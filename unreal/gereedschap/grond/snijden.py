"""Vlakken in vakjes snijden en in driehoeken verdelen: vlak bij het water 2 m, verder weg 4 m."""
import mapbox_earcut
import numpy as np
import shapely


def cellen(fijn):
    """Vakjes als (x0, z0, x1, z1); fijn: 600 x 600, True waar de vakjes klein zijn."""
    j, i = np.nonzero(~fijn)
    uit = [np.column_stack([i, j, i + 1, j + 1]) * 4.0 - 1200]
    j, i = np.nonzero(fijn)
    for a in (0, 1):
        for b in (0, 1):
            x, z = i * 4.0 - 1200 + a * 2, j * 4.0 - 1200 + b * 2
            uit.append(np.column_stack([x, z, x + 2, z + 2]))
    return np.concatenate(uit)


class Snijder:
    def __init__(self, vakjes):
        self.vak = vakjes
        self.doos = shapely.box(*vakjes.T)
        self.boom = shapely.STRtree(self.doos)

    def deel(self, vlak):
        """Punten (x, z) en driehoeken van een vlak."""
        shapely.prepare(vlak)
        i = self.boom.query(vlak, predicate='intersects')
        heel = shapely.contains(vlak, self.doos[i])
        a = self.vak[i[heel]]
        n = len(a)
        P = [a[:, [0, 1, 0, 3, 2, 3, 2, 1]].reshape(-1, 2)]
        k = np.arange(n)[:, None] * 4
        F = [np.concatenate([k + [0, 1, 2], k + [0, 2, 3]])]
        m = 4 * n
        stuk = shapely.get_parts(shapely.intersection(vlak, self.doos[i[~heel]]))
        stuk = stuk[(shapely.get_type_id(stuk) == 3) & (shapely.area(stuk) > 1e-5)]
        for q in shapely.orient_polygons(stuk):
            ringen = [shapely.get_coordinates(r)[:-1] for r in (q.exterior, *q.interiors)]
            v = np.concatenate(ringen)
            t = mapbox_earcut.triangulate_float64(v, np.cumsum([len(r) for r in ringen]).astype(np.uint32)).reshape(-1, 3)
            P.append(v)
            F.append(t.astype(np.int64) + m)
            m += len(v)
        P, F = np.concatenate(P), np.concatenate(F)
        a, b, c = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]
        s = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
        F[s > 0] = F[s > 0][:, ::-1]      # van boven gezien tegen de klok in
        return P, F[np.abs(s) > 1e-7]


def samen(P, *rest, F):
    """Gelijke punten een keer; P en rest per punt."""
    alles = np.column_stack([P, *rest])
    _, eerste, naar = np.unique(np.round(alles * 1000).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    return [q[eerste] for q in (P, *rest)], naar.ravel()[F]


def rand(vlak, stap=2.0):
    """De rand van een vlak als losse stukjes (van, naar), met het vlak links; geknipt op de vakjes, zodat het de hoogte volgt."""
    uit = []
    for r in (vlak.exterior, *vlak.interiors):
        c = shapely.get_coordinates(shapely.segmentize(r, stap))
        uit.append(np.stack([c[:-1], c[1:]], 1))
    return np.concatenate(uit)
