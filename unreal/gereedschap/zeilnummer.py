"""Zet het zeilnummer opnieuw op de plaatjes van het grootzeil: ronde cijfers met ruimte ertussen.

De hoekige 95 uit Godot liep van ver in elkaar over tot een vorm die op een hakenkruis leek.
Draai dit na gereedschap/export.gd:  python3 unreal/gereedschap/zeilnummer.py
"""
import os

from PIL import Image, ImageDraw, ImageFont

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal", "Bron")
NUMMER, HOOG, TUSSEN = "95", 92, 34      # beeldpunten
WIT = (247, 240, 230)
# per kant: waar het oude nummer staat (x, y, x, y) en vanaf welke x er schoon doek op dezelfde hoogte ligt
KANTEN = {"bb": ((282, 390, 392, 484), 420), "sb": ((634, 390, 744, 484), 520)}


def cijfers():
    letter = ImageFont.truetype(os.path.join(BRON, "menu", "fredoka-600.ttf"), 400)
    delen = []
    for c in NUMMER:
        x0, y0, x1, y1 = letter.getbbox(c)
        d = Image.new("L", (x1 - x0, y1 - y0))
        ImageDraw.Draw(d).text((-x0, -y0), c, 255, font=letter)
        delen.append(d.resize((round(d.width * HOOG / d.height), HOOG), Image.LANCZOS))
    uit = Image.new("L", (sum(d.width for d in delen) + TUSSEN * (len(delen) - 1), HOOG))
    x = 0
    for d in delen:
        uit.paste(d, (x, 0))
        x += d.width + TUSSEN
    return uit.transpose(Image.FLIP_LEFT_RIGHT)      # het doek ligt gespiegeld op het zeil


for kant, (vak, schoon) in KANTEN.items():
    pad = os.path.join(BRON, "zeil_groot_%s.png" % kant)
    beeld = Image.open(pad)
    nummer = cijfers()
    midden = ((vak[0] + vak[2]) // 2, (vak[1] + vak[3]) // 2)
    breed = max(vak[2] - vak[0], nummer.width + 8)
    links = midden[0] - breed // 2
    strook = beeld.crop((schoon, vak[1] - 6, schoon + 1, vak[3] + 6)).resize((breed, vak[3] - vak[1] + 12))
    beeld.paste(strook, (links, vak[1] - 6))
    beeld.paste(WIT + ((255,) if beeld.mode == "RGBA" else ()), (midden[0] - nummer.width // 2, midden[1] - HOOG // 2), nummer)
    beeld.save(pad)
