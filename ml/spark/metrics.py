"""Pure ball metrics. Boxes are (x1, y1, x2, y2) in pixels."""
from __future__ import annotations

Box = tuple[float, float, float, float]


def iou(a: Box, b: Box) -> float:
    ix1, iy1 = max(a[0], b[0]), max(a[1], b[1])
    ix2, iy2 = min(a[2], b[2]), min(a[3], b[3])
    inter = max(0.0, ix2 - ix1) * max(0.0, iy2 - iy1)
    if inter == 0:
        return 0.0
    area = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter
    return inter / area


def ball_recall(preds: list[list[tuple[Box, float]]], gts: list[list[Box]],
                conf: float, iou_thr: float = 0.3) -> dict:
    tp = fn = fp = 0
    for frame_preds, frame_gts in zip(preds, gts):
        kept = [b for b, c in frame_preds if c >= conf]
        matched = set()
        for g in frame_gts:
            hit = next((i for i, p in enumerate(kept) if i not in matched and iou(p, g) >= iou_thr), None)
            if hit is None:
                fn += 1
            else:
                tp += 1
                matched.add(hit)
        fp += len(kept) - len(matched)
    n_gt = tp + fn
    return {"recall": (tp / n_gt) if n_gt else None, "tp": tp, "fn": fn, "fp": fp,
            "fp_per_frame": fp / len(preds) if preds else 0.0}


def longest_gap(has_ball: list[bool], fps: float) -> dict:
    best = run = 0
    best_start = start = 0
    for i, seen in enumerate(has_ball):
        if seen:
            run = 0
            continue
        if run == 0:
            start = i
        run += 1
        if run > best:
            best, best_start = run, start
    return {"longest_gap_frames": best, "longest_gap_s": best / fps,
            "gap_start_frame": best_start if best else 0,
            "coverage": (sum(has_ball) / len(has_ball)) if has_ball else 0.0}
