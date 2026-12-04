#!/bin/zsh
# Assemble renders/frames/f_####.png (1600x900) into the site media, upscaled to 1080p.
set -e
cd "$(dirname "$0")"
MEDIA=../../../site/media
mkdir -p $MEDIA
VF="scale=1920:1080:flags=lanczos,format=yuv420p"
ffmpeg -y -loglevel error -framerate 24 -i renders/frames/f_%04d.png -vf "$VF" \
  -c:v libx264 -preset slow -crf 15 -profile:v high -tune film -movflags +faststart -an \
  $MEDIA/hoopr-hero.mp4
ffmpeg -y -loglevel error -framerate 24 -i renders/frames/f_%04d.png -vf "$VF" \
  -c:v libvpx-vp9 -b:v 0 -crf 28 -row-mt 1 -deadline good -an \
  $MEDIA/hoopr-hero.webm
# poster: the hero end frame
ffmpeg -y -loglevel error -i renders/frames/f_0144.png -vf "scale=1920:1080:flags=lanczos" -q:v 2 \
  $MEDIA/hoopr-hero.jpg
ls -la $MEDIA/hoopr-hero.*
