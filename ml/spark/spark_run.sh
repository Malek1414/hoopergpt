#!/usr/bin/env bash
# Run one command inside the FollowCam training container on the DGX Spark.
#
#   ml/spark/spark_run.sh python -m ml.spark.train --config ml/spark/configs/s_1280.yaml --device 0
#   ml/spark/spark_run.sh bash                        # interactive shell in the container
#
# The repo checkout is mounted at /workspace, so data/spark, runs/spark and
# models/ land in the checkout. Usually called through `make spark-run-train`.
set -euo pipefail

IMAGE=followcam-train:26.09
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$REPO"

# Built from ml/spark/Dockerfile, not a bare `pip install ultralytics` in the NGC
# image: that pulls GUI opencv-python and fails at import with libxcb.so.1 missing.
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  docker build -t "$IMAGE" -f ml/spark/Dockerfile .
fi

tty=()
# Only the Roboflow key goes into the container, through an env file so it never
# shows up in a process list on the shared Spark.
# (A process-substitution pipe would be closed by `exec`, so use a private temp file.)
envf=()
if [ -f .env ] && grep -q '^ROBOFLOW_API_KEY=' .env; then
  keyfile=$(mktemp)
  chmod 600 "$keyfile"
  trap 'rm -f "$keyfile"' EXIT
  grep '^ROBOFLOW_API_KEY=' .env > "$keyfile"
  envf=(--env-file "$keyfile")
fi
[ -t 0 ] && [ -t 1 ] && tty=(-it)

# The Spark is shared: the hard 48 GB cap with no extra swap gets the container
# OOM-killed instead of freezing the box (an uncapped run already did that).
docker run --rm ${tty[@]+"${tty[@]}"} \
  --gpus all --ipc=host \
  --memory 48g --memory-swap 48g \
  -v "$REPO":/workspace -w /workspace \
  -e HF_HOME=/workspace/.cache/hf \
  ${envf[@]+"${envf[@]}"} \
  "$IMAGE" "$@"
