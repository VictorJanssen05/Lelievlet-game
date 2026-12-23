#!/bin/sh
# Beelden van maak_laadfilm.gd omzetten naar assets/laadfilm.ogv: codeer.sh <map met f0000.png ...> [kwaliteit 0-10]
# Beeld 30..899 en daarna 900..929 overvloeiend in 0..29: zo loopt de herhaling naadloos door.
# De golfjes onder de voorste vlet worden iets gladder gemaakt: dat scheelt in grootte, en boten en skyline blijven scherp.
set -e
cd "$(dirname "$0")/../.."
ffmpeg -loglevel error -y -framerate 30 -i "$1/f%04d.png" -filter_complex "
[0]split=2[a][b];
[a]trim=start_frame=30:end_frame=930,setpts=PTS-STARTPTS[lang];
[b]trim=start_frame=0:end_frame=30,setpts=PTS-STARTPTS[begin];
[lang][begin]xfade=transition=fade:duration=1:offset=29,split[beeld][onder];
[onder]crop=1280:170:0:550,gblur=sigma=0.7[water];
[beeld][water]overlay=0:550,format=yuv420p[uit]" \
	-map "[uit]" -c:v libtheora -q:v "${2:-5}" -g 64 -an assets/laadfilm.ogv
ls -l assets/laadfilm.ogv
