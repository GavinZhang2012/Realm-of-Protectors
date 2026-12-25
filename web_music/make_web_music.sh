#!/bin/bash
# Makes the browser version's music: the three themes composed by scripts/audio/music.gd, as OGG.
# Run the desktop game once first (or open the menu, Training and the Skin Shop) so the themes are
# composed and cached in user://. Run this again after bumping Music.CACHE_VER.
set -e
cd "$(dirname "$0")"
VER=$(grep -o 'CACHE_VER := [0-9]*' ../scripts/audio/music.gd | grep -o '[0-9]*$')
SRC="$APPDATA/Godot/app_userdata/Realm of Protectors"
for t in menu training shop; do
  ffmpeg -loglevel error -y -i "$SRC/theme_${t}_v$VER.wav" -c:a libvorbis -q:a 5 "$t.ogg"
  echo "$t.ogg: $(du -k "$t.ogg" | cut -f1) KB"
done
