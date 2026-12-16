#!/usr/bin/env bash
# Usage: ./make_hls.sh input.mp3 out_dir [segment_seconds]
# Makes a master playlist with 3 AAC variants: 64, 128, 256 kbps.
# segment_seconds defaults to 6; the segment-length experiment uses 2 and 10.
set -euo pipefail
in="$1"; out="$2"; seg="${3:-6}"
mkdir -p "$out"/{low,mid,high}

# -vn: MP3s often carry album art, which the player would treat as a video track.
# Three -map lines feed the same audio into three encoders, one per quality level.
# 64 kbps is listed first: Apple's authoring spec calls the first variant the default.
# It's a hint, not a rule: on the 3G profile (Dec 16), AVPlayer's first attempt was 256 kbps.
ffmpeg -hide_banner -loglevel error -y -i "$in" -vn \
  -map 0:a -map 0:a -map 0:a \
  -c:a aac -ar 44100 -ac 2 \
  -b:a:0 64k -b:a:1 128k -b:a:2 256k \
  -f hls -hls_time "$seg" -hls_playlist_type vod \
  -hls_segment_filename "$out/%v/seg_%03d.ts" \
  -master_pl_name master.m3u8 \
  -var_stream_map "a:0,name:low a:1,name:mid a:2,name:high" \
  "$out/%v/index.m3u8"
