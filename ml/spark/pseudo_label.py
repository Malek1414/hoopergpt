"""Round 2: relabel the auto-labelled YouTube frames with the round-1 model.

Grounding DINO tagged coaches, the bench and spectators as referees. The round-1 model
learnt referees from the hand-labelled Roboflow sets (91% recall on held-out frames), so
its boxes replace the auto-labels for player, hoop and referee. The ball boxes from the
avishah ball model are kept and joined with the round-1 model's confident balls.
Frames of one video are near-duplicates, so frames without a ball are thinned.

    python -m ml.spark.pseudo_label --weights runs/spark/s_1280/weights/best.pt
"""
import argparse
import hashlib
import json
import os
import shutil
import time
from pathlib import Path

import yaml

from ml.spark.classes import load_classes
from ml.spark.fetch_public import IMG_EXT, REPO

BALL = 1
# Referee is stricter: it is the class round 1 is meant to clean up.
CONF = {0: 0.5, 1: 0.5, 2: 0.5, 3: 0.6}
SRC = REPO / "data" / "spark" / "raw" / "youtube_tier2" / "dataset"
OUT = REPO / "data" / "spark" / "raw" / "youtube_tier2" / "pseudo"


def iou(a, b) -> float:
    """Boxes as normalised (x_center, y_center, w, h)."""
    ax0, ay0, ax1, ay1 = a[0] - a[2] / 2, a[1] - a[3] / 2, a[0] + a[2] / 2, a[1] + a[3] / 2
    bx0, by0, bx1, by1 = b[0] - b[2] / 2, b[1] - b[3] / 2, b[0] + b[2] / 2, b[1] + b[3] / 2
    inter = max(0.0, min(ax1, bx1) - max(ax0, bx0)) * max(0.0, min(ay1, by1) - max(ay0, by0))
    union = a[2] * a[3] + b[2] * b[3] - inter
    return inter / union if union > 0 else 0.0


def merge_labels(preds, kept_balls, conf=CONF, same_ball_iou=0.3):
    """preds: (cls, conf, x, y, w, h) from the round-1 model; kept_balls: (x, y, w, h).
    Returns label rows (cls, x, y, w, h)."""
    out = [(BALL, *b) for b in kept_balls]
    for c, p, *box in preds:
        if p < conf[c]:
            continue
        if c == BALL and any(iou(box, b) > same_ball_iou for b in kept_balls):
            continue
        out.append((c, *box))
    return out


def keep_frame(name: str, has_ball: bool, every: int = 3) -> bool:
    """Every ball frame, and a fixed 1-in-`every` of the rest (stable across runs)."""
    return has_ball or int(hashlib.md5(name.encode()).hexdigest(), 16) % every == 0


def _read_balls(label: Path):
    if not label.exists():
        return []
    rows = [line.split() for line in label.read_text().splitlines() if line.strip()]
    return [tuple(float(v) for v in r[1:5]) for r in rows if int(r[0]) == BALL]


def _place(src: Path, dst: Path) -> None:
    try:
        os.link(src, dst)  # same disk: no second copy of 11k frames
    except OSError:
        shutil.copy2(src, dst)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--weights", type=Path, required=True)
    ap.add_argument("--src", type=Path, default=SRC)
    ap.add_argument("--out", type=Path, default=OUT)
    ap.add_argument("--every", type=int, default=3, help="keep 1 in N frames that have no ball")
    ap.add_argument("--imgsz", type=int, default=1280)
    ap.add_argument("--device", default="0")
    a = ap.parse_args()

    from ultralytics import YOLO
    model = YOLO(str(a.weights))
    classes = load_classes()
    assert {int(k): v for k, v in model.names.items()} == classes, (model.names, classes)

    if a.out.exists():
        shutil.rmtree(a.out)
    t0, counts, kept, seen = time.time(), {v: 0 for v in classes.values()}, 0, 0
    for split in ("train", "val"):
        (a.out / "images" / split).mkdir(parents=True)
        (a.out / "labels" / split).mkdir(parents=True)
        imgs = sorted(p for p in (a.src / "images" / split).iterdir() if p.suffix.lower() in IMG_EXT)
        for r in model.predict([str(p) for p in imgs], imgsz=a.imgsz, conf=min(CONF.values()),
                               agnostic_nms=True, device=a.device, stream=True, verbose=False, batch=16):
            img = Path(r.path)
            seen += 1
            preds = [(int(c), float(p), *map(float, xywh))
                     for c, p, xywh in zip(r.boxes.cls, r.boxes.conf, r.boxes.xywhn)]
            rows = merge_labels(preds, _read_balls(a.src / "labels" / split / (img.stem + ".txt")))
            if not keep_frame(img.name, any(c == BALL for c, *_ in rows), a.every):
                continue
            kept += 1
            _place(img, a.out / "images" / split / img.name)
            (a.out / "labels" / split / (img.stem + ".txt")).write_text(
                "".join(f"{c} {x:.6f} {y:.6f} {w:.6f} {h:.6f}\n" for c, x, y, w, h in rows))
            for c, *_ in rows:
                counts[classes[c]] += 1
    (a.out / "data.yaml").write_text(yaml.safe_dump(
        {"train": "images/train", "val": "images/val", "names": classes}, sort_keys=False))
    summary = {"weights": str(a.weights), "frames_seen": seen, "frames_kept": kept, "every": a.every,
               "conf": CONF, "counts": counts, "seconds": round(time.time() - t0, 1)}
    (a.out / "label_summary.json").write_text(json.dumps(summary, indent=1))
    print(json.dumps(summary))


if __name__ == "__main__":
    main()
