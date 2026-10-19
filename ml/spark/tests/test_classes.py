from pathlib import Path

from ml.spark.classes import build_id_map, load_classes, remap_file, remap_line


def test_load_classes_reads_canonical_ids():
    names = load_classes()
    assert names == {0: "player", 1: "ball", 2: "hoop", 3: "referee"}


def test_build_id_map_uses_aliases_and_drops_unknown():
    canonical = {0: "player", 1: "ball", 2: "hoop", 3: "referee"}
    aliases = {"person": "player", "basketball": "ball", "rim": "hoop"}
    src = {0: "Person", 1: "basketball", 2: "Rim", 3: "scoreboard"}
    assert build_id_map(src, canonical, aliases) == {0: 0, 1: 1, 2: 2}


def test_remap_line_rewrites_id_and_drops_unmapped():
    id_map = {5: 1}
    assert remap_line("5 0.5 0.5 0.1 0.1", id_map) == "1 0.5 0.5 0.1 0.1"
    assert remap_line("7 0.5 0.5 0.1 0.1", id_map) is None
    assert remap_line("   ", id_map) is None


def test_remap_file_writes_only_mapped_boxes(tmp_path: Path):
    src = tmp_path / "a.txt"
    src.write_text("0 0.1 0.1 0.2 0.2\n3 0.5 0.5 0.1 0.1\n9 0.9 0.9 0.1 0.1\n")
    dst = tmp_path / "out" / "a.txt"
    n = remap_file(src, dst, {0: 0, 3: 3})
    assert n == 2
    assert dst.read_text().splitlines() == ["0 0.1 0.1 0.2 0.2", "3 0.5 0.5 0.1 0.1"]


def test_remap_file_creates_empty_file_when_nothing_maps(tmp_path: Path):
    src = tmp_path / "a.txt"
    src.write_text("9 0.9 0.9 0.1 0.1\n")
    dst = tmp_path / "a_out.txt"
    assert remap_file(src, dst, {0: 0}) == 0
    assert dst.exists() and dst.read_text() == ""
