#!/usr/bin/env bash
# Rebuild from the four master sheets and the project's own audio. Run from any directory.
set -euo pipefail
HERE=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
P=$(CDPATH= cd -- "$HERE/../../.." && pwd)
GODOT=${GODOT:-godot}
FF=${FF:-ffmpeg}
W=$(mktemp -d)
export W FF P
cd "$W"
for idx in 0 1 2 3 4 5 6 7 8 9 10 11; do
  case "$idx" in
     0|1|2) PLATE="$HERE/etchings.png";;
     3|4|5) PLATE="$HERE/threshold.png";;
     9|10|11) PLATE="$HERE/house.png";;
     6|7|8) PLATE="$HERE/east.png";;
  esac
  case "$idx" in
     0|3|6|9) yy=1;;
     1|4|7|10) yy=485;;
     2|5|8|11) yy=968;;
  esac
  of="crop=1086:476:0:${yy},scale=1280:560:flags=lanczos"
  if [ "$idx" = "2" ];then of="crop=1086:480:0:966,scale=1214:536:flags=lanczos,pad=1280:560:46:24:color=0x100e0b";fi
  "$FF" -v error -nostdin -y -i "$PLATE" -vf "$of" -frames:v 1 -pix_fmt rgb24 -f rawvideo "plate$idx.rgb"
done

"${CXX:-clang++}" -std=c++17 -O3 -ffast-math "$HERE/bake.cpp" -lz -o bake
for lang in zh en zh_tw ja; do
  python3 -B "$HERE/typeset.py" "$lang" >titles
  if [ "$lang" = zh ];then ./bake scene; fi
  ./bake
  cp titles "$lang.cues"
  cp lettering.bin "$lang.ink"
  cp specks.bin "$lang.specks"
done
python3 -B "$HERE/foley.py"
python3 -B "$HERE/stems.py"
for name in opening_music opening_dialogue opening_effects;do
  "$FF" -v error -nostdin -y -i "$name.wav" -map 0:a -ac 2 -ar 44100 -map_metadata -1 -codec:a libmp3lame -b:a 224k "$name.mp3"
done
"$GODOT" --headless --path "$P" --script res://tools/opening/unbolted/pack.gd
cp opening_*.mp3 "$P/assets/cinema/"
"$GODOT" --headless --path "$P" --editor --import
"$GODOT" --headless --path "$P" --fixed-fps 60 res://tests/opening_flow.tscn
printf "Rebuilt. Intermediate plates and cues are in %s\n" "$W"
