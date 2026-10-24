"""Round 2: clean the auto-labelled YouTube frames with the round-1 model.

The auto-labels (Grounding DINO people and hoops, avishah balls) find far players and sideline
hoops that round 1, trained on broadcast angles, misses. Their weak class is referee: coaches,
the bench and spectators were boxed as referees. So the auto-labels stay, except that an auto
referee is kept only where round 1 also sees a person, and gets round 1's class. Round 1 then
adds confident boxes nobody had. Frames of one video are near-duplicates, so frames without a
ball are thinned.

Round 3 (--clean-ball) drops every frame that might show a ball. Round 5 (--ball-from-model CONF)
puts those frames back with the model's own balls: the auto ball rows are dropped, the model's balls
at >= CONF are the ball labels, and the other classes are merged as above.

    python -m ml.spark.pseudo_label --weights runs/spark/s_1280/weights/best.pt
    python -m ml.spark.pseudo_label --weights runs/spark/m_1280_clean100/weights/best.pt --ball-from-model 0.6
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

PLAYER, BALL, HOOP, REFEREE = 0, 1, 2, 3
# Bar for round 1 to add a box nobody had. Sideline footage is a new angle, so hoop and referee are lower.
CONF = {PLAYER: 0.5, BALL: 0.5, HOOP: 0.4, REFEREE: 0.4}
CONFIRM = 0.25        # round 1 "sees a person" at an auto referee
RELABEL_REF = 0.5     # round 1 referee confidence that turns an auto player into a referee
SRC = REPO / "data" / "spark" / "raw" / "youtube_tier2" / "dataset"
OUT = REPO / "data" / "spark" / "raw" / "youtube_tier2" / "pseudo"


def iou(a, b) -> float:
    """Boxes as normalised (x_center, y_center, w, h)."""
    ax0, ay0, ax1, ay1 = a[0] - a[2] / 2, a[1] - a[3] / 2, a[0] + a[2] / 2, a[1] + a[3] / 2
    bx0, by0, bx1, by1 = b[0] - b[2] / 2, b[1] - b[3] / 2, b[0] + b[2] / 2, b[1] + b[3] / 2
    inter = max(0.0, min(ax1, bx1) - max(ax0, bx0)) * max(0.0, min(ay1, by1) - max(ay0, by0))
    union = a[2] * a[3] + b[2] * b[3] - inter
    return inter / union if union > 0 else 0.0


def merge_labels(preds, auto, conf=CONF, same_iou=0.3):
    """preds: (cls, conf, x, y, w, h) from round 1; auto: (cls, x, y, w, h) auto-label rows.
    Returns label rows (cls, x, y, w, h)."""
    def best(box, classes, at_least):
        hits = [(p, c) for c, p, *b in preds if c in classes and p >= at_least and iou(box, b) > same_iou]
        return max(hits, default=None)

    out = []
    for c, *box in auto:
        if c == REFEREE:
            hit = best(box, (PLAYER, REFEREE), CONFIRM)
            if hit:
                out.append((hit[1], *box))
            continue
        if c == PLAYER and best(box, (REFEREE,), RELABEL_REF):
            c = REFEREE
        out.append((c, *box))
    for c, p, *box in preds:
        if p >= conf[c] and not any(iou(box, b) > same_iou for _, *b in out):
            out.append((c, *box))
    return out


def merge_labels_ball_from_model(preds, auto, ball_conf, conf=CONF, same_iou=0.3):
    """Round 5: ball labels only from the model. Auto ball rows are dropped; model balls at
    >= ball_conf are kept, the most confident first, one box per ball (IoU > same_iou is the same
    ball). The other classes go through merge_labels."""
    rows = merge_labels([p for p in preds if p[0] != BALL], [r for r in auto if r[0] != BALL], conf, same_iou)
    balls = []
    for _, _, *box in sorted((p for p in preds if p[0] == BALL and p[1] >= ball_conf), key=lambda p: -p[1]):
        if not any(iou(box, b) > same_iou for b in balls):
            balls.append(box)
    return rows + [(BALL, *b) for b in balls]


BALL_CANDIDATE = 0.15  # round 3: any ball this likely means the frame cannot be shown without its ball


def has_ball_candidate(preds, auto, min_conf: float = BALL_CANDIDATE) -> bool:
    return any(c == BALL for c, *_ in auto) or any(c == BALL and p >= min_conf for c, p, *_ in preds)


def keep_frame(name: str, has_ball: bool, every: int = 3) -> bool:
    """Every ball frame, and a fixed 1-in-`every` of the rest (stable across runs)."""
    return has_ball or int(hashlib.md5(name.encode()).hexdigest(), 16) % every == 0


def _read_auto(label: Path) -> list:
    if not label.exists():
        return []
    rows = [line.split() for line in label.read_text().splitlines() if line.strip()]
    return [(int(r[0]), *(float(v) for v in r[1:5])) for r in rows]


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
    ball = ap.add_mutually_exclusive_group()
    ball.add_argument("--clean-ball", action="store_true",
                      help="round 3: drop every frame with a ball candidate, so all ball labels come from people")
    ball.add_argument("--ball-from-model", type=float, default=None, metavar="CONF",
                      help="round 5: drop the auto balls, label the model's balls at >= CONF instead")
    a = ap.parse_args()

    from ultralytics import YOLO
    model = YOLO(str(a.weights))
    classes = load_classes()
    assert {int(k): v for k, v in model.names.items()} == classes, (model.names, classes)

    if a.out.exists():
        shutil.rmtree(a.out)
    t0, counts, kept, seen = time.time(), {v: 0 for v in classes.values()}, 0, 0
    unsure = 0  # kept frames that may show a ball but have no ball label
    pred_conf = min(CONFIRM, BALL_CANDIDATE, *([] if a.ball_from_model is None else [a.ball_from_model]))
    for split in ("train", "val"):
        (a.out / "images" / split).mkdir(parents=True)
        (a.out / "labels" / split).mkdir(parents=True)
        # A folder, not a list of paths: ultralytics decodes a whole list into memory up front.
        for r in model.predict(str(a.src / "images" / split), imgsz=a.imgsz, conf=pred_conf,
                               agnostic_nms=True, device=a.device, stream=True, verbose=False, batch=16):
            img = Path(r.path)
            seen += 1
            preds = [(int(c), float(p), *map(float, xywh))
                     for c, p, xywh in zip(r.boxes.cls, r.boxes.conf, r.boxes.xywhn)]
            auto = _read_auto(a.src / "labels" / split / (img.stem + ".txt"))
            if a.clean_ball and has_ball_candidate(preds, auto):
                continue
            if a.ball_from_model is not None:
                rows = merge_labels_ball_from_model(preds, auto, a.ball_from_model)
            else:
                rows = merge_labels(preds, auto)
            has_ball = any(c == BALL for c, *_ in rows)
            if not keep_frame(img.name, has_ball, a.every):
                continue
            kept += 1
            unsure += not has_ball and has_ball_candidate(preds, auto)
            _place(img, a.out / "images" / split / img.name)
            (a.out / "labels" / split / (img.stem + ".txt")).write_text(
                "".join(f"{c} {x:.6f} {y:.6f} {w:.6f} {h:.6f}\n" for c, x, y, w, h in rows))
            for c, *_ in rows:
                counts[classes[c]] += 1
    (a.out / "data.yaml").write_text(yaml.safe_dump(
        {"train": "images/train", "val": "images/val", "names": classes}, sort_keys=False))
    summary = {"weights": str(a.weights), "frames_seen": seen, "frames_kept": kept, "every": a.every,
               "clean_ball": a.clean_ball, "ball_from_model": a.ball_from_model,
               "kept_unlabelled_ball_candidate": unsure,
               "conf": CONF, "counts": counts, "seconds": round(time.time() - t0, 1)}
    (a.out / "label_summary.json").write_text(json.dumps(summary, indent=1))
    print(json.dumps(summary))


if __name__ == "__main__":
    main()
