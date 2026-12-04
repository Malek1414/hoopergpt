# HooperGPT MCP Plugin Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship `uvx hoopergpt`, an MCP server for Claude Code and Codex that analyses a basketball video locally, lets the player identify themselves and confirm their shots in chat, and publishes their stats to a public results page with a QR code, while counting every use.

**Architecture:** A Python package (`plugin/hoopergpt/`, published to PyPI as `hoopergpt`) wraps the existing pipeline (`vision/track` → `vision/numbers` → `vision/stats`) as background jobs in `~/.hoopergpt/jobs/<id>/` and exposes them as MCP tools over stdio. Publishing goes through Supabase Edge Functions (free tier) into Postgres + Storage. A static page in `site/r/` (GitHub Pages) shows results, records views/QR scans and collects the waitlist. An `/admin` page shows the demand numbers.

**Tech Stack:** Python 3.11-3.13, `mcp` SDK (FastMCP), ultralytics, OpenCV, EasyOCR, scikit-learn, huggingface_hub, qrcode, httpx, pytest; Supabase (Postgres, Storage, Edge Functions in Deno/TypeScript); static HTML/JS on GitHub Pages; uv for packaging.

Spec: `docs/superpowers/specs/2026-11-24-hoopergpt-mcp-plugin-design.md`.

## Global Constraints

- Free only: PyPI, GitHub, GitHub Pages, Hugging Face, Supabase free tier. Never enable billing or a paid plan. If something only works paid, stop and tell Malek.
- Install lines (verbatim): `claude mcp add hoopergpt -- uvx hoopergpt` and `codex mcp add hoopergpt -- uvx hoopergpt`.
- Python `requires-python = ">=3.11,<3.14"`. Package name `hoopergpt`, console entry point `hoopergpt`.
- v1 limits: one video, max 15 minutes (900 s), max 1080p (larger is downscaled), `.mp4`/`.mov`.
- The video never leaves the user's machine. `publish` uploads only stats, shots and (opt-in) blurred clips.
- Clips off by default (`include_clips=False`); `blur_others=True` by default.
- Telemetry: anonymous `install_id` (UUID4 in `~/.hoopergpt/install_id`), opt-out with `HOOPERGPT_TELEMETRY=0`. No names, emails or IPs in telemetry.
- Publish rate limit: 10 per `install_id` per day. Views: 1 per browser per result per day.
- Team mode is always `--team-mode kmeans` (the `rules` mode is tuned to one game).
- Never claim a fixed accuracy in user-facing text. Results show "confirmed by player" vs "automatic".
- Commits end with `Co-Authored-By: WOZCODE <contact@withwoz.com>`. Work on a branch `plugin-v1`, PR to `main`.
- Python for development: `uv` (`~/.local/bin/uv`); tests with `uv run pytest plugin/tests -q`. Never touch system Python.
- No em dashes in user-facing copy (README, page, tool descriptions).

## File Structure

```
pyproject.toml                      package metadata; wheel = plugin/hoopergpt + vision (no tests)
LICENSE                             AGPL-3.0 (ultralytics is AGPL; repo is public)
plugin/
  README.md                         install + usage for users (the two lines)
  hoopergpt/
    __init__.py                     __version__
    __main__.py                     `python -m hoopergpt`
    cli.py                          entry point: --version, else run MCP server
    paths.py                        ~/.hoopergpt layout, install_id
    jobs.py                         Job dataclass + JobStore (status.json per job)
    device.py                       pick mps / cuda / cpu, time estimate
    weights.py                      download + cache detector weights from Hugging Face
    video.py                        probe, validate, trim/downscale with ffmpeg
    pipeline.py                     run track → numbers → stats as subprocesses, background thread
    players.py                      player list + thumbnails from identities/tracks
    colors.py                       BGR → colour name, colour name → team
    identify.py                     match "#23 in white" / description / player_id
    shots.py                        review list, confirmations, final stats
    blur.py                         blur every head except the chosen player's tracks
    clips.py                        cut short shot clips (ffmpeg) + blur
    qr.py                           QR PNG + terminal text
    telemetry.py                    anonymous analyze events (opt-out)
    publish.py                      payload, upload via Edge Function, delete token
    config.py                       backend URL + anon key (public values)
    server.py                       FastMCP tools
  tests/
    conftest.py                     tmp HOME, fixture job dir builder
    fixtures/                       tiny tracks.jsonl / identities.json / events.json / stats.json
    test_paths.py ... test_server.py
backend/supabase/
  config.toml
  migrations/0001_init.sql          tables, RLS, views for admin
  functions/_shared/validate.ts     payload validation (pure, unit-tested)
  functions/_shared/validate_test.ts
  functions/publish/index.ts
  functions/view/index.ts
  functions/waitlist/index.ts
  functions/delete/index.ts
site/r/index.html                   results page (reads ?id=, pings view, waitlist form)
site/r/app.js
site/admin/index.html               Malek-only dashboard
site/admin/app.js
.claude-plugin/plugin.json          Claude Code plugin manifest
.claude-plugin/marketplace.json     marketplace entry for this repo
.mcp.json                           plugin's MCP server: uvx hoopergpt
skills/hoopergpt/SKILL.md           flow instructions for Claude
.github/workflows/plugin.yml        tests on push; publish to PyPI on tag (trusted publishing)
```

---

### Task 1: Package skeleton, license, `hoopergpt --version`

**Files:**
- Create: `pyproject.toml`, `LICENSE`, `plugin/hoopergpt/__init__.py`, `plugin/hoopergpt/__main__.py`, `plugin/hoopergpt/cli.py`, `plugin/tests/test_cli.py`

**Interfaces:**
- Produces: `hoopergpt.__version__: str`; `hoopergpt.cli.main(argv: list[str] | None = None) -> int` (prints version for `--version`, otherwise calls `hoopergpt.server.run()` which Task 9 adds).

- [ ] **Step 1: Create branch**

```bash
cd ~/Desktop/Projects/hoopergpt && git checkout main && git pull && git checkout -b plugin-v1
```

- [ ] **Step 2: Write the failing test** `plugin/tests/test_cli.py`

```python
import subprocess, sys
from hoopergpt import __version__
from hoopergpt.cli import main


def test_version_flag(capsys):
    assert main(["--version"]) == 0
    assert capsys.readouterr().out.strip() == f"hoopergpt {__version__}"


def test_module_entry():
    out = subprocess.run([sys.executable, "-m", "hoopergpt", "--version"], capture_output=True, text=True)
    assert out.returncode == 0 and out.stdout.startswith("hoopergpt ")
```

- [ ] **Step 3: Write `pyproject.toml`**

```toml
[project]
name = "hoopergpt"
version = "0.1.0"
description = "Analyse your basketball game from a video, right inside Claude Code or Codex."
readme = "plugin/README.md"
license = "AGPL-3.0-only"
requires-python = ">=3.11,<3.14"
dependencies = [
  "mcp>=1.2",
  "ultralytics>=8.3",
  "opencv-python-headless>=4.9",
  "numpy>=1.26",
  "easyocr>=1.7",
  "scikit-learn>=1.4",
  "lap>=0.5",
  "imageio-ffmpeg>=0.5",
  "huggingface_hub>=0.24",
  "qrcode[pil]>=7.4",
  "httpx>=0.27",
]

[project.scripts]
hoopergpt = "hoopergpt.cli:main"

[dependency-groups]
dev = ["pytest>=8", "pytest-asyncio>=0.23"]

[build-system]
requires = ["hatchling>=1.25"]
build-backend = "hatchling.build"

[tool.hatch.build.targets.wheel]
packages = ["plugin/hoopergpt", "vision"]
exclude = ["vision/**/tests/**", "vision/**/__pycache__/**"]

[tool.pytest.ini_options]
testpaths = ["plugin/tests"]
pythonpath = ["plugin", "."]
```

- [ ] **Step 4: Write the package files**

`plugin/hoopergpt/__init__.py`
```python
__version__ = "0.1.0"
```

`plugin/hoopergpt/__main__.py`
```python
import sys
from hoopergpt.cli import main

sys.exit(main())
```

`plugin/hoopergpt/cli.py`
```python
from __future__ import annotations

import argparse

from hoopergpt import __version__


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(prog="hoopergpt")
    p.add_argument("--version", action="store_true")
    args = p.parse_args(argv)
    if args.version:
        print(f"hoopergpt {__version__}")
        return 0
    from hoopergpt.server import run
    run()
    return 0
```

- [ ] **Step 5: Add LICENSE** (AGPL-3.0 full text, required because `ultralytics` is AGPL-3.0 and the package ships it as a dependency)

```bash
curl -sL https://www.gnu.org/licenses/agpl-3.0.txt -o LICENSE && head -3 LICENSE
```
Expected: `GNU AFFERO GENERAL PUBLIC LICENSE`. Malek confirms the license choice before Task 14 (release gate).

- [ ] **Step 6: Run tests**

Run: `uv run pytest plugin/tests/test_cli.py -q`
Expected: 2 passed (uv creates `.venv` from `pyproject.toml` on first run; add `.venv/` to `.gitignore` if it is not there).

- [ ] **Step 7: Commit**

```bash
git add pyproject.toml LICENSE plugin/ .gitignore uv.lock
git commit -m "plugin: package skeleton, hoopergpt --version, AGPL license

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 2: Paths, install id, job store

**Files:**
- Create: `plugin/hoopergpt/paths.py`, `plugin/hoopergpt/jobs.py`, `plugin/tests/conftest.py`, `plugin/tests/test_paths.py`, `plugin/tests/test_jobs.py`

**Interfaces:**
- Produces:
  - `paths.home() -> Path` (`$HOOPERGPT_HOME` or `~/.hoopergpt`, created), `paths.jobs_dir() -> Path`, `paths.weights_dir() -> Path`, `paths.install_id() -> str` (UUID4, created once).
  - `jobs.Job` dataclass: `id: str, video: str, created_at: float, stage: str, percent: int, error: str | None, eta_s: float | None, player_id: str | None, result_id: str | None, delete_token: str | None`.
  - Stages (in order): `"queued", "preparing", "tracking", "numbers", "stats", "done", "failed"`.
  - `jobs.JobStore(root: Path)`: `.create(video: str) -> Job`, `.get(job_id: str) -> Job` (raises `KeyError`), `.save(job: Job) -> None`, `.dir(job_id: str) -> Path`.

- [ ] **Step 1: Write the failing tests**

`plugin/tests/conftest.py`
```python
import pytest


@pytest.fixture(autouse=True)
def tmp_home(tmp_path, monkeypatch):
    monkeypatch.setenv("HOOPERGPT_HOME", str(tmp_path / "home"))
    monkeypatch.setenv("HOOPERGPT_TELEMETRY", "0")
    return tmp_path / "home"
```

`plugin/tests/test_paths.py`
```python
import uuid
from hoopergpt import paths


def test_home_created(tmp_home):
    assert paths.home() == tmp_home and tmp_home.is_dir()
    assert paths.jobs_dir().is_dir() and paths.weights_dir().is_dir()


def test_install_id_stable():
    a = paths.install_id()
    assert uuid.UUID(a).version == 4
    assert paths.install_id() == a
```

`plugin/tests/test_jobs.py`
```python
import pytest
from hoopergpt.jobs import JobStore
from hoopergpt import paths


def test_create_get_save_roundtrip():
    store = JobStore(paths.jobs_dir())
    job = store.create("/v/game.mov")
    assert job.stage == "queued" and job.percent == 0
    job.stage, job.percent = "tracking", 40
    store.save(job)
    again = store.get(job.id)
    assert (again.stage, again.percent, again.video) == ("tracking", 40, "/v/game.mov")
    assert store.dir(job.id).is_dir()


def test_unknown_job():
    with pytest.raises(KeyError):
        JobStore(paths.jobs_dir()).get("nope")
```

- [ ] **Step 2: Run to see them fail**

Run: `uv run pytest plugin/tests/test_paths.py plugin/tests/test_jobs.py -q`
Expected: FAIL, `ModuleNotFoundError: hoopergpt.paths`.

- [ ] **Step 3: Implement**

`plugin/hoopergpt/paths.py`
```python
from __future__ import annotations

import os
import uuid
from pathlib import Path


def home() -> Path:
    p = Path(os.environ.get("HOOPERGPT_HOME", Path.home() / ".hoopergpt"))
    p.mkdir(parents=True, exist_ok=True)
    return p


def _sub(name: str) -> Path:
    p = home() / name
    p.mkdir(parents=True, exist_ok=True)
    return p


def jobs_dir() -> Path:
    return _sub("jobs")


def weights_dir() -> Path:
    return _sub("weights")


def install_id() -> str:
    f = home() / "install_id"
    if not f.exists():
        f.write_text(str(uuid.uuid4()))
    return f.read_text().strip()
```

`plugin/hoopergpt/jobs.py`
```python
from __future__ import annotations

import json
import secrets
import time
from dataclasses import asdict, dataclass
from pathlib import Path

STAGES = ("queued", "preparing", "tracking", "numbers", "stats", "done", "failed")


@dataclass
class Job:
    id: str
    video: str
    created_at: float
    stage: str = "queued"
    percent: int = 0
    error: str | None = None
    eta_s: float | None = None
    player_id: str | None = None
    result_id: str | None = None
    delete_token: str | None = None


class JobStore:
    def __init__(self, root: Path):
        self.root = root

    def dir(self, job_id: str) -> Path:
        d = self.root / job_id
        d.mkdir(parents=True, exist_ok=True)
        return d

    def create(self, video: str) -> Job:
        job = Job(id=secrets.token_hex(4), video=video, created_at=time.time())
        self.save(job)
        return job

    def save(self, job: Job) -> None:
        f = self.dir(job.id) / "status.json"
        tmp = f.with_suffix(".tmp")
        tmp.write_text(json.dumps(asdict(job), indent=2))
        tmp.replace(f)

    def get(self, job_id: str) -> Job:
        f = self.root / job_id / "status.json"
        if not f.exists():
            raise KeyError(job_id)
        return Job(**json.loads(f.read_text()))
```

- [ ] **Step 4: Run tests**

Run: `uv run pytest plugin/tests/test_paths.py plugin/tests/test_jobs.py -q`
Expected: 4 passed.

- [ ] **Step 5: Commit**

```bash
git add plugin/hoopergpt/paths.py plugin/hoopergpt/jobs.py plugin/tests/
git commit -m "plugin: home dir, install id, job store

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 3: Device choice, weights download, video checks

**Files:**
- Create: `plugin/hoopergpt/device.py`, `plugin/hoopergpt/weights.py`, `plugin/hoopergpt/video.py`, `plugin/tests/test_device.py`, `plugin/tests/test_weights.py`, `plugin/tests/test_video.py`

**Interfaces:**
- Produces:
  - `device.pick() -> str` (`"mps"`, `"cuda"` or `"cpu"`); `device.estimate_seconds(duration_s: float, dev: str) -> float` (factors: mps 1.5, cuda 0.8, cpu 6.0 times the video length; recalibrate in Task 14).
  - `weights.WEIGHTS_REPO = "Malek1414/hoopergpt-detector"`, `weights.WEIGHTS_FILE = "hooper_m_1280_r5mini.pt"`; `weights.ensure() -> Path` (env `HOOPERGPT_WEIGHTS` overrides with a local file).
  - `video.VideoInfo(path: Path, duration_s: float, width: int, height: int, fps: float)`; `video.VideoError(Exception)`; `video.probe(path: Path) -> VideoInfo`; `video.check(path: Path) -> VideoInfo` (raises `VideoError` with a fix in the message); `video.prepare(info: VideoInfo, out: Path, start: float | None, end: float | None) -> Path` (returns the original path if no trim and ≤1080p, else writes `out` via ffmpeg).
  - Constants: `MAX_SECONDS = 900`, `MAX_HEIGHT = 1080`, `EXTENSIONS = {".mp4", ".mov"}`.

- [ ] **Step 1: Write the failing tests**

`plugin/tests/test_device.py`
```python
from hoopergpt import device


def test_pick_returns_known():
    assert device.pick() in {"mps", "cuda", "cpu"}


def test_estimate_scales_with_device():
    assert device.estimate_seconds(600, "cpu") > device.estimate_seconds(600, "mps") > device.estimate_seconds(600, "cuda")
```

`plugin/tests/test_weights.py`
```python
from hoopergpt import weights


def test_env_override(tmp_path, monkeypatch):
    f = tmp_path / "w.pt"
    f.write_bytes(b"x")
    monkeypatch.setenv("HOOPERGPT_WEIGHTS", str(f))
    assert weights.ensure() == f


def test_downloads_once(monkeypatch, tmp_home):
    calls = []

    def fake_download(repo_id, filename, local_dir):
        calls.append((repo_id, filename))
        p = tmp_home / "weights" / filename
        p.write_bytes(b"w")
        return str(p)

    monkeypatch.delenv("HOOPERGPT_WEIGHTS", raising=False)
    monkeypatch.setattr(weights, "hf_hub_download", fake_download)
    a = weights.ensure()
    b = weights.ensure()
    assert a == b and a.exists() and len(calls) == 1
```

`plugin/tests/test_video.py`
```python
import cv2
import numpy as np
import pytest
from hoopergpt import video


def make_clip(path, seconds=2, fps=10, w=320, h=240):
    out = cv2.VideoWriter(str(path), cv2.VideoWriter_fourcc(*"mp4v"), fps, (w, h))
    for _ in range(int(seconds * fps)):
        out.write(np.zeros((h, w, 3), np.uint8))
    out.release()
    return path


def test_probe(tmp_path):
    info = video.probe(make_clip(tmp_path / "a.mp4"))
    assert info.width == 320 and info.height == 240 and 1.5 < info.duration_s < 2.5


def test_rejects_missing_and_extension(tmp_path):
    with pytest.raises(video.VideoError, match="not found"):
        video.check(tmp_path / "nope.mp4")
    bad = tmp_path / "a.avi"
    bad.write_bytes(b"x")
    with pytest.raises(video.VideoError, match=".mp4 or .mov"):
        video.check(bad)


def test_rejects_too_long(tmp_path, monkeypatch):
    monkeypatch.setattr(video, "MAX_SECONDS", 1)
    with pytest.raises(video.VideoError, match="start and end"):
        video.check(make_clip(tmp_path / "a.mp4"))


def test_prepare_passthrough_and_trim(tmp_path):
    info = video.check(make_clip(tmp_path / "a.mp4"))
    assert video.prepare(info, tmp_path / "p.mp4", None, None) == info.path
    out = video.prepare(info, tmp_path / "p.mp4", 0.5, 1.5)
    assert out == tmp_path / "p.mp4" and 0.7 < video.probe(out).duration_s < 1.3
```

- [ ] **Step 2: Run to see them fail**

Run: `uv run pytest plugin/tests/test_device.py plugin/tests/test_weights.py plugin/tests/test_video.py -q`
Expected: FAIL, missing modules.

- [ ] **Step 3: Implement**

`plugin/hoopergpt/device.py`
```python
from __future__ import annotations

FACTOR = {"cuda": 0.8, "mps": 1.5, "cpu": 6.0}


def pick() -> str:
    try:
        import torch
        if torch.cuda.is_available():
            return "cuda"
        if torch.backends.mps.is_available():
            return "mps"
    except Exception:
        pass
    return "cpu"


def estimate_seconds(duration_s: float, dev: str) -> float:
    return duration_s * FACTOR.get(dev, FACTOR["cpu"])
```

`plugin/hoopergpt/weights.py`
```python
from __future__ import annotations

import os
from pathlib import Path

from huggingface_hub import hf_hub_download

from hoopergpt import paths

WEIGHTS_REPO = "Malek1414/hoopergpt-detector"
WEIGHTS_FILE = "hooper_m_1280_r5mini.pt"


def ensure() -> Path:
    override = os.environ.get("HOOPERGPT_WEIGHTS")
    if override:
        return Path(override)
    local = paths.weights_dir() / WEIGHTS_FILE
    if local.exists():
        return local
    try:
        got = hf_hub_download(repo_id=WEIGHTS_REPO, filename=WEIGHTS_FILE, local_dir=str(paths.weights_dir()))
    except Exception as e:  # one retry, then a clear message
        try:
            got = hf_hub_download(repo_id=WEIGHTS_REPO, filename=WEIGHTS_FILE, local_dir=str(paths.weights_dir()))
        except Exception:
            raise RuntimeError(
                f"Could not download the model ({e}). Download {WEIGHTS_FILE} from "
                f"https://huggingface.co/{WEIGHTS_REPO} and set HOOPERGPT_WEIGHTS=/path/to/{WEIGHTS_FILE}"
            ) from e
    return Path(got)
```

`plugin/hoopergpt/video.py`
```python
from __future__ import annotations

import subprocess
from dataclasses import dataclass
from pathlib import Path

import cv2
import imageio_ffmpeg

MAX_SECONDS = 900
MAX_HEIGHT = 1080
EXTENSIONS = {".mp4", ".mov"}


class VideoError(Exception):
    pass


@dataclass
class VideoInfo:
    path: Path
    duration_s: float
    width: int
    height: int
    fps: float


def probe(path: Path) -> VideoInfo:
    cap = cv2.VideoCapture(str(path))
    if not cap.isOpened():
        raise VideoError(f"Could not open {path}. Export it again as .mp4 (H.264) and retry.")
    fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
    frames = cap.get(cv2.CAP_PROP_FRAME_COUNT) or 0
    w, h = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH)), int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    cap.release()
    return VideoInfo(Path(path), frames / fps if fps else 0.0, w, h, fps)


def check(path: Path) -> VideoInfo:
    path = Path(path).expanduser()
    if not path.exists():
        raise VideoError(f"File not found: {path}. Check the path, for example drag the file into the terminal.")
    if path.suffix.lower() not in EXTENSIONS:
        raise VideoError(f"{path.name} is not supported. Use .mp4 or .mov.")
    info = probe(path)
    if info.duration_s > MAX_SECONDS:
        raise VideoError(
            f"The video is {info.duration_s / 60:.0f} minutes. The limit is {MAX_SECONDS // 60} minutes. "
            "Pass start and end (in seconds) to analyse one part, for example one quarter."
        )
    return info


def prepare(info: VideoInfo, out: Path, start: float | None, end: float | None) -> Path:
    if start is None and end is None and info.height <= MAX_HEIGHT:
        return info.path
    cmd = [imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error"]
    if start is not None:
        cmd += ["-ss", str(start)]
    cmd += ["-i", str(info.path)]
    if end is not None:
        cmd += ["-t", str(end - (start or 0.0))]
    if info.height > MAX_HEIGHT:
        cmd += ["-vf", f"scale=-2:{MAX_HEIGHT}"]
    cmd += ["-c:v", "libx264", "-preset", "veryfast", "-crf", "20", "-an", str(out)]
    subprocess.run(cmd, check=True)
    return out
```

- [ ] **Step 4: Run tests**

Run: `uv run pytest plugin/tests/test_device.py plugin/tests/test_weights.py plugin/tests/test_video.py -q`
Expected: 8 passed.

- [ ] **Step 5: Commit**

```bash
git add plugin/hoopergpt/device.py plugin/hoopergpt/weights.py plugin/hoopergpt/video.py plugin/tests/
git commit -m "plugin: device pick, weights download, video checks and prep

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 4: Pipeline runner (background job)

**Files:**
- Create: `plugin/hoopergpt/pipeline.py`, `plugin/tests/test_pipeline.py`

**Interfaces:**
- Consumes: `JobStore`, `Job` (Task 2); `video.check/prepare`, `weights.ensure`, `device.pick/estimate_seconds` (Task 3).
- Produces:
  - `pipeline.steps(video: Path, job_dir: Path, weights: Path, dev: str) -> list[tuple[str, list[str]]]`: the stage name and the argv for each subprocess, in order `tracking`, `numbers`, `numbers` (merge), `stats`.
  - `pipeline.start(store: JobStore, job: Job, start: float | None, end: float | None, runner=subprocess.run) -> threading.Thread` (daemon thread; updates `job.stage`, `job.percent`, `job.error`).
  - Job dir outputs after `done`: `tracks.jsonl`, `tracks_meta.json`, `numbers_reads.json`, `identities.json`, `events.json`, `stats.json`, `pipeline.log`, `input.mp4` (only if trimmed/downscaled).

- [ ] **Step 1: Write the failing tests** `plugin/tests/test_pipeline.py`

```python
import sys
import time
from pathlib import Path

from hoopergpt import pipeline, paths
from hoopergpt.jobs import JobStore
from tests_util import make_clip  # noqa: F401  (see Step 2)


def test_steps_order_and_flags(tmp_path):
    s = pipeline.steps(Path("/v/g.mp4"), tmp_path, Path("/w.pt"), "mps")
    assert [name for name, _ in s] == ["tracking", "numbers", "numbers", "stats"]
    track = s[0][1]
    assert track[:3] == [sys.executable, "-m", "vision.track.run"]
    assert "--team-mode" in track and track[track.index("--team-mode") + 1] == "kmeans"
    assert track[track.index("--out") + 1] == str(tmp_path / "tracks.jsonl")
    assert "--no-overlay" in track
    stats = s[3][1]
    assert stats[stats.index("--out-dir") + 1] == str(tmp_path)


def test_runs_to_done_with_fake_runner(tmp_path, monkeypatch):
    clip = make_clip(tmp_path / "g.mp4")
    monkeypatch.setattr(pipeline.weights, "ensure", lambda: Path("/w.pt"))
    seen = []

    def fake_run(argv, **kw):
        seen.append(argv[2])

        class R:
            returncode = 0
        return R()

    store = JobStore(paths.jobs_dir())
    job = store.create(str(clip))
    pipeline.start(store, job, None, None, runner=fake_run).join(timeout=10)
    job = store.get(job.id)
    assert job.stage == "done" and job.percent == 100
    assert seen == ["vision.track.run", "vision.numbers.read", "vision.numbers.merge", "vision.stats.build"]


def test_failure_is_reported(tmp_path, monkeypatch):
    clip = make_clip(tmp_path / "g.mp4")
    monkeypatch.setattr(pipeline.weights, "ensure", lambda: Path("/w.pt"))

    def failing(argv, **kw):
        class R:
            returncode = 1
        return R()

    store = JobStore(paths.jobs_dir())
    job = store.create(str(clip))
    pipeline.start(store, job, None, None, runner=failing).join(timeout=10)
    job = store.get(job.id)
    assert job.stage == "failed" and "tracking" in job.error
```

- [ ] **Step 2: Move the clip helper into a shared test util** `plugin/tests/tests_util.py`

```python
import cv2
import numpy as np


def make_clip(path, seconds=2, fps=10, w=320, h=240):
    out = cv2.VideoWriter(str(path), cv2.VideoWriter_fourcc(*"mp4v"), fps, (w, h))
    for _ in range(int(seconds * fps)):
        out.write(np.zeros((h, w, 3), np.uint8))
    out.release()
    return path
```
Then in `plugin/tests/test_video.py` replace the local `make_clip` definition with `from tests_util import make_clip`, and add `"plugin/tests"` to `pythonpath` in `pyproject.toml` (`pythonpath = ["plugin", ".", "plugin/tests"]`).

- [ ] **Step 3: Run to see them fail**

Run: `uv run pytest plugin/tests/test_pipeline.py -q`
Expected: FAIL, `ModuleNotFoundError: hoopergpt.pipeline`.

- [ ] **Step 4: Implement** `plugin/hoopergpt/pipeline.py`

```python
from __future__ import annotations

import subprocess
import sys
import threading
from pathlib import Path

from hoopergpt import device, video, weights
from hoopergpt.jobs import Job, JobStore

PERCENT_AFTER = {"tracking": 70, "numbers": 90, "stats": 100}


def steps(clip: Path, job_dir: Path, w: Path, dev: str) -> list[tuple[str, list[str]]]:
    py = sys.executable
    tracks = job_dir / "tracks.jsonl"
    return [
        ("tracking", [py, "-m", "vision.track.run", "--video", str(clip), "--weights", str(w),
                      "--device", dev, "--team-mode", "kmeans", "--out", str(tracks),
                      "--overlay", str(job_dir / "overlay.mp4"), "--no-overlay",
                      "--work-dir", str(job_dir / "work"), "--publish",
                      "--events", str(job_dir / "events.json"),
                      "--identities", str(job_dir / "identities.json")]),
        ("numbers", [py, "-m", "vision.numbers.read", "--tracks", str(tracks), "--video", str(clip), "--no-preview"]),
        ("numbers", [py, "-m", "vision.numbers.merge", "--reads", str(job_dir / "numbers_reads.json"),
                     "--out", str(job_dir / "identities.json")]),
        ("stats", [py, "-m", "vision.stats.build", "--tracks", str(tracks), "--clip", str(clip),
                   "--out-dir", str(job_dir), "--identities", str(job_dir / "identities.json")]),
    ]


def _work(store: JobStore, job: Job, start, end, runner) -> None:
    job_dir = store.dir(job.id)
    log = job_dir / "pipeline.log"
    try:
        job.stage = "preparing"
        store.save(job)
        info = video.check(Path(job.video))
        clip = video.prepare(info, job_dir / "input.mp4", start, end)
        dev = device.pick()
        job.eta_s = device.estimate_seconds((end or info.duration_s) - (start or 0.0), dev)
        w = weights.ensure()
        for name, argv in steps(clip, job_dir, w, dev):
            job.stage = name
            store.save(job)
            with log.open("a") as fh:
                r = runner(argv, stdout=fh, stderr=subprocess.STDOUT, cwd=str(job_dir))
            if r.returncode != 0:
                raise RuntimeError(f"step {name} failed (exit {r.returncode}), see {log}")
            job.percent = PERCENT_AFTER[name]
            store.save(job)
        job.stage, job.percent = "done", 100
    except Exception as e:
        job.stage, job.error = "failed", str(e)
    store.save(job)


def start(store: JobStore, job: Job, start: float | None, end: float | None, runner=subprocess.run) -> threading.Thread:
    t = threading.Thread(target=_work, args=(store, job, start, end, runner), daemon=True)
    t.start()
    return t
```

Note: `stage` names in the test's failure assertion use the step name (`"tracking"`), which is in the error text (`step tracking failed`).

- [ ] **Step 5: Run tests**

Run: `uv run pytest plugin/tests/test_pipeline.py plugin/tests/test_video.py -q`
Expected: all passed.

- [ ] **Step 6: Real smoke run on a 60 s clip** (Mac, needs the weights in `models/` and a clip; `data/` and `models/` are gitignored, copy them from the Spark through NVIDIA Sync only, never plain SSH)

```bash
HOOPERGPT_WEIGHTS=models/hooper_m_1280_r5mini.pt uv run python -c "
from hoopergpt import pipeline, paths; from hoopergpt.jobs import JobStore
s=JobStore(paths.jobs_dir()); j=s.create('data/clips/dev60.mp4')
pipeline.start(s,j,None,None).join(); print(s.get(j.id))"
```
Expected: `stage='done'`; `~/.hoopergpt/jobs/<id>/` has `tracks.jsonl`, `identities.json`, `events.json`, `stats.json`. If a step fails, read `pipeline.log` and fix the argv in `steps()` (the CLIs are in `vision/track/run.py:42`, `vision/numbers/read.py:453`, `vision/numbers/merge.py:148`, `vision/stats/build.py:385`). Record the wall time for Task 14's estimate factors.

- [ ] **Step 7: Commit**

```bash
git add plugin/hoopergpt/pipeline.py plugin/tests/ pyproject.toml
git commit -m "plugin: background pipeline runner (track, numbers, stats)

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 5: Players, thumbnails and colour names

**Files:**
- Create: `plugin/hoopergpt/colors.py`, `plugin/hoopergpt/players.py`, `plugin/tests/fixtures/` (see Step 1), `plugin/tests/test_colors.py`, `plugin/tests/test_players.py`

**Interfaces:**
- Consumes: job dir files from Task 4 (`tracks.jsonl`, `identities.json`) and the contracts in `docs/ORCHESTRATION.md:46-90`.
- Produces:
  - `colors.name_of(bgr: tuple[int, int, int]) -> str` (one of `white, black, grey, red, orange, yellow, green, blue, purple, pink`).
  - `players.Player` dataclass: `key: str` (e.g. `"A12"`, `"A?7"`), `team: int`, `number: int | None`, `number_conf: float`, `track_ids: list[int]`, `seconds: float`, `color: str`, `thumbnail: str | None`.
  - `players.load(job_dir: Path, clip: Path | None) -> list[Player]` (sorted by `seconds` desc; `thumbnail` written to `job_dir/thumbs/<key>.jpg` when `clip` is given; `color` = team's mean torso colour name).

- [ ] **Step 1: Create fixtures** in `plugin/tests/fixtures/`

`tracks.jsonl` (6 frames at 10 fps; players 1, 2 team 0, player 3 team 1)
```
{"frame": 0, "t": 0.0, "players": [{"id": 1, "bbox": [10,10,40,90], "foot": [25,90], "team": 0, "conf": 0.9}, {"id": 3, "bbox": [100,10,130,90], "foot": [115,90], "team": 1, "conf": 0.9}], "ball": null, "hoops": []}
{"frame": 1, "t": 0.1, "players": [{"id": 1, "bbox": [12,10,42,90], "foot": [27,90], "team": 0, "conf": 0.9}, {"id": 3, "bbox": [100,10,130,90], "foot": [115,90], "team": 1, "conf": 0.9}], "ball": null, "hoops": []}
{"frame": 2, "t": 0.2, "players": [{"id": 1, "bbox": [14,10,44,90], "foot": [29,90], "team": 0, "conf": 0.9}, {"id": 2, "bbox": [200,10,230,90], "foot": [215,90], "team": 0, "conf": 0.9}], "ball": null, "hoops": []}
{"frame": 3, "t": 0.3, "players": [{"id": 1, "bbox": [16,10,46,90], "foot": [31,90], "team": 0, "conf": 0.9}, {"id": 2, "bbox": [200,10,230,90], "foot": [215,90], "team": 0, "conf": 0.9}], "ball": null, "hoops": []}
{"frame": 4, "t": 0.4, "players": [{"id": 1, "bbox": [18,10,48,90], "foot": [33,90], "team": 0, "conf": 0.9}], "ball": null, "hoops": []}
{"frame": 5, "t": 0.5, "players": [{"id": 1, "bbox": [20,10,50,90], "foot": [35,90], "team": 0, "conf": 0.9}], "ball": null, "hoops": []}
```

`identities.json`
```json
{"clip": "fixture.mp4",
 "tracks": {"1": {"team": 0, "number": 23, "conf": 0.8, "votes": {"23": 5}, "reads": 5},
            "2": {"team": 0, "number": null, "conf": 0.0, "votes": {}, "reads": 0},
            "3": {"team": 1, "number": 7, "conf": 0.6, "votes": {"7": 3}, "reads": 3}},
 "players": [{"key": "A23", "team": 0, "number": 23, "track_ids": [1], "first_t": 0.0, "last_t": 0.5},
             {"key": "A?2", "team": 0, "number": null, "track_ids": [2], "first_t": 0.2, "last_t": 0.3},
             {"key": "B7", "team": 1, "number": 7, "track_ids": [3], "first_t": 0.0, "last_t": 0.1}]}
```

`events.json`
```json
{"fps": 10, "clip": "fixture.mp4",
 "shots": [{"t": 0.2, "frame": 2, "player_id": 1, "player_key": "A23", "team": 0, "made": true, "points": 2},
           {"t": 0.4, "frame": 4, "player_id": 1, "player_key": "A23", "team": 0, "made": false, "points": 0},
           {"t": 0.3, "frame": 3, "player_id": 2, "player_key": "A?2", "team": 0, "made": true, "points": 2},
           {"t": 0.1, "frame": 1, "player_id": 3, "player_key": "B7", "team": 1, "made": true, "points": 3}]}
```

And a test helper in `plugin/tests/tests_util.py` (append):
```python
import shutil
from pathlib import Path

FIXTURES = Path(__file__).parent / "fixtures"


def fixture_job(dst: Path) -> Path:
    for name in ("tracks.jsonl", "identities.json", "events.json"):
        shutil.copy(FIXTURES / name, dst / name)
    return dst


def coloured_clip(path, frames=6, w=320, h=240):
    """Team 0 boxes white, team 1 boxes blue, matching fixtures/tracks.jsonl."""
    out = cv2.VideoWriter(str(path), cv2.VideoWriter_fourcc(*"mp4v"), 10, (w, h))
    for i in range(frames):
        img = np.full((h, w, 3), 60, np.uint8)
        img[10:90, 10 + 2 * i:40 + 2 * i] = (250, 250, 250)
        img[10:90, 100:130] = (200, 60, 20)   # BGR blue
        img[10:90, 200:230] = (250, 250, 250)
        out.write(img)
    out.release()
    return path
```

- [ ] **Step 2: Write the failing tests**

`plugin/tests/test_colors.py`
```python
from hoopergpt.colors import name_of


def test_basic_names():
    assert name_of((250, 250, 250)) == "white"
    assert name_of((10, 10, 10)) == "black"
    assert name_of((200, 60, 20)) == "blue"
    assert name_of((20, 20, 220)) == "red"
    assert name_of((20, 200, 20)) == "green"
    assert name_of((0, 220, 240)) == "yellow"
```

`plugin/tests/test_players.py`
```python
from hoopergpt import players
from tests_util import fixture_job, coloured_clip


def test_load_without_clip(tmp_path):
    ps = players.load(fixture_job(tmp_path), None)
    assert [p.key for p in ps] == ["A23", "A?2", "B7"]
    a23 = ps[0]
    assert a23.number == 23 and a23.team == 0 and abs(a23.seconds - 0.6) < 1e-6
    assert a23.thumbnail is None


def test_thumbnails_and_colours(tmp_path):
    job = fixture_job(tmp_path)
    clip = coloured_clip(tmp_path / "c.mp4")
    ps = {p.key: p for p in players.load(job, clip)}
    assert ps["A23"].color == "white" and ps["B7"].color == "blue"
    assert (job / "thumbs" / "A23.jpg").exists()
```

- [ ] **Step 3: Run to see them fail**

Run: `uv run pytest plugin/tests/test_colors.py plugin/tests/test_players.py -q`
Expected: FAIL, missing modules.

- [ ] **Step 4: Implement**

`plugin/hoopergpt/colors.py`
```python
from __future__ import annotations

import colorsys


def name_of(bgr: tuple[int, int, int]) -> str:
    b, g, r = (c / 255.0 for c in bgr)
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    if l > 0.8:
        return "white"
    if l < 0.18:
        return "black"
    if s < 0.2:
        return "grey"
    deg = h * 360
    if deg < 15 or deg >= 330:
        return "pink" if l > 0.65 else "red"
    if deg < 40:
        return "orange"
    if deg < 70:
        return "yellow"
    if deg < 170:
        return "green"
    if deg < 255:
        return "blue"
    if deg < 290:
        return "purple"
    return "pink"
```

`plugin/hoopergpt/players.py`
```python
from __future__ import annotations

import json
from collections import defaultdict
from dataclasses import dataclass
from pathlib import Path

import cv2
import numpy as np

from hoopergpt.colors import name_of


@dataclass
class Player:
    key: str
    team: int
    number: int | None
    number_conf: float
    track_ids: list[int]
    seconds: float
    color: str
    thumbnail: str | None


def _rows(job_dir: Path) -> list[dict]:
    with (job_dir / "tracks.jsonl").open() as fh:
        return [json.loads(line) for line in fh if line.strip()]


def _frame_dt(rows: list[dict]) -> float:
    if len(rows) < 2:
        return 0.0
    return (rows[-1]["t"] - rows[0]["t"]) / (len(rows) - 1)


def _torso(img: np.ndarray, bbox) -> np.ndarray | None:
    x1, y1, x2, y2 = (int(v) for v in bbox)
    h = y2 - y1
    crop = img[y1 + int(0.15 * h): y1 + int(0.6 * h), x1:x2]
    return None if crop.size == 0 else crop.reshape(-1, 3).mean(axis=0)


def load(job_dir: Path, clip: Path | None) -> list[Player]:
    ident = json.loads((job_dir / "identities.json").read_text())
    rows = _rows(job_dir)
    dt = _frame_dt(rows)
    seen = defaultdict(int)          # track id -> frames seen
    best = {}                        # track id -> (area, frame, bbox)
    for row in rows:
        for p in row["players"]:
            seen[p["id"]] += 1
            x1, y1, x2, y2 = p["bbox"]
            area = (x2 - x1) * (y2 - y1)
            if area > best.get(p["id"], (0,))[0]:
                best[p["id"]] = (area, row["frame"], p["bbox"])

    team_px = defaultdict(list)
    thumbs: dict[str, str] = {}
    if clip is not None:
        cap = cv2.VideoCapture(str(clip))
        (job_dir / "thumbs").mkdir(exist_ok=True)
        for pl in ident["players"]:
            tid = max(pl["track_ids"], key=lambda t: best.get(t, (0,))[0])
            if tid not in best:
                continue
            _, frame, bbox = best[tid]
            cap.set(cv2.CAP_PROP_POS_FRAMES, frame)
            ok, img = cap.read()
            if not ok:
                continue
            mean = _torso(img, bbox)
            if mean is not None:
                team_px[pl["team"]].append(mean)
            x1, y1, x2, y2 = (int(v) for v in bbox)
            pad = int(0.3 * (x2 - x1))
            crop = img[max(0, y1 - pad): y2 + pad, max(0, x1 - pad): x2 + pad]
            out = job_dir / "thumbs" / f"{pl['key']}.jpg"
            cv2.imwrite(str(out), crop)
            thumbs[pl["key"]] = str(out)
        cap.release()
    team_color = {t: name_of(tuple(int(c) for c in np.mean(v, axis=0))) for t, v in team_px.items()}

    result = []
    for pl in ident["players"]:
        tids = [int(t) for t in pl["track_ids"]]
        confs = [ident["tracks"].get(str(t), {}).get("conf", 0.0) for t in tids]
        result.append(Player(
            key=pl["key"], team=int(pl["team"]), number=pl.get("number"),
            number_conf=max(confs, default=0.0), track_ids=tids,
            seconds=sum(seen[t] for t in tids) * dt if dt else 0.0,
            color=team_color.get(int(pl["team"]), "unknown"), thumbnail=thumbs.get(pl["key"]),
        ))
    return sorted(result, key=lambda p: p.seconds, reverse=True)
```

Note: `seconds` uses the median frame step times frames seen (fixture: 6 frames × 0.1 s = 0.6 s for A23).

- [ ] **Step 5: Run tests**

Run: `uv run pytest plugin/tests/test_colors.py plugin/tests/test_players.py -q`
Expected: all passed. If a colour boundary fails, adjust the hue ranges in `name_of`, not the test.

- [ ] **Step 6: Commit**

```bash
git add plugin/hoopergpt/colors.py plugin/hoopergpt/players.py plugin/tests/
git commit -m "plugin: player list with thumbnails and team colour names

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 6: Identify the player

**Files:**
- Create: `plugin/hoopergpt/identify.py`, `plugin/tests/test_identify.py`

**Interfaces:**
- Consumes: `players.Player` (Task 5).
- Produces: `identify.Match` dataclass: `player: Player | None`, `candidates: list[Player]`, `reason: str`. `identify.match(players: list[Player], jersey: int | None = None, color: str | None = None, player_key: str | None = None, description: str | None = None) -> Match`.
- Rules: `player_key` wins. Otherwise parse a number and colour out of `description` (e.g. `"#23 in white"`, `"number 23"`, `"the guy in blue"`) and merge with explicit args. Exactly one player matching number (+ colour if given) → `player` set. Several → `candidates` (max 6, longest on court first). None by number → fall back to colour → `candidates` of that team. Nothing at all → `candidates` = top 6 players.

- [ ] **Step 1: Write the failing tests** `plugin/tests/test_identify.py`

```python
from hoopergpt.identify import match, parse
from hoopergpt.players import Player


def P(key, team, number, color, seconds=1.0):
    return Player(key, team, number, 0.8, [1], seconds, color, None)


PS = [P("A23", 0, 23, "white", 5), P("A?2", 0, None, "white", 3), P("B23", 1, 23, "blue", 4), P("B7", 1, 7, "blue", 2)]


def test_parse():
    assert parse("#23 in white") == (23, "white")
    assert parse("number 7, blue jersey") == (7, "blue")
    assert parse("the tall guy") == (None, None)


def test_key_wins():
    assert match(PS, player_key="B7").player.key == "B7"


def test_number_and_colour_unique():
    m = match(PS, description="I'm #23 in white")
    assert m.player.key == "A23" and "23" in m.reason


def test_number_ambiguous_without_colour():
    m = match(PS, jersey=23)
    assert m.player is None and {p.key for p in m.candidates} == {"A23", "B23"}


def test_colour_only_gives_team_candidates():
    m = match(PS, color="blue")
    assert m.player is None and [p.key for p in m.candidates] == ["B23", "B7"]


def test_nothing_gives_top_players():
    m = match(PS, description="the tall guy")
    assert m.player is None and len(m.candidates) == 4
```

- [ ] **Step 2: Run to see it fail**

Run: `uv run pytest plugin/tests/test_identify.py -q`
Expected: FAIL, missing module.

- [ ] **Step 3: Implement** `plugin/hoopergpt/identify.py`

```python
from __future__ import annotations

import re
from dataclasses import dataclass, field

from hoopergpt.players import Player

COLOURS = ("white", "black", "grey", "gray", "red", "orange", "yellow", "green", "blue", "purple", "pink")


@dataclass
class Match:
    player: Player | None
    candidates: list[Player] = field(default_factory=list)
    reason: str = ""


def parse(text: str | None) -> tuple[int | None, str | None]:
    if not text:
        return None, None
    t = text.lower()
    num = re.search(r"(?:#|number|no\.?|nr\.?)\s*(\d{1,2})\b", t) or re.search(r"\b(\d{1,2})\b", t)
    col = next((c for c in COLOURS if re.search(rf"\b{c}\b", t)), None)
    if col == "gray":
        col = "grey"
    return (int(num.group(1)) if num else None), col


def match(players: list[Player], jersey: int | None = None, color: str | None = None,
          player_key: str | None = None, description: str | None = None) -> Match:
    if player_key:
        for p in players:
            if p.key == player_key:
                return Match(p, [], f"picked {p.key}")
        return Match(None, players[:6], f"no player {player_key}")
    d_num, d_col = parse(description)
    jersey = jersey if jersey is not None else d_num
    color = (color or d_col or "").lower() or None
    pool = players
    if jersey is not None:
        by_num = [p for p in pool if p.number == jersey]
        if color:
            both = [p for p in by_num if p.color == color]
            by_num = both or by_num
        if len(by_num) == 1:
            p = by_num[0]
            return Match(p, [], f"jersey #{jersey}" + (f" on the {p.color} team" if color else ""))
        if by_num:
            return Match(None, by_num[:6], f"more than one #{jersey}, pick one")
    if color:
        team = [p for p in pool if p.color == color]
        if team:
            return Match(None, team[:6], f"players on the {color} team, pick one")
    return Match(None, players[:6], "could not tell from that, pick your thumbnail")
```

- [ ] **Step 4: Run tests**

Run: `uv run pytest plugin/tests/test_identify.py -q`
Expected: 6 passed.

- [ ] **Step 5: Commit**

```bash
git add plugin/hoopergpt/identify.py plugin/tests/test_identify.py
git commit -m "plugin: identify the player from jersey, colour or a picked thumbnail

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 7: Shot review, confirmations and final stats

**Files:**
- Create: `plugin/hoopergpt/shots.py`, `plugin/tests/test_shots.py`

**Interfaces:**
- Consumes: `events.json` (contract), `players.Player` (Task 5).
- Produces:
  - `shots.Shot` dataclass: `id: str` (`"s<index>"` from `events.json` order), `t: float`, `made: bool`, `points: int`, `player_key: str`, `mine: str` (`"auto"` = the pipeline gave it to this player, `"maybe"` = shooter is an unnumbered teammate), `verdict: str | None` (`"mine"`, `"not_mine"`, `"made"`, `"missed"`), `still: str | None`.
  - `shots.review(job_dir: Path, player: Player, all_players: list[Player]) -> list[Shot]` (auto shots of the player + "maybe" shots: same team, shooter has no jersey number, i.e. key contains `?`).
  - `shots.confirm(job_dir: Path, verdicts: list[dict]) -> None` (writes/merges `job_dir/verdicts.json`; each `{"shot_id": "s0", "verdict": "mine"|"not_mine"|"made"|"missed"}`; `made`/`missed` imply `mine`).
  - `shots.Stats` dataclass: `fga: int, fgm: int, fg_pct: float | None, points: int, three_pa: int, three_pm: int, seconds_on_screen: float, confirmed: int, auto: int, corrected: int`.
  - `shots.final(job_dir: Path, player: Player, all_players: list[Player]) -> tuple[Stats, list[Shot]]`: counted shots = auto shots not marked `not_mine` + maybe shots marked `mine`/`made`/`missed`; `made` overridden by `made`/`missed` verdicts; `corrected` = number of verdicts that changed the automatic call.

- [ ] **Step 1: Write the failing tests** `plugin/tests/test_shots.py`

```python
from hoopergpt import players, shots
from tests_util import fixture_job


def setup(tmp_path):
    job = fixture_job(tmp_path)
    ps = players.load(job, None)
    me = next(p for p in ps if p.key == "A23")
    return job, me, ps


def test_review_lists_auto_and_maybe(tmp_path):
    job, me, ps = setup(tmp_path)
    r = shots.review(job, me, ps)
    assert [(s.id, s.mine) for s in r] == [("s0", "auto"), ("s2", "maybe"), ("s1", "auto")]


def test_final_without_verdicts(tmp_path):
    job, me, ps = setup(tmp_path)
    st, counted = shots.final(job, me, ps)
    assert (st.fga, st.fgm, st.points, st.confirmed, st.auto, st.corrected) == (2, 1, 2, 0, 2, 0)
    assert st.fg_pct == 0.5


def test_final_with_verdicts(tmp_path):
    job, me, ps = setup(tmp_path)
    shots.confirm(job, [{"shot_id": "s1", "verdict": "made"}, {"shot_id": "s2", "verdict": "mine"},
                        {"shot_id": "s0", "verdict": "mine"}])
    st, counted = shots.final(job, me, ps)
    assert (st.fga, st.fgm, st.points) == (3, 3, 6)
    assert st.confirmed == 3 and st.corrected == 2   # s1 miss->made, s2 maybe->mine


def test_not_mine_removes(tmp_path):
    job, me, ps = setup(tmp_path)
    shots.confirm(job, [{"shot_id": "s0", "verdict": "not_mine"}])
    st, _ = shots.final(job, me, ps)
    assert (st.fga, st.fgm, st.corrected) == (1, 0, 1)
```

- [ ] **Step 2: Run to see it fail**

Run: `uv run pytest plugin/tests/test_shots.py -q`
Expected: FAIL, missing module.

- [ ] **Step 3: Implement** `plugin/hoopergpt/shots.py`

```python
from __future__ import annotations

import json
from dataclasses import dataclass
from pathlib import Path

import cv2

from hoopergpt.players import Player

VERDICTS = {"mine", "not_mine", "made", "missed"}


@dataclass
class Shot:
    id: str
    t: float
    made: bool
    points: int
    player_key: str
    mine: str
    verdict: str | None = None
    still: str | None = None


@dataclass
class Stats:
    fga: int
    fgm: int
    fg_pct: float | None
    points: int
    three_pa: int
    three_pm: int
    seconds_on_screen: float
    confirmed: int
    auto: int
    corrected: int


def _events(job_dir: Path) -> list[dict]:
    return json.loads((job_dir / "events.json").read_text())["shots"]


def _verdicts(job_dir: Path) -> dict[str, str]:
    f = job_dir / "verdicts.json"
    return json.loads(f.read_text()) if f.exists() else {}


def _value(e: dict) -> int:
    pts = int(e.get("points") or 0)
    return pts if pts else (2 if e.get("made") else 0)


def review(job_dir: Path, player: Player, all_players: list[Player], clip: Path | None = None) -> list[Shot]:
    unknown_same_team = {p.key for p in all_players if p.team == player.team and "?" in p.key}
    v = _verdicts(job_dir)
    out = []
    for i, e in enumerate(_events(job_dir)):
        key = e.get("player_key", "")
        mine = "auto" if key == player.key else "maybe" if key in unknown_same_team else None
        if mine:
            out.append(Shot(f"s{i}", float(e["t"]), bool(e["made"]), _value(e), key, mine, v.get(f"s{i}")))
    out.sort(key=lambda s: s.t)
    if clip is not None:
        _stills(job_dir, clip, out)
    return out


def _stills(job_dir: Path, clip: Path, shots: list[Shot]) -> None:
    d = job_dir / "stills"
    d.mkdir(exist_ok=True)
    cap = cv2.VideoCapture(str(clip))
    for s in shots:
        cap.set(cv2.CAP_PROP_POS_MSEC, max(0.0, s.t - 0.5) * 1000)
        ok, img = cap.read()
        if ok:
            p = d / f"{s.id}.jpg"
            cv2.imwrite(str(p), img)
            s.still = str(p)
    cap.release()


def confirm(job_dir: Path, verdicts: list[dict]) -> None:
    v = _verdicts(job_dir)
    for item in verdicts:
        if item["verdict"] not in VERDICTS:
            raise ValueError(f"verdict must be one of {sorted(VERDICTS)}")
        v[item["shot_id"]] = item["verdict"]
    (job_dir / "verdicts.json").write_text(json.dumps(v, indent=2))


def final(job_dir: Path, player: Player, all_players: list[Player]) -> tuple[Stats, list[Shot]]:
    counted, confirmed, corrected = [], 0, 0
    for s in review(job_dir, player, all_players):
        v = s.verdict
        if v:
            confirmed += 1
        if s.mine == "auto" and v == "not_mine":
            corrected += 1
            continue
        if s.mine == "maybe" and v not in {"mine", "made", "missed"}:
            continue
        if s.mine == "maybe":
            corrected += 1
        if v == "made" and not s.made:
            s.made, s.points, corrected = True, max(s.points, 2), corrected + 1
        elif v == "missed" and s.made:
            s.made, s.points, corrected = False, 0, corrected + 1
        counted.append(s)
    fga = len(counted)
    fgm = sum(s.made for s in counted)
    threes = [s for s in counted if s.points == 3]
    st = Stats(
        fga=fga, fgm=fgm, fg_pct=round(fgm / fga, 3) if fga else None,
        points=sum(s.points for s in counted if s.made),
        three_pa=len(threes), three_pm=sum(s.made for s in threes),
        seconds_on_screen=round(player.seconds, 1), confirmed=confirmed,
        auto=sum(s.mine == "auto" for s in counted), corrected=corrected,
    )
    return st, counted
```

Note on threes: v1 only knows a shot was a three when the pipeline scored it 3 (made threes). Missed threes need court calibration (out of scope), so `three_pa` counts made threes only and the page labels it "3PT made".

- [ ] **Step 4: Run tests**

Run: `uv run pytest plugin/tests/test_shots.py -q`
Expected: 4 passed. In `test_final_without_verdicts`, `auto` = 2 (s0, s1), points = 2 (s0 made).

- [ ] **Step 5: Commit**

```bash
git add plugin/hoopergpt/shots.py plugin/tests/test_shots.py
git commit -m "plugin: shot review, player confirmations, final stats with correction count

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 8: Clips with blur, QR code, telemetry

**Files:**
- Create: `plugin/hoopergpt/blur.py`, `plugin/hoopergpt/clips.py`, `plugin/hoopergpt/qr.py`, `plugin/hoopergpt/telemetry.py`, `plugin/hoopergpt/config.py`, `plugin/tests/test_blur.py`, `plugin/tests/test_qr.py`, `plugin/tests/test_telemetry.py`

**Interfaces:**
- Consumes: `tracks.jsonl`, `vision.privacy.blur.head_region` and `vision.privacy.blur.pixelate` (existing, `vision/privacy/blur.py:84,98`), `shots.Shot`.
- Produces:
  - `config.BACKEND_URL: str` (`$HOOPERGPT_BACKEND` or the Supabase project URL, filled in Task 10), `config.ANON_KEY: str`, `config.PAGE_URL: str` (`https://malek1414.github.io/hoopergpt/r/`).
  - `blur.blur_others(img, row: dict | None, keep_ids: set[int]) -> int` (pixelates heads of every player box not in `keep_ids`, returns count).
  - `clips.cut(clip: Path, tracks: Path, shot: Shot, keep_ids: set[int], out: Path, before=3.0, after=1.5) -> Path` (H.264 mp4, 720p max, no audio, others blurred).
  - `qr.make(url: str, png: Path) -> str` (writes PNG, returns the terminal text QR).
  - `telemetry.send(kind: str, **fields) -> None` (fire-and-forget POST to `<BACKEND_URL>/functions/v1/event`, swallowed errors, nothing sent when `HOOPERGPT_TELEMETRY=0`).

- [ ] **Step 1: Write the failing tests**

`plugin/tests/test_blur.py`
```python
import numpy as np
from hoopergpt.blur import blur_others


def test_keeps_chosen_player():
    img = np.random.randint(0, 255, (200, 300, 3), np.uint8)
    before = img.copy()
    row = {"players": [{"id": 1, "bbox": [10, 10, 60, 190]}, {"id": 2, "bbox": [200, 10, 250, 190]}]}
    n = blur_others(img, row, keep_ids={1})
    assert n == 1
    assert np.array_equal(img[10:40, 10:60], before[10:40, 10:60])      # player 1 head untouched
    assert not np.array_equal(img[10:40, 200:250], before[10:40, 200:250])
```

`plugin/tests/test_qr.py`
```python
from hoopergpt.qr import make


def test_qr_png_and_text(tmp_path):
    text = make("https://example.org/r/?id=abc&src=qr", tmp_path / "q.png")
    assert (tmp_path / "q.png").stat().st_size > 100
    assert len(text.splitlines()) > 10
```

`plugin/tests/test_telemetry.py`
```python
from hoopergpt import telemetry


def test_disabled_sends_nothing(monkeypatch):
    calls = []
    monkeypatch.setattr(telemetry, "_post", lambda *a, **k: calls.append(a))
    monkeypatch.setenv("HOOPERGPT_TELEMETRY", "0")
    telemetry.send("analyze", client="claude-code")
    assert calls == []


def test_enabled_sends_install_id(monkeypatch):
    calls = []
    monkeypatch.setattr(telemetry, "_post", lambda url, body: calls.append(body))
    monkeypatch.setenv("HOOPERGPT_TELEMETRY", "1")
    telemetry.send("analyze", client="codex")
    t = telemetry._last_thread
    t.join(timeout=5)
    assert calls and calls[0]["kind"] == "analyze" and "install_id" in calls[0] and calls[0]["client"] == "codex"
```

- [ ] **Step 2: Run to see them fail**

Run: `uv run pytest plugin/tests/test_blur.py plugin/tests/test_qr.py plugin/tests/test_telemetry.py -q`
Expected: FAIL, missing modules.

- [ ] **Step 3: Implement**

`plugin/hoopergpt/config.py`
```python
import os

BACKEND_URL = os.environ.get("HOOPERGPT_BACKEND", "https://REPLACE_IN_TASK_10.supabase.co")
ANON_KEY = os.environ.get("HOOPERGPT_ANON_KEY", "REPLACE_IN_TASK_10")
PAGE_URL = os.environ.get("HOOPERGPT_PAGE", "https://malek1414.github.io/hoopergpt/r/")
```
(Task 10 Step 6 replaces both `REPLACE_IN_TASK_10` values with the real public project URL and anon key. The anon key is public by design; RLS protects the data.)

`plugin/hoopergpt/blur.py`
```python
from __future__ import annotations

import numpy as np

from vision.privacy.blur import head_region, pixelate


def blur_others(img: np.ndarray, row: dict | None, keep_ids: set[int]) -> int:
    if not row:
        return 0
    h, w = img.shape[:2]
    n = 0
    for p in row.get("players", []) + row.get("others", []):
        if p.get("id") in keep_ids:
            continue
        if pixelate(img, head_region(p["bbox"], w, h)):
            n += 1
    return n
```

`plugin/hoopergpt/clips.py`
```python
from __future__ import annotations

import json
import subprocess
from pathlib import Path

import cv2
import imageio_ffmpeg

from hoopergpt.blur import blur_others
from hoopergpt.shots import Shot


def cut(clip: Path, tracks: Path, shot: Shot, keep_ids: set[int], out: Path,
        before: float = 3.0, after: float = 1.5) -> Path:
    rows = {}
    with tracks.open() as fh:
        for line in fh:
            if line.strip():
                r = json.loads(line)
                rows[r["frame"]] = r
    cap = cv2.VideoCapture(str(clip))
    fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
    w, h = int(cap.get(cv2.CAP_PROP_FRAME_WIDTH)), int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    scale = min(1.0, 720 / h)
    ow, oh = int(w * scale) // 2 * 2, int(h * scale) // 2 * 2
    first = max(0, int((shot.t - before) * fps))
    last = int((shot.t + after) * fps)
    cap.set(cv2.CAP_PROP_POS_FRAMES, first)
    proc = subprocess.Popen(
        [imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "bgr24",
         "-s", f"{ow}x{oh}", "-r", str(fps), "-i", "-", "-c:v", "libx264", "-preset", "veryfast", "-crf", "26",
         "-pix_fmt", "yuv420p", "-movflags", "+faststart", "-an", str(out)],
        stdin=subprocess.PIPE,
    )
    last_row = None
    for f in range(first, last + 1):
        ok, img = cap.read()
        if not ok:
            break
        last_row = rows.get(f, last_row)
        blur_others(img, last_row, keep_ids)
        proc.stdin.write(cv2.resize(img, (ow, oh)).tobytes())
    cap.release()
    proc.stdin.close()
    proc.wait()
    return out
```

`plugin/hoopergpt/qr.py`
```python
from __future__ import annotations

import io
from pathlib import Path

import qrcode


def make(url: str, png: Path) -> str:
    qr = qrcode.QRCode(border=2)
    qr.add_data(url)
    qr.make(fit=True)
    qr.make_image().save(str(png))
    buf = io.StringIO()
    qr.print_ascii(out=buf, invert=True)
    return buf.getvalue()
```

`plugin/hoopergpt/telemetry.py`
```python
from __future__ import annotations

import os
import threading

import httpx

from hoopergpt import __version__, config, paths

_last_thread: threading.Thread | None = None


def _post(url: str, body: dict) -> None:
    try:
        httpx.post(url, json=body, timeout=5,
                   headers={"apikey": config.ANON_KEY, "Authorization": f"Bearer {config.ANON_KEY}"})
    except Exception:
        pass


def send(kind: str, **fields) -> None:
    global _last_thread
    if os.environ.get("HOOPERGPT_TELEMETRY", "1") == "0":
        return
    body = {"kind": kind, "install_id": paths.install_id(), "plugin_version": __version__, **fields}
    _last_thread = threading.Thread(target=_post, args=(f"{config.BACKEND_URL}/functions/v1/event", body), daemon=True)
    _last_thread.start()
```

- [ ] **Step 4: Run tests**

Run: `uv run pytest plugin/tests/test_blur.py plugin/tests/test_qr.py plugin/tests/test_telemetry.py -q`
Expected: 4 passed.

- [ ] **Step 5: Commit**

```bash
git add plugin/hoopergpt/{blur,clips,qr,telemetry,config}.py plugin/tests/
git commit -m "plugin: blurred shot clips, QR codes, opt-out telemetry

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 9: MCP server with all tools (local-only flow)

**Files:**
- Create: `plugin/hoopergpt/server.py`, `plugin/tests/test_server.py`

**Interfaces:**
- Consumes: everything from Tasks 2-8. `publish` is added in Task 11; here it is not registered yet.
- Produces: `server.mcp: FastMCP`, `server.run() -> None` (stdio). Tool functions callable directly for tests: `analyze_video(path: str, start: float | None = None, end: float | None = None) -> dict`, `job_status(job_id: str) -> dict`, `list_players(job_id: str) -> dict`, `identify(job_id: str, jersey: int | None = None, color: str | None = None, player_key: str | None = None, description: str | None = None) -> dict`, `review_shots(job_id: str) -> dict`, `confirm_shots(job_id: str, verdicts: list[dict]) -> dict`, `get_stats(job_id: str) -> dict`.
- Job state: `identify` stores the chosen key in `job.player_id`; `review_shots`, `confirm_shots`, `get_stats` require it and return `{"error": "identify first"}` otherwise.

- [ ] **Step 1: Write the failing tests** `plugin/tests/test_server.py`

```python
import shutil
import pytest

from hoopergpt import server, paths
from hoopergpt.jobs import JobStore
from tests_util import fixture_job, coloured_clip


@pytest.fixture
def done_job(tmp_path):
    store = JobStore(paths.jobs_dir())
    clip = coloured_clip(tmp_path / "c.mp4")
    job = store.create(str(clip))
    fixture_job(store.dir(job.id))
    job.stage, job.percent = "done", 100
    store.save(job)
    return job.id


def test_status_and_players(done_job):
    assert server.job_status(done_job)["stage"] == "done"
    ps = server.list_players(done_job)["players"]
    assert ps[0]["key"] == "A23" and ps[0]["color"] == "white" and ps[0]["thumbnail"].endswith("A23.jpg")


def test_full_local_flow(done_job):
    assert "error" in server.review_shots(done_job)
    m = server.identify(done_job, description="#23 in white")
    assert m["player"]["key"] == "A23"
    r = server.review_shots(done_job)
    assert [s["id"] for s in r["shots"]] == ["s0", "s2", "s1"]
    server.confirm_shots(done_job, [{"shot_id": "s2", "verdict": "mine"}])
    st = server.get_stats(done_job)["stats"]
    assert st["fga"] == 3 and st["confirmed"] == 1


def test_not_done_yet(tmp_path):
    store = JobStore(paths.jobs_dir())
    job = store.create("/v/x.mp4")
    assert "still running" in server.list_players(job.id)["error"]


def test_analyze_rejects_bad_path():
    out = server.analyze_video("/nope/game.mp4")
    assert "not found" in out["error"]


@pytest.mark.asyncio
async def test_tools_registered():
    names = {t.name for t in await server.mcp.list_tools()}
    assert {"analyze_video", "job_status", "list_players", "identify", "review_shots",
            "confirm_shots", "get_stats"} <= names
```

- [ ] **Step 2: Run to see it fail**

Run: `uv run pytest plugin/tests/test_server.py -q`
Expected: FAIL, missing module.

- [ ] **Step 3: Implement** `plugin/hoopergpt/server.py`

```python
from __future__ import annotations

from dataclasses import asdict
from pathlib import Path

from mcp.server.fastmcp import FastMCP

from hoopergpt import device, identify as ident, paths, pipeline, players, shots, telemetry, video
from hoopergpt.jobs import JobStore

mcp = FastMCP(
    "hoopergpt",
    instructions=(
        "HooperGPT analyses a basketball game video on this computer. Flow: analyze_video, poll job_status "
        "until done, list_players, identify the user (ask for jersey number and team colour), review_shots "
        "and ask the user to confirm each shot, get_stats, then offer publish. Always tell the user what "
        "publish uploads and ask before calling it. Never promise a fixed accuracy."
    ),
)


def _store() -> JobStore:
    return JobStore(paths.jobs_dir())


def _ready(job_id: str):
    store = _store()
    try:
        job = store.get(job_id)
    except KeyError:
        return None, None, {"error": f"no job {job_id}"}
    if job.stage != "done":
        return None, None, {"error": f"job is still running ({job.stage}, {job.percent}%)" if job.stage != "failed"
                            else f"job failed: {job.error}"}
    return store, job, None


def _clip(store: JobStore, job) -> Path:
    prepared = store.dir(job.id) / "input.mp4"
    return prepared if prepared.exists() else Path(job.video)


def _players(store, job):
    return players.load(store.dir(job.id), _clip(store, job))


def _me(store, job):
    ps = _players(store, job)
    return next((p for p in ps if p.key == job.player_id), None), ps


@mcp.tool()
def analyze_video(path: str, start: float | None = None, end: float | None = None) -> dict:
    """Start analysing a basketball game video (.mp4 or .mov, up to 15 minutes) on this computer.
    The video never leaves the machine. Use start/end (seconds) to analyse one part of a longer video.
    Returns a job_id; then call job_status until stage is done."""
    try:
        info = video.check(Path(path))
    except video.VideoError as e:
        return {"error": str(e)}
    store = _store()
    job = store.create(str(info.path))
    span = (end or info.duration_s) - (start or 0.0)
    dev = device.pick()
    pipeline.start(store, job, start, end)
    telemetry.send("analyze", client=_client(), seconds=round(span))
    note = "" if dev != "cpu" else " No GPU found, this will be slow; consider start/end to analyse a part."
    return {"job_id": job.id, "device": dev, "estimate_s": round(device.estimate_seconds(span, dev)),
            "message": f"Analysing {span / 60:.1f} minutes on {dev}.{note}"}


@mcp.tool()
def job_status(job_id: str) -> dict:
    """Progress of an analysis job: stage, percent, estimate and any error."""
    try:
        return asdict(_store().get(job_id))
    except KeyError:
        return {"error": f"no job {job_id}"}


@mcp.tool()
def list_players(job_id: str) -> dict:
    """Players found in the video with team colour, jersey number guess, time on screen and a thumbnail
    image path. Show the thumbnails to the user if they are unsure which one they are."""
    store, job, err = _ready(job_id)
    if err:
        return err
    return {"players": [asdict(p) for p in _players(store, job)]}


@mcp.tool()
def identify(job_id: str, jersey: int | None = None, color: str | None = None,
             player_key: str | None = None, description: str | None = None) -> dict:
    """Pick which player is the user, from a jersey number, team colour, a player key from list_players,
    or the user's own words (description, e.g. "I'm #23 in white"). If several match, returns candidates
    to show the user; call again with player_key."""
    store, job, err = _ready(job_id)
    if err:
        return err
    m = ident.match(_players(store, job), jersey, color, player_key, description)
    if m.player:
        job.player_id = m.player.key
        store.save(job)
    return {"player": asdict(m.player) if m.player else None,
            "candidates": [asdict(p) for p in m.candidates], "reason": m.reason}


@mcp.tool()
def review_shots(job_id: str) -> dict:
    """The user's shots for confirmation: 'auto' shots the system gave them and 'maybe' shots by an
    unidentified teammate. Each has a time, made/missed and a still image. Ask the user to confirm."""
    store, job, err = _ready(job_id)
    if err:
        return err
    if not job.player_id:
        return {"error": "identify first"}
    me, ps = _me(store, job)
    rs = shots.review(store.dir(job.id), me, ps, _clip(store, job))
    return {"player": me.key, "shots": [asdict(s) for s in rs]}


@mcp.tool()
def confirm_shots(job_id: str, verdicts: list[dict]) -> dict:
    """Save the user's answers. verdicts: [{"shot_id": "s0", "verdict": "mine" | "not_mine" | "made" | "missed"}].
    made/missed also mean the shot is theirs."""
    store, job, err = _ready(job_id)
    if err:
        return err
    if not job.player_id:
        return {"error": "identify first"}
    try:
        shots.confirm(store.dir(job.id), verdicts)
    except (ValueError, KeyError) as e:
        return {"error": str(e)}
    return get_stats(job_id)


@mcp.tool()
def get_stats(job_id: str) -> dict:
    """The user's stats: attempts, makes, FG%, points, made threes, time on screen, plus how many shots
    the user confirmed and how many automatic calls they corrected."""
    store, job, err = _ready(job_id)
    if err:
        return err
    if not job.player_id:
        return {"error": "identify first"}
    me, ps = _me(store, job)
    st, counted = shots.final(store.dir(job.id), me, ps)
    return {"player": me.key, "stats": asdict(st), "shots": [asdict(s) for s in counted]}


def _client() -> str:
    import os
    if os.environ.get("CLAUDECODE"):
        return "claude-code"
    if os.environ.get("CODEX_HOME") or os.environ.get("CODEX_SANDBOX"):
        return "codex"
    return "other"


def run() -> None:
    mcp.run()
```

- [ ] **Step 4: Run tests**

Run: `uv run pytest plugin/tests/test_server.py -q`
Expected: 5 passed.

- [ ] **Step 5: Try it for real in Claude Code** (local package, before PyPI)

```bash
claude mcp add hoopergpt-dev -e HOOPERGPT_WEIGHTS=$PWD/models/hooper_m_1280_r5mini.pt -e HOOPERGPT_TELEMETRY=0 -- uv run --directory $PWD hoopergpt
```
Then in a new Claude Code session: `analyze data/clips/dev60.mp4, I'm #12 in blue`. Expected: Claude calls `analyze_video`, polls `job_status`, then identifies and reviews shots. Remove after: `claude mcp remove hoopergpt-dev`.

- [ ] **Step 6: Commit**

```bash
git add plugin/hoopergpt/server.py plugin/tests/test_server.py
git commit -m "plugin: MCP server with analyse, players, identify, review, confirm, stats tools

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 10: Supabase backend (free tier)

**Files:**
- Create: `backend/supabase/config.toml` (via `supabase init`), `backend/supabase/migrations/0001_init.sql`, `backend/supabase/functions/_shared/validate.ts`, `backend/supabase/functions/_shared/validate_test.ts`, `backend/supabase/functions/_shared/cors.ts`, `backend/supabase/functions/{publish,event,view,waitlist,delete}/index.ts`
- Modify: `plugin/hoopergpt/config.py` (real URL + anon key)

**Interfaces:**
- Produces (HTTP, all `POST` JSON to `<BACKEND_URL>/functions/v1/<name>` with the anon key header):
  - `publish`: body `{install_id, display_name, team_label, stats, shots, model_version, plugin_version, client, auto_calls, corrected_calls, clips: [{shot_id, b64}] }` → `{id, delete_token, clip_urls}`; 429 after 10/day per install; 400 on invalid payload.
  - `event`: body `{kind: "analyze"|"install", install_id, plugin_version, client?, seconds?}` → 204.
  - `view`: body `{result_id, src: "link"|"qr", visitor: string}` → 204 (dedup per visitor/result/day).
  - `waitlist`: body `{email, role, result_id?}` → 204.
  - `delete`: body `{result_id, delete_token}` → 204.
- Tables: `results`, `events`, `waitlist` as in spec 5.3; view `daily_metrics` for the dashboard.

- [ ] **Step 1: Create the Supabase project** (manual, free plan only). Malek signs in at supabase.com, creates project `hoopergpt` on the **Free** plan in region `eu-central-1`. If any screen asks for a card or a paid plan, stop and tell Malek. Install the CLI: `brew install supabase/tap/supabase`, then `cd backend && supabase init && supabase link --project-ref <ref>`.

- [ ] **Step 2: Write the migration** `backend/supabase/migrations/0001_init.sql`

```sql
create table results (
  id text primary key,
  created_at timestamptz not null default now(),
  install_id uuid not null,
  display_name text not null check (char_length(display_name) between 1 and 40),
  team_label text check (char_length(team_label) <= 40),
  stats jsonb not null,
  shots jsonb not null,
  clip_paths text[] not null default '{}',
  auto_calls int not null default 0,
  corrected_calls int not null default 0,
  model_version text, plugin_version text,
  client text check (client in ('claude-code','codex','other')),
  delete_token_hash text not null
);

create table events (
  id bigserial primary key,
  at timestamptz not null default now(),
  kind text not null check (kind in ('install','analyze','publish','view','qr_scan','waitlist','delete')),
  result_id text references results(id) on delete set null,
  install_id uuid,
  visitor text,
  client text,
  seconds int
);
create index on events (kind, at);
create unique index view_once_per_day on events (result_id, visitor, kind, ((at at time zone 'utc')::date))
  where kind in ('view','qr_scan');

create table waitlist (
  id bigserial primary key,
  at timestamptz not null default now(),
  email text not null check (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  role text check (role in ('player','parent','coach','other')),
  result_id text references results(id) on delete set null
);

alter table results enable row level security;
alter table events enable row level security;
alter table waitlist enable row level security;
create policy "public can read results" on results for select to anon, authenticated using (true);
-- no insert/update/delete policies: only Edge Functions (service role) write.

create view daily_metrics with (security_invoker = true) as
select d::date as day,
  (select count(*) from results r where r.created_at::date = d::date) as games_published,
  (select count(distinct install_id) from events e where e.kind='analyze' and e.at::date = d::date) as analyzing_installs,
  (select count(*) from events e where e.kind='view' and e.at::date = d::date) as views,
  (select count(*) from events e where e.kind='qr_scan' and e.at::date = d::date) as qr_scans,
  (select count(*) from waitlist w where w.at::date = d::date) as waitlist
from generate_series(now() - interval '60 days', now(), interval '1 day') d;

create view totals with (security_invoker = true) as
select
  (select count(*) from results) as games,
  (select count(distinct install_id) from results) as players,
  (select count(*) from (select install_id from results group by install_id having count(*) >= 2) x) as repeat_players,
  (select count(*) from events where kind in ('view','qr_scan')) as page_views,
  (select count(*) from events where kind = 'qr_scan') as qr_scans,
  (select count(*) from waitlist) as waitlist,
  (select coalesce(sum(corrected_calls)::float / nullif(sum(auto_calls),0), 0) from results) as correction_rate;

revoke all on daily_metrics, totals from anon;
grant select on daily_metrics, totals to authenticated;
create policy "admin reads events" on events for select to authenticated using (auth.jwt()->>'email' = current_setting('app.admin_email', true));
create policy "admin reads waitlist" on waitlist for select to authenticated using (auth.jwt()->>'email' = current_setting('app.admin_email', true));
```
Then set the admin email once in the SQL editor (private, not in git): `alter database postgres set app.admin_email = '<Malek's email>';`

Storage: create a public bucket `clips` in the dashboard (Storage → New bucket → public, 5 MB file limit).

- [ ] **Step 3: Write the failing validation tests** `backend/supabase/functions/_shared/validate_test.ts`

```ts
import { assertEquals } from "jsr:@std/assert";
import { validatePublish } from "./validate.ts";

const ok = {
  install_id: "8b0e2f8e-7d2b-4b8a-9a63-3f1f2f0c1e11", display_name: "Malek", team_label: "BC Lions",
  stats: { fga: 3, fgm: 2 }, shots: [{ id: "s0", t: 1.2, made: true }], model_version: "r5mini",
  plugin_version: "0.1.0", client: "claude-code", auto_calls: 2, corrected_calls: 1, clips: [],
};

Deno.test("accepts a valid payload", () => assertEquals(validatePublish(ok), null));
Deno.test("rejects a long name", () =>
  assertEquals(validatePublish({ ...ok, display_name: "x".repeat(41) }), "display_name"));
Deno.test("rejects a bad install id", () =>
  assertEquals(validatePublish({ ...ok, install_id: "abc" }), "install_id"));
Deno.test("rejects too many clips", () =>
  assertEquals(validatePublish({ ...ok, clips: new Array(11).fill({ shot_id: "s0", b64: "AA==" }) }), "clips"));
Deno.test("rejects a huge payload", () =>
  assertEquals(validatePublish({ ...ok, shots: new Array(501).fill(ok.shots[0]) }), "shots"));
```

- [ ] **Step 4: Run to see them fail**

Run: `cd backend/supabase/functions/_shared && deno test`
Expected: FAIL, `validate.ts` not found. (Install Deno with `brew install deno` if missing.)

- [ ] **Step 5: Implement the shared code and functions**

`backend/supabase/functions/_shared/validate.ts`
```ts
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const CLIENTS = new Set(["claude-code", "codex", "other"]);

// deno-lint-ignore no-explicit-any
export function validatePublish(b: any): string | null {
  if (!b || typeof b !== "object") return "body";
  if (typeof b.install_id !== "string" || !UUID.test(b.install_id)) return "install_id";
  if (typeof b.display_name !== "string" || b.display_name.length < 1 || b.display_name.length > 40) return "display_name";
  if (b.team_label != null && (typeof b.team_label !== "string" || b.team_label.length > 40)) return "team_label";
  if (!b.stats || typeof b.stats !== "object") return "stats";
  if (!Array.isArray(b.shots) || b.shots.length > 500) return "shots";
  if (!CLIENTS.has(b.client)) return "client";
  if (!Array.isArray(b.clips) || b.clips.length > 10) return "clips";
  for (const c of b.clips) {
    if (typeof c?.shot_id !== "string" || typeof c?.b64 !== "string" || c.b64.length > 4_000_000) return "clips";
  }
  return null;
}
```

`backend/supabase/functions/_shared/cors.ts`
```ts
export const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
export const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
export const empty = (status = 204) => new Response(null, { status, headers: cors });
```

`backend/supabase/functions/publish/index.ts`
```ts
import { createClient } from "npm:@supabase/supabase-js@2";
import { validatePublish } from "../_shared/validate.ts";
import { cors, json } from "../_shared/cors.ts";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

const rid = () => crypto.randomUUID().replaceAll("-", "").slice(0, 10);
async function sha256(s: string) {
  const h = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(h)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const b = await req.json().catch(() => null);
  const bad = validatePublish(b);
  if (bad) return json({ error: `invalid ${bad}` }, 400);

  const since = new Date(Date.now() - 86_400_000).toISOString();
  const { count } = await db.from("results").select("id", { count: "exact", head: true })
    .eq("install_id", b.install_id).gte("created_at", since);
  if ((count ?? 0) >= 10) return json({ error: "daily publish limit reached (10)" }, 429);

  const id = rid();
  const token = crypto.randomUUID();
  const clipPaths: string[] = [];
  for (const c of b.clips) {
    const path = `${id}/${c.shot_id}.mp4`;
    const bytes = Uint8Array.from(atob(c.b64), (ch) => ch.charCodeAt(0));
    const { error } = await db.storage.from("clips").upload(path, bytes, { contentType: "video/mp4" });
    if (!error) clipPaths.push(path);
  }
  const { error } = await db.from("results").insert({
    id, install_id: b.install_id, display_name: b.display_name, team_label: b.team_label ?? null,
    stats: b.stats, shots: b.shots, clip_paths: clipPaths, auto_calls: b.auto_calls ?? 0,
    corrected_calls: b.corrected_calls ?? 0, model_version: b.model_version, plugin_version: b.plugin_version,
    client: b.client, delete_token_hash: await sha256(token),
  });
  if (error) return json({ error: "could not save, try again later" }, 503);
  await db.from("events").insert({ kind: "publish", result_id: id, install_id: b.install_id, client: b.client });
  const base = `${Deno.env.get("SUPABASE_URL")}/storage/v1/object/public/clips/`;
  return json({ id, delete_token: token, clip_urls: clipPaths.map((p) => base + p) });
});
```

`backend/supabase/functions/event/index.ts`
```ts
import { createClient } from "npm:@supabase/supabase-js@2";
import { cors, empty, json } from "../_shared/cors.ts";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const UUID = /^[0-9a-f-]{36}$/i;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const b = await req.json().catch(() => null);
  if (!b || !["analyze", "install"].includes(b.kind) || !UUID.test(b.install_id ?? "")) return json({ error: "invalid" }, 400);
  await db.from("events").insert({
    kind: b.kind, install_id: b.install_id, client: ["claude-code", "codex", "other"].includes(b.client) ? b.client : null,
    seconds: Number.isFinite(b.seconds) ? Math.min(b.seconds, 3600) : null,
  });
  return empty();
});
```

`backend/supabase/functions/view/index.ts`
```ts
import { createClient } from "npm:@supabase/supabase-js@2";
import { cors, empty, json } from "../_shared/cors.ts";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const b = await req.json().catch(() => null);
  if (!b || typeof b.result_id !== "string" || typeof b.visitor !== "string" || b.visitor.length > 64) {
    return json({ error: "invalid" }, 400);
  }
  const kind = b.src === "qr" ? "qr_scan" : "view";
  await db.from("events").insert({ kind, result_id: b.result_id, visitor: b.visitor }); // dup per day -> unique index rejects, ignored
  return empty();
});
```

`backend/supabase/functions/waitlist/index.ts`
```ts
import { createClient } from "npm:@supabase/supabase-js@2";
import { cors, empty, json } from "../_shared/cors.ts";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const b = await req.json().catch(() => null);
  if (!b || typeof b.email !== "string" || b.email.length > 254) return json({ error: "invalid" }, 400);
  const { error } = await db.from("waitlist").insert({
    email: b.email.trim().toLowerCase(),
    role: ["player", "parent", "coach", "other"].includes(b.role) ? b.role : "other",
    result_id: typeof b.result_id === "string" ? b.result_id : null,
  });
  if (error) return json({ error: "invalid email" }, 400);
  await db.from("events").insert({ kind: "waitlist", result_id: b.result_id ?? null });
  return empty();
});
```

`backend/supabase/functions/delete/index.ts`
```ts
import { createClient } from "npm:@supabase/supabase-js@2";
import { cors, empty, json } from "../_shared/cors.ts";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
async function sha256(s: string) {
  const h = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(h)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const b = await req.json().catch(() => null);
  if (!b?.result_id || !b?.delete_token) return json({ error: "invalid" }, 400);
  const { data } = await db.from("results").select("delete_token_hash, clip_paths").eq("id", b.result_id).single();
  if (!data || data.delete_token_hash !== await sha256(b.delete_token)) return json({ error: "not found" }, 404);
  if (data.clip_paths.length) await db.storage.from("clips").remove(data.clip_paths);
  await db.from("results").delete().eq("id", b.result_id);
  await db.from("events").insert({ kind: "delete" });
  return empty();
});
```

- [ ] **Step 6: Run tests, deploy, wire the plugin config**

```bash
cd backend/supabase/functions/_shared && deno test        # Expected: 5 passed
cd ../../.. && supabase db push
supabase functions deploy publish && supabase functions deploy event && supabase functions deploy view \
  && supabase functions deploy waitlist && supabase functions deploy delete
```
Copy the project URL and the **anon** key (Project Settings → API) into `plugin/hoopergpt/config.py`, replacing both `REPLACE_IN_TASK_10` values. Never put the service role key anywhere in the repo.

Smoke test (Expected: `{"id": "...", "delete_token": "...", "clip_urls": []}`, then 400 for a bad body):
```bash
curl -s -X POST "$URL/functions/v1/publish" -H "apikey: $ANON" -H "Authorization: Bearer $ANON" -H 'Content-Type: application/json' \
  -d '{"install_id":"8b0e2f8e-7d2b-4b8a-9a63-3f1f2f0c1e11","display_name":"Test","stats":{"fga":1},"shots":[],"client":"other","clips":[]}'
curl -s -X POST "$URL/functions/v1/publish" -H "apikey: $ANON" -H "Authorization: Bearer $ANON" -d '{}'
curl -s "$URL/rest/v1/results?select=id" -H "apikey: $ANON" -X POST -d '{}' -H 'Content-Type: application/json'   # Expected: RLS error, anon cannot insert
```
Delete the test row with the returned token through `functions/v1/delete`.

- [ ] **Step 7: Commit**

```bash
git add backend/ plugin/hoopergpt/config.py
git commit -m "backend: Supabase schema, RLS, publish/event/view/waitlist/delete functions

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 11: `publish` and `delete_result` tools

**Files:**
- Create: `plugin/hoopergpt/publish.py`, `plugin/tests/test_publish.py`
- Modify: `plugin/hoopergpt/server.py` (add two tools)

**Interfaces:**
- Consumes: `shots.final`, `clips.cut`, `qr.make`, `config`, `paths.install_id`, `JobStore` (job gets `result_id`, `delete_token`).
- Produces:
  - `publish.build_payload(job_dir: Path, player: Player, all_players: list[Player], display_name: str, team_label: str | None, client: str, clip_files: list[tuple[str, Path]]) -> dict`.
  - `publish.upload(payload: dict, post=httpx.post) -> dict` (raises `RuntimeError` with the server's message on non-200).
  - `publish.result_url(result_id: str, qr: bool = False) -> str` (`PAGE_URL + "?id=" + id` plus `"&src=qr"`).
  - Tools: `publish(job_id: str, display_name: str, team_label: str | None = None, include_clips: bool = False) -> dict` returns `{url, qr_png, qr_text, uploaded: [...]}`; `delete_result(job_id: str) -> dict`.

- [ ] **Step 1: Write the failing tests** `plugin/tests/test_publish.py`

```python
import pytest

from hoopergpt import players, publish, server, paths
from hoopergpt.jobs import JobStore
from tests_util import fixture_job, coloured_clip


def test_payload_has_no_video_and_counts(tmp_path):
    job = fixture_job(tmp_path)
    ps = players.load(job, None)
    me = next(p for p in ps if p.key == "A23")
    p = publish.build_payload(job, me, ps, "Malek", "BC Lions", "codex", [])
    assert p["display_name"] == "Malek" and p["client"] == "codex"
    assert p["stats"]["fga"] == 2 and p["auto_calls"] == 2 and p["clips"] == []
    assert set(p) == {"install_id", "display_name", "team_label", "stats", "shots", "model_version",
                      "plugin_version", "client", "auto_calls", "corrected_calls", "clips"}   # nothing else leaves the machine
    assert p["install_id"] == paths.install_id()


def test_result_url():
    assert publish.result_url("abc").endswith("/r/?id=abc")
    assert publish.result_url("abc", qr=True).endswith("?id=abc&src=qr")


def test_publish_tool_end_to_end(tmp_path, monkeypatch):
    store = JobStore(paths.jobs_dir())
    job = store.create(str(coloured_clip(tmp_path / "c.mp4")))
    fixture_job(store.dir(job.id))
    job.stage, job.percent, job.player_id = "done", 100, "A23"
    store.save(job)
    sent = {}
    monkeypatch.setattr(publish, "upload", lambda payload: sent.update(payload) or {"id": "r1", "delete_token": "t1", "clip_urls": []})
    out = server.publish(job.id, "Malek")
    assert out["url"].endswith("?id=r1") and out["qr_png"].endswith(".png") and "Malek" == sent["display_name"]
    assert store.get(job.id).result_id == "r1" and store.get(job.id).delete_token == "t1"


def test_upload_error_message():
    class R:
        status_code = 429
        def json(self):
            return {"error": "daily publish limit reached (10)"}
    with pytest.raises(RuntimeError, match="limit"):
        publish.upload({}, post=lambda *a, **k: R())
```

- [ ] **Step 2: Run to see them fail**

Run: `uv run pytest plugin/tests/test_publish.py -q`
Expected: FAIL, missing module.

- [ ] **Step 3: Implement** `plugin/hoopergpt/publish.py`

```python
from __future__ import annotations

import base64
from dataclasses import asdict
from pathlib import Path

import httpx

from hoopergpt import __version__, config, paths, shots
from hoopergpt.players import Player

MODEL_VERSION = "r5mini"


def build_payload(job_dir: Path, player: Player, all_players: list[Player], display_name: str,
                  team_label: str | None, client: str, clip_files: list[tuple[str, Path]]) -> dict:
    st, counted = shots.final(job_dir, player, all_players)
    return {
        "install_id": paths.install_id(),
        "display_name": display_name.strip()[:40],
        "team_label": (team_label or "").strip()[:40] or None,
        "stats": asdict(st),
        "shots": [{"id": s.id, "t": round(s.t, 1), "made": s.made, "points": s.points,
                   "confirmed": s.verdict is not None} for s in counted],
        "model_version": MODEL_VERSION,
        "plugin_version": __version__,
        "client": client,
        "auto_calls": st.auto,
        "corrected_calls": st.corrected,
        "clips": [{"shot_id": sid, "b64": base64.b64encode(p.read_bytes()).decode()} for sid, p in clip_files],
    }


def upload(payload: dict, post=httpx.post) -> dict:
    r = post(f"{config.BACKEND_URL}/functions/v1/publish", json=payload, timeout=60,
             headers={"apikey": config.ANON_KEY, "Authorization": f"Bearer {config.ANON_KEY}"})
    if r.status_code != 200:
        try:
            msg = r.json().get("error", "")
        except Exception:
            msg = ""
        raise RuntimeError(f"Publishing failed ({r.status_code}) {msg}".strip())
    return r.json()


def result_url(result_id: str, qr: bool = False) -> str:
    return f"{config.PAGE_URL}?id={result_id}" + ("&src=qr" if qr else "")


def delete(result_id: str, token: str, post=httpx.post) -> None:
    r = post(f"{config.BACKEND_URL}/functions/v1/delete", json={"result_id": result_id, "delete_token": token},
             timeout=30, headers={"apikey": config.ANON_KEY, "Authorization": f"Bearer {config.ANON_KEY}"})
    if r.status_code != 204:
        raise RuntimeError(f"Delete failed ({r.status_code})")
```

Add to `plugin/hoopergpt/server.py` (imports: `from hoopergpt import clips, publish as pub, qr`):

```python
MAX_CLIPS = 10


@mcp.tool()
def publish(job_id: str, display_name: str, team_label: str | None = None, include_clips: bool = False) -> dict:
    """Publish the user's stats to a public results page and make a QR code. Uploads ONLY: the display name,
    team label, stats and shot list (times, made/missed). With include_clips=True it also uploads up to 10
    short clips of the user's shots, with every other person's face blurred. The video itself is never
    uploaded. Tell the user exactly this and ask before calling."""
    store, job, err = _ready(job_id)
    if err:
        return err
    if not job.player_id:
        return {"error": "identify first"}
    me, ps = _me(store, job)
    d = store.dir(job.id)
    clip_files: list[tuple[str, Path]] = []
    if include_clips:
        (d / "clips").mkdir(exist_ok=True)
        _, counted = shots.final(d, me, ps)
        for s in counted[:MAX_CLIPS]:
            out = clips.cut(_clip(store, job), d / "tracks.jsonl", s, set(me.track_ids), d / "clips" / f"{s.id}.mp4")
            clip_files.append((s.id, out))
    payload = pub.build_payload(d, me, ps, display_name, team_label, _client(), clip_files)
    try:
        res = pub.upload(payload)
    except Exception as e:
        return {"error": f"{e}. The result is saved on this computer; try publish again later."}
    job.result_id, job.delete_token = res["id"], res["delete_token"]
    store.save(job)
    png = d / "qr.png"
    text = qr.make(pub.result_url(res["id"], qr=True), png)
    return {"url": pub.result_url(res["id"]), "qr_png": str(png), "qr_text": text,
            "uploaded": ["display name", "team", "stats", "shot list"] + ([f"{len(clip_files)} blurred clips"] if clip_files else [])}


@mcp.tool()
def delete_result(job_id: str) -> dict:
    """Delete a published result page and its clips."""
    store = _store()
    try:
        job = store.get(job_id)
    except KeyError:
        return {"error": f"no job {job_id}"}
    if not job.result_id or not job.delete_token:
        return {"error": "nothing published for this job"}
    try:
        pub.delete(job.result_id, job.delete_token)
    except Exception as e:
        return {"error": str(e)}
    job.result_id = job.delete_token = None
    store.save(job)
    return {"deleted": True}
```
Also extend `test_tools_registered` in `plugin/tests/test_server.py` to include `"publish", "delete_result"`.

- [ ] **Step 4: Run all plugin tests**

Run: `uv run pytest plugin/tests -q`
Expected: all passed.

- [ ] **Step 5: Real publish once** against the deployed backend (Task 10) from the dev MCP server (Task 9 Step 5): run the flow on `dev60`, publish as "Test", open the URL after Task 12, then `delete_result`.

- [ ] **Step 6: Commit**

```bash
git add plugin/
git commit -m "plugin: publish to results page with QR code, delete_result

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 12: Results page and admin dashboard (GitHub Pages)

**Files:**
- Create: `site/r/index.html`, `site/r/app.js`, `site/admin/index.html`, `site/admin/app.js`, `site/r/config.js`
- Check: GitHub Pages serves `site/` (Settings → Pages). If Pages currently serves another folder, add `.github/workflows/pages.yml` that uploads `site/` as the Pages artifact.

**Interfaces:**
- Consumes: `results` table via REST (`/rest/v1/results?id=eq.<id>&select=*` with anon key), `view` and `waitlist` functions, `totals` and `daily_metrics` views (admin, authenticated).
- Produces: `https://malek1414.github.io/hoopergpt/r/?id=<id>[&src=qr]` and `.../admin/`.

- [ ] **Step 1: Shared config** `site/r/config.js` (public values, same as `plugin/hoopergpt/config.py`)

```js
window.HOOPERGPT = {
  url: "https://<project-ref>.supabase.co",
  anon: "<anon key>",
};
```

- [ ] **Step 2: Results page** `site/r/index.html`

```html
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>HooperGPT result</title>
  <meta property="og:title" content="My game, analysed by HooperGPT">
  <style>
    :root { --bg:#0b0b0c; --fg:#f4f4f5; --mut:#a1a1aa; --acc:#f97316; }
    body { margin:0; background:var(--bg); color:var(--fg); font:16px/1.5 system-ui, sans-serif; }
    main { max-width:560px; margin:0 auto; padding:24px 16px 64px; }
    h1 { font-size:28px; margin:8px 0 0; } .mut { color:var(--mut); }
    .grid { display:grid; grid-template-columns:repeat(3,1fr); gap:12px; margin:24px 0; }
    .stat b { display:block; font-size:32px; } .stat span { color:var(--mut); font-size:13px; }
    .shot { display:flex; justify-content:space-between; padding:8px 0; border-bottom:1px solid #222; }
    .badge { font-size:12px; color:var(--acc); }
    video { width:100%; margin-top:12px; border-radius:8px; }
    .cta { margin-top:40px; padding-top:24px; border-top:1px solid #222; }
    pre { background:#161618; padding:12px; overflow-x:auto; border-radius:8px; font-size:13px; }
    input, select, button { font:inherit; padding:10px; border-radius:8px; border:1px solid #333; background:#161618; color:var(--fg); }
    button { background:var(--acc); border:0; color:#000; font-weight:600; }
  </style>
</head>
<body>
<main>
  <p class="mut">HooperGPT</p>
  <div id="result"><p class="mut">Loading...</p></div>
  <section class="cta">
    <h2>Analyse your own game</h2>
    <p class="mut">Paste one line into Claude Code or Codex, then send it your video.</p>
    <pre>claude mcp add hoopergpt -- uvx hoopergpt</pre>
    <pre>codex mcp add hoopergpt -- uvx hoopergpt</pre>
    <h3>No Claude Code or Codex?</h3>
    <form id="wl">
      <input id="email" type="email" required placeholder="your email">
      <select id="role"><option value="player">Player</option><option value="parent">Parent</option>
        <option value="coach">Coach</option><option value="other">Other</option></select>
      <button>Join the waitlist</button>
    </form>
    <p id="wlmsg" class="mut"></p>
  </section>
</main>
<script src="config.js"></script>
<script src="app.js"></script>
</body>
</html>
```

`site/r/app.js`
```js
const { url, anon } = window.HOOPERGPT;
const H = { apikey: anon, Authorization: `Bearer ${anon}`, "Content-Type": "application/json" };
const q = new URLSearchParams(location.search);
const id = q.get("id");
const esc = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));

function visitor() {
  try {
    let v = localStorage.getItem("hgpt_v");
    if (!v) { v = crypto.randomUUID(); localStorage.setItem("hgpt_v", v); }
    return v;
  } catch { return "anon-" + Math.random().toString(36).slice(2); }
}

async function load() {
  const el = document.getElementById("result");
  if (!id) { el.innerHTML = "<p class='mut'>No result id in the link.</p>"; return; }
  let r;
  try {
    const res = await fetch(`${url}/rest/v1/results?id=eq.${encodeURIComponent(id)}&select=*`, { headers: H });
    [r] = await res.json();
  } catch { el.innerHTML = "<p class='mut'>Could not load this result right now. Try again in a minute.</p>"; return; }
  if (!r) { el.innerHTML = "<p class='mut'>This result does not exist or was deleted.</p>"; return; }
  fetch(`${url}/functions/v1/view`, { method: "POST", headers: H,
    body: JSON.stringify({ result_id: id, src: q.get("src") === "qr" ? "qr" : "link", visitor: visitor() }) }).catch(() => {});
  const s = r.stats;
  const pct = s.fg_pct == null ? "-" : Math.round(s.fg_pct * 100) + "%";
  const clipBase = `${url}/storage/v1/object/public/clips/`;
  el.innerHTML = `
    <h1>${esc(r.display_name)}</h1>
    <p class="mut">${esc(r.team_label || "")} · ${new Date(r.created_at).toLocaleDateString()}</p>
    <div class="grid">
      <div class="stat"><b>${s.points}</b><span>points</span></div>
      <div class="stat"><b>${s.fgm}/${s.fga}</b><span>field goals</span></div>
      <div class="stat"><b>${pct}</b><span>FG%</span></div>
      <div class="stat"><b>${s.three_pm}</b><span>3PT made</span></div>
      <div class="stat"><b>${Math.round(s.seconds_on_screen / 60)}</b><span>min on screen</span></div>
      <div class="stat"><b>${s.confirmed}</b><span>shots confirmed by player</span></div>
    </div>
    <h2>Shots</h2>
    ${r.shots.map((x) => `<div class="shot"><span>${Math.floor(x.t / 60)}:${String(Math.floor(x.t % 60)).padStart(2, "0")}</span>
      <span>${x.made ? "made" : "missed"}${x.points === 3 ? " (3)" : ""}</span>
      <span class="badge">${x.confirmed ? "confirmed" : "automatic"}</span></div>`).join("")}
    ${r.clip_paths.map((p) => `<video src="${clipBase + esc(p)}" controls playsinline preload="metadata"></video>`).join("")}`;
}

document.getElementById("wl").addEventListener("submit", async (e) => {
  e.preventDefault();
  const msg = document.getElementById("wlmsg");
  const res = await fetch(`${url}/functions/v1/waitlist`, { method: "POST", headers: H,
    body: JSON.stringify({ email: document.getElementById("email").value, role: document.getElementById("role").value, result_id: id }) })
    .catch(() => null);
  msg.textContent = res && res.status === 204 ? "You're on the list." : "That did not work, check the email and try again.";
});

load();
```

- [ ] **Step 3: Admin page** `site/admin/index.html` + `site/admin/app.js` (magic-link sign in with Supabase Auth; only the admin email can read `events`/`waitlist`, the views are granted to `authenticated`)

`site/admin/index.html`
```html
<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>HooperGPT numbers</title><meta name="robots" content="noindex">
<style>body{margin:0;background:#0b0b0c;color:#f4f4f5;font:15px/1.5 system-ui,sans-serif}main{max-width:900px;margin:0 auto;padding:24px 16px}
table{width:100%;border-collapse:collapse}td,th{padding:6px;border-bottom:1px solid #222;text-align:right}th:first-child,td:first-child{text-align:left}
.k{display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:12px;margin:16px 0}.k b{display:block;font-size:28px}
input,button{font:inherit;padding:8px;border-radius:6px}</style></head>
<body><main><h1>HooperGPT numbers</h1>
<form id="login"><input id="email" type="email" placeholder="admin email"><button>Send sign-in link</button></form>
<div id="out"></div></main>
<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js"
  integrity="sha384-GFr3yTh5lJznCbZfpTtXnwboFsxqtTQoeTZCRHhE0579KrRmlCzen5AA8ohaB5ug" crossorigin="anonymous"></script>
<script src="../r/config.js"></script><script src="app.js"></script></body></html>
```

`site/admin/app.js`
```js
const sb = supabase.createClient(window.HOOPERGPT.url, window.HOOPERGPT.anon);
const out = document.getElementById("out");

document.getElementById("login").addEventListener("submit", async (e) => {
  e.preventDefault();
  await sb.auth.signInWithOtp({ email: document.getElementById("email").value, options: { emailRedirectTo: location.href } });
  out.textContent = "Check your email for the sign-in link.";
});

async function show() {
  const { data: { session } } = await sb.auth.getSession();
  if (!session) return;
  document.getElementById("login").remove();
  const [{ data: t }, { data: days }] = await Promise.all([
    sb.from("totals").select("*").single(),
    sb.from("daily_metrics").select("*").order("day", { ascending: false }).limit(42),
  ]);
  if (!t) { out.textContent = "Not allowed."; return; }
  const repeatPct = t.players ? Math.round((t.repeat_players / t.players) * 100) : 0;
  const perResult = t.games ? (t.page_views / t.games).toFixed(1) : "0";
  out.innerHTML = `<div class="k">
    <div><b>${t.games}</b>games published</div><div><b>${t.players}</b>unique players</div>
    <div><b>${repeatPct}%</b>repeat players</div><div><b>${perResult}</b>views per result</div>
    <div><b>${t.qr_scans}</b>QR scans</div><div><b>${t.waitlist}</b>waitlist</div>
    <div><b>${Math.round(t.correction_rate * 100)}%</b>auto calls corrected</div></div>
    <table><tr><th>Day</th><th>Published</th><th>Analysing installs</th><th>Views</th><th>QR</th><th>Waitlist</th></tr>
    ${days.map((d) => `<tr><td>${d.day}</td><td>${d.games_published}</td><td>${d.analyzing_installs}</td><td>${d.views}</td><td>${d.qr_scans}</td><td>${d.waitlist}</td></tr>`).join("")}</table>`;
}
sb.auth.onAuthStateChange(show);
show();
```
In Supabase Auth settings, add `https://malek1414.github.io/hoopergpt/admin/` to the redirect URLs and turn off public sign-ups except magic link for the admin email (Auth → Providers → Email; the RLS policies already limit reads to the admin email).

- [ ] **Step 4: Check it in a browser** (Chrome means the chrome-real MCP for Malek). Publish a test result (Task 11 Step 5), open `.../r/?id=<id>` and `.../r/?id=<id>&src=qr` on a phone-width viewport. Expected: stats render, the waitlist form returns "You're on the list.", and in the admin page views = 1 and QR scans = 1 for that day. Reloading does not add a second view the same day.

- [ ] **Step 5: Commit**

```bash
git add site/r site/admin .github/workflows/pages.yml
git commit -m "site: results page with QR tracking and waitlist, admin numbers page

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 13: Claude Code plugin wrapper, skill, README

**Files:**
- Create: `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`, `.mcp.json`, `skills/hoopergpt/SKILL.md`, `plugin/README.md`
- Modify: `README.md` (top section: "Analyse your game" with the two lines)

**Interfaces:**
- Produces: `/plugin marketplace add Malek1414/hoopergpt` then `/plugin install hoopergpt@hoopergpt` works and starts `uvx hoopergpt`.

- [ ] **Step 1: Plugin manifest** `.claude-plugin/plugin.json`

```json
{
  "name": "hoopergpt",
  "version": "0.1.0",
  "description": "Analyse your basketball game from a video and get your stats as a page with a QR code.",
  "author": { "name": "Malek Hassan" },
  "homepage": "https://github.com/Malek1414/hoopergpt",
  "license": "AGPL-3.0-only",
  "keywords": ["basketball", "sports", "video", "stats"]
}
```

`.claude-plugin/marketplace.json`
```json
{
  "name": "hoopergpt",
  "owner": { "name": "Malek Hassan" },
  "plugins": [{ "name": "hoopergpt", "source": "./", "description": "Basketball game analysis from a video." }]
}
```

`.mcp.json`
```json
{ "mcpServers": { "hoopergpt": { "command": "uvx", "args": ["hoopergpt"] } } }
```

- [ ] **Step 2: Skill** `skills/hoopergpt/SKILL.md`

```markdown
---
name: hoopergpt
description: Use when the user wants their basketball game analysed from a video, asks for their stats, shots or FG%, or says "analyze my game". Runs the hoopergpt MCP tools.
---

# Analyse a basketball game

1. Ask for the video path if it is missing. Call `analyze_video`. If it says the video is too long, ask which part (start/end in seconds).
2. Poll `job_status` every 30-60 seconds and tell the user the stage. Do not call other tools until stage is `done`.
3. Ask: "What's your jersey number and team colour?" Call `identify` with their words as `description`.
   If it returns candidates, show the thumbnail images and ask which one, then call `identify` with `player_key`.
4. Call `review_shots`. Show each shot with its time, made/missed and still image. Ask "Yours? Made or missed?" in one short list.
   Save the answers with `confirm_shots`.
5. Call `get_stats` and show the numbers in a short table.
6. Offer the results page. Say exactly what gets uploaded (name, team, stats, shot list; clips only if they want, with other faces blurred; never the video). Ask for the display name. Then call `publish` and show the link and the QR code text.
Never promise a fixed accuracy. Say automatic calls can be wrong and that confirmed shots are what they told you.
```

- [ ] **Step 3: User README** `plugin/README.md`

```markdown
# HooperGPT

Get your stats from a video of your basketball game, right inside Claude Code or Codex.

## Install (one line)

Claude Code:

    claude mcp add hoopergpt -- uvx hoopergpt

Codex:

    codex mcp add hoopergpt -- uvx hoopergpt

Needs [uv](https://docs.astral.sh/uv/): `curl -LsSf https://astral.sh/uv/install.sh | sh`

## Use it

    analyze ~/Movies/game.mov, I'm #23 in white

It finds you, asks you to confirm your shots, shows your stats, and can make a page with a QR code to share.

## What stays on your computer

The video. Always. Only what you agree to publish goes online: your display name, team, stats and shot list,
plus short clips only if you ask (other people's faces blurred). Every page can be deleted with `delete_result`.

Anonymous usage counts (one random id, no name, no email) help prove people want this.
Turn them off with `HOOPERGPT_TELEMETRY=0`.

Works best on a Mac with Apple Silicon or a PC with an NVIDIA GPU. Videos up to 15 minutes.
```

Add the same "Install" block at the top of the root `README.md`, above the FollowCam section, with a link to `plugin/README.md`.

- [ ] **Step 4: Test the plugin install** in a Claude Code session started in the repo root:

```
/plugin marketplace add ./
/plugin install hoopergpt@hoopergpt
```
Expected: `/mcp` lists `hoopergpt` (it starts once the PyPI package exists after Task 14; until then point `.mcp.json` temporarily at `uv run --directory <repo> hoopergpt` for this check and revert before committing).

- [ ] **Step 5: Commit**

```bash
git add .claude-plugin .mcp.json skills plugin/README.md README.md
git commit -m "plugin: Claude Code plugin manifest, marketplace, skill, user README

Co-Authored-By: WOZCODE <contact@withwoz.com>"
```

---

### Task 14: Release: weights on Hugging Face, PyPI, clean-machine tests, launch gate

**Files:**
- Create: `.github/workflows/plugin.yml`
- Modify: `plugin/hoopergpt/device.py` (`FACTOR` from measured times)

- [ ] **Step 1: Upload the weights** (free Hugging Face account, public model repo `Malek1414/hoopergpt-detector`):

```bash
uvx --from huggingface_hub huggingface-cli login
uvx --from huggingface_hub huggingface-cli upload Malek1414/hoopergpt-detector models/hooper_m_1280_r5mini.pt hooper_m_1280_r5mini.pt
```
Add a model card noting AGPL-3.0 (trained with ultralytics) and the training data sources from `ml/spark/sources.yaml`; check each source's license allows redistributing derived weights before making the repo public. If one does not, stop and tell Malek.

- [ ] **Step 2: CI** `.github/workflows/plugin.yml`

```yaml
name: plugin
on:
  push: { paths: ["plugin/**", "vision/**", "pyproject.toml", ".github/workflows/plugin.yml"] }
  release: { types: [published] }
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: astral-sh/setup-uv@v5
      - run: uv run pytest plugin/tests -q
  publish:
    if: github.event_name == 'release'
    needs: test
    runs-on: ubuntu-latest
    environment: pypi
    permissions: { id-token: write }
    steps:
      - uses: actions/checkout@v4
      - uses: astral-sh/setup-uv@v5
      - run: uv build
      - uses: pypa/gh-action-pypi-publish@release/v1
```
On pypi.org (free account): add a pending trusted publisher for project `hoopergpt`, owner `Malek1414`, repo `hoopergpt`, workflow `plugin.yml`, environment `pypi`.

- [ ] **Step 3: Measure speed and set the estimate factors.** Run the full flow on `data/clips/game10.mp4` (10 min) on the Mac (MPS) and once on the Spark through NVIDIA Sync (CUDA, one job at a time, no polling loops). Set `FACTOR["mps"]` and `FACTOR["cuda"]` in `device.py` to `wall_time / video_seconds`, rounded up to one decimal. Run `uv run pytest plugin/tests -q`, commit.

- [ ] **Step 4: Launch gate (Malek decides, nothing ships before all are yes)**
  - [ ] License: AGPL-3.0 for the plugin is OK.
  - [ ] Weights and training data licenses checked (Step 1).
  - [ ] Supabase project is on the Free plan, no card on file.
  - [ ] Privacy page text in `plugin/README.md` is accurate.
  - [ ] One full run each in Claude Code and Codex with the PyPI package on a clean user account (macOS) and on Linux:
    `uvx hoopergpt --version`, then the full chat flow, publish, open the page on a phone, scan the QR, delete.

- [ ] **Step 5: Release**

```bash
git push -u origin plugin-v1
gh pr create --base main --title "HooperGPT MCP plugin v0.1.0" --body "$(cat <<'EOF'
Adds the HooperGPT MCP plugin (uvx hoopergpt), Supabase backend, results page with QR tracking and the admin numbers page.

Spec: docs/superpowers/specs/2026-11-24-hoopergpt-mcp-plugin-design.md
Plan: docs/superpowers/plans/2026-11-24-hoopergpt-mcp-plugin.md

🧙 Built with [WOZCODE](https://wozcode.com)
EOF
)"
```
After merge: `gh release create v0.1.0 --title "HooperGPT 0.1.0" --notes "First release"` (triggers the PyPI publish). Then verify `uvx hoopergpt --version` prints `hoopergpt 0.1.0` from a clean shell.

---

## Self-review notes

- Spec coverage: goal/metrics (Task 10 views + Task 12 admin), flow (Tasks 4-9, 11), accuracy via confirmation and correction rate (Tasks 7, 10 `totals.correction_rate`), architecture (all), tools table (Tasks 9, 11; `job_status` included), data model (Task 10), Edge Functions incl. rate limit (Task 10), results page + waitlist + admin (Task 12), plugin wrapper (Task 13), error handling (video errors Task 3, no GPU Task 9, OCR fallback Task 6, weights retry Task 3, publish offline Task 11), free-only (Global Constraints, Task 10 Step 1, Task 14 gate), privacy/blur/telemetry/delete (Tasks 8, 11, 13), license blocker (Tasks 1, 14), testing (each task + Task 14 clean-machine runs), launch (Task 14). Supabase pause after 7 days of inactivity: the admin page visits and normal traffic keep it active; if paused, the page shows "Could not load this result right now" (Task 12 `load()` catch).
- Known v1 limits stated in the plan: missed threes are not counted (needs court calibration), so the page says "3PT made".
