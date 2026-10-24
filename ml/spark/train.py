"""Train one config on the Spark (or anywhere ultralytics runs).

  python -m ml.spark.train --config ml/spark/configs/s_1280.yaml [--device 0] [--batch 16] [--data data/spark/dataset/data.yaml]

Writes runs/spark/<config>/ and copies best.pt to models/followcam_<config>.pt.
"""
from __future__ import annotations

import argparse
import shutil
from pathlib import Path

import yaml

REPO = Path(__file__).resolve().parents[2]
# batch is a fixed 8, never -1: auto-batch sizes against the GB10's 128 GB
# unified pool and can starve the shared Spark (one run already froze it)
DEFAULTS = {"batch": 8, "patience": 20, "fraction": 1.0, "optimizer": "auto", "cos_lr": False,
            "scale": 0.5, "copy_paste": 0.0, "close_mosaic": 10, "workers": 8}
# lr0 has no default here: it reaches ultralytics only when a config sets it
ALLOWED = {"model", "imgsz", "epochs", "lr0", *DEFAULTS}


def gpu_fraction(limit_gb: float, total_bytes: int) -> float | None:
    """Share of the GPU pool a run may take, or None for no cap."""
    if limit_gb <= 0:
        return None
    return min(1.0, limit_gb * 1024 ** 3 / total_bytes)


def load_config(path: Path) -> dict:
    cfg = yaml.safe_load(path.read_text()) or {}
    unknown = set(cfg) - ALLOWED
    if unknown:
        raise SystemExit(f"{path}: unknown keys {sorted(unknown)}; allowed {sorted(ALLOWED)}")
    for k in ("model", "imgsz", "epochs"):
        if k not in cfg:
            raise SystemExit(f"{path}: missing {k}")
    return {**DEFAULTS, **cfg, "name": path.stem}


def train_kwargs(cfg: dict, data_yaml: Path, project: Path) -> dict:
    kw = {k: v for k, v in cfg.items() if k not in ("model", "name")}
    kw.update(data=str(data_yaml), project=str(project), name=cfg["name"], exist_ok=True)
    return kw


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--config", type=Path, required=True)
    ap.add_argument("--data", type=Path, default=REPO / "data" / "spark" / "dataset" / "data.yaml")
    ap.add_argument("--project", type=Path, default=REPO / "runs" / "spark")
    ap.add_argument("--device", default="0", help="cuda index, 'cpu' or 'mps'")
    ap.add_argument("--batch", type=int, default=None, help="override the config's batch")
    ap.add_argument("--gpu-mem-gb", type=float, default=32, help="cap on GPU memory for this run, 0 = no cap")
    a = ap.parse_args()
    import torch
    from ultralytics import YOLO  # lazy: keeps --help and tests light

    # On the GB10 the GPU allocates from the same unified pool as the rest of the
    # Spark, and docker's --memory does not count those allocations, so cap them here.
    if a.device not in ("cpu", "mps") and torch.cuda.is_available():
        frac = gpu_fraction(a.gpu_mem_gb, torch.cuda.get_device_properties(0).total_memory)
        if frac:
            torch.cuda.set_per_process_memory_fraction(frac, 0)
            print(f"GPU memory capped at {a.gpu_mem_gb:g} GB ({frac:.0%} of the pool)")

    cfg = load_config(a.config)
    if a.batch:
        cfg["batch"] = a.batch
    # ultralytics files a relative project under its own runs_dir/detect/, so pin it absolute
    project, data = a.project.resolve(), a.data.resolve()
    model = YOLO(cfg["model"])
    model.train(device=a.device, **train_kwargs(cfg, data, project))
    best = project / cfg["name"] / "weights" / "best.pt"
    out = REPO / "models" / f"followcam_{cfg['name']}.pt"
    out.parent.mkdir(exist_ok=True)
    shutil.copy2(best, out)
    metrics = model.val(data=str(data), imgsz=cfg["imgsz"], batch=cfg["batch"], device=a.device, plots=False)
    names = metrics.names
    print(f"\nbest weights: {out}")
    print("class            P      R   mAP50  mAP50-95")
    for i, cls_idx in enumerate(metrics.box.ap_class_index):
        p, r, m50, m = metrics.box.class_result(i)
        print(f"{names[int(cls_idx)]:<12} {p:6.3f} {r:6.3f} {m50:7.3f} {m:9.3f}")
    print(f"{'all':<12} {metrics.box.mp:6.3f} {metrics.box.mr:6.3f} {metrics.box.map50:7.3f} {metrics.box.map:9.3f}")


if __name__ == "__main__":
    main()
