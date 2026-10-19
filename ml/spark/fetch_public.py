"""Import training sources into data/spark/sources/<name>/ with canonical ids.

  ml/.venv/bin/python -m ml.spark.fetch_public                 # all sources in sources.yaml
  ml/.venv/bin/python -m ml.spark.fetch_public --only bootstrap_youtube
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
from collections import Counter
from pathlib import Path

import yaml

from ml.spark.classes import build_id_map, load_aliases, load_classes, remap_file

REPO = Path(__file__).resolve().parents[2]
SOURCES_YAML = Path(__file__).with_name("sources.yaml")
SOURCES_DIR = REPO / "data" / "spark" / "sources"
IMG_EXT = (".jpg", ".jpeg", ".png")
_FRAME_SUFFIX = re.compile(r"_\d+$")


def video_key(filename: str) -> str:
    """Group frames of one video: strip the extension and a trailing _<digits>."""
    stem = Path(filename).stem
    return _FRAME_SUFFIX.sub("", stem)


def read_data_yaml_names(path: Path) -> dict[int, str]:
    names = yaml.safe_load(path.read_text())["names"]
    if isinstance(names, list):
        return {i: str(n) for i, n in enumerate(names)}
    return {int(k): str(v) for k, v in names.items()}


def _find_image(label: Path) -> Path | None:
    # Roboflow: <split>/labels/x.txt <-> <split>/images/x.jpg
    # bootstrap: labels/train/x.txt  <-> images/train/x.jpg
    for cand_dir in (label.parent.parent / "images", Path(str(label.parent).replace("labels", "images"))):
        for ext in IMG_EXT:
            p = cand_dir / (label.stem + ext)
            if p.exists():
                return p
    return None


def import_yolo_dir(src_root: Path, dest: Path, source_name: str,
                    names: dict[int, str] | None = None) -> dict:
    if names is None:
        yml = next(iter(src_root.rglob("data.yaml")), None)
        if yml is None:
            raise SystemExit(f"{src_root}: no data.yaml and no names given")
        names = read_data_yaml_names(yml)
    canonical = load_classes()
    id_map = build_id_map(names, canonical, load_aliases())
    if not id_map:
        raise SystemExit(f"{source_name}: none of {names} maps to {canonical}")
    (dest / "images").mkdir(parents=True, exist_ok=True)
    (dest / "labels").mkdir(parents=True, exist_ok=True)
    boxes: Counter[str] = Counter()
    images = 0
    for label in sorted(src_root.rglob("*.txt")):
        if label.name == "classes.txt" or "labels" not in label.parts:
            continue
        img = _find_image(label)
        if img is None:
            continue
        shutil.copy2(img, dest / "images" / img.name)
        out_label = dest / "labels" / (img.stem + ".txt")
        remap_file(label, out_label, id_map)
        for line in out_label.read_text().splitlines():
            boxes[canonical[int(line.split()[0])]] += 1
        images += 1
    summary = {"name": source_name, "images": images, "boxes": dict(boxes), "id_map": id_map}
    (dest / "source.json").write_text(json.dumps(summary, indent=1))
    return summary


def _download_roboflow(entry: dict, into: Path) -> Path:
    if "CHANGE_ME" in (entry.get("workspace", ""), entry.get("project", "")):
        raise SystemExit(f"{entry['name']}: fill workspace/project/version in sources.yaml. "
                         "Pick from https://universe.roboflow.com/search?q=basketball%20ball%20hoop%20referee")
    key = os.environ.get("ROBOFLOW_API_KEY")
    if not key:
        raise SystemExit("ROBOFLOW_API_KEY not set (put it in .env and `set -a; . .env`)")
    from roboflow import Roboflow  # imported lazily: only needed for kind=roboflow

    project = Roboflow(api_key=key).workspace(entry["workspace"]).project(entry["project"])
    ds = project.version(int(entry["version"])).download("yolov11", location=str(into), overwrite=True)
    return Path(ds.location)


def import_entry(entry: dict, dest_root: Path) -> dict | None:
    """Import one sources.yaml entry. Returns None when a local source is not on disk yet."""
    if entry["kind"] == "local":
        root = REPO / entry["path"]
        # local sources can be produced later (youtube_tier2) or simply not synced to
        # this machine; skipping keeps the other sources importable
        if not root.exists():
            print(f"{entry['name']}: skip, {root} does not exist yet")
            return None
    elif entry["kind"] == "roboflow":
        root = _download_roboflow(entry, dest_root / "_downloads" / entry["name"])
    else:
        raise SystemExit(f"{entry['name']}: unknown kind {entry['kind']}")
    names = {int(k): str(v) for k, v in entry["names"].items()} if entry.get("names") else None
    return import_yolo_dir(root, dest_root / entry["name"], entry["name"], names)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--sources", type=Path, default=SOURCES_YAML)
    ap.add_argument("--dest", type=Path, default=SOURCES_DIR)
    ap.add_argument("--only", nargs="*", default=None, help="source names to import")
    a = ap.parse_args()
    entries = yaml.safe_load(a.sources.read_text())["sources"]
    for e in entries:
        if a.only and e["name"] not in a.only:
            continue
        s = import_entry(e, a.dest)
        if s is not None:
            print(f"{s['name']}: {s['images']} images, boxes {s['boxes']}")


if __name__ == "__main__":
    main()
