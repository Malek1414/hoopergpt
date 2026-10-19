# Spark setup (DGX Spark, GB10, 128 GB unified, ARM64 DGX OS)

## Access
- Host: `spark.local` (fill in the real hostname or Tailscale name). User: `followcam`.
- `ssh followcam@spark.local`. Keys only; nothing in git.
- Project folder on the Spark: `~/followcam` (a clone of this repo).

## Sync
From the Mac, data and weights (gitignored) go over rsync:

    rsync -av --progress data/spark/ followcam@spark.local:~/followcam/data/spark/
    rsync -av followcam@spark.local:~/followcam/models/ models/          # weights back
    rsync -av followcam@spark.local:~/followcam/runs/spark/ runs/spark/  # curves, val plots

`data/spark/dataset/data.yaml` has no absolute `path`, so a dataset built on
the Mac trains unchanged on the Spark.

## Container
Training runs in `followcam-train:26.09`, built from `ml/spark/Dockerfile`
(`nvcr.io/nvidia/pytorch:26.09-py3` plus ultralytics 8.4, transformers,
roboflow). Do not `pip install ultralytics` into the bare NGC image at run
time: it pulls the GUI `opencv-python`, which fails at import with
`libxcb.so.1` missing; the Dockerfile swaps in `opencv-python-headless`.

`ml/spark/spark_run.sh <command>` builds the image if it is missing
(`docker build -t followcam-train:26.09 -f ml/spark/Dockerfile .`) and runs
the command with

    docker run --rm --gpus all --ipc=host --memory 48g --memory-swap 48g \
      -v <checkout>:/workspace -w /workspace -e HF_HOME=/workspace/.cache/hf \
      followcam-train:26.09 <command>

The Spark is shared and an uncapped run once froze it by running out of
memory. The 48 GB cap with no extra swap gets the container OOM-killed
instead; keep it. Check the GPU from inside once:

    ml/spark/spark_run.sh python -c "import torch;print(torch.cuda.is_available(), torch.cuda.get_device_name(0))"

Make targets on the Spark host (they wrap `spark_run.sh`):

    make spark-run-smoke
    make spark-run-train CONFIG=s_1280            # batch 16
    make spark-run-train CONFIG=m_1280            # batch 8
    make spark-run-train CONFIG=m_1280 BATCH=12   # override the config's batch

Run long jobs inside `tmux new -s train` so an ssh drop does not kill them;
`runs/spark/<config>/results.csv` gains a row per epoch. The container runs
as root, so outputs in the checkout are root-owned; `sudo chown -R $USER
runs models data/spark .cache` if you need to delete them.

## Batch size
Configs pin the batch (YOLO11s 16, YOLO11m 8 at imgsz 1280; `train.py`
defaults to 8). Never use `batch: -1`: ultralytics auto-batch sizes against
the whole 128 GB unified pool, not the 48 GB container cap. Raise `BATCH`
only after watching `free -g` and `nvidia-smi` through a full epoch.

## Sources
`ml/spark/sources.yaml` lists them; a local source whose folder does not exist
yet is skipped with a message.
- `bootstrap_youtube`: `ml/data/dataset`, 1,115 frames from two YouTube
  videos (player, ball). Gitignored; rsync it if building on the Spark.
- `youtube_tier2`: `data/spark/raw/youtube_tier2/dataset`, auto-labelled
  YouTube frames with canonical ids, named `<youtube_id>_<frame>.jpg` so each
  video stays in one split.
- `rf_basketball_a/b`: Roboflow Universe sets; need `ROBOFLOW_API_KEY` in
  `.env` and the `CHANGE_ME` fields filled. Until then build with
  `SOURCES="bootstrap_youtube youtube_tier2"`, because a `CHANGE_ME` entry
  stops the fetch.

Other weights on disk (gitignored): `models/ball_hoop_avishah.pt` is `best.pt`
from github.com/avishah3/AI-Basketball-Shot-Detection-Tracker, classes
`{0: Basketball, 1: Basketball Hoop}`.

## First run checklist
1. `make spark-test` on the Mac is green.
2. `make spark-data SOURCES="bootstrap_youtube youtube_tier2"` on the Mac (or
   `make spark-run-data ...` on the Spark). With only the bootstrap source,
   val is one whole video (CakjTJXij7g, 46 frames): the split always keeps
   at least one video for val because ultralytics refuses an empty val dir.
   Pass `HOLDOUT="<source>/<video>"` to keep our own eval clips out of both splits.
3. rsync `data/spark/` to the Spark.
4. On the Spark: `make spark-run-smoke` (one epoch, minutes; 45 s on the M2).
5. `make spark-run-train CONFIG=s_1280`, then `CONFIG=m_1280`.
6. rsync `models/` and `runs/spark/` back. Record the val table in
   docs/RESULTS.md under "Spark round one".
