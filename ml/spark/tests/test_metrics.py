from ml.spark.metrics import ball_recall, iou, longest_gap


def test_iou_basic():
    assert iou((0, 0, 10, 10), (0, 0, 10, 10)) == 1.0
    assert iou((0, 0, 10, 10), (10, 10, 20, 20)) == 0.0
    assert abs(iou((0, 0, 10, 10), (5, 0, 15, 10)) - 1 / 3) < 1e-9


def test_ball_recall_counts_tp_fn_fp_at_threshold():
    gts = [[(0, 0, 10, 10)], [(0, 0, 10, 10)], []]
    preds = [[((1, 1, 11, 11), 0.9)],            # tp
             [((50, 50, 60, 60), 0.9)],          # fp, and the gt is fn
             [((0, 0, 10, 10), 0.2)]]            # below conf: ignored
    r = ball_recall(preds, gts, conf=0.35)
    assert r == {"recall": 0.5, "tp": 1, "fn": 1, "fp": 1, "fp_per_frame": 1 / 3}


def test_ball_recall_handles_no_ground_truth():
    assert ball_recall([[]], [[]], conf=0.35)["recall"] is None


def test_longest_gap_measures_the_longest_false_run():
    has = [True, False, False, False, True, False, True, True]
    g = longest_gap(has, fps=2.0)
    assert g == {"longest_gap_frames": 3, "longest_gap_s": 1.5, "gap_start_frame": 1, "coverage": 0.5}


def test_longest_gap_all_seen_and_all_missing():
    assert longest_gap([True, True], fps=30)["longest_gap_frames"] == 0
    assert longest_gap([False] * 60, fps=30)["longest_gap_s"] == 2.0
