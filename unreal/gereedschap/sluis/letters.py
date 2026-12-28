"""Letters als vlakjes, voor de borden bij de sluizen. Zo is er geen plaatje of nieuw materiaal nodig."""
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf"      # strak, zoals op een echt bord (Ubuntu: fonts-freefont-ttf)
FIJN = 40      # beeldpunten per hoofdletter


def rechthoeken(tekst):
    """(x0, y0, x1, y1) met de voet van de letters op 0 en een hoofdletter 1 hoog."""
    f = ImageFont.truetype(FONT, 100)
    a = f.getbbox("H", anchor="ls")
    f = ImageFont.truetype(FONT, round(100 * FIJN / -a[1]))
    x0, y0, x1, y1 = f.getbbox(tekst, anchor="ls")
    beeld = Image.new("L", (x1 + 2, y1 - y0 + 2))
    ImageDraw.Draw(beeld).text((0, -y0), tekst, fill=255, font=f, anchor="ls")
    zwart = np.asarray(beeld) > 127
    open_, uit = {}, []      # gelijke stukken onder elkaar worden een vlakje
    for rij in range(len(zwart) + 1):
        nu = set()
        if rij < len(zwart):
            rand = np.flatnonzero(np.diff(np.concatenate([[0], zwart[rij].astype(int), [0]])))
            nu = set(zip(rand[::2].tolist(), rand[1::2].tolist()))
        for k in [k for k in open_ if k not in nu]:
            uit.append((k[0] / FIJN, (-y0 - rij) / FIJN, k[1] / FIJN, (-y0 - open_.pop(k)) / FIJN))
        for k in nu:
            open_.setdefault(k, rij)
    return uit


def schrijf(b, stof, tekst, voet, rechts, hoog, breed=None):
    """voet: links onder de eerste letter (kaart); rechts: leesrichting; hoog: een hoofdletter (m); breed: hooguit zo breed. Geeft de breedte."""
    v = rechthoeken(tekst)
    lang = max(q[2] for q in v)
    maat = min(hoog, breed / lang) if breed else hoog
    voet, rechts, op = np.asarray(voet, float), np.asarray(rechts, float), np.array((0.0, 1.0, 0.0))
    n = np.cross(rechts, op)
    for x0, y0, x1, y1 in v:
        b.vlak(stof, [voet + rechts * x * maat + op * y * maat for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))], n, tint=0.5)
    return lang * maat
