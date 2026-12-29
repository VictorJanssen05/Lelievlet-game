"""Bouwstenen voor het model van de Avontuur: vlakken, buizen, platen met gaten en letters, per stof verzameld in een Bak.

Alles in de assen van het schip: +x boeg, +y omhoog, +z stuurboord, in m. Elke stof wordt een vak in Unreal; plas/motorverf.py geeft er lak, rubber of staal aan.
"""
import json
import os
import struct

import numpy as np
from matplotlib.font_manager import FontProperties
from matplotlib.textpath import TextPath
from shapely.geometry import Polygon, box
from shapely.ops import unary_union
import mapbox_earcut

LETTERS = "/usr/share/fonts/truetype/liberation/Liberation%s.ttf"
VOUW = np.cos(np.radians(38.0))      # een scherpere hoek dan dit blijft een rand


def a3(p):
    return np.asarray(p, float).reshape(-1, 3)


def eenheid(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def draai(as_, hoek):
    x, y, z = eenheid(np.asarray(as_, float))
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(hoek) * k + (1 - np.cos(hoek)) * k @ k


class Bak:
    def __init__(self):
        self.delen = {}

    def erbij(self, stof, p, f, uv=None, n=None):
        """Driehoeken erbij; zonder n worden de normalen zacht waar de vlakken bijna doorlopen."""
        p, f = a3(p), np.asarray(f, int).reshape(-1, 3)
        plat = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
        goed = np.linalg.norm(plat, axis=1) > 1e-11
        f, plat = f[goed], plat[goed]
        if not len(f):
            return
        h = f.ravel()
        if n is None:
            vn = eenheid(plat)
            _, plek = np.unique(np.round(p, 5), axis=0, return_inverse=True)
            plek = plek.ravel()[h]
            wie = np.repeat(np.arange(len(f)), 3)
            volg = np.argsort(plek, kind="stable")
            begin = np.r_[0, np.flatnonzero(np.diff(plek[volg])) + 1, len(volg)]
            n = np.zeros((len(h), 3))
            for a, b in zip(begin[:-1], begin[1:]):
                w = volg[a:b]
                eigen = vn[wie[w]]
                n[w] = (eigen @ eigen.T > VOUW) @ plat[wie[w]]
            n = eenheid(n)
        else:
            n = eenheid(a3(n))[h]
        q = p[h]
        if uv is None:      # recht van opzij, in m
            as_ = np.abs(eenheid(plat)).argmax(1).repeat(3)
            uv = np.where((as_ == 1)[:, None], q[:, [0, 2]], np.where((as_ == 0)[:, None], q[:, [2, 1]], q[:, [0, 1]]))
        else:
            uv = np.asarray(uv, float).reshape(-1, 2)[h]
        self.delen.setdefault(stof, []).append((q, n, uv))

    def net(self, stof, g, dicht=False, om=False, uv=None):
        """Een rooster van punten [rij, kolom, 3]. dicht: de laatste kolom sluit aan op de eerste."""
        g = np.asarray(g, float)
        r, k = g.shape[:2]
        i = np.arange(r * k).reshape(r, k)
        if dicht:
            i = np.c_[i, i[:, :1]]
        a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
        f = np.r_[np.c_[a, b, c], np.c_[a, c, d]]
        self.erbij(stof, g.reshape(-1, 3), f[:, ::-1] if om else f, uv=uv)

    def snij(self, stof, g, stoffen, om=False):
        """Een net in stoffen verdelen langs vloeiende lijnen. stoffen: [(stof, functie van de punten)], waar de functie boven nul is hoort het bij die stof."""
        g = np.asarray(g, float)
        r, k = g.shape[:2]
        i = np.arange(r * k).reshape(r, k)
        a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
        p, f = g.reshape(-1, 3), np.r_[np.c_[a, b, c], np.c_[a, c, d]]
        f = f[:, ::-1] if om else f
        n = np.zeros_like(p)
        plat = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
        for h in range(3):
            np.add.at(n, f[:, h], plat)
        rest = np.concatenate([p, eenheid(n)], 1)[f]      # driehoek x hoek x (plek, normaal)
        for wat, fn in stoffen:
            binnen, rest = knip(rest, fn)
            if len(binnen):
                self.erbij(wat, binnen[:, :, :3], np.arange(len(binnen) * 3), n=binnen[:, :, 3:])
        if len(rest):
            self.erbij(stof, rest[:, :, :3], np.arange(len(rest) * 3), n=rest[:, :, 3:])

    def doos(self, stof, laag, hoog, schuin=0.004, m=None, om=(0, 0, 0)):
        """Een kist met afgeschuinde randen; m: draaiing, om het punt om."""
        a, b = np.minimum(laag, hoog).astype(float), np.maximum(laag, hoog).astype(float)
        c = min(schuin, *((b - a) / 2.01))
        hart, half = (a + b) / 2, (b - a) / 2
        p, f = [], []
        for as_ in range(3):
            u, w = (as_ + 1) % 3, (as_ + 2) % 3
            for t in (-1, 1):
                for su, sw in ((-1, -1), (1, -1), (1, 1), (-1, 1))[::t]:
                    q = np.zeros(3)
                    q[as_], q[u], q[w] = t * half[as_], su * (half[u] - c), sw * (half[w] - c)
                    p.append(q)
                f += [[len(p) - 4, len(p) - 3, len(p) - 2], [len(p) - 4, len(p) - 2, len(p) - 1]]
        p = np.array(p)
        # randen en hoeken: de bolle romp om de zes vlakken heen
        from scipy.spatial import ConvexHull
        h = ConvexHull(p)
        f = np.where((np.einsum("ij,ij->i", np.cross(p[h.simplices[:, 1]] - p[h.simplices[:, 0]], p[h.simplices[:, 2]] - p[h.simplices[:, 0]]), h.equations[:, :3]) > 0)[:, None], h.simplices, h.simplices[:, ::-1])
        p = p + hart
        if m is not None:
            p = (p - np.array(om)) @ np.asarray(m).T + np.array(om)
        self.erbij(stof, p, f)

    def buis(self, stof, lijn, r, hoeken=10, dicht=False, doppen=True):
        """Een ronde buis langs een lijn; r is een getal of een rij per punt."""
        lijn = a3(lijn)
        r = np.broadcast_to(np.asarray(r, float), len(lijn))
        t = eenheid(np.roll(lijn, -1, 0) - np.roll(lijn, 1, 0)) if dicht else eenheid(np.gradient(lijn, axis=0))
        u = np.cross(t[0], (0, 1, 0) if abs(t[0][1]) < 0.9 else (1, 0, 0))
        ring = []
        hoek = np.arange(hoeken) / hoeken * 2 * np.pi
        for k in range(len(lijn)):
            u = eenheid(u - t[k] * (u @ t[k]))
            w = np.cross(t[k], u)
            ring.append(lijn[k] + r[k] * (np.cos(hoek)[:, None] * u + np.sin(hoek)[:, None] * w))
        g = np.array(ring)
        if dicht:
            g = np.concatenate([g, g[:1]])
        self.net(stof, g, dicht=True)
        if doppen and not dicht:
            for ringen, om in ((g[0], False), (g[-1], True)):
                f = [[0, i, i + 1] for i in range(1, hoeken - 1)]
                self.erbij(stof, ringen, np.array(f)[:, ::-1] if not om else f)

    def draaivorm(self, stof, profiel, plek, as_=(0, 1, 0), hoeken=16):
        """Een gedraaid stuk: profiel is [(hoogte langs de as, straal)]."""
        as_ = eenheid(np.asarray(as_, float))
        u = eenheid(np.cross(as_, (1, 0, 0) if abs(as_[0]) < 0.9 else (0, 0, 1)))
        w = np.cross(as_, u)
        hoek = np.arange(hoeken) / hoeken * 2 * np.pi
        straal = np.cos(hoek)[:, None] * u + np.sin(hoek)[:, None] * w
        self.net(stof, np.array([np.asarray(plek, float) + h * as_ + max(r, 1e-4) * straal for h, r in profiel]), dicht=True)

    def plaat(self, stof, vlak, nul, u, v, dik=0.0, uv=None):
        """Een vlak met gaten (shapely) op nul + x u + y v. Met dik krijgt het een achterkant en randen; de voorkant ligt op het vlak."""
        nul, u, v = (np.asarray(q, float) for q in (nul, u, v))
        n = eenheid(np.cross(u, v))
        for g in getattr(vlak, "geoms", [vlak]):
            if g.geom_type != "Polygon" or g.area < 1e-8:
                continue
            p, f, ringen = vul(g)
            q = nul + p[:, :1] * u + p[:, 1:] * v
            self.erbij(stof, q, f, uv=None if uv is None else uv(p), n=np.tile(n, (len(q), 1)))
            if dik:
                self.erbij(stof, q - n * dik, f[:, ::-1], n=np.tile(-n, (len(q), 1)))
                for a, b in ringen:
                    rand = np.r_[np.arange(a, b), a]
                    self.net(stof, np.stack([q[rand] - n * dik, q[rand]]))

    def tekst(self, stof, tekst, nul, u, v, hoog, breed=None, vet="Sans-Bold", op=None):
        """Letters met de voet op nul. op: functie die (x, y) in m op een gebogen vlak legt, met zijn normaal."""
        vlak = letters(tekst, vet)
        schaal = hoog
        vlak = [Polygon(np.array(g.exterior.coords) * schaal, [np.array(i.coords) * schaal for i in g.interiors]) for g in vlak]
        if breed:
            lang = max(g.bounds[2] for g in vlak)
            vlak = [Polygon(np.array(g.exterior.coords) * (breed / lang, 1), [np.array(i.coords) * (breed / lang, 1) for i in g.interiors]) for g in vlak]
        for g in vlak:
            if op is None:
                self.plaat(stof, g, nul, u, v)
                continue
            for x0 in np.arange(np.floor(g.bounds[0] / 0.08), g.bounds[2] / 0.08):      # smalle stroken, dan buigen ze mee
                stuk = g.intersection(box(x0 * 0.08, -1, x0 * 0.08 + 0.08, 2))
                for s in getattr(stuk, "geoms", [stuk]):
                    if s.geom_type == "Polygon" and s.area > 1e-8:
                        p, f, _ = vul(s)
                        q, n = op(p)
                        self.erbij(stof, q, f, n=n)

    def spiegel(self, ander):
        """Alles uit ander erbij, aan de andere kant van het schip."""
        m = np.array([1.0, 1.0, -1.0])
        for stof, stukken in ander.delen.items():
            for p, n, uv in stukken:
                i = np.arange(len(p)).reshape(-1, 3)[:, ::-1].ravel()
                self.delen.setdefault(stof, []).append((p[i] * m, n[i] * m, uv[i]))

    def neem(self, ander):
        for stof, stukken in ander.delen.items():
            self.delen.setdefault(stof, []).extend(stukken)

    def schuif(self, naar):
        uit = Bak()
        uit.delen = {stof: [(p + np.array(naar, float), n, uv) for p, n, uv in stukken] for stof, stukken in self.delen.items()}
        return uit

    def driehoeken(self):
        return sum(len(p) // 3 for s in self.delen.values() for p, _, _ in s)

    def bewaar(self, pad, naam, stoffen, nul=(0, 0, 0)):
        """Schrijft het als glb weg, met nul als oorsprong. stoffen: glTF-materialen op naam, uit stoffen.py."""
        data, kop = bytearray(), dict(asset=dict(version="2.0", generator="maak_avontuur.py"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(name=naam, mesh=0)],
                                      accessors=[], bufferViews=[], materials=[], meshes=[dict(name=naam, primitives=[])], buffers=[{}])

        def erbij(w, soort, code, doel):
            data.extend(b"\0" * (-len(data) % 4))
            kop["bufferViews"].append(dict(buffer=0, byteOffset=len(data), byteLength=w.nbytes, **({"target": doel} if doel else {})))
            data.extend(w.tobytes())
            if soort:
                kop["accessors"].append(dict(bufferView=len(kop["bufferViews"]) - 1, componentType=code, count=len(w), type=soort))
                if soort == "VEC3":
                    kop["accessors"][-1].update(min=w.min(0).tolist(), max=w.max(0).tolist())
            return len(kop["accessors"] if soort else kop["bufferViews"]) - 1

        for stof in sorted(self.delen):
            p, n, uv = (np.concatenate(q) for q in zip(*self.delen[stof]))
            alles = np.concatenate([p - np.array(nul), n, uv], 1).astype("<f4")
            uniek, i = np.unique(np.round(alles, 5), axis=0, return_inverse=True)
            uniek = uniek.astype("<f4")
            stel = {k: v for k, v in stoffen[stof].items() if k != "plaatjes"}
            for soort, png in stoffen[stof].get("plaatjes", {}).items():
                kop.setdefault("images", []).append(dict(name=stof + "_" + soort, mimeType="image/png", bufferView=erbij(np.frombuffer(png, "u1"), None, 0, None)))
                kop.setdefault("samplers", [dict(wrapS=10497, wrapT=10497, magFilter=9729, minFilter=9987)])
                kop.setdefault("textures", []).append(dict(source=len(kop["images"]) - 1, sampler=0))
                plek = dict(index=len(kop["textures"]) - 1)
                if soort == "kleur":
                    stel["pbrMetallicRoughness"] = dict(stel["pbrMetallicRoughness"], baseColorTexture=plek)
                else:
                    stel["normalTexture"] = plek
            kop["materials"].append(dict(stel, name=stof))
            kop["meshes"][0]["primitives"].append(dict(attributes=dict(POSITION=erbij(uniek[:, :3], "VEC3", 5126, 34962), NORMAL=erbij(uniek[:, 3:6], "VEC3", 5126, 34962), TEXCOORD_0=erbij(uniek[:, 6:], "VEC2", 5126, 34962)),
                                                       indices=erbij(i.ravel().astype("<u4"), "SCALAR", 5125, 34963), material=len(kop["materials"]) - 1))
        data.extend(b"\0" * (-len(data) % 4))
        kop["buffers"][0]["byteLength"] = len(data)
        j = json.dumps(kop, separators=(",", ":")).encode()
        j += b" " * (-len(j) % 4)
        with open(os.path.join(pad, naam + ".glb"), "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(data)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(data), b"BIN\0") + data)


def knip(d, fn):
    """Driehoeken (n x 3 x getallen) splitsen langs fn = 0. Geeft (fn > 0, de rest)."""
    if not len(d):
        return d, d
    w = fn(d[:, :, :3].reshape(-1, 3)).reshape(-1, 3)
    w = np.where(np.abs(w) < 1e-6, 1e-6, w)
    uit = {True: [d[(w > 0).all(1)]], False: [d[(w < 0).all(1)]]}
    half = ~((w > 0).all(1) | (w < 0).all(1))
    for t, q in zip(d[half], w[half]):
        k = next(i for i in range(3) if (q[i] > 0) != (q[i - 1] > 0) and (q[i] > 0) != (q[i - 2] > 0))      # de hoek die alleen staat
        a, b, c = t[k], t[(k + 1) % 3], t[(k + 2) % 3]
        ab, ac = a + (b - a) * q[k] / (q[k] - q[(k + 1) % 3]), a + (c - a) * q[k] / (q[k] - q[(k + 2) % 3])
        uit[bool(q[k] > 0)].append(np.array([[a, ab, ac]]))
        uit[not q[k] > 0].append(np.array([[ab, b, c], [ab, c, ac]]))
    return np.concatenate(uit[True]), np.concatenate(uit[False])


def vul(g):
    """Driehoeken in een veelhoek: punten, driehoeken linksom, en waar elke rand begint en eindigt."""
    from shapely.geometry.polygon import orient
    g = orient(g)
    ringen = [np.array(r.coords)[:-1] for r in (g.exterior, *g.interiors)]
    eind = np.cumsum([len(r) for r in ringen])
    p = np.concatenate(ringen)
    f = mapbox_earcut.triangulate_float64(p, eind.astype(np.uint32)).reshape(-1, 3).astype(int)
    a, b, c = p[f[:, 0]], p[f[:, 1]], p[f[:, 2]]
    om = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0]) < 0
    f[om] = f[om][:, ::-1]
    return p, f, list(zip(np.r_[0, eind[:-1]], eind))


def rond(x0, y0, x1, y1, r, stappen=5):
    """Een rechthoek met ronde hoeken."""
    return box(x0 + r, y0 + r, x1 - r, y1 - r).buffer(r, quad_segs=stappen)


def letters(tekst, vet="Sans-Bold"):
    """Veelhoeken met de voet op 0 en een hoofdletter 1 hoog."""
    f = FontProperties(fname=LETTERS % vet)
    hoog = TextPath((0, 0), "H", size=100, prop=f).get_extents().y1
    uit = None
    for r in TextPath((0, 0), tekst, size=100, prop=f).to_polygons(closed_only=True):
        if len(r) > 3:
            q = Polygon(np.array(r) / hoog).buffer(0)
            uit = q if uit is None else uit.symmetric_difference(q)      # een gat ligt binnen de letter
    uit = unary_union(uit).simplify(0.004)
    return list(getattr(uit, "geoms", [uit]))
