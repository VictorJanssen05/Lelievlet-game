"""De plaatjes van Joe zo maken dat elke haarkleur past: het haar zelf, het haar dat op zijn hoofdhuid is geschilderd, en zijn wenkbrauwen.

In het origineel is dat allemaal bijna zwart. Onder blond haar zag je daardoor zwarte vlekken. Hier wordt haar overal lichtgrijs en doet het spel
de kleur erbij; onder het geschilderde haar komt gewone huid. De stoffen staan in Content/Python/plas/mensverf.py.
"""
import numpy as np
from PIL import Image
from scipy import ndimage

HAAR_LICHT = 0.60    # gemiddelde grijs van het haar, HAARPLAATJE in zeilkern/eigen/zeiler.cpp
UITGROEI, WENKBRAUW = 0.44, 0.27      # op de huid is haar donkerder dan de lokken erboven, en wenkbrauwen nog meer
ZWART, DUN, HUID = 45.0, 62.0, 100.0         # zo licht zijn dicht en dun geschilderd haar hooguit, en huid minstens (0 tot 255)
WIMPERS, OPZIJ = 0.737, (0.71, 0.325)      # wat hierboven zit hoort bij het oog en niet bij de wenkbrauw; naast het oog mag hij hoger
MOND = (0.945, 0.09)  # in de onderste hoeken van het plaatje staat de binnenkant van de mond
KRUIN, BRAUWEN = (0.07, 0.63), ((0.395, 0.757), (0.615, 0.757))      # een punt in elk stuk geschilderd haar, van linksboven, als deel van het plaatje
DIKTE = 1.6          # hoe diep de groeven tussen de haren lijken
WEEGT = np.array([0.2126, 0.7152, 0.0722], "f4")


def licht_haar(beeld):
    """Lichtgrijs met alleen de lokken erin: zo blijft blond haar egaal in plaats van vol donkere vlekken."""
    a = np.asarray(beeld.convert("RGBA")).copy()
    licht = np.maximum(a[..., :3].astype("f4") @ WEEGT, 1.0)
    dekt = a[..., 3] > 107
    licht = np.where(dekt, licht, np.median(licht[dekt])) ** 0.6
    a[..., :3] = np.clip(licht / licht[dekt].mean() * HAAR_LICHT * 255.0, 0, 255)[..., None]
    return Image.fromarray(a)


def reliefplaat(beeld):
    """Reliëf van losse haren, uit hoe licht en hoe dicht ze op het plaatje zijn. Zonder dit glimt het haar als een helm. Groen wijst omhoog, zoals in een glb."""
    a = np.asarray(beeld.convert("RGBA")).astype("f4")
    hoog = ndimage.gaussian_filter((a[..., :3] @ WEEGT) / 255.0 + 0.5 * a[..., 3] / 255.0, (2.0, 0.8))
    dwars, langs = -ndimage.sobel(hoog, 1) * DIKTE, ndimage.sobel(hoog, 0) * DIKTE
    n = np.dstack([dwars, langs, np.ones_like(hoog)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(np.round((n * 0.5 + 0.5) * 255.0).astype("u1"))


def gezicht(beeld):
    """Geeft het gezicht zonder geschilderd haar, en een plaatje van dat haar: rood is waar het zit, groen hoe licht het daar is."""
    a = np.asarray(beeld.convert("RGB")).astype("f4")
    hoogte, breedte = a.shape[:2]
    licht = a @ WEEGT
    zacht = ndimage.gaussian_filter(licht, 1.5)
    stukken, _ = ndimage.label(zacht < DUN)

    def stuk(plek):
        nr = stukken[int(plek[1] * hoogte), int(plek[0] * breedte)]
        if nr == 0:
            raise RuntimeError("geen geschilderd haar op %s" % (plek,))
        return stukken == nr
    kruin = stuk(KRUIN) | stuk((1.0 - KRUIN[0], KRUIN[1]))
    brauw = stuk(BRAUWEN[0]) | stuk(BRAUWEN[1])
    y, x = np.mgrid[0:hoogte, 0:breedte].astype("f4") / np.array([hoogte, breedte], "f4")[:, None, None]
    naast = np.minimum(x, 1.0 - x)
    oog = y < np.where(naast < OPZIJ[1], OPZIJ[0], WIMPERS)
    brauw &= ~oog
    ruim = max(3, breedte // 70)      # de losse haartjes aan de rand horen erbij
    bij_brauw = ndimage.distance_transform_edt(~brauw) < ruim
    bij_brauw &= ~oog
    mag = (ndimage.distance_transform_edt(~kruin) < ruim) & ~((y > MOND[0]) & (naast < MOND[1])) | bij_brauw
    haar = np.clip((HUID - licht) / (HUID - ZWART), 0.0, 1.0) * mag

    vaag = ndimage.binary_dilation(haar > 0.02, iterations=3)
    huid = ~ndimage.binary_dilation(vaag, iterations=8) & (licht > 85.0)
    som, gewicht = np.median(a[huid], axis=0) * 1e-6 * np.ones_like(a), np.full((hoogte, breedte), 1e-6, "f4")
    for breed, telt in ((10.0, 1.0), (30.0, 0.03), (90.0, 0.001)):      # vooral huid van dichtbij, en waar die niet is van verder weg
        gewicht += telt * ndimage.gaussian_filter(huid.astype("f4"), breed)
        for k in range(3):
            som[..., k] += telt * ndimage.gaussian_filter(a[..., k] * huid, breed)
    mengt = ndimage.gaussian_filter(ndimage.binary_dilation(vaag, iterations=4).astype("f4"), 2.0)[..., None]
    vol = a + (som / gewicht[..., None] - a) * mengt

    grijs = np.maximum(licht, 1.0) ** 0.6
    grijs = np.minimum(grijs, 1.15 * grijs[kruin].mean())
    doel = np.where(bij_brauw, WENKBRAUW, UITGROEI)
    groen = np.clip(grijs / grijs[kruin].mean() * doel * 255.0, 0, 255)
    masker = np.dstack([haar * 255.0, groen, np.zeros_like(groen)])
    return Image.fromarray(np.round(vol).astype("u1")), Image.fromarray(np.round(masker).astype("u1"))
