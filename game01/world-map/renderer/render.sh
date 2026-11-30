#!/bin/sh
set -eu

if [ "$#" -ne 2 ] || ! printf '%s %s\n' "$@" | grep -Eq '^-?[0-9]{1,8} -?[0-9]{1,8}$'; then
    echo 'Supply two integer block coordinates: X Z.' >&2
    exit 2
fi

if [ ! -f /data/world/level.dat ]; then
    echo 'The Minecraft world is missing from /data/world.' >&2
    exit 1
fi

image=$(mktemp --suffix=.png /output/.map.XXXXXX)
trap 'rm -f "$image"' EXIT
mcmap -center "$1" "$2" -radius 128 -fragment 128 -mb 512 -file "$image" /data/world

size=$(wc -c < "$image")
if [ "$size" -eq 0 ] || [ "$size" -gt 1000000000 ]; then
    echo 'The generated map is empty or exceeds the 1 GB limit.' >&2
    exit 1
fi

chmod 0644 "$image"
mv -fT "$image" /output/map.png
printf 'Saved map.png (%s bytes) around X=%s Z=%s.\n' "$size" "$1" "$2"
