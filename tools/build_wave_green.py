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

Output: data/bootgolf_green.bin (float32, row-major [tau][r]) and data/bootgolf_green.json.
Needs numpy and scipy. Run: python3 tools/build_wave_green.py
"""
import json
import os
import numpy as np
from scipy.special import j0

G = 9.81
H = 2.0          # m, water depth of the Kralingse Plas around the sailing area (estimate)
# Match the transverse second moment of the submerged upright 900 kg hull.
# Gaussian var(z) = 2 A^2. See tests/test_bootgolven.gd.
A = 0.25449
R_MAX, TAU_MAX = 60.0, 20.0
NR, NT = 384, 256

w = np.linspace(1e-3, 12.5, 4000)
dw = w[1] - w[0]
# Newton also converges for long waves, where fixed point iteration oscillates.
k = np.maximum(w*w/G, w/np.sqrt(G*H))
for _ in range(8):
    th = np.tanh(k*H)
    k -= (k*th - w*w/G) / (th + k*H*(1-th**2))
dkdw = np.gradient(k, w)
weight = k * w * np.exp(-(k * A) ** 2) * dkdw * dw / (2.0 * np.pi)

r = np.linspace(0.0, R_MAX, NR)
tau = np.linspace(0.0, TAU_MAX, NT)
J = j0(np.outer(r, k))                     # [NR, NW]
T = np.empty((NT, NR), dtype=np.float32)
for i, t in enumerate(tau):
    T[i] = J @ (weight * np.sin(w * t))

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")
T.astype("<f4").tofile(os.path.join(root, "bootgolf_green.bin"))
with open(os.path.join(root, "bootgolf_green.json"), "w") as f:
    json.dump({"_uitleg": "Impulsrespons van het water voor bootgolven, gemaakt door tools/build_wave_green.py. Niet met de hand aanpassen.",
               "r_max": R_MAX, "tau_max": TAU_MAX, "nr": NR, "nt": NT, "A": A, "diepte": H, "g": G}, f, indent=1)
print("T max %.3f, file %d bytes" % (np.abs(T).max(), T.nbytes))
