"""Round 2: relabel the auto-labelled YouTube frames with the round-1 model.

Grounding DINO tagged coaches, the bench and spectators as referees, so player and referee
boxes come from the round-1 model, which learnt referees from the hand-labelled Roboflow sets.
Round 1 learnt hoops from broadcast angles and misses most sideline hoops (198 found where
Grounding DINO found 13k), so hoops are Grounding DINO's plus any new ones round 1 finds, and
balls are the avishah ball model's plus round 1's confident ones.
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
from ml.spark.fetch_public import REPO

BALL, HOOP = 1, 2
# Sideline YouTube footage is a new angle for round 1, so hoop and referee use a lower bar.
CONF = {0: 0.5, 1: 0.5, 2: 0.4, 3: 0.4}
KEEP_AUTO = (BALL, HOOP)  # classes whose existing auto-labels are kept and joined with round 1's
SRC = REPO / "data" / "spark" / "raw" / "youtube_tier2" / "dataset"
OUT = REPO / "data" / "spark" / "raw" / "youtube_tier2" / "pseudo"


def iou(a, b) -> float:
    """Boxes as normalised (x_center, y_center, w, h)."""
    ax0, ay0, ax1, ay1 = a[0] - a[2] / 2, a[1] - a[3] / 2, a[0] + a[2] / 2, a[1] + a[3] / 2
    bx0, by0, bx1, by1 = b[0] - b[2] / 2, b[1] - b[3] / 2, b[0] + b[2] / 2, b[1] + b[3] / 2
    inter = max(0.0, min(ax1, bx1) - max(ax0, bx0)) * max(0.0, min(ay1, by1) - max(ay0, by0))
    union = a[2] * a[3] + b[2] * b[3] - inter
    return inter / union if union > 0 else 0.0


def merge_labels(preds, kept, conf=CONF, same_iou=0.3):
    """preds: (cls, conf, x, y, w, h) from the round-1 model; kept: {cls: [(x, y, w, h)]} existing
    auto-labels to keep. A prediction of a kept class is added only if it is a new box.
    Returns label rows (cls, x, y, w, h)."""
    out = [(c, *b) for c, boxes in kept.items() for b in boxes]
    for c, p, *box in preds:
        if p < conf[c]:
            continue
        if c in kept and any(iou(box, b) > same_iou for b in kept[c]):
            continue
        out.append((c, *box))
    return out


def keep_frame(name: str, has_ball: bool, every: int = 3) -> bool:
    """Every ball frame, and a fixed 1-in-`every` of the rest (stable across runs)."""
    return has_ball or int(hashlib.md5(name.encode()).hexdigest(), 16) % every == 0


def _read_kept(label: Path) -> dict:
    kept = {c: [] for c in KEEP_AUTO}
    if label.exists():
        for r in (line.split() for line in label.read_text().splitlines() if line.strip()):
            if int(r[0]) in kept:
                kept[int(r[0])].append(tuple(float(v) for v in r[1:5]))
    return kept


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
        # A folder, not a list of paths: ultralytics decodes a whole list into memory up front.
        for r in model.predict(str(a.src / "images" / split), imgsz=a.imgsz, conf=min(CONF.values()),
                               agnostic_nms=True, device=a.device, stream=True, verbose=False, batch=16):
            img = Path(r.path)
            seen += 1
            preds = [(int(c), float(p), *map(float, xywh))
                     for c, p, xywh in zip(r.boxes.cls, r.boxes.conf, r.boxes.xywhn)]
            rows = merge_labels(preds, _read_kept(a.src / "labels" / split / (img.stem + ".txt")))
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
