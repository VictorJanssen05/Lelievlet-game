#!/bin/sh
# Bouwt de starter en de pakker voor Windows op Linux, met mingw (apt install g++-mingw-w64-x86-64-posix).  sh unreal/installatie/starter/bouwen.sh <doelmap>
set -e
doel=$(mkdir -p "$1" && cd "$1" && pwd)
cd "$(dirname "$0")"
bouw="x86_64-w64-mingw32-g++-posix -std=c++20 -O2 -Wall -Wextra -static -s"
x86_64-w64-mingw32-windres starter.rc "$doel/starter.o"
$bouw pakken.cpp lijst.cpp som.cpp -o "$doel/pakken.exe" &
$bouw -mwindows starter.cpp venster.cpp web.cpp plek.cpp bijwerken.cpp lijst.cpp som.cpp "$doel/starter.o" -o "$doel/Lelievlet.exe" -lwinhttp -lole32 -lshell32 -luuid -lcomctl32 -lgdi32
wait
rm "$doel/starter.o"
