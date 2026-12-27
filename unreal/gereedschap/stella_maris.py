"""Maakt de afgemeerde vlet klaar voor de kleuren van Stella Maris: dolboord en stootrand krijgen een eigen vak, en de naam een plaatje.

    python3 unreal/gereedschap/stella_maris.py
Draai dit na gereedschap/export.gd en vlaggen.py. Nog een keer draaien kan geen kwaad. De kleuren staan in Python/plas/stella.py.
De letters lijken op die van hun echte boten: Ranchers van Google Fonts (OFL), elke letter even hoog en een tikje scheef.
"""
import io
import os
import urllib.request

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON

LETTER = "https://raw.githubusercontent.com/google/fonts/main/ofl/ranchers/Ranchers-Regular.ttf"
RANDEN = {"stootrand": "berghout_geel_", "dolboord": "mat_12"}      # vak: hoe dat stuk in vlet_romp heet
DICHTBIJ = 0.003      # m


def stuk(j, d, begin):
    return next(p for m in j["meshes"] for p in m["primitives"] if j["materials"][p["material"]]["name"].startswith(begin))


def randen():
    pad = os.path.join(BRON, "haven_vlet_blauw.glb")
    j, d = lees(pad)
    if any(m["name"] in RANDEN for m in j["materials"]):
        return
    heel_j, heel_d = lees(os.path.join(BRON, "vlet_romp.glb"))
    binnen = stuk(j, d, "mat_")      # het eerste vak zonder naam: binnenkant, dolboord en stootrand in een
    punten, hoeken = rij(j, d, binnen["attributes"]["POSITION"]), rij(j, d, binnen["indices"]).reshape(-1, 3)
    over = np.ones(len(hoeken), bool)
    mesh = next(m for m in j["meshes"] if binnen in m["primitives"])
    for vak, begin in RANDEN.items():
        doel = rij(heel_j, heel_d, stuk(heel_j, heel_d, begin)["attributes"]["POSITION"])
        doel = doel[np.argsort(doel[:, 0])]
        ver = np.full(len(punten), 9.0, np.float32)
        for k in np.where(punten[:, 1] > doel[:, 1].min() - 0.01)[0]:
            a, b = np.searchsorted(doel[:, 0], (punten[k, 0] - DICHTBIJ, punten[k, 0] + DICHTBIJ))
            if b > a:
                ver[k] = np.linalg.norm(doel[a:b] - punten[k], axis=1).min()
        hoort = (ver[hoeken] < DICHTBIJ).all(1) & over
        over &= ~hoort
        j["materials"].append(dict(j["materials"][binnen["material"]], name=vak))
        mesh["primitives"].append(dict(binnen, indices=erbij(j, d, hoeken[hoort].reshape(-1, 1), "SCALAR", 34963), material=len(j["materials"]) - 1))
        print(vak, int(hoort.sum()), "driehoeken")
    binnen["indices"] = erbij(j, d, hoeken[over].reshape(-1, 1), "SCALAR", 34963)
    schrijf(pad, j, d)


def naam():
    """Wit op zwart, zie NAAM in plas/stella.py voor de maat; geschilderd met de hand, dus niet alle letters staan even recht."""
    letter = ImageFont.truetype(io.BytesIO(urllib.request.urlopen(LETTER).read()), 600)
    rng, delen = np.random.default_rng(4), []
    for c in "stella marıs":
        if c == " ":
            delen.append(None)
            continue
        x0, y0, x1, y1 = letter.getbbox(c)
        b = Image.new("L", (x1 - x0, y1 - y0))
        ImageDraw.Draw(b).text((-x0, -y0), c, 255, font=letter)
        hoog = 215 if c in "tl" else 195
        b = b.resize((round(b.width * 0.52), hoog), Image.LANCZOS)
        b = Image.fromarray(np.pad(np.asarray(b), 24)).rotate(rng.uniform(-4, 1), Image.BICUBIC)
        delen.append((b, round(rng.uniform(-9, 9))))
    lang = sum(130 if q is None else q[0].width - 30 for q in delen) + 30
    uit, x = Image.new("L", (lang, 256)), 0
    for q in delen:
        if q is None:
            x += 130
            continue
        b, op = q
        y = 256 - b.height + 6 + op
        uit.paste(255, (x, y), b)
        x += b.width - 30
    print("naam", uit.size)
    uit.resize((2048, 256), Image.LANCZOS).save(os.path.join(BRON, "stella_maris.png"))


if __name__ == "__main__":
    randen()
    naam()
