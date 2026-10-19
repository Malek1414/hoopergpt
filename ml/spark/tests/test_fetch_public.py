import json
from pathlib import Path

import yaml
from PIL import Image

from ml.spark.classes import build_id_map, load_aliases, load_classes
from ml.spark.fetch_public import SOURCES_YAML, import_entry, import_yolo_dir, read_data_yaml_names, video_key


def _img(p: Path):
    p.parent.mkdir(parents=True, exist_ok=True)
    Image.new("RGB", (8, 8)).save(p)


def test_video_key_strips_frame_suffix():
    assert video_key("CakjTJXij7g_000330.jpg") == "CakjTJXij7g"
    assert video_key("game10_f_00012.jpg") == "game10_f"
    assert video_key("single.jpg") == "single"


def test_video_key_keeps_youtube_ids_with_underscores_and_digits():
    # youtube ids may contain '_' and '-'; only the last _<frame> is dropped
    assert video_key("a_B-c9_x1yZ_000123.jpg") == "a_B-c9_x1yZ"
    assert video_key("abcdefgh_12_000330.jpg") == "abcdefgh_12"


def test_read_data_yaml_names_accepts_list_and_dict(tmp_path: Path):
    (tmp_path / "a.yaml").write_text("names: ['Ball', 'Rim']\n")
    (tmp_path / "b.yaml").write_text("names:\n  0: player\n  1: ball\n")
    assert read_data_yaml_names(tmp_path / "a.yaml") == {0: "Ball", 1: "Rim"}
    assert read_data_yaml_names(tmp_path / "b.yaml") == {0: "player", 1: "ball"}


def test_import_yolo_dir_flattens_splits_and_remaps(tmp_path: Path):
    src = tmp_path / "rf"
    _img(src / "train" / "images" / "x_000001.jpg")
    (src / "train" / "labels").mkdir(parents=True)
    (src / "train" / "labels" / "x_000001.txt").write_text("0 0.5 0.5 0.1 0.1\n1 0.2 0.2 0.1 0.1\n")
    _img(src / "valid" / "images" / "y_000001.jpg")
    (src / "valid" / "labels").mkdir(parents=True)
    (src / "valid" / "labels" / "y_000001.txt").write_text("2 0.5 0.5 0.1 0.1\n")
    dest = tmp_path / "out"
    summary = import_yolo_dir(src, dest, "rf_test", names={0: "Ball", 1: "Rim", 2: "scoreboard"})
    assert summary["images"] == 2
    assert summary["boxes"] == {"ball": 1, "hoop": 1}
    assert (dest / "images" / "x_000001.jpg").exists()
    assert (dest / "labels" / "x_000001.txt").read_text() == "1 0.5 0.5 0.1 0.1\n2 0.2 0.2 0.1 0.1\n"
    assert (dest / "labels" / "y_000001.txt").read_text() == ""
    assert json.loads((dest / "source.json").read_text())["name"] == "rf_test"


def test_missing_local_source_is_skipped_not_fatal(tmp_path: Path, capsys):
    entry = {"name": "youtube_tier2", "kind": "local", "path": str(tmp_path / "not_yet"),
             "names": {0: "player", 1: "ball", 2: "hoop", 3: "referee"}}
    assert import_entry(entry, tmp_path / "sources") is None
    out = capsys.readouterr().out
    assert "youtube_tier2" in out and "skip" in out
    assert not (tmp_path / "sources" / "youtube_tier2").exists()


def test_youtube_tier2_source_maps_identity_onto_canonical():
    entries = {e["name"]: e for e in yaml.safe_load(SOURCES_YAML.read_text())["sources"]}
    tier2 = entries["youtube_tier2"]
    assert tier2["kind"] == "local" and tier2["path"] == "data/spark/raw/youtube_tier2/dataset"
    names = {int(k): str(v) for k, v in tier2["names"].items()}
    assert build_id_map(names, load_classes(), load_aliases()) == {0: 0, 1: 1, 2: 2, 3: 3}
