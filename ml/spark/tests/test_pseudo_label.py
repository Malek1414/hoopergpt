from pathlib import Path

import pytest

from ml.spark.pseudo_label import BALL, HOOP, iou, keep_frame, merge_labels

CONF = {0: 0.5, 1: 0.5, 2: 0.4, 3: 0.4}


def test_iou_of_identical_and_disjoint_boxes():
    assert iou((0.5, 0.5, 0.2, 0.2), (0.5, 0.5, 0.2, 0.2)) == pytest.approx(1.0)
    assert iou((0.1, 0.1, 0.1, 0.1), (0.9, 0.9, 0.1, 0.1)) == 0.0


def test_auto_referees_stay_only_where_round_1_sees_a_person_and_take_its_class():
    # Grounding DINO calls coaches, the bench and spectators referees (yellow boxes in the preview).
    auto = [(3, 0.1, 0.5, 0.05, 0.2),   # round 1 sees a player here -> player
            (3, 0.3, 0.5, 0.05, 0.2),   # round 1 sees a referee here -> referee
            (3, 0.9, 0.9, 0.05, 0.2)]   # nobody else sees a person (a seated spectator) -> dropped
    preds = [(0, 0.3, 0.1, 0.5, 0.05, 0.2), (3, 0.3, 0.3, 0.5, 0.05, 0.2)]
    out = merge_labels(preds, auto, conf=CONF)
    assert (0, 0.1, 0.5, 0.05, 0.2) in out and (3, 0.3, 0.5, 0.05, 0.2) in out
    assert not any(x == 0.9 for _, x, *_ in out)


def test_auto_players_balls_and_hoops_are_kept_and_round_1_only_adds_new_boxes():
    auto = [(0, 0.2, 0.5, 0.05, 0.2), (BALL, 0.40, 0.40, 0.02, 0.02), (HOOP, 0.8, 0.3, 0.05, 0.08)]
    preds = [(BALL, 0.7, 0.401, 0.40, 0.02, 0.02),   # same ball, not doubled
             (BALL, 0.6, 0.80, 0.20, 0.02, 0.02),    # a ball the avishah model missed
             (HOOP, 0.9, 0.801, 0.3, 0.05, 0.08),    # same hoop
             (0, 0.8, 0.6, 0.5, 0.05, 0.2),          # a far player Grounding DINO missed
             (0, 0.3, 0.7, 0.5, 0.05, 0.2)]          # too unsure to add
    out = merge_labels(preds, auto, conf=CONF)
    assert [c for c, *_ in out].count(BALL) == 2 and [c for c, *_ in out].count(HOOP) == 1
    assert (0, 0.6, 0.5, 0.05, 0.2) in out and not any(x == 0.7 for _, x, *_ in out)
    assert (0, 0.2, 0.5, 0.05, 0.2) in out


def test_a_confident_round_1_referee_relabels_an_auto_player():
    out = merge_labels([(3, 0.7, 0.2, 0.5, 0.05, 0.2)], [(0, 0.2, 0.5, 0.05, 0.2)], conf=CONF)
    assert out == [(3, 0.2, 0.5, 0.05, 0.2)]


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


def test_clean_ball_mode_drops_any_frame_where_a_ball_might_be():
    # Round 3: every ball label comes from a person. A YouTube frame with any ball candidate (an
    # auto-labelled ball, or round 2 at a low 0.15) is dropped, since keeping it without its ball
    # would teach "ball = background".
    from ml.spark.pseudo_label import has_ball_candidate
    assert has_ball_candidate([], [(BALL, 0.5, 0.5, 0.02, 0.02)])
    assert has_ball_candidate([(BALL, 0.2, 0.5, 0.5, 0.02, 0.02)], [])
    assert not has_ball_candidate([(BALL, 0.1, 0.5, 0.5, 0.02, 0.02), (0, 0.9, 0.2, 0.5, 0.1, 0.3)],
                                  [(0, 0.2, 0.5, 0.1, 0.3), (HOOP, 0.8, 0.3, 0.05, 0.08)])


def test_ball_from_model_drops_auto_balls_and_keeps_confident_model_balls():
    # Round 5: the avishah auto balls are dropped; round 4's own balls at >= 0.6 are the ball labels.
    from ml.spark.pseudo_label import merge_labels_ball_from_model
    auto = [(0, 0.2, 0.5, 0.05, 0.2), (BALL, 0.40, 0.40, 0.02, 0.02)]
    preds = [(BALL, 0.9, 0.70, 0.30, 0.02, 0.02),    # confident: kept
             (BALL, 0.6, 0.10, 0.10, 0.02, 0.02),    # exactly at the bar: kept
             (BALL, 0.5, 0.401, 0.40, 0.02, 0.02)]   # the auto ball's spot, too unsure: no ball there
    out = merge_labels_ball_from_model(preds, auto, ball_conf=0.6, conf=CONF)
    assert sorted(r for r in out if r[0] == BALL) == [(BALL, 0.10, 0.10, 0.02, 0.02), (BALL, 0.70, 0.30, 0.02, 0.02)]
    assert (0, 0.2, 0.5, 0.05, 0.2) in out


def test_ball_from_model_keeps_one_box_per_ball():
    from ml.spark.pseudo_label import merge_labels_ball_from_model
    preds = [(BALL, 0.7, 0.505, 0.50, 0.02, 0.02),   # same ball as the 0.9 box (IoU > 0.3): dropped
             (BALL, 0.9, 0.500, 0.50, 0.02, 0.02),
             (BALL, 0.8, 0.200, 0.20, 0.02, 0.02)]   # another ball: kept
    out = merge_labels_ball_from_model(preds, [], ball_conf=0.6, conf=CONF)
    assert sorted(out) == [(BALL, 0.2, 0.2, 0.02, 0.02), (BALL, 0.5, 0.5, 0.02, 0.02)]


def test_ball_from_model_treats_other_classes_like_merge_labels():
    from ml.spark.pseudo_label import merge_labels_ball_from_model
    auto = [(3, 0.1, 0.5, 0.05, 0.2), (3, 0.9, 0.9, 0.05, 0.2), (0, 0.3, 0.5, 0.05, 0.2),
            (HOOP, 0.8, 0.3, 0.05, 0.08), (BALL, 0.5, 0.5, 0.02, 0.02)]
    preds = [(0, 0.3, 0.1, 0.5, 0.05, 0.2), (3, 0.7, 0.3, 0.5, 0.05, 0.2), (0, 0.8, 0.6, 0.5, 0.05, 0.2),
             (HOOP, 0.9, 0.801, 0.3, 0.05, 0.08), (BALL, 0.55, 0.7, 0.7, 0.02, 0.02)]
    out = merge_labels_ball_from_model(preds, auto, ball_conf=0.6, conf=CONF)
    no_ball = merge_labels([p for p in preds if p[0] != BALL], [r for r in auto if r[0] != BALL], conf=CONF)
    assert out == no_ball and BALL not in [c for c, *_ in out]


class _Boxes:
    def __init__(self, rows):
        self.cls = [r[0] for r in rows]
        self.conf = [r[1] for r in rows]
        self.xywhn = [r[2:] for r in rows]


def _run_main(tmp_path, monkeypatch, extra, frames):
    """Runs pseudo_label.main on fake predictions. frames: {split: {name: (preds, auto_rows)}}."""
    import sys
    import types

    from ml.spark import pseudo_label
    from ml.spark.classes import load_classes

    src = tmp_path / "src"
    for split in ("train", "val"):
        (src / "images" / split).mkdir(parents=True)
        (src / "labels" / split).mkdir(parents=True)
        for name, (_, auto) in frames.get(split, {}).items():
            (src / "images" / split / name).write_bytes(b"")
            (src / "labels" / split / name.replace(".jpg", ".txt")).write_text(
                "".join(" ".join(map(str, r)) + "\n" for r in auto))

    class FakeYOLO:
        def __init__(self, path):
            self.names = load_classes()

        def predict(self, source, **kw):
            assert kw["conf"] <= 0.15
            split = Path(source).name
            return iter([types.SimpleNamespace(path=str(Path(source) / n), boxes=_Boxes(p))
                         for n, (p, _) in frames.get(split, {}).items()])

    monkeypatch.setitem(sys.modules, "ultralytics", types.SimpleNamespace(YOLO=FakeYOLO))
    out = tmp_path / "out"
    monkeypatch.setattr(sys, "argv", ["pl", "--weights", "w.pt", "--src", str(src), "--out", str(out), *extra])
    pseudo_label.main()
    return out


def test_main_ball_from_model_writes_model_balls_and_records_the_option(tmp_path, monkeypatch):
    import json
    frames = {"train": {"v_00001.jpg": ([(BALL, 0.8, 0.3, 0.3, 0.02, 0.02), (0, 0.9, 0.6, 0.5, 0.05, 0.2)],
                                        [(BALL, 0.7, 0.7, 0.02, 0.02)]),
                        # an auto ball, but round 4 is unsure (0.5): kept without a ball, and counted
                        "v_00002.jpg": ([(BALL, 0.5, 0.7, 0.7, 0.02, 0.02)], [(BALL, 0.7, 0.7, 0.02, 0.02)])}}
    out = _run_main(tmp_path, monkeypatch, ["--ball-from-model", "0.6", "--every", "1"], frames)
    rows = [line.split() for line in (out / "labels" / "train" / "v_00001.txt").read_text().splitlines()]
    assert [r[0] for r in rows].count("1") == 1 and ["1", "0.300000", "0.300000", "0.020000", "0.020000"] in rows
    summary = json.loads((out / "label_summary.json").read_text())
    assert summary["ball_from_model"] == 0.6 and summary["clean_ball"] is False
    assert summary["counts"]["ball"] == 1 and summary["kept_unlabelled_ball_candidate"] == 1
    assert (out / "labels" / "train" / "v_00002.txt").read_text() == ""


def test_ball_from_model_and_clean_ball_are_mutually_exclusive(tmp_path, monkeypatch, capsys):
    with pytest.raises(SystemExit):
        _run_main(tmp_path, monkeypatch, ["--ball-from-model", "0.6", "--clean-ball"], {})
    assert "not allowed with" in capsys.readouterr().err
