"""De kademuur van het haventerrein: planken en palen met een betonnen rand erop, bolders, ladders, en waar de steiger op de wal komt."""
import numpy as np

from terreinplek import A0, A1, BOLDERS, D0, DEK, HEKKEN, INHAM, KADE, STEIGERS

PAAL, PLANK, BETON = "sluis_paalhout", "sluis_deurhout", "sluis_deksteen"
WATER = 2                  # het water waar de natte rand bij hoort: de plas (Python/plas/sluis.py, Peil)
BOVEN = KADE + 0.03        # bovenkant van de betonnen rand
DIK = 0.18                 # m beton
BREED = 0.55               # m rand op de kade; ten zuiden van het haventje ligt op de luchtfoto een bredere strook
BREED_ZUID = 1.05
VOOR = 0.08                # m: zo ver steekt de rand over; een boot stuit op d = 0


def wand(t, van, tot, op, breed):
    """Een stuk kademuur van (d, a) naar (d, a). op = richting van het water, (d, a). De planken staan op de lijn waar een boot stuit."""
    van, tot, op = (np.asarray(q, float) for q in (van, tot, op))
    lang = np.linalg.norm(tot - van)
    e = (tot - van) / lang

    def blok(stof, l, uit, y, **k):
        p, q = van + e * l[0] + op * uit[0], van + e * l[1] + op * uit[1]
        t.blok(stof, sorted((p[0], q[0])), sorted((p[1], q[1])), y, water=WATER, **k)
    n = max(1, round(lang / 0.22))
    for i in range(n):      # staande planken, elk een beetje anders
        diep = t.r.uniform(0.0, 0.018)
        blok(PLANK, (lang * i / n + 0.003, lang * (i + 1) / n - 0.003), (-0.09, -0.012 - diep), (-1.7, BOVEN - DIK + 0.01), nerf=1)
    n = max(1, round(lang / 4.0))
    for i in range(n):      # gording: de liggende balk waar de planken tegen staan
        blok(PAAL, (lang * i / n + 0.004, lang * (i + 1) / n - 0.004), (-0.03, 0.045), (0.20, 0.38), nerf=0 if abs(e[0]) > 0.5 else 2, af=0.012)
    n = max(1, round(lang / 2.0))
    for i in range(n + 1):
        p = van + e * np.clip(lang * i / n, 0.12, lang - 0.12) + op * -0.02
        r = t.r.uniform(0.080, 0.092)
        t.pijp(PAAL, [(*p, -2.2), (*p, BOVEN - DIK - 0.005)], r, 12, water=WATER)
    n = max(1, round(lang / 1.5))
    for i in range(n):      # betonnen rand in stukken van anderhalve meter, met een kier
        h = BOVEN + t.r.uniform(-0.004, 0.004)
        blok(BETON, (lang * i / n + 0.004, lang * (i + 1) / n - 0.004), (-breed, VOOR + t.r.uniform(-0.004, 0.002)), (BOVEN - DIK, h), af=0.018)


def kades(t):
    a0, a1, kop = INHAM
    wand(t, (0.0, A0), (0.0, a0), (1, 0), BREED)
    wand(t, (0.0, a1), (0.0, A1), (1, 0), BREED_ZUID)
    wand(t, (kop, a0), (-BREED - 0.005, a0), (0, 1), 0.35)
    wand(t, (kop, a1), (-BREED_ZUID - 0.005, a1), (0, -1), 0.35)
    for a in (A0, A1):      # langs het land een smal bandje
        s = 1 if a < 0 else -1
        t.blok(BETON, (D0, -BREED_ZUID - 0.01), (a, a + s * 0.14), (-0.9, BOVEN - 0.02), water=WATER, tint=0.5)


def bolders(t):
    for a in BOLDERS:
        d, y = -0.30, BOVEN
        t.pijp("ijzer", [(d, a, y - 0.02), (d, a, y + 0.025)], 0.16, 18)
        t.pijp("ijzer", [(d, a, y), (d, a, y + 0.05), (d, a, y + 0.20), (d, a, y + 0.27), (d, a, y + 0.31), (d, a, y + 0.345)], (0.10, 0.078, 0.074, 0.11, 0.107, 0.066), 18)
        if t.r.random() < 0.6:      # een lijn die er nog omheen ligt
            h = np.linspace(0, 4 * np.pi, 33)
            t.pijp("touw", [(d + 0.09 * np.cos(q), a + 0.09 * np.sin(q), y + 0.10 + 0.012 * q) for q in h], 0.013, 6)


def ladders(t):
    for a in (-27.0, 7.0, 27.5):
        for z in (-0.19, 0.19):
            t.pijp("zink", [(0.10, a + z, -0.9), (0.10, a + z, BOVEN - 0.04), (0.10, a + z, BOVEN + 0.06), (-0.34, a + z, BOVEN + 0.06), (-0.38, a + z, BOVEN - 0.01)], 0.019, 8, strak=True, water=WATER)
        for y in np.arange(-0.75, BOVEN - 0.05, 0.28):
            t.pijp("zink", [(0.10, a - 0.19, y), (0.10, a + 0.19, y)], 0.014, 6, water=WATER)


def overgang(t):
    """De steiger ligt op een balk tegen de kade; een plaat van traanplaat dekt de kier af, op stalen hoeken met bouten."""
    for a in STEIGERS:
        t.blok(PAAL, (0.08, 0.20), (a - 1.02, a + 1.02), (DEK - 0.36, DEK - 0.20), nerf=2, water=WATER, af=0.012)
        for z in (-0.78, 0.78):
            t.blok("roest", (0.05, 0.08), (a + z - 0.06, a + z + 0.06), (DEK - 0.42, DEK - 0.05), water=WATER)
        t.blok("zink", (-0.30, 0.34), (a - 0.80, a + 0.80), (BOVEN + 0.004, BOVEN + 0.012))
        for d in (-0.25, 0.29):
            for z in (-0.72, 0.0, 0.72):
                t.pijp("ijzer", [(d, a + z, BOVEN + 0.010), (d, a + z, BOVEN + 0.018)], 0.016, 8)
        for i in range(9):      # de ruitjes van het traanplaat, net genoeg om licht te vangen
            for j in range(23):
                t.scheef("zink", (-0.25 + i * 0.0675, a - 0.77 + j * 0.07, BOVEN + 0.0125), (0.017, 0.0015, 0.004), 45 if (i + j) % 2 else -45)


def hekken(t):
    """Dubbelstaafmat tussen groene palen."""
    for a0, d0, a1, d1 in HEKKEN:
        van, tot = np.array([d0, a0]), np.array([d1, a1])
        lang = np.linalg.norm(tot - van)
        e = (tot - van) / lang
        dichtbij = max(d0, d1) > -20.0      # het hek aan het water zie je van dichtbij
        n = max(1, round(lang / 2.5))
        for i in range(n + 1):
            p = van + e * lang * i / n
            t.blok("hekgroen", (p[0] - 0.03, p[0] + 0.03), (p[1] - 0.03, p[1] + 0.03), (KADE - 0.05, KADE + 1.88))
        om, dik = (0.05, 0.0035) if dichtbij else (0.10, 0.005)
        for l in np.arange(om / 2, lang, om):
            p = van + e * l
            t.blok("hekgroen", (p[0] - dik, p[0] + dik), (p[1] - dik, p[1] + dik), (KADE + 0.05, KADE + 1.83))
        for y in np.arange(0.08, 1.82, 0.20 if dichtbij else 0.40):
            for z in (-0.007, 0.007):
                p, q = sorted((van[0], tot[0])), sorted((van[1], tot[1]))
                s = (z, 0.0) if abs(e[0]) < 0.5 else (0.0, z)
                t.blok("hekgroen", (p[0] + s[0] - 0.003, p[1] + s[0] + 0.003), (q[0] + s[1] - 0.003, q[1] + s[1] + 0.003), (KADE + y - 0.004, KADE + y + 0.004))


def alles(t):
    kades(t)
    bolders(t)
    ladders(t)
    overgang(t)
    hekken(t)
