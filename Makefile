# FollowCam analytics pipeline (PIPELINE role, docs/tasks/PIPELINE.md)
#   make demo CLIP=data/clips/dev60.mp4      whole pipeline on one clip (skips steps that are current)
#   make demo CLIP=... ARGS="--force"        rerun everything; ARGS is passed to vision/run_all.py
#   make smoke                               10 s cut of dev60 through the pipeline, contract check, waits for a free GPU
#   make monitor                             status board on http://127.0.0.1:8600
#   make plan CLIP=...                       dry run, shows the commands per step

PY   := .venv/bin/python
CLIP ?= data/clips/dev60.mp4
OUT  ?= out
ARGS ?=

.PHONY: demo smoke plan monitor help

help:
	@sed -n '2,7p' $(MAKEFILE_LIST)

demo:
	$(PY) -m vision.run_all --clip $(CLIP) --out-dir $(OUT) $(ARGS)

plan:
	$(PY) -m vision.run_all --clip $(CLIP) --out-dir $(OUT) --dry-run $(ARGS)

smoke:
	$(PY) -m vision.smoke_test $(ARGS)

monitor:
	$(PY) -m vision.monitor.serve

# ---- Spark training pipeline (ml/spark, docs/superpowers/plans/2026-09-16-spark-training-pipeline.md)
#   make spark-test                        unit tests on the Mac
#   make spark-data [SOURCES="a b"]        import sources + merge dataset (Mac or Spark)
#   make spark-smoke                       one-epoch smoke run (any device)
#   make spark-train CONFIG=s_1280         train one config (inside the container, MLPY=python)
#   make spark-eval WEIGHTS=... CLIP=...    ball report on a clip
#   make app-model WEIGHTS=...             Core ML model + thresholds into the iOS app (Mac only)
# On the Spark host (wraps ml/spark/spark_run.sh: followcam-train image, 48 GB cap):
#   make spark-run-data [SOURCES=...]      spark-data inside the container
#   make spark-run-smoke                   smoke run inside the container
#   make spark-run-train CONFIG=m_1280 [BATCH=8]
MLPY   ?= ml/.venv/bin/python
CONFIG ?= smoke
DEVICE ?= 0
BATCH  ?=
WEIGHTS ?= models/followcam_s_1280.pt
HOLDOUT ?=
SOURCES ?=

.PHONY: spark-test spark-data spark-smoke spark-train spark-eval spark-export app-model \
        spark-run-data spark-run-smoke spark-run-train

spark-test:
	$(MLPY) -m pytest ml/spark/tests -q

spark-data:
	$(MLPY) -m ml.spark.fetch_public $(if $(SOURCES),--only $(SOURCES))
	$(MLPY) -m ml.spark.merge_dataset --holdout $(HOLDOUT)

spark-smoke:
	$(MLPY) -m ml.spark.train --config ml/spark/configs/smoke.yaml --device $(DEVICE)

spark-train:
	$(MLPY) -m ml.spark.train --config ml/spark/configs/$(CONFIG).yaml --device $(DEVICE) $(if $(BATCH),--batch $(BATCH))

spark-eval:
	$(MLPY) -m ml.spark.eval_ball --weights $(WEIGHTS) --clip $(CLIP) --device $(DEVICE)

# coremltools is tested against torch 2.7, so the export runs in its own pinned Python 3.12 env.
APP_EXPORT_PY = uv run --no-project --python 3.12 --with "ultralytics==8.4.183" --with "coremltools==9.0" \
	--with "torch==2.7.0" --with "torchvision==0.22.0" --with "numpy<2.3" --with pyyaml python

spark-export app-model:
	$(APP_EXPORT_PY) -m ml.spark.export_coreml --weights $(WEIGHTS)

spark-run-data:
	ml/spark/spark_run.sh bash -c 'python -m ml.spark.fetch_public $(if $(SOURCES),--only $(SOURCES)) && python -m ml.spark.merge_dataset --holdout $(HOLDOUT)'

spark-run-smoke:
	ml/spark/spark_run.sh python -m ml.spark.train --config ml/spark/configs/smoke.yaml --device $(DEVICE)

spark-run-train:
	ml/spark/spark_run.sh python -m ml.spark.train --config ml/spark/configs/$(CONFIG).yaml --device $(DEVICE) $(if $(BATCH),--batch $(BATCH))
