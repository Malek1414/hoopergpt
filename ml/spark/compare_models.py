"""Score several weights on one fixed test set, so rounds compare like for like.

    python -m ml.spark.compare_models --test data/spark/test_r1 \
        --weights r1=runs/spark/s_1280/weights/best.pt r2=runs/spark/m_1280/weights/best.pt
"""
import argparse
import json
from pathlib import Path

import yaml

from ml.spark.classes import load_classes


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--test", type=Path, required=True, help="dir with images/ and labels/")
    ap.add_argument("--weights", nargs="+", required=True, help="name=path")
    ap.add_argument("--imgsz", type=int, default=1280)
    ap.add_argument("--device", default="0")
    ap.add_argument("--out", type=Path, default=None)
    a = ap.parse_args()

    from ultralytics import YOLO
    classes = load_classes()
    data = a.test / "data.yaml"
    data.write_text(yaml.safe_dump({"path": str(a.test.resolve()), "train": "images", "val": "images",
                                    "names": classes}, sort_keys=False))
    report = {}
    for spec in a.weights:
        name, path = spec.split("=", 1)
        m = YOLO(path).val(data=str(data), imgsz=a.imgsz, device=a.device, batch=8, plots=False,
                           verbose=False, project=str(a.test / "val"), name=name, exist_ok=True)
        per = {classes[c]: {"precision": round(float(m.box.p[i]), 3), "recall": round(float(m.box.r[i]), 3),
                            "map50": round(float(m.box.ap50[i]), 3)} for i, c in enumerate(m.box.ap_class_index)}
        report[name] = {"weights": path, "map50": round(float(m.box.map50), 3),
                        "map50_95": round(float(m.box.map), 3), "classes": per}
    text = json.dumps(report, indent=1)
    (a.out or a.test / "compare.json").write_text(text)
    print(text)


if __name__ == "__main__":
    main()
