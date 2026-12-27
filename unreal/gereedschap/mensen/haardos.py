"""Kapsels van MakeHuman op het hoofd van Joe: de lokken worden op zijn schedel gelegd, zodat er geen haar doorheen steekt of ervoor zweeft."""
import os

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

from gezichten import DATA, KOP, PER_MH
from lijfmodel import Deel, normalen, zacht

HIER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "makehuman")
GEMIDDELD = np.array([0.16, 0.14, 0.12])      # zoals het haarplaatje van Joe: daar rekent eigen::tint mee
MAAT = 512
HOOFD, NEK, BORST = 18, 17, 8


def _naar_schedel(q, p, n, boom):
    """Hoe ver q buiten de huid zit (min is erin), en het punt en de normaal daar."""
    ver, i = boom.query(q, k=6)
    w = 1.0 / (ver + 1e-4) ** 2
    w /= w.sum(1, keepdims=True)
    op, om = (p[i] * w[..., None]).sum(1), (n[i] * w[..., None]).sum(1)
    om /= np.linalg.norm(om, axis=1, keepdims=True)
    return ((q - op) * om).sum(1), op, om


def maak(naam, vorm, schedel, dikte=1.0, pony=False):
    """schedel: punten en normalen van het gezicht van Joe in deze vorm. pony: de lok voor de ogen eraf."""
    vast, maat = DATA[naam + "_vast"], DATA[naam + "_maat"]
    i, lijf = vast[:, :3].astype(int), vorm.lijf
    groei = np.array([abs(lijf[int(a)][k] - lijf[int(b)][k]) / s for k, (a, b, s) in enumerate(maat)])
    q = (lijf[i] * vast[:, 3:6, None]).sum(1) + vast[:, 6:9] * groei
    # hoe ver zit elke lok bij MakeHuman van de huid? zo ver komt hij ook bij Joe
    kop = lijf[KOP]
    midden = np.array([0.0, 8.25, 0.45]) + vorm.los      # een kind is bij MakeHuman ook korter
    om = (kop - midden) / np.linalg.norm(kop - midden, axis=1, keepdims=True)
    boven = kop[:, 1] - vorm.los[1] > 7.9
    ver_mh = _naar_schedel(q, kop[boven], om[boven], cKDTree(kop[boven]))[0] * PER_MH
    p = vorm.haar_plek(q)
    sp, sn = schedel
    hoog = sp[:, 1] > 1.53
    ver, op, om = _naar_schedel(p, sp[hoog], sn[hoog], cKDTree(sp[hoog]))
    wil = np.maximum(ver_mh * dikte, 0.0035)
    f = zacht(0.075, 0.03, np.abs(ver)) * zacht(1.50, 1.56, p[:, 1])      # lange lokken en de staart hangen vrij
    p = p + om * ((wil - ver) * f)[:, None]
    hoek_ = DATA[naam + "_hoek"]
    paar, nieuw = np.unique(hoek_, axis=0, return_inverse=True)
    hoek = nieuw.ravel().reshape(-1, 3)
    punt, uv = p[paar[:, 0]], DATA[naam + "_uv"][paar[:, 1]].astype("f4")
    bot = np.zeros((len(punt), 4), "u1")
    gewicht = np.zeros((len(punt), 4), "u1")
    # boven zit het haar aan het hoofd; wat over de schouders valt gaat deels met de nek en de borst mee
    hoofd = zacht(1.36, 1.50, punt[:, 1])
    borst = (1.0 - hoofd) * zacht(1.45, 1.25, punt[:, 1])
    g = np.stack([hoofd, 1.0 - hoofd - borst, borst, np.zeros(len(punt))], 1)
    bot[:] = (HOOFD, NEK, BORST, 0)
    gewicht[:] = np.round(g * 255)
    if pony:
        m = punt[hoek].mean(1)
        hoek = hoek[~((m[:, 1] < 1.606) & (np.abs(m[:, 0]) < 0.058) & (m[:, 2] > 0.06))]
    d = Deel(punt, None, np.stack([uv[:, 0], 1.0 - uv[:, 1]], 1), hoek, bot, gewicht)
    d.n = normalen(d.p, d.hoek)
    return d


def over_kleren(haar, romp, ruimte=0.044, onder=1.20):
    """Lang haar valt over het shirt en het vest heen, niet erdoor. Tot hoogte onder, want tot op de billen zit in de weg."""
    p = haar.p.copy()
    laagst = p[:, 1].min()
    if laagst < onder:
        p[:, 1] = np.where(p[:, 1] < 1.43, 1.43 - (1.43 - p[:, 1]) * (1.43 - onder) / (1.43 - laagst), p[:, 1])
    smal = zacht(1.47, 1.40, p[:, 1])
    breed = 0.085 * np.tanh(p[:, 0] / 0.085)
    p[:, 0] += (breed - p[:, 0]) * smal
    laag = p[:, 1] < 1.44
    kant = np.arctan2(p[:, 0], p[:, 2])
    ver = np.hypot(p[:, 0], p[:, 2])
    wil = romp.ver(np.clip(p[:, 1], 0.97, 1.40), kant) + ruimte * zacht(1.43, 1.36, p[:, 1])
    # de lokken houden hun onderlinge diepte
    nieuw = np.where(laag & (ver < wil), wil + np.clip(ver - wil, -0.05, 0) * 0.2, ver)
    f = nieuw / np.maximum(ver, 1e-6)
    f = 1.0 + (f - 1.0) * zacht(1.44, 1.38, p[:, 1])
    haar.p = p * np.stack([f, np.ones(len(p)), f], 1)
    haar.n = normalen(haar.p, haar.hoek)


def plaatje(naam):
    """Zonder eigen kleur en zo donker als het haar van Joe, dan klopt elke haarkleur die je kiest."""
    b = Image.open(os.path.join(HIER, naam + ".png")).resize((MAAT, MAAT), Image.LANCZOS)
    a = np.asarray(b, "f4") / 255.0
    zicht = a[..., 3] > 0.4
    licht = a[..., :3] @ np.array([0.2126, 0.7152, 0.0722], "f4")
    # grote lichte en donkere vlekken eruit, de haren zelf blijven
    breed = gaussian_filter(licht * zicht, 22) / np.maximum(gaussian_filter(zicht.astype("f4"), 22), 1e-3)
    licht = licht / np.maximum(breed, 0.01) ** 0.85
    gem = licht[zicht].mean()
    vlak = np.clip(1.0 + (licht / gem - 1.0) * 0.55, 0.35, 1.8)
    uit = np.concatenate([np.clip(vlak[..., None] * GEMIDDELD, 0, 1), a[..., 3:]], 2)
    uit[~zicht, :3] = GEMIDDELD
    return Image.fromarray((uit * 255).astype("u1"), "RGBA")
