"""Merge data/spark/sources/* into data/spark/dataset with a source-level split.

  ml/.venv/bin/python -m ml.spark.merge_dataset [--val-frac 0.1] [--seed 0] [--holdout own/rig01 ...]
"""
from __future__ import annotations

import argparse
import json
import random
import shutil
from collections import Counter, defaultdict
from pathlib import Path

import yaml

from ml.spark.classes import load_classes
from ml.spark.fetch_public import IMG_EXT, REPO, SOURCES_DIR, video_key

DATASET_DIR = REPO / "data" / "spark" / "dataset"


def split_groups(groups: list[str], val_frac: float, seed: int,
                 holdout: set[str] = frozenset()) -> dict[str, str]:
    rest = sorted(g for g in groups if g not in holdout)
    rng = random.Random(seed)
    rng.shuffle(rest)
    n_val = int(round(len(rest) * val_frac))
    # ultralytics refuses to train with an empty val dir, and with only a few
    # videos (the bootstrap set is two) round() gives 0
    if val_frac > 0 and len(rest) > 1:
        n_val = max(1, n_val)
    out = {g: "holdout" for g in groups if g in holdout}
    out.update({g: "val" for g in rest[:n_val]})
    out.update({g: "train" for g in rest[n_val:]})
    return out


def build(sources_dir: Path, dataset_dir: Path, val_frac: float = 0.1, seed: int = 0,
          holdout: set[str] = frozenset()) -> dict:
    classes = load_classes()
    if dataset_dir.exists():
        shutil.rmtree(dataset_dir)
    for split in ("train", "val"):
        (dataset_dir / "images" / split).mkdir(parents=True)
        (dataset_dir / "labels" / split).mkdir(parents=True)

    by_group: dict[str, list[tuple[str, Path]]] = defaultdict(list)
    for src in sorted(p for p in sources_dir.iterdir() if (p / "images").is_dir()):
        for img in sorted(src.glob("images/*")):
            if img.suffix.lower() in IMG_EXT:
                by_group[f"{src.name}/{video_key(img.name)}"].append((src.name, img))

    assignment = split_groups(list(by_group), val_frac, seed, holdout)
    split_counts: Counter[str] = Counter()
    per_source: dict[str, dict] = defaultdict(lambda: {"images": 0, "boxes": Counter(), "train": 0, "val": 0, "holdout": 0})
    for group, items in by_group.items():
        split = assignment[group]
        for source_name, img in items:
            label = img.parent.parent / "labels" / (img.stem + ".txt")
            s = per_source[source_name]
            s["images"] += 1
            s[split] += 1
            split_counts[split] += 1
            if label.exists():
                for line in label.read_text().splitlines():
                    if line.strip():
                        s["boxes"][classes[int(line.split()[0])]] += 1
            if split == "holdout":
                continue
            out_name = f"{source_name}__{img.name}"
            shutil.copy2(img, dataset_dir / "images" / split / out_name)
            dst_label = dataset_dir / "labels" / split / f"{source_name}__{img.stem}.txt"
            if label.exists():
                shutil.copy2(label, dst_label)
            else:
                dst_label.write_text("")

    # no `path` key: ultralytics then resolves train/val next to data.yaml, so a
    # dataset built on the Mac still works after rsync into the Spark container
    (dataset_dir / "data.yaml").write_text(yaml.safe_dump({
        "train": "images/train", "val": "images/val",
        "names": {k: v for k, v in classes.items()}}, sort_keys=False))
    manifest = {
        "classes": {str(k): v for k, v in classes.items()},
        "val_frac": val_frac, "seed": seed, "holdout": sorted(holdout),
        "split": {k: split_counts.get(k, 0) for k in ("train", "val", "holdout")},
        "sources": {k: {**v, "boxes": dict(v["boxes"])} for k, v in per_source.items()},
    }
    (dataset_dir / "manifest.json").write_text(json.dumps(manifest, indent=1))
    return manifest


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--sources", type=Path, default=SOURCES_DIR)
    ap.add_argument("--dataset", type=Path, default=DATASET_DIR)
    ap.add_argument("--val-frac", type=float, default=0.1)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--holdout", nargs="*", default=[], help="group keys <source>/<video> kept out of both splits")
    a = ap.parse_args()
    m = build(a.sources, a.dataset, a.val_frac, a.seed, set(a.holdout))
    print(json.dumps({"split": m["split"], "sources": {k: v["images"] for k, v in m["sources"].items()}}, indent=1))


if __name__ == "__main__":
    main()
