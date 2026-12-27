#!/bin/sh
# Beelden van -laadfilm (Source/VletLaadfilm.cpp) omzetten naar de video en de foto van het laadscherm:
#   sh unreal/gereedschap/laadfilm.sh [map met f0000.png ...] [map waar de video komt]
# Beeld 30 tot en met 899, en daarna 900 tot en met 929 overvloeiend in 0 tot en met 29: zo loopt de herhaling naadloos door.
set -e
cd "$(dirname "$0")/../LelievletUnreal"
van="${1:-Beelden/laadfilm}"
naar="${2:-Content/Movies}"
[ -f "$van/f0929.png" ] || { echo "In $van staan geen 930 beelden: start Unreal eerst met -laadfilm."; exit 1; }
mkdir -p "$naar"
ffmpeg -loglevel error -y -framerate 30 -i "$van/f%04d.png" -filter_complex "
[0]trim=end_frame=930,split=2[a][b];
[a]trim=start_frame=30,setpts=PTS-STARTPTS[lang];
[b]trim=end_frame=30,setpts=PTS-STARTPTS[begin];
[lang][begin]xfade=transition=fade:duration=1:offset=29,scale=1920:1080:out_color_matrix=bt709:out_range=tv,format=yuv420p[uit]" \
	-map "[uit]" -c:v libx264 -profile:v high -preset slow -crf 19 -g 30 -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart -an "$naar/laadfilm.mp4"
# de foto staat er zolang er geen video is
ffmpeg -loglevel error -y -i "$van/f0600.png" -vf scale=1920:1080 -q:v 3 "${3:-Bron/menu}/laad_plas.jpg"
ls -l "$naar/laadfilm.mp4"
