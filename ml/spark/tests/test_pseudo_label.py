import pytest

from ml.spark.pseudo_label import BALL, iou, keep_frame, merge_labels

CONF = {0: 0.5, 1: 0.5, 2: 0.5, 3: 0.6}


def test_iou_of_identical_and_disjoint_boxes():
    assert iou((0.5, 0.5, 0.2, 0.2), (0.5, 0.5, 0.2, 0.2)) == pytest.approx(1.0)
    assert iou((0.1, 0.1, 0.1, 0.1), (0.9, 0.9, 0.1, 0.1)) == 0.0


def test_merge_drops_low_confidence_and_keeps_the_avishah_balls():
    preds = [(0, 0.9, 0.2, 0.5, 0.1, 0.3),   # player, kept
             (3, 0.55, 0.6, 0.5, 0.1, 0.3),  # referee under its stricter 0.6, dropped
             (3, 0.8, 0.7, 0.5, 0.1, 0.3),   # referee, kept
             (1, 0.7, 0.40, 0.40, 0.02, 0.02),  # same ball as the avishah one, not doubled
             (1, 0.6, 0.80, 0.20, 0.02, 0.02)]  # a second ball the avishah model missed
    out = merge_labels(preds, kept_balls=[(0.401, 0.40, 0.02, 0.02)], conf=CONF)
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
