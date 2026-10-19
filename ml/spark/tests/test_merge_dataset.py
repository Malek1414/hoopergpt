import json
from pathlib import Path

from PIL import Image

from ml.spark.merge_dataset import build, split_groups


def _source(root: Path, name: str, files: dict[str, str]):
    (root / name / "images").mkdir(parents=True)
    (root / name / "labels").mkdir(parents=True)
    for fname, label in files.items():
        Image.new("RGB", (8, 8)).save(root / name / "images" / fname)
        (root / name / "labels" / (Path(fname).stem + ".txt")).write_text(label)
    (root / name / "source.json").write_text(json.dumps({"name": name}))


def test_split_groups_is_deterministic_and_respects_holdout():
    groups = [f"g{i}" for i in range(20)]
    a = split_groups(groups, val_frac=0.2, seed=1, holdout={"g3"})
    b = split_groups(groups, val_frac=0.2, seed=1, holdout={"g3"})
    assert a == b
    assert a["g3"] == "holdout"
    assert sum(v == "val" for v in a.values()) == 4
    assert set(a.values()) == {"train", "val", "holdout"}


def test_split_groups_never_leaves_val_empty_with_two_groups():
    # ultralytics refuses an empty val dir, and the bootstrap set alone is two videos
    a = split_groups(["v1", "v2"], val_frac=0.1, seed=0)
    assert sorted(a.values()) == ["train", "val"]
    assert split_groups(["v1"], val_frac=0.1, seed=0) == {"v1": "train"}
    assert set(split_groups(["v1", "v2"], val_frac=0.0, seed=0).values()) == {"train"}


def test_build_never_puts_one_video_in_both_splits(tmp_path: Path):
    src = tmp_path / "sources"
    # two videos with 5 frames each, and one "video" of single images
    _source(src, "vid", {f"A_{i:06d}.jpg": "1 0.5 0.5 0.1 0.1\n" for i in range(5)}
            | {f"B_{i:06d}.jpg": "0 0.5 0.5 0.1 0.1\n" for i in range(5)})
    _source(src, "rf", {f"img{i}.jpg": "2 0.5 0.5 0.1 0.1\n" for i in range(10)})
    ds = tmp_path / "dataset"
    manifest = build(src, ds, val_frac=0.5, seed=0)
    train = {p.name for p in (ds / "images" / "train").iterdir()}
    val = {p.name for p in (ds / "images" / "val").iterdir()}
    assert not (train & val)
    for vid in ("A_", "B_"):
        frames = {n for n in train | val if n.startswith(vid)}
        assert frames <= train or frames <= val, f"{vid} split across train and val"
    assert (ds / "data.yaml").exists()
    assert manifest["classes"] == {"0": "player", "1": "ball", "2": "hoop", "3": "referee"}
    assert manifest["sources"]["vid"]["images"] == 10
    assert manifest["split"]["train"] + manifest["split"]["val"] == 20
    assert all((ds / "labels" / s / (Path(n).stem + ".txt")).exists()
               for s, names in (("train", train), ("val", val)) for n in names)


def test_build_holdout_is_excluded(tmp_path: Path):
    src = tmp_path / "sources"
    _source(src, "own", {f"rig01_{i:06d}.jpg": "1 0.5 0.5 0.1 0.1\n" for i in range(4)})
    ds = tmp_path / "dataset"
    manifest = build(src, ds, val_frac=0.5, seed=0, holdout={"own/rig01"})
    assert manifest["split"]["holdout"] == 4
    assert not list((ds / "images" / "train").iterdir()) and not list((ds / "images" / "val").iterdir())


def test_data_yaml_has_no_absolute_path(tmp_path: Path):
    # built on the Mac, trained in the Spark container under /workspace: without
    # `path`, ultralytics resolves train/val against the data.yaml folder
    import yaml

    src = tmp_path / "sources"
    _source(src, "vid", {f"A_{i:06d}.jpg": "1 0.5 0.5 0.1 0.1\n" for i in range(2)})
    ds = tmp_path / "dataset"
    build(src, ds, val_frac=0.0, seed=0)
    data = yaml.safe_load((ds / "data.yaml").read_text())
    assert "path" not in data
    assert data["train"] == "images/train" and data["val"] == "images/val"
