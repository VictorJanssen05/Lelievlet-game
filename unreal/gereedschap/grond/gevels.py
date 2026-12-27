"""Zet de gevels in Bron/stad_*.glb, route_*.glb en harderhaven/stad_*.glb klaar voor het gevelmateriaal (Python/plas/gevel.py).

    python3 unreal/gereedschap/grond/gevels.py      (na export.gd, stad_dubbel.py en voor steigers/maak_steigers.py)
De export maakt voor elke kleur en bouwstijl een eigen materiaal met een plaatje van 4 x 4 ramen: gevel_g<stijl>_<r>_<g>_<b>. Hier wordt dat een onderdeel
"gevel", met in de uv's wat het materiaal moet weten:
  uv0  welk raam: naar rechts en omhoog, een per raam
  uv1  hoe breed en hoog een vak is in m; breedte met een min als het de andere kant op telt
  uv2  kleur (r * 100 + g * 10 + b, elk 0 tot 9) en stijl * 200 + een toevalsgetal van 0 tot 199 per gevel
  uv3  hoeveel ramen naast elkaar, en hoeveel verdiepingen tot aan de goot
De plaatjes van de gevels, het palet en de luchtfoto gaan weg: de materialen in Unreal gebruiken ze niet. Een tweede keer draaien verandert niets.
"""
import glob, os, sys
import numpy as np

import glb

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'LelievletUnreal', 'Bron')


def gevel(naam, V, N, U, F):
    """Van een materiaal: per hoekpunt van elke driehoek (punt, normaal, vier uv's)."""
    stijl, *rgb = (int(q) for q in naam[len('gevel_g'):].split('_'))
    p, n, u = V[F].astype(float), N[F[:, 0]].astype(float), U[F] * 4.0
    n[:, 1] = 0
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    langs = np.column_stack([n[:, 2], -n[:, 0]])
    a, y = np.einsum('ijk,ik->ij', p[:, :, [0, 2]], langs), p[:, :, 1]
    cx, cy = u[..., 0], -u[..., 1]
    # welk raam = plek langs de muur * kx + c0, en verdieping = hoogte * ky + c1
    m = np.stack([a - a.mean(1, keepdims=True), y - y.mean(1, keepdims=True), np.ones_like(a)], -1)
    goed = np.abs(np.linalg.det(m)) > 1e-7
    k = np.zeros((len(F), 3, 2))
    k[goed] = np.linalg.solve(m[goed], np.stack([cx, cy], -1)[goed])
    kx, ky = k[:, 0, 0], k[:, 1, 1]
    goed &= (np.abs(kx) > 0.05) & (np.abs(ky) > 0.05)
    kx, ky = np.where(goed, kx, 0.5), np.where(goed, ky, 0.35)
    begin = a.mean(1) - k[:, 2, 0] / kx
    vlak = np.einsum('ij,ij->i', p[:, 0, [0, 2]], n[:, [0, 2]])
    # dezelfde gevel: zelfde muur en zelfde begin
    sleutel = np.round(np.column_stack([begin * 5, vlak * 5, np.arctan2(n[:, 2], n[:, 0]) * 20, kx * 50])).astype(int)
    _, groep = np.unique(sleutel, axis=0, return_inverse=True)
    groep = groep.ravel()
    toeval = (np.abs(sleutel[:, 0] * 7919 + sleutel[:, 1] * 104729 + sum(rgb) * 31) >> 2) % 200
    aantal = groep.max() + 1
    rechts, links = np.full(aantal, -1e9), np.full(aantal, 1e9)
    np.maximum.at(rechts, groep, cx.max(1))
    np.minimum.at(links, groep, cx.min(1))
    # de goot is de laagste van de twee bovenhoeken; daarboven zit de punt van het dak
    top = np.full((aantal, 2), 0.0)
    for zij, grens in enumerate((links, rechts)):
        bij = np.abs(cx - grens[groep][:, None]) < 0.12
        np.maximum.at(top[:, zij], np.repeat(groep, 3)[bij.ravel()], cy.ravel()[bij.ravel()])
    lagen = np.maximum(np.round(top.min(1)), 1)
    drie = lambda w: np.repeat(np.asarray(w, float), 3)
    kleur = rgb[0] * 100 + rgb[1] * 10 + rgb[2]
    return np.column_stack([p.reshape(-1, 3), N[F].reshape(-1, 3), cx.ravel(), cy.ravel(), drie(1 / kx), drie(1 / np.abs(ky)), drie(np.full(len(F), kleur)),
                            drie(stijl * 200 + toeval), drie(np.maximum(np.round(rechts), 1)[groep]), drie(lagen[groep])]), goed


def main():
    for pad in sorted(q for w in ('stad_*', 'route_*', 'harderhaven/stad_*') for q in glob.glob(os.path.join(BRON, w + '.glb'))):
        delen = glb.lees(pad, True)
        gevels = [d for d in delen if d[0].startswith('gevel_g')]
        if not gevels:
            continue
        rijen, goed = zip(*(gevel(*d) for d in gevels))
        rij, F = np.unique(np.concatenate(rijen).astype('<f4'), axis=0, return_inverse=True)
        uit = [d for d in delen if not d[0].startswith('gevel_g')]
        uit.append(('gevel', rij[:, :3], rij[:, 3:6], rij[:, 6:8], F.reshape(-1, 3), rij[:, 8:10], rij[:, 10:12], rij[:, 12:14]))
        oud, goed = os.path.getsize(pad), np.concatenate(goed)
        nieuw = glb.schrijf(pad, os.path.basename(pad)[:-4], uit)
        print('%s: %d gevelkleuren samen, %d driehoeken (%d zonder raam), %.1f naar %.1f MB' % (
            os.path.relpath(pad, BRON), len(gevels), len(goed), (~goed).sum(), oud / 1e6, nieuw / 1e6))


if __name__ == '__main__':
    sys.exit(main())
