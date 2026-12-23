"""Maakt assets/bos/takjes.png: vier takjes vol blad (loof, berk/els, wilg, struik) uit de losse bladeren van assets/terrein/blad.png (CC0).
Eén kaartje met een takje vervangt zo'n vijftien losse bladeren. Gebruik: python3 maak_takjes.py"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter
HIER = os.path.dirname(os.path.abspath(__file__))
B = Image.open(os.path.join(HIER, "../../assets/terrein/blad.png")).convert("RGBA")
W = B.width / 512
CEL = 1024      # wordt aan het eind gehalveerd
BLAD = []
for x0, y0, x1, y1 in [(200, 14, 310, 240), (374, 20, 470, 230), (205, 270, 308, 495)]:
    b = B.crop([int(v * W) for v in (x0, y0, x1, y1)])
    BLAD.append(b.crop(b.getchannel("A").getbbox()))
random.seed(4)

def blad(vel, x, y, hoek, lang, breed, licht):
    b = random.choice(BLAD).resize((max(4, int(lang * breed)), int(lang)), Image.LANCZOS)
    r, g, bl, a = b.split()
    f = licht * random.uniform(0.82, 1.15)
    gl = random.uniform(0.92, 1.1)
    b = Image.merge("RGBA", (r.point(lambda v: min(255, int(v * f * gl))), g.point(lambda v: min(255, int(v * f))), bl.point(lambda v: min(255, int(v * f))), a))
    # voet van het blad ligt in het midden van een groter vel, dan draaien
    m = Image.new("RGBA", (int(lang * 2) + 4,) * 2)
    m.alpha_composite(b, (m.width // 2 - b.width // 2, m.height // 2 - b.height))
    m = m.rotate(math.degrees(-hoek), Image.BICUBIC)
    plak(vel, m, int(x - m.width / 2), int(y - m.height / 2))

def plak(vel, m, x, y):
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(vel.width, x + m.width), min(vel.height, y + m.height)
    if x1 > x0 and y1 > y0:
        vel.alpha_composite(m.crop((x0 - x, y0 - y, x1 - x, y1 - y)), (x0, y0))

def tak(vel, x, y, hoek, lang, o, diep):
    n = max(4, int(lang / o["stap"]))
    d = ImageDraw.Draw(vel)
    punten = [(x, y, hoek)]
    for i in range(n):
        hoek += random.gauss(0, o["krom"])
        x += math.sin(hoek) * lang / n
        y -= math.cos(hoek) * lang / n
        punten.append((x, y, hoek))
    d.line([(p[0], p[1]) for p in punten], fill=(84, 66, 42, 255), width=o["dik"] - 3 * diep if o["dik"] - 3 * diep > 2 else 2)
    for i, (px, py, h) in enumerate(punten):
        t = i / n
        if diep < o["diep"] and 0 < i < n:
            kant = 1 if i % 2 else -1
            tak(vel, px, py, h + kant * random.uniform(*o["zij"]), lang * o["kort"] * (1 - 0.55 * t) * random.uniform(0.8, 1.15), o, diep + 1)
        if diep or i > 1:
            for kant in (-1, 1):
                blad(vel, px, py, h + kant * random.uniform(*o["bl_hoek"]), o["blad"] * random.uniform(0.75, 1.15), o["breed"], o["licht"] * (0.72 + 0.1 * diep + 0.2 * t))
    blad(vel, x, y, hoek, o["blad"], o["breed"], o["licht"])

SOORT = [
    {"lang": 760, "stap": 105, "krom": .05, "dik": 12, "diep": 2, "zij": (.55, 1.0), "kort": .52, "blad": 84, "breed": .46, "bl_hoek": (.5, 1.2), "licht": 1.0},
    {"lang": 760, "stap": 90, "krom": .07, "dik": 9, "diep": 2, "zij": (.5, .95), "kort": .5, "blad": 62, "breed": .66, "bl_hoek": (.5, 1.3), "licht": 1.05},
    {"lang": 740, "stap": 88, "krom": .05, "dik": 7, "diep": 1, "zij": (.16, .42), "kort": .72, "blad": 118, "breed": .17, "bl_hoek": (.2, .6), "licht": 1.08},
    {"lang": 740, "stap": 100, "krom": .08, "dik": 9, "diep": 2, "zij": (.55, 1.15), "kort": .5, "blad": 78, "breed": .6, "bl_hoek": (.5, 1.3), "licht": .95},
]
uit = Image.new("RGBA", (CEL * 2, CEL * 2))
for i, o in enumerate(SOORT):
    vel = Image.new("RGBA", (CEL, CEL))
    tak(vel, CEL / 2, CEL - 14, 0.0, o["lang"], o, 0)
    uit.paste(vel, (i % 2 * CEL, i // 2 * CEL))
uit = uit.resize((CEL, CEL), Image.LANCZOS)
# lege plekken krijgen de kleur van het blad ernaast, anders wordt de rand in de verte donker
a = uit.getchannel("A")
laag = uit.copy()
for r in (2, 6, 20, 60):
    v = uit.convert("RGBa").filter(ImageFilter.GaussianBlur(r)).convert("RGBA")
    v.putalpha(v.getchannel("A").point(lambda q: 255 if q > 6 else 0))
    basis = v if r == 2 else Image.alpha_composite(v, basis)
vol = Image.alpha_composite(Image.new("RGBA", uit.size, (70, 105, 38, 255)), basis)
vol = Image.alpha_composite(vol, uit)
vol.putalpha(a)
vol.save(os.path.join(HIER, "../../assets/bos/takjes.png"))

