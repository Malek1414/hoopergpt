from pathlib import Path

import pytest

from ml.spark.train import load_config, train_kwargs

CONFIGS = Path(__file__).resolve().parents[1] / "configs"


def test_every_committed_config_loads():
    for p in sorted(CONFIGS.glob("*.yaml")):
        cfg = load_config(p)
        assert cfg["name"] == p.stem
        assert cfg["model"].endswith(".pt") and cfg["imgsz"] % 32 == 0


def test_defaults_are_filled(tmp_path: Path):
    p = tmp_path / "x.yaml"
    p.write_text("model: yolo11n.pt\nimgsz: 640\nepochs: 2\n")
    cfg = load_config(p)
    # conservative fixed batch, never auto (-1), on the shared Spark
    assert cfg["batch"] == 8 and cfg["patience"] == 20 and cfg["fraction"] == 1.0


def test_committed_configs_pin_a_conservative_batch():
    assert load_config(CONFIGS / "s_1280.yaml")["batch"] == 16
    assert load_config(CONFIGS / "m_1280.yaml")["batch"] == 8
    assert all(load_config(p)["batch"] > 0 for p in CONFIGS.glob("*.yaml"))


def test_unknown_key_is_rejected(tmp_path: Path):
    p = tmp_path / "x.yaml"
    p.write_text("model: yolo11n.pt\nimgsz: 640\nepochs: 2\nlearning_rate: 1\n")
    with pytest.raises(SystemExit, match="learning_rate"):
        load_config(p)


def test_train_kwargs_pin_name_and_project(tmp_path: Path):
    cfg = load_config(CONFIGS / "s_1280.yaml")
    kw = train_kwargs(cfg, tmp_path / "data.yaml", tmp_path / "runs")
    assert kw["name"] == "s_1280" and kw["project"] == str(tmp_path / "runs")
    assert kw["exist_ok"] is True and kw["imgsz"] == 1280 and kw["copy_paste"] == 0.3
    assert "model" not in kw and "name" in kw


def test_gpu_fraction_caps_training_at_a_share_of_the_pool():
    from ml.spark.train import gpu_fraction
    gib = 1024 ** 3
    assert gpu_fraction(32, 128 * gib) == 0.25
    assert gpu_fraction(500, 128 * gib) == 1.0  # never more than the whole pool
    assert gpu_fraction(0, 128 * gib) is None   # 0 means no cap


def test_lr0_is_passed_only_when_the_config_sets_it(tmp_path: Path):
    # Round 5 fine-tunes at AdamW lr0 0.002; other configs keep ultralytics' default.
    p = tmp_path / "x.yaml"
    p.write_text("model: yolo11n.pt\nimgsz: 640\nepochs: 2\noptimizer: AdamW\nlr0: 0.002\n")
    assert train_kwargs(load_config(p), tmp_path / "data.yaml", tmp_path)["lr0"] == 0.002
    assert "lr0" not in train_kwargs(load_config(CONFIGS / "s_1280.yaml"), tmp_path / "data.yaml", tmp_path)
