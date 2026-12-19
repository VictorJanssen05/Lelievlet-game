import trimesh, numpy as np, matplotlib, pickle
import os, gzip, shutil
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
A = lambda *p: os.path.join(ROOT, 'assets-src', *p)
T = lambda *p: os.path.join(ROOT, 'tools', *p)
P = lambda *p: os.path.join(ROOT, 'public', *p)
if not os.path.exists(T('kuip_v2.stl')):
    with gzip.open(A('kuip_v2.stl.gz')) as f, open(T('kuip_v2.stl'), 'wb') as o: shutil.copyfileobj(f, o)
matplotlib.use('Agg'); import matplotlib.pyplot as plt
from matplotlib.path import Path
m = trimesh.load(T('kuip_v2.stl'), force='mesh')
c = m.triangles_center
cx, cy, cz = c[:,0], c[:,1], c[:,2]
line_x = 1220 - (cz - 200) * (610 / 820)
rud = (np.abs(cy) < 45) & (((cx < line_x - 8) & ((cz > 200) | (cx < 1215))) | ((cz > 1010) & (cx > 630) & (cx < 1600)))
board_poly = Path([(3375, 55), (3495, -450), (4310, 5), (4085, 380), (3375, 55)])
inpoly = board_poly.contains_points(np.c_[cx, cz], radius=12) | board_poly.contains_points(np.c_[cx, cz], radius=-12)
brd = ((np.abs(cy) < 13.5) & inpoly) | ((np.abs(cy) < 13.5) & (cz < -15) & (cx > 3370) & (cx < 4330))
# keep the largest connected pieces of each selection
def clean(mask, keep_frac=0.02):
    sub = m.submesh([np.where(mask)[0]], append=True)
    comps = sub.split(only_watertight=False)
    big = max(len(p.faces) for p in comps)
    print('  pieces', len(comps), 'sizes', sorted([len(p.faces) for p in comps], reverse=True)[:6])
    return mask
print('rudder faces', rud.sum()); clean(rud)
print('board faces', brd.sum()); clean(brd)
np.save(T('rud.npy'), rud); np.save(T('brd.npy'), brd)
fig, ax = plt.subplots(2,1, figsize=(14,10))
for a, (i, j) in zip(ax, [(0, 2), (0, 1)]):
    hull = ~(rud | brd)
    a.scatter(c[hull][::6, i], c[hull][::6, j], s=0.05, c='0.6')
    a.scatter(c[rud][:, i], c[rud][:, j], s=0.2, c='r')
    a.scatter(c[brd][:, i], c[brd][:, j], s=0.2, c='b')
    a.set_aspect('equal'); a.grid(True)
plt.tight_layout(); plt.savefig(T('split.png'), dpi=70)
