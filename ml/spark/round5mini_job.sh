#!/bin/bash
# Mini round 5 on the Spark: 8 epochs from round 4 on the round-2 dataset, then rounds 1-5 on the fixed test set.
set -euo pipefail
cd ~/followcam/repo
log() { echo "[$(date '+%F %T')] $*"; }
R=ml/spark/spark_run.sh
T=data/spark/test_r1
log "training round 5 mini (8 epochs from round 4)"
$R python -m ml.spark.train --config ml/spark/configs/m_1280_r5mini.yaml --data data/spark/dataset/data.yaml --device 0 --gpu-mem-gb 44
log "rounds 1-5 on the same test set"
$R python -m ml.spark.compare_models --test $T --out $T/compare_r5mini.json --weights r1=runs/spark/s_1280/weights/best.pt \
  r2=runs/spark/m_1280/weights/best.pt r3=runs/spark/m_1280_clean/weights/best.pt r4=runs/spark/m_1280_clean100/weights/best.pt \
  r5=runs/spark/m_1280_r5mini/weights/best.pt
log "done"
