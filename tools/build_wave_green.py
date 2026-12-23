#!/usr/bin/env python3
"""Tabulates the linear water-wave impulse response for boat waves (scripts/render/boat_waves.gd).

A boat presses on the water with a moving pressure p = rho g d(x, t) (d = local draft). In linear
potential flow the surface answer to that, per Fourier mode, is (Havelock; Cauchy-Poisson problem):

    eta_k'' + w^2 eta_k = -w^2 d_k,     w^2 = g k tanh(k H)          (finite depth H)

so a short press of volume V dt at a point gives the ring wave

    eta(r, tau) = -V dt * T(r, tau),
    T(r, tau)   = 1/(2 pi) * integral_0^inf  k J0(k r) w sin(w tau) exp(-(k A)^2) dk.

exp(-(k A)^2) is the footprint of one pressure source (a Gaussian of radius ~sqrt(2) A); the hull is
built from several of them along its length. Summing T over the track of every source gives the
whole Kelvin wake, including turns, speeding up and slowing down. Integrated over omega (k(w) from
the dispersion relation) so sin(w tau) is sampled evenly.

Two tables (float32, row-major [tau][r], with a .json next to it):
  data/bootgolf_green.bin   A = 0.45: what a lelievlet feels of its OWN old waves (boat physics, do not touch)
  data/bootgolf_spits.bin   A = 0.28: the waves you see and that other boats feel. A sharper press keeps the short
                            diverging waves, so the V shows and not only the transverse waves behind the stern.
Needs numpy and scipy. Run: python3 tools/build_wave_green.py [green|spits], then tools/build_wake_atlas.py
"""
import json
import os
import sys
import numpy as np
from scipy.special import j0

G = 9.81
H = 2.0          # m, water depth of the Kralingse Plas around the sailing area (estimate)
NAAM = sys.argv[1] if len(sys.argv) > 1 else "spits"
A = {"green": 0.45, "spits": 0.28}[NAAM]   # m, footprint radius of one pressure source (hull half-beam ~0.9 m, 7 sources)
R_MAX, TAU_MAX = 60.0, 20.0
NR, NT = 384, 256

w = np.linspace(1e-3, 10.0, 3000)
dw = w[1] - w[0]
k = w * w / G
for _ in range(60):
    k = w * w / (G * np.tanh(k * H))
dkdw = np.gradient(k, w)
weight = k * w * np.exp(-(k * A) ** 2) * dkdw * dw / (2.0 * np.pi)

r = np.linspace(0.0, R_MAX, NR)
tau = np.linspace(0.0, TAU_MAX, NT)
J = j0(np.outer(r, k))                     # [NR, NW]
T = np.empty((NT, NR), dtype=np.float32)
for i, t in enumerate(tau):
    T[i] = J @ (weight * np.sin(w * t))

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
T.astype("<f4").tofile(os.path.join(root, "bootgolf_%s.bin" % NAAM))
with open(os.path.join(root, "bootgolf_%s.json" % NAAM), "w") as f:
    json.dump({"_uitleg": "Impulsrespons van het water voor bootgolven, gemaakt door tools/build_wave_green.py. Niet met de hand aanpassen.",
               "r_max": R_MAX, "tau_max": TAU_MAX, "nr": NR, "nt": NT, "A": A, "diepte": H, "g": G}, f, indent=1)
print("T max %.3f, file %d bytes" % (np.abs(T).max(), T.nbytes))
