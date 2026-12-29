"""Wat de zeilen van Aphrodite uit haar model nodig hebben: per zeil het oppervlak, het midden en de lijn waar het om draait, en het zwaard aan lij.
Gebruikt door maak_aphrodite.py; gelezen door zeilkern/boten/zeiltuig.cpp ("zeilen" in motorboten.json). Zelfde assen als varen.py."""
import numpy as np


def midden(d):
    """Oppervlak en zwaartepunt van een stel driehoeken."""
    a = np.linalg.norm(np.cross(d[:, 1] - d[:, 0], d[:, 2] - d[:, 0]), axis=1) / 2
    return float(a.sum()), (d.mean(1) * a[:, None]).sum(0) / a.sum()


def zeil(d, as_x=None):
    """draai: x van de lijn waar het zeil om draait, op de hoogte van zijn midden. Bij het grootzeil de mast, bij de voorzeilen hun voorlijk."""
    a, m = midden(d)
    p = d.reshape(-1, 3)
    if as_x is None:
        hals, top = p[p[:, 0].argmax()], p[p[:, 1].argmax()]
        as_x = hals[0] + (top[0] - hals[0]) * (m[1] - hals[1]) / (top[1] - hals[1])
    return {"a": a, "y": float(m[1]), "x_as": float(as_x), "arm": float(as_x - m[0]), "hoog": float(np.ptp(p[:, 1]))}


def zwaard(blad, plek, as_, zak):
    """Het zwaard helemaal neer: gedraaid om zijn bout. Alleen wat onder water en onder de romp uit komt telt als vleugel."""
    c, s, k = np.cos(zak), np.sin(zak), as_ / np.linalg.norm(as_)
    p = blad.reshape(-1, 3) - plek
    p = p * c + np.cross(k, p) * s + (p @ k)[:, None] * k * (1 - c) + plek
    d = p.reshape(-1, 3, 3)
    y = np.arange(-2.5, 0.0, 0.02) + 0.01
    koorde, waar = np.zeros(len(y)), np.zeros(len(y))
    for i, h in enumerate(y):
        q = d[(d[:, :, 1].min(1) <= h) & (d[:, :, 1].max(1) > h)]
        x = [a[0] + (b[0] - a[0]) * (h - a[1]) / (b[1] - a[1]) for t in q for a, b in zip(t, np.roll(t, -1, 0)) if (a[1] <= h) != (b[1] <= h)]
        if x:
            koorde[i], waar[i] = np.ptp(x), (max(x) + min(x)) / 2
    a = koorde.sum() * 0.02
    return {"a": a, "x": float((koorde * waar).sum() * 0.02 / a), "y": float((koorde * y).sum() * 0.02 / a), "diep": float(-y[koorde > 0][0]), "z": float(abs(p[:, 2]).mean())}
