import pytest

from ml.spark.pseudo_label import BALL, HOOP, iou, keep_frame, merge_labels

CONF = {0: 0.5, 1: 0.5, 2: 0.4, 3: 0.4}


def test_iou_of_identical_and_disjoint_boxes():
    assert iou((0.5, 0.5, 0.2, 0.2), (0.5, 0.5, 0.2, 0.2)) == pytest.approx(1.0)
    assert iou((0.1, 0.1, 0.1, 0.1), (0.9, 0.9, 0.1, 0.1)) == 0.0


def test_merge_drops_low_confidence_and_keeps_the_avishah_balls():
    preds = [(0, 0.9, 0.2, 0.5, 0.1, 0.3),   # player, kept
             (3, 0.35, 0.6, 0.5, 0.1, 0.3),  # referee under 0.4, dropped
             (3, 0.8, 0.7, 0.5, 0.1, 0.3),   # referee, kept
             (1, 0.7, 0.40, 0.40, 0.02, 0.02),  # same ball as the avishah one, not doubled
             (1, 0.6, 0.80, 0.20, 0.02, 0.02)]  # a second ball the avishah model missed
    out = merge_labels(preds, kept={BALL: [(0.401, 0.40, 0.02, 0.02)]}, conf=CONF)
    assert [c for c, *_ in out].count(BALL) == 2
    assert (0, 0.2, 0.5, 0.1, 0.3) in out and (3, 0.7, 0.5, 0.1, 0.3) in out
    assert not any(c == 3 and x == 0.6 for c, x, *_ in out)
    assert (BALL, 0.401, 0.40, 0.02, 0.02) in out


def test_keep_frame_keeps_every_ball_frame_and_thins_the_rest():
    names = [f"vid_{i:05d}.jpg" for i in range(300)]
    assert all(keep_frame(n, has_ball=True, every=3) for n in names)
    kept = sum(keep_frame(n, has_ball=False, every=3) for n in names)
    assert 70 < kept < 130  # about a third, and the same third on every run
    assert kept == sum(keep_frame(n, has_ball=False, every=3) for n in names)


def test_main_streams_each_split_from_its_folder(tmp_path, monkeypatch):
    # A Python list makes ultralytics decode every image up front (autocast_list): with 11k
    # frames that blew the container's 48 GB cap and killed the first round-2 run.
    import sys
    import types

    from ml.spark import pseudo_label
    from ml.spark.classes import load_classes

    sources = []

    class FakeYOLO:
        def __init__(self, path):
            self.names = load_classes()

        def predict(self, source, **kw):
            sources.append(source)
            assert kw["stream"] is True
            return iter(())

    monkeypatch.setitem(sys.modules, "ultralytics", types.SimpleNamespace(YOLO=FakeYOLO))
    src = tmp_path / "src"
    for split in ("train", "val"):
        (src / "images" / split).mkdir(parents=True)
        (src / "images" / split / "v_00001.jpg").write_bytes(b"")
    monkeypatch.setattr(sys, "argv", ["pl", "--weights", "w.pt", "--src", str(src), "--out", str(tmp_path / "out")])
    pseudo_label.main()
    assert sources == [str(src / "images" / "train"), str(src / "images" / "val")]


def test_merge_keeps_the_auto_labelled_hoops_the_round_1_model_misses():
    # Round 1 learnt hoops from broadcast angles and found 198 hoops in 6,460 sideline frames
    # where Grounding DINO found 13k; dropping those would teach "hoop = background".
    gdino_hoops = [(0.8, 0.3, 0.05, 0.08), (0.1, 0.3, 0.05, 0.08)]
    preds = [(2, 0.9, 0.801, 0.3, 0.05, 0.08),   # same hoop as GDINO's first, not doubled
             (2, 0.5, 0.5, 0.2, 0.05, 0.08)]     # a hoop GDINO missed
    out = merge_labels(preds, kept={HOOP: gdino_hoops}, conf=CONF)
    assert [c for c, *_ in out].count(HOOP) == 3
    assert (HOOP, 0.1, 0.3, 0.05, 0.08) in out
