"""Ball report for a model, on a labeled YOLO dir or on a clip.

  python -m ml.spark.eval_ball --weights models/followcam_s_1280.pt --labeled data/spark/dataset --split val
  python -m ml.spark.eval_ball --weights models/followcam_s_1280.pt --clip data/clips/rig01.mp4 --conf 0.35

Labeled mode: recall at IoU 0.3 and FP per frame for conf in 0.25/0.35/0.45.
Clip mode: fraction of frames with a ball, longest gap in seconds, and a
contact sheet of the 8 frames around the longest gap (out/spark/*_gaps.jpg).
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image

from ml.spark.classes import load_classes
from ml.spark.metrics import ball_recall, longest_gap

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "out" / "spark"
BALL = 1


def _yolo_to_xyxy(line: str, w: int, h: int):
    c, cx, cy, bw, bh = line.split()[:5]
    cx, cy, bw, bh = float(cx) * w, float(cy) * h, float(bw) * w, float(bh) * h
    return int(c), (cx - bw / 2, cy - bh / 2, cx + bw / 2, cy + bh / 2)


def eval_labeled(model, root: Path, split: str, imgsz: int, device: str, confs: list[float]) -> dict:
    images = sorted((root / "images" / split).glob("*"))
    gts, preds = [], []
    for img in images:
        w, h = Image.open(img).size
        label = root / "labels" / split / (img.stem + ".txt")
        g = []
        if label.exists():
            for line in label.read_text().splitlines():
                if line.strip():
                    c, box = _yolo_to_xyxy(line, w, h)
                    if c == BALL:
                        g.append(box)
        gts.append(g)
        r = model.predict(str(img), imgsz=imgsz, conf=min(confs), device=device, verbose=False)[0]
        preds.append([(tuple(b.xyxy[0].tolist()), float(b.conf[0])) for b in r.boxes if int(b.cls[0]) == BALL])
    return {"mode": "labeled", "split": split, "images": len(images),
            "by_conf": {str(c): ball_recall(preds, gts, conf=c) for c in confs}}


def eval_clip(model, clip: Path, imgsz: int, device: str, conf: float, sheet: Path) -> dict:
    import cv2

    cap = cv2.VideoCapture(str(clip))
    fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
    has: list[bool] = []
    while True:
        ok, frame = cap.read()
        if not ok:
            break
        r = model.predict(frame, imgsz=imgsz, conf=conf, device=device, verbose=False)[0]
        has.append(any(int(b.cls[0]) == BALL for b in r.boxes))
    cap.release()
    g = longest_gap(has, fps)
    _gap_sheet(clip, has, g["gap_start_frame"], sheet)
    return {"mode": "clip", "clip": str(clip), "fps": fps, "frames": len(has), "conf": conf, **g,
            "gap_sheet": str(sheet)}


def _gap_sheet(clip: Path, has: list[bool], start: int, out: Path) -> None:
    """Second pass: seek to the longest gap and tile 8 frames around it. Keeps memory flat on long clips."""
    import cv2

    cap = cv2.VideoCapture(str(clip))
    first = max(0, start - 2)
    cap.set(cv2.CAP_PROP_POS_FRAMES, first)
    tiles = []
    for i in range(first, min(first + 8, len(has))):
        ok, f = cap.read()
        if not ok:
            break
        f = cv2.resize(f, (480, 270))
        cv2.putText(f, f"f{i} {'ball' if has[i] else 'no ball'}", (8, 24), cv2.FONT_HERSHEY_SIMPLEX, 0.7,
                    (0, 255, 0) if has[i] else (0, 0, 255), 2)
        tiles.append(f)
    cap.release()
    if not tiles:
        return
    while len(tiles) % 4:
        tiles.append(tiles[-1] * 0)
    rows = [cv2.hconcat(tiles[i:i + 4]) for i in range(0, len(tiles), 4)]
    out.parent.mkdir(parents=True, exist_ok=True)
    cv2.imwrite(str(out), cv2.vconcat(rows) if len(rows) > 1 else rows[0])


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--weights", type=Path, required=True)
    ap.add_argument("--labeled", type=Path, help="YOLO dataset root")
    ap.add_argument("--split", default="val")
    ap.add_argument("--clip", type=Path)
    ap.add_argument("--imgsz", type=int, default=1280)
    ap.add_argument("--conf", type=float, default=0.35, help="clip mode threshold")
    ap.add_argument("--device", default="0")
    a = ap.parse_args()
    if bool(a.labeled) == bool(a.clip):
        ap.error("give exactly one of --labeled or --clip")
    from ultralytics import YOLO

    model = YOLO(str(a.weights))
    assert load_classes()[BALL] == "ball"
    if a.labeled:
        rep = eval_labeled(model, a.labeled, a.split, a.imgsz, a.device, [0.25, 0.35, 0.45])
        name = f"eval_{a.weights.stem}_{a.labeled.name}_{a.split}"
    else:
        name = f"eval_{a.weights.stem}_{a.clip.stem}"
        rep = eval_clip(model, a.clip, a.imgsz, a.device, a.conf, OUT / f"{name}_gaps.jpg")
    rep["weights"] = str(a.weights)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{name}.json").write_text(json.dumps(rep, indent=1))
    print(json.dumps(rep, indent=1))


if __name__ == "__main__":
    main()
