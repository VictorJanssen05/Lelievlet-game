"""Rebuild the distant multiplayer wake after build_wave_green.py (numpy + scipy).
Same seven sources as BoatWaves.generic_sources, on steady, straight tracks.
16 speed slices of a symmetric half-wake. Axes in metres aft and outboard.
"""
import json
from pathlib import Path

import numpy as np
from scipy.ndimage import map_coordinates

DATA = Path(__file__).resolve().parents[1] / 'data'


def build():
    meta = json.loads((DATA / 'bootgolf_spits.json').read_text())
    tab = np.fromfile(DATA / 'bootgolf_spits.bin', '<f4').reshape(meta['nt'], meta['nr'])
    # Collocate the impulses at the middle of each 0.2 s emission interval.
    age = np.arange(.1, meta['tau_max'], .2)
    fade = np.clip((meta['tau_max'] - age) / 5., 0, 1)
    weight = .2 * fade**2 * (3 - 2*fade)
    aft, side = np.meshgrid(np.arange(128)*.25-4., np.arange(48)*.25)
    xo = np.arange(-3, 4) * 4.7 / 8
    vol = 1 - (xo / 2.35)**2
    k4 = 4 * meta['A']**2
    frames = []
    for speed in np.arange(.75, 4.51, .25):
        share = vol/vol.sum()
        s = np.clip((speed - .3)/.7, 0, 1)
        share[-1] += .13 * s*s*(3 - 2*s)      # GolfSporen.BOEG
        height = np.zeros_like(aft)
        for x, v in zip(xo, .90*share):
            r = np.hypot((aft+x)[..., None] - age*speed, side[..., None])
            uv = np.broadcast_arrays(age*(meta['nt']-1)/meta['tau_max'], r*(meta['nr']-1)/meta['r_max'])
            eta = map_coordinates(tab, uv, order=1)
            height += v*(np.exp(-((aft+x)**2+side**2)/k4)/(np.pi*k4) - (eta*weight).sum(axis=2))
        dy, dx = np.gradient(height, .25)
        dy[:, 0] = 0
        # Signed RGB8, exact zero at 128. Height in mm and slopes in 1/400.
        frames.append(np.stack((1000*height, 400*dx, 400*dy), axis=-1))
    np.clip(np.rint(frames)+128, 0, 255).astype('uint8').tofile(DATA / 'bootgolf_ver.bin')


if __name__ == '__main__':
    build()
