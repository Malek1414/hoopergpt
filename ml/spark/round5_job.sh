#!/bin/bash
# FollowCam round 5 on the Spark: the YouTube ball frames back, labelled by round 4 itself (balls at
# >= 0.6, auto balls dropped), fine-tuned from round 4, then rounds 1-5 on the same test set.
# Waits until no other round*_job.sh or taste_*job.sh runs (one GPU job at a time).
# Launch detached, after the Slack heads-up and Malek's OK:
#   cd ~/followcam/repo && (setsid nohup bash ml/spark/round5_job.sh > ~/followcam/round5.log 2>&1 < /dev/null &)
set -euo pipefail
cd ~/followcam/repo
log() { echo "[$(date '+%F %T')] $*"; }
R=ml/spark/spark_run.sh
T=data/spark/test_r1
# round*_job.sh (also round5mini_job.sh) and taste_*job.sh, except this job; $-anchored so the
# greps never match their own command lines
others() { ps -eo args= | grep -E '(round[^ /]*_job|taste_[^ /]*job)\.sh$' | grep -vE '(^|[ /])round5_job\.sh$'; }
log "waiting for other GPU jobs to finish"
while others >/dev/null; do sleep 120; done

log "YouTube frames with their balls back, ball labels from round 4 at >= 0.6"
$R python -m ml.spark.pseudo_label --weights runs/spark/m_1280_clean100/weights/best.pt --ball-from-model 0.6 \
  --every 2 --src data/spark/raw/youtube_tier2/dataset --out data/spark/raw/youtube_tier2/pseudo_r5

log "round 5 sources: Roboflow sets (hand-labelled) + YouTube pseudo_r5, no bootstrap"
mkdir -p data/spark/sources_r5
for s in rf_basketball_a rf_basketball_b rf_basketball_c; do ln -sfn ../sources/$s data/spark/sources_r5/$s; done
# fetch_public adds to an existing folder, so clear round 5's own YouTube import first (root-owned, so inside the container)
$R bash -c "rm -rf data/spark/sources_r5/youtube_tier2 &&
  python -m ml.spark.fetch_public --sources ml/spark/sources_r5.yaml --dest data/spark/sources_r5 --only youtube_tier2 &&
  python -m ml.spark.merge_dataset --sources data/spark/sources_r5 --dataset data/spark/dataset_r5 --holdout $(cat $T/groups.txt)"
python3 -c "import json; m=json.load(open('data/spark/dataset_r5/manifest.json')); print(m['split'], {k: (v['images'], v['boxes'].get('ball', 0)) for k, v in m['sources'].items()})"

log "training YOLO26m (round 5, fine-tuned from round 4)"
$R python -m ml.spark.train --config ml/spark/configs/m_1280_r5.yaml --data data/spark/dataset_r5/data.yaml --device 0

log "rounds 1-5 on the same test set"
$R python -m ml.spark.compare_models --test $T --out $T/compare_r5.json --weights r1=runs/spark/s_1280/weights/best.pt \
  r2=runs/spark/m_1280/weights/best.pt r3=runs/spark/m_1280_clean/weights/best.pt \
  r4=runs/spark/m_1280_clean100/weights/best.pt r5=runs/spark/m_1280_r5/weights/best.pt
log "done"
