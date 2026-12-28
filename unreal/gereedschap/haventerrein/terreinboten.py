"""Bootjes op de kant: kajaks op een stapel, een vlet onder een dekzeil, een sloep op een trailer en een lege trailer."""
import numpy as np

from terreinplek import KADE


def romp(t, stof, plek, graden, lang, breed, hoog, zeeg=0.0, spits=1.0, ringen=17, hoeken=9, dek=None, bol=0.0, om=False):
    """Een romp van spanten. plek = (d, a, y van de kiel), graden = waar de boeg heen wijst. dek: stof van de bovenkant, bol: hoe ver die omhoog komt. om: ligt ondersteboven."""
    d, a, y = plek
    h = np.radians(graden)
    s = np.linspace(-1, 1, ringen)
    vorm = np.where(s > 0, 1 - np.abs(s) ** 2.2, 1 - spits * np.abs(s) ** 2.6)
    vorm = np.maximum(vorm, 0.02)
    kiel = hoog * 0.55 * np.abs(s) ** 4
    boven = hoog + zeeg * s ** 2
    q = np.linspace(0, np.pi, hoeken)
    net = []
    for i in range(ringen):
        x = s[i] * lang / 2
        z = np.cos(q) * breed / 2 * vorm[i]
        w = boven[i] - (boven[i] - kiel[i]) * np.sin(q) ** 0.6
        net.append(np.array([t.s.plek(d + x * np.cos(h) - zz * np.sin(h), a + x * np.sin(h) + zz * np.cos(h), y + (hoog + zeeg - ww if om else ww)) for zz, ww in zip(z, w)]))
    net = np.array(net)
    midden = net.mean((0, 1))
    _huid(t, stof, net, midden)
    if spits < 0.95:      # de spiegel
        achter = net[1].mean(0) - net[0].mean(0)
        t.vlak(stof, net[0], -achter / np.linalg.norm(achter))
    if dek:
        kap = []
        for i in range(ringen):
            links, rechts = net[i][0], net[i][-1]
            f = np.linspace(0, 1, 5)
            kap.append([links + (rechts - links) * g + np.array([0, (-1 if om else 1) * bol * vorm[i] ** 0.5 * (1 - abs(2 * g - 1)), 0]) for g in f])
        _huid(t, dek, np.array(kap), midden)
        if spits < 0.95:
            t.vlak(dek, kap[0], -achter / np.linalg.norm(achter))


def _huid(t, stof, net, midden):
    """Vlakken tussen de spanten, met normalen die over de naden doorlopen."""
    dl, dq = np.gradient(net, axis=0), np.gradient(net, axis=1)
    n = np.cross(dl, dq)
    n /= np.maximum(np.linalg.norm(n, axis=2), 1e-9)[..., None]
    if (n * (net - midden)).sum() < 0:
        n = -n
    tint = t.r.random()
    for i in range(len(net) - 1):
        for j in range(net.shape[1] - 1):
            k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            p = np.array([net[w] for w in k])
            if np.linalg.norm(np.cross(p[1] - p[0], p[2] - p[0])) + np.linalg.norm(np.cross(p[2] - p[0], p[3] - p[0])) < 1e-7:
                continue
            t.vlak(stof, p, np.array([n[w] for w in k]), np.array([(w[0] * 0.3, w[1] * 0.12) for w in k]), tint=tint)


def kajak(t, stof, plek, graden, lang, breed=0.66, hoog=0.27):
    """Een zitopkajak van gegoten kunststof: spits aan beide kanten, met een kuip voor de zitter, twee goten voor de benen, een bak achterin en handvatten."""
    d, a, y = plek
    h = np.radians(graden)
    glad = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    kuil = lambda x, van, tot, rand: glad((x - van) / rand) * glad((tot - x) / rand)
    hier = lambda x, z, w: (d + x * np.cos(h) - z * np.sin(h), a + x * np.sin(h) + z * np.cos(h), y + w)
    zet = lambda *p: t.s.plek(*hier(*p))
    s = np.sin(np.linspace(-np.pi / 2, np.pi / 2, 35))      # dichter bij elkaar waar hij spits toeloopt
    half = breed / 2 * np.maximum(1 - np.abs(s + 0.04 * (1 - s * s)) ** 2.3, 0.0) ** 0.8 + 0.012
    half[[0, -1]] = 0.001      # daar komt hij dicht
    boord = hoog * 0.80 + 0.11 * np.abs(s) ** 3
    kiel = 0.20 * np.abs(s) ** 5
    q = np.linspace(0, np.pi, 11)
    onder = np.array([[zet(s[i] * lang / 2, np.cos(u) * half[i], boord[i] - (boord[i] - kiel[i]) * np.sin(u) ** 0.55) for u in q] for i in range(len(s))])
    midden = onder.mean((0, 1))
    _huid(t, stof, onder, midden)
    v = np.linspace(-1, 1, 15)
    dek = []
    for i, x in enumerate(s):
        bol = 0.045 * np.sqrt(np.maximum(1 - v * v, 0))
        kuip = 0.15 * kuil(x, -0.30, 0.04, 0.10) * kuil(np.abs(v), -1.0, 0.80, 0.22)
        been = 0.12 * kuil(x, 0.02, 0.62, 0.10) * kuil(np.abs(v), 0.12, 0.80, 0.20)
        bak = 0.10 * kuil(x, -0.82, -0.40, 0.08) * kuil(np.abs(v), -1.0, 0.72, 0.22)
        dek.append([zet(x * lang / 2, -w * half[i], boord[i] + b) for w, b in zip(v, bol - np.maximum.reduce([kuip, been, bak]))])
    dek = np.array(dek)
    _huid(t, stof, dek, midden - np.array([0, 3.0, 0]))      # de kuilen kijken ook omhoog
    for kant in (-1, 1):
        x = kant * lang / 2
        t.pijp("band", [hier(x * f, 0, hoog * 0.80 + w) for f, w in ((0.90, 0.105), (0.92, 0.150), (0.985, 0.165), (1.0, 0.100))], 0.012, 6)


def kajaks(t):
    """Twee stapels zitopkajaks tegen het hoofdgebouw, zoals op de luchtfoto: oranje, rood en geel."""
    kleur = ("oranje", "oranje", "rood", "geel", "oranje", "geel", "rood", "oranje")
    for nr, (d, a) in enumerate(((-14.6, -1.35), (-11.4, -1.35))):
        for z in (-1.0, 1.0):      # rek van twee liggers met staanders
            t.blok("sluis_paalhout", (d - 1.45, d + 1.45), (a + z - 0.045, a + z + 0.045), (KADE + 0.10, KADE + 0.19), nerf=0)
            for x in (-1.40, 0.0, 1.40):
                t.blok("sluis_paalhout", (d + x - 0.045, d + x + 0.045), (a + z - 0.045, a + z + 0.045), (KADE, KADE + (1.15 if x else 0.10)), nerf=1)
        for laag in range(3):
            for i in range(4 if laag < 2 else 3 - nr):
                x = d - 1.02 + i * 0.68 + t.r.uniform(-0.04, 0.04) + (0.2 if laag == 2 else 0)
                stof = kleur[(i * 3 + laag * 2 + nr) % len(kleur)]
                kajak(t, stof, (x, a + t.r.uniform(-0.1, 0.1), KADE + 0.20 + laag * 0.30), 90 + t.r.uniform(-2.5, 2.5), t.r.uniform(3.2, 3.7))


def wiel(t, d, a, graden, straal=0.27, dik=0.16):
    h = np.radians(graden)
    q = np.array([-np.sin(h), np.cos(h)])
    p = [(d + q[0] * z, a + q[1] * z, KADE + straal) for z in (-dik / 2, -dik / 3, dik / 3, dik / 2)]
    t.pijp("band", p, (straal * 0.90, straal, straal, straal * 0.90), 20)
    for z in (-1, 1):
        t.pijp("zink", [(d + q[0] * z * (dik / 2 - 0.01), a + q[1] * z * (dik / 2 - 0.01), KADE + straal), (d + q[0] * z * (dik / 2 + 0.012), a + q[1] * z * (dik / 2 + 0.012), KADE + straal)], (straal * 0.56, straal * 0.50), 14)


def trailer(t, d, a, graden, lang=5.0, breed=1.7):
    """Verzinkte boottrailer: twee liggers die naar de dissel lopen, dwarsbalken met kielrollen, wielen onder spatborden. De dissel wijst naar graden."""
    h = np.radians(graden)

    def p(l, z, y):
        return d + l * np.cos(h) - z * np.sin(h), a + l * np.sin(h) + z * np.cos(h), KADE + y
    b = breed / 2 - 0.2
    for z in (-1, 1):
        t.pijp("zink", [p(-lang / 2, z * b, 0.45), p(lang * 0.18, z * b, 0.45), p(lang / 2, z * 0.05, 0.45)], 0.035, 8, strak=True)
        wiel(t, *p(-0.45, z * (breed / 2 + 0.03), 0)[:2], graden)
        boog = np.linspace(0.15, np.pi - 0.15, 9)
        for q0, q1 in zip(boog, boog[1:]):
            r = 0.35
            hoek = [(-0.45 + r * np.cos(w), z * (breed / 2 + 0.03) + u, 0.27 + r * np.sin(w)) for w, u in ((q0, -0.11), (q1, -0.11), (q1, 0.11), (q0, 0.11))]
            v = [t.s.plek(*p(*w)) for w in hoek]
            n = t.e[1]
            t.vlak("zwart", v, n)
            t.vlak("zwart", v, -n)
        t.pijp("zink", [p(-lang / 2 + 0.6, z * 0.45, 0.45), p(-lang / 2 + 0.6, z * 0.45, 0.74)], 0.025, 8)
        t.scheef("zwart", p(-0.3, z * 0.45, 0.76), (1.0, 0.03, 0.05), graden)
    t.pijp("zink", [p(-0.45, -breed / 2, 0.27), p(-0.45, breed / 2, 0.27)], 0.03, 8)
    for l in (-lang / 2, -lang / 4, 0.0, lang * 0.2):
        t.pijp("zink", [p(l, -b, 0.45), p(l, b, 0.45)], 0.028, 8)
        t.pijp("zwart", [p(l, -0.11, 0.53), p(l, 0.0, 0.53), p(l, 0.11, 0.53)], (0.055, 0.03, 0.055), 10)
    t.pijp("zink", [p(lang * 0.38, 0, 0.45), p(lang * 0.38, 0, 0.95)], 0.03, 8)      # lierpaal
    t.pijp("ijzer", [p(lang * 0.38, -0.08, 0.88), p(lang * 0.38, 0.08, 0.88)], 0.06, 10)
    t.pijp("zink", [p(lang * 0.45, 0.0, 0.50), p(lang * 0.45, 0.0, 0.10)], 0.022, 8)      # neuswiel
    t.pijp("band", [p(lang * 0.45, -0.03, 0.09), p(lang * 0.45, 0.03, 0.09)], 0.09, 12)
    t.pijp("ijzer", [p(lang * 0.5 - 0.04, 0, 0.47), p(lang * 0.5 + 0.10, 0, 0.47)], (0.035, 0.05), 10)


def bokken(t, d, a, graden, plekken, hoog):
    h = np.radians(graden)
    for l in plekken:
        t.scheef("sluis_paalhout", (d + l * np.cos(h), a + l * np.sin(h), KADE + hoog / 2), (0.09, hoog / 2, 0.45), graden, nerf=2)


def alles(t):
    kajaks(t)
    # noordkant: een vlet onder een donker dekzeil en een lege trailer ernaast
    bokken(t, -5.9, -21.0, 90, (-1.3, 1.3), 0.28)
    romp(t, "stella_blauw", (-5.9, -21.0, KADE + 0.26), 90, 5.5, 1.9, 0.78, 0.22, 0.55, dek="dekzeil", bol=0.42)
    trailer(t, -3.0, -25.3, 90)
    # aan de rand van het gras: een witte sloep op zijn trailer
    trailer(t, -8.3, -3.1, 98, 5.2, 1.8)
    romp(t, "polyester", (-8.33, -3.3, KADE + 0.60), 98, 5.0, 1.8, 0.72, 0.18, 0.45, dek="zeilblauw", bol=0.16)
