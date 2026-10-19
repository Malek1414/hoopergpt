"""Canonical class map and YOLO label remapping."""
from __future__ import annotations

from pathlib import Path

import yaml

CLASSES_YAML = Path(__file__).with_name("classes.yaml")


def load_classes(path: Path = CLASSES_YAML) -> dict[int, str]:
    data = yaml.safe_load(path.read_text())
    return {int(k): str(v) for k, v in data["names"].items()}


def load_aliases(path: Path = CLASSES_YAML) -> dict[str, str]:
    data = yaml.safe_load(path.read_text())
    return {str(k).lower(): str(v) for k, v in (data.get("aliases") or {}).items()}


def build_id_map(source_names: dict[int, str], canonical: dict[int, str],
                 aliases: dict[str, str]) -> dict[int, int]:
    """Map a source's class ids onto canonical ids. Unknown names are dropped."""
    by_name = {v: k for k, v in canonical.items()}
    out: dict[int, int] = {}
    for sid, name in source_names.items():
        key = name.strip().lower()
        key = aliases.get(key, key)
        if key in by_name:
            out[int(sid)] = by_name[key]
    return out


def remap_line(line: str, id_map: dict[int, int]) -> str | None:
    parts = line.split()
    if len(parts) < 5:
        return None
    cid = int(parts[0])
    if cid not in id_map:
        return None
    return " ".join([str(id_map[cid]), *parts[1:5]])


def remap_file(src: Path, dst: Path, id_map: dict[int, int]) -> int:
    dst.parent.mkdir(parents=True, exist_ok=True)
    kept = [l for l in (remap_line(x, id_map) for x in src.read_text().splitlines()) if l]
    dst.write_text("\n".join(kept) + ("\n" if kept else ""))
    return len(kept)
