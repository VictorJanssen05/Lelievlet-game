"""Maakt de nummers voor de radio in de botenloods: assets/geluid/radio_1.ogg enzovoort. Bestaande nummers van opengameart.org, allemaal CC0.

    python3 tools/geluid/radio.py <map om in op te halen>
Nodig: ffmpeg. Elk nummer wordt een stuk van het origineel, op een kanaal (het komt uit een radio) en even hard gezet. De lengtes die dit
programma laat zien horen in unreal/zeilkern/spel/klus_radio.cpp. Bij "Bouncer" slaan we het begin over: daar lijkt een stem in te zitten."""
import os
import subprocess
import sys

VAN = "https://opengameart.org/sites/default/files/"
UIT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "geluid")
# bestand op opengameart.org, van en tot (s), uitklinken (s)
NUMMERS = [
    ("Of%20Far%20Different%20Nature%20-%20Bouncer%20%28CC0%29.wav", 15.0, None, 1.0),
    ("technomania101_notempochange.ogg", 0.0, None, 1.0),
    ("Of%20Far%20Different%20Nature%20-%20Vengeance%20Electro%20%28CC0%29.mp3", 0.0, 180.0, 5.0),
    ("cool_0.ogg", 0.0, None, 1.0),
    ("hyperpulse_generator_0.ogg", 0.0, None, 1.0),
    ("acidious_0.mp3", 32.0, 208.0, 5.0),
]


def duur(pad):
    return float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", pad], capture_output=True, text=True, check=True).stdout)


def main():
    for nr, (bestand, van, tot, weg) in enumerate(NUMMERS, 1):
        bron = os.path.join(sys.argv[1], "radio_%d%s" % (nr, os.path.splitext(bestand)[1]))
        if not os.path.exists(bron):
            subprocess.run(["curl", "-sf", "-A", "Mozilla/5.0", "-o", bron, VAN + bestand], check=True)
        lang = (tot or duur(bron)) - van
        doel = os.path.join(UIT, "radio_%d.ogg" % nr)
        af = "loudnorm=I=-16:TP=-1.5:LRA=11,afade=t=in:d=0.02,afade=t=out:st=%.2f:d=%.2f" % (lang - weg, weg)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(van), "-t", str(lang), "-i", bron, "-vn", "-map_metadata", "-1", "-ac", "1", "-af", af, "-ar", "44100", "-c:a", "libvorbis", "-q:a", "3", doel], check=True)
        print("radio_%d %.1f s, %d kB" % (nr, duur(doel), os.path.getsize(doel) // 1024))


if __name__ == "__main__":
    main()
