"""Maakt Bron/loods_beeld.jpg: foto's uit het spel, de klussenlijst op het schoolbord en de bordjes, samen op één plaat. De indeling staat in bouwer.PLAAT."""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

from bouwer import BRON, HIER, PLAAT

LETTER = "/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf"
KLUSSEN = [("Klussen vlet 1861", True), ("Kiel schuren", True), ("Dolboord lakken", False), ("Giek: 2 lagen lak", False), ("Vallen nakijken", True), ("Zeilen drogen", False), ("Wie veegt de vloer?", False)]


def letter(maat, vet=False):
    return ImageFont.truetype(LETTER % ("-Bold" if vet else ""), maat)


def bord(w, h):
    """Groen schoolbord met krijt, met vegen van het uitwissen."""
    im = Image.new("RGB", (w, h), (34, 72, 54))
    veeg = Image.effect_noise((w // 40, h // 12), 60).resize((w, h), Image.BICUBIC).filter(ImageFilter.GaussianBlur(9))
    im = Image.blend(im, Image.merge("RGB", [veeg] * 3), 0.10)
    krijt = Image.new("L", (w, h))
    t = ImageDraw.Draw(krijt)
    for i, (regel, klaar) in enumerate(KLUSSEN):
        y = 40 + i * 98
        if i == 0:
            t.text((48, y), regel, 235, letter(58, True))
            t.line((48, y + 76, w - 90, y + 72), 215, 5)
            continue
        t.rectangle((52, y + 12, 94, y + 54), outline=215, width=5)
        if klaar:
            t.line([(58, y + 32), (72, y + 50), (106, y)], 240, 7)
        t.text((130, y), regel, 215, letter(48))
    korrel = Image.effect_noise((w, h), 130).point(lambda v: 255 if v > 80 else 120)
    im.paste((232, 232, 220), (0, 0), Image.composite(krijt, Image.new("L", (w, h)), korrel))
    return im


def nooduit(w, h):
    im = Image.new("RGB", (w, h), (0, 122, 72))
    t = ImageDraw.Draw(im)
    wit = (245, 250, 245)
    t.rectangle((330, 36, 450, 220), outline=wit, width=12)                                      # deur
    t.ellipse((232, 34, 266, 68), fill=wit)                                                       # rennend mannetje
    for lijn in ([(240, 80), (212, 142)], [(236, 84), (280, 112), (304, 96)], [(236, 84), (196, 88), (178, 118)], [(212, 142), (254, 170), (238, 216)], [(212, 142), (186, 180), (138, 184)]):
        t.line(lijn, wit, 22, joint="curve")
        for x, y in lijn:
            t.ellipse((x - 11, y - 11, x + 11, y + 11), fill=wit)
    t.line([(30, 128), (110, 128)], wit, 18)
    t.polygon([(100, 92), (140, 128), (100, 164)], fill=wit)
    return im


def blusser(w, h):
    im = Image.new("RGB", (w, h), (188, 24, 22))
    t = ImageDraw.Draw(im)
    wit = (248, 244, 240)
    t.rounded_rectangle((104, 84, 160, 224), 16, fill=wit)
    t.rectangle((120, 60, 144, 90), fill=wit)
    t.line([(112, 56), (160, 44)], wit, 12)
    t.line([(120, 70), (82, 92), (78, 150)], wit, 10, joint="curve")
    return im


def maak():
    im = Image.new("RGB", (2048, 1536), (120, 118, 112))
    for naam, (u0, v0, u1, v1) in PLAAT.items():
        x, y, w, h = round(u0 * 2048), round(v0 * 1536), round((u1 - u0) * 2048), round((v1 - v0) * 1536)
        if naam.startswith("groep"):
            deel = Image.open(os.path.join(HIER, "fotos", naam[-1] + ".jpg"))
        else:
            deel = {"klussen": bord, "nooduit": nooduit, "blusser": blusser}[naam](w, h)
        im.paste(deel, (x, y))
    im.save(os.path.join(BRON, "loods_beeld.jpg"), quality=88)
