"""Afgemeerde boten, woonboten en schepen -> data/harderhaven/boten.json, uit de luchtfoto (PDOK, vroeg voorjaar 2026).

Alles wat in het water (BGT) licht afsteekt en geen steiger, brug of gebouw is, wordt een rechthoek met plek, richting, maat en
gemiddelde kleur. Een donkere boot op donker water mist het script; het zijn dus eerder te weinig boten dan te veel."""
import json, os, sys
import numpy as np, shapely
from PIL import Image
from scipy import ndimage as nd
from shapely.geometry import MultiPoint, Polygon
from shapely.ops import unary_union
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'omgeving'))
import plek, raster as R

H = plek.GROND
PER_M = 4
# hier bouwt het spel zelf (haven van de zeilschool, bruggen) of beweegt er iets
NIET = [Polygon([(-440, -400), (-355, -470), (-300, -470), (-300, -360), (-400, -340)]), Polygon([(-700, 120), (-540, 130), (-540, 280), (-700, 280)]),
        Polygon([(-200, 470), (-60, 470), (-60, 640), (-200, 640)])]
# donkere daken op donker water: met de hand opgemeten op dezelfde foto
WOONBOTEN = [('woonboot', -463, -153.5, 0.85, 17, 8, '#4a4038'), ('woonboot', -533, -89.5, 0.85, 23, 8.5, '#4b4340'), ('woonboot', -551, -69, 0.85, 18, 9, '#4c5256')]


def rechthoek(px):
    r = MultiPoint(px[:, ::-1] / PER_M - H + 0.125).minimum_rotated_rectangle
    if r.geom_type != 'Polygon':
        return None
    c = np.array(r.exterior.coords)
    a, b = c[1] - c[0], c[2] - c[1]
    la, lb = np.hypot(*a), np.hypot(*b)
    if la < lb:
        a, la, lb = b, lb, la
    return r.centroid.x, r.centroid.y, float(np.arctan2(-a[1], a[0])), float(la), float(lb)


def main():
    foto = R.foto(H, PER_M)
    n = foto.size[0]
    m = Image.new('L', (n, n), 0)
    water = unary_union([g.buffer(0) for g, p in R.lees_bgt('waterdeel') if p.get('relatieve_hoogteligging') == 0]).buffer(-0.4)
    dicht = [g.buffer(0.5) for k in ('overbruggingsdeel', 'kunstwerkdeel_vlak', 'pand', 'overigbouwwerk') for g, p in R.lees_bgt(k)]
    R.teken(m, [water], 255, H, PER_M)
    R.teken(m, dicht + NIET, 0, H, PER_M)
    vrij = np.asarray(m) > 0
    f = np.asarray(foto)
    kleur = nd.uniform_filter(f.astype(np.float32), (3, 3, 0))
    licht = kleur.max(2) > 96
    licht &= vrij
    # riet en ondiepe bodem zijn egaal bruin; een boot heeft een scherpe rand en ligt los
    hart = nd.binary_erosion(licht, iterations=2)
    lab, k = nd.label(hart)
    vol = nd.distance_transform_edt(lab == 0, return_distances=False, return_indices=True)
    lab2 = np.where(licht & (nd.distance_transform_edt(lab == 0) < 4), lab[tuple(vol)], 0)
    sdf = R.plas_sdf(int(2 * H))
    uit = [list(w) for w in WOONBOTEN]
    for i, s in enumerate(nd.find_objects(lab2)):
        if s is None:
            continue
        q = np.argwhere(lab2[s] == i + 1)
        if len(q) < 60:
            continue
        r = rechthoek(q + [s[0].start, s[1].start])
        if r is None:
            continue
        x, z, yaw, l, b = r
        vulling = len(q) / PER_M ** 2 / (l * b)
        if l < 3.6 or l > 130 or b < 1.3 or vulling < 0.55 or l / b < 1.7 or l / b > 9.5 or b > 13:
            continue
        kl = np.median(f[s][lab2[s] == i + 1], 0)
        bij_wal = sdf[int(z + H), int(x + H)] > -b / 2 - 1.5
        if bij_wal and kl[0] > kl[2] * 1.08 and kl.max() < 190:      # rietkraag of oever
            continue
        soort = 'schip' if l > 26 else 'woonboot' if b > 4.6 and l > 13 and vulling > 0.85 and -600 < x < -430 and z < 0 else 'boot'
        if soort == 'boot' and l > 17 and b < 3:
            continue
        uit.append([soort, round(x, 1), round(z, 1), round(yaw, 3), round(l, 1), round(b, 1), '#%02x%02x%02x' % tuple(int(v) for v in kl)])
    json.dump({'bron': 'luchtfoto PDOK 2026 (CC BY 4.0), water BGT (CC0)', 'boten': uit}, open(os.path.join(plek.UIT, 'boten.json'), 'w'), separators=(',', ':'))
    print(len(uit), {k: sum(u[0] == k for u in uit) for k in ('boot', 'woonboot', 'schip')})
    if 'proef' in sys.argv:
        from PIL import ImageDraw
        d = ImageDraw.Draw(foto)
        for soort, x, z, yaw, l, b, _ in uit:
            a = np.array([np.cos(yaw), -np.sin(yaw)]) * l / 2
            c = np.array([np.sin(yaw), np.cos(yaw)]) * b / 2
            h = [(np.array([x, z]) + p * a + q * c + H) * PER_M for p, q in ((1, 1), (1, -1), (-1, -1), (-1, 1), (1, 1))]
            d.line([tuple(v) for v in h], fill={'boot': 'red', 'woonboot': 'yellow', 'schip': 'cyan'}[soort], width=2)
        foto.save(os.path.join(plek.CACHE, 'proef_boten.jpg'), quality=85)


if __name__ == '__main__':
    main()
