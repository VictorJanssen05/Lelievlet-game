import trimesh, numpy as np, json, struct, fast_simplification
import os, gzip, shutil
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
A = lambda *p: os.path.join(ROOT, 'assets-src', *p)
T = lambda *p: os.path.join(ROOT, 'tools', *p)
P = lambda *p: os.path.join(ROOT, 'public', *p)
if not os.path.exists(T('kuip_v2.stl')):
    with gzip.open(A('kuip_v2.stl.gz')) as f, open(T('kuip_v2.stl'), 'wb') as o: shutil.copyfileobj(f, o)
os.makedirs(T('out'), exist_ok=True)
m = trimesh.load(T('kuip_v2.stl'), force='mesh')
rud = np.load(T('rud.npy')); brd = np.load(T('brd.npy'))
hullmask = ~(rud | brd)
V = m.vertices
XC = 3475.0
# bottom of keel near midships (centreline, outside)
mid = V[(np.abs(V[:,0]-3000) < 150) & (np.abs(V[:,1]) < 60)]
keel = mid[:,2].min()
YOFF = -0.24 - keel/1000
print('keel z', keel, 'YOFF', YOFF)
def to_game(p): return np.c_[(p[:,0]-XC)/1000, p[:,2]/1000 + YOFF, -p[:,1]/1000]

def sub(mask):
    s = m.submesh([np.where(mask)[0]], append=True); return s
def decimate(mesh, target):
    if len(mesh.faces) <= target: return mesh
    v, f = fast_simplification.simplify(mesh.vertices.astype(np.float32), mesh.faces.astype(np.int32), target_reduction=1 - target/len(mesh.faces))
    return trimesh.Trimesh(v, f, process=True)

# floorboards (vlonders): aft port + aft starboard + front starboard exist; mirror the front starboard one to port
cc = m.triangles_center
fb_front = hullmask & (cc[:,0] > 3395) & (cc[:,0] < 4795) & (cc[:,1] < -42) & (cc[:,1] > -632) & (cc[:,2] > 142) & (cc[:,2] < 202)
fb = sub(fb_front); fbv = fb.vertices.copy(); fbv[:,1] *= -1
fb_copy = trimesh.Trimesh(fbv, fb.faces[:, ::-1], process=False)
_hullsrc = trimesh.util.concatenate([sub(hullmask), fb_copy])
print('floorboard faces copied', len(fb.faces))
def in_floorboard(c):
    a = (c[:,0] > 2040) & (c[:,0] < 3400) & (np.abs(c[:,1]) > 60) & (np.abs(c[:,1]) < 610) & (c[:,2] > 140) & (c[:,2] < 226)
    f = (c[:,0] > 3395) & (c[:,0] < 4795) & (np.abs(c[:,1]) > 42) & (np.abs(c[:,1]) < 632) & (c[:,2] > 142) & (c[:,2] < 202)
    return a | f
hull = decimate(_hullsrc, 110000)
hull_lo = decimate(_hullsrc, 7000)
rudm = decimate(sub(rud), 5000)
brdm = decimate(sub(brd), 1500)
print('faces', len(hull.faces), len(rudm.faces), len(brdm.faces))

# envelope from original hull verts
HV = V[np.isin(np.arange(len(V)), np.unique(m.faces[hullmask]))]
def envelope():
    bx = np.round(HV[:,0]/25).astype(int); bz = np.round(HV[:,2]/25).astype(int)
    env = {}
    for a, b, y in zip(bx, bz, np.abs(HV[:,1])):
        k = (a, b)
        if y > env.get(k, -1): env[k] = y
    return env
env = envelope()
sheer = {}
for a, z, y in zip(np.round(HV[:,0]/50).astype(int), HV[:,2], np.abs(HV[:,1])):
    if y > 150 and z > sheer.get(a, -1e9): sheer[a] = z

PAL = {'red':0, 'yellow':1, 'beige':2, 'wood':3, 'dark':4, 'brown':5}
def colour_hull(mesh):
    # outer skin = a ray along +normal or -normal escapes without hitting the hull again
    p = mesh.vertices; n = mesh.vertex_normals
    ri = trimesh.ray.ray_triangle.RayMeshIntersector(mesh)
    side = np.c_[np.zeros(len(p)), np.where(p[:,1] >= 0, 1.0, -1.0), np.zeros(len(p))]
    down = np.tile([0.0, 0.0, -1.0], (len(p), 1))
    o1 = p + side * 3.0 + n * 1.0; o2 = p + down * 3.0 + n * 1.0
    h1 = np.zeros(len(p), bool); h2 = np.zeros(len(p), bool)
    for i in range(0, len(p), 800):
        sl = slice(i, i + 800)
        h1[sl] = ri.intersects_any(o1[sl], side[sl]); h2[sl] = ri.intersects_any(o2[sl], down[sl])
    sd = (n * side).sum(1); nd = n[:,2]
    outer = ((~h1) & (sd > -0.25)) | ((~h2) & (nd < 0.3))
    out = np.where(outer, PAL['red'], PAL['beige']).astype(np.uint8)
    print('outer verts', outer.sum(), 'of', len(p))
    return out

from scipy.spatial import cKDTree
SRC = {}
def hires_normals(sm, src):
    # average the normals of the original, dense mesh around each vertex, only those facing the same way
    key = id(src)
    if key not in SRC: SRC[key] = (cKDTree(src.vertices), src.vertex_normals)
    tree, nrm = SRC[key]
    d, idx = tree.query(sm.vertices, k=24, distance_upper_bound=40.0)
    out = sm.vertex_normals.copy()
    for i in range(len(out)):
        ok = idx[i][np.isfinite(d[i])]
        if len(ok) == 0: continue
        cand = nrm[ok]; m = cand @ out[i] > 0.55
        if m.sum() >= 2: v = cand[m].mean(0); out[i] = v / (np.linalg.norm(v) + 1e-9)
    return out
def face_outer(sm, src):
    # per-triangle: outer skin if a ray from the face centre sideways-out or down escapes the (full-res) hull
    ri = trimesh.ray.ray_triangle.RayMeshIntersector(sm)
    c = sm.triangles_center; n = sm.face_normals
    side = np.c_[np.zeros(len(c)), np.where(c[:,1] >= 0, 1.0, -1.0), np.zeros(len(c))]
    down = np.tile([0.0, 0.0, -1.0], (len(c), 1))
    h1 = np.zeros(len(c), bool); h2 = np.zeros(len(c), bool)
    for i in range(0, len(c), 600):
        sl = slice(i, i + 600)
        h1[sl] = ri.intersects_any(c[sl] + side[sl] * 3.0, side[sl]); h2[sl] = ri.intersects_any(c[sl] + down[sl] * 3.0, down[sl])
    sd = (n * side).sum(1)
    return ((~h1) & (sd > -0.2)) | ((~h2) & (n[:,2] < 0.3))
def split_classes(sm, fclass):
    # duplicate vertices shared by outer and inner triangles so colours never blend across the plate edge
    key = {}; verts = []; faces = []; cls = []
    for fi, f in enumerate(sm.faces):
        k2 = int(fclass[fi]); row = []
        for v in f:
            kk = (int(v), k2)
            if kk not in key: key[kk] = len(verts); verts.append(sm.vertices[v]); cls.append(k2)
            row.append(key[kk])
        faces.append(row)
    return trimesh.Trimesh(np.array(verts), np.array(faces), process=False), np.array(cls, np.uint8)
def pack(name, mesh, colours, xform, smooth=35, src=None, faceclass=False):
    sm = trimesh.Trimesh(mesh.vertices, mesh.faces, process=False)
    if smooth: sm = trimesh.graph.smooth_shade(sm, angle=np.radians(smooth))
    if faceclass:
        fo = face_outer(sm, src).astype(np.uint8)
        fo[in_floorboard(sm.triangles_center) & (fo == 0)] = 2
        sm, vc = split_classes(sm, fo)
        colours = np.where(vc == 1, PAL['red'], np.where(vc == 2, PAL['brown'], PAL['beige'])).astype(np.uint8); smooth = 0
        print(name, 'outer faces', int(fo.sum()), 'of', len(fo))
    # map colours through smooth-shaded vertex split
    if smooth:
        # smooth_shaded duplicates vertices; find nearest original vertex
        from scipy.spatial import cKDTree
        idx = cKDTree(mesh.vertices).query(sm.vertices)[1]
        colours = colours[idx]
    p = xform(sm.vertices); n = hires_normals(sm, src) if src is not None else sm.vertex_normals.copy()
    n = xform_dir(n, xform)
    lo, hi = p.min(0), p.max(0)
    q = np.round((p - lo) / (hi - lo + 1e-9) * 65535).astype(np.uint16)
    nn = np.clip(np.round(n * 32767), -32767, 32767).astype(np.int16)
    f = sm.faces.astype(np.uint32 if len(p) > 65535 else np.uint16)
    return {'name': name, 'n': len(p), 'f': len(sm.faces), 'lo': lo.tolist(), 'hi': hi.tolist(), 'big': len(p) > 65535}, [q.tobytes(), nn.tobytes(), colours.astype(np.uint8).tobytes(), f.tobytes()]

def xform_dir(n, xf):
    o = xf(np.zeros((1,3))); d = xf(n * 1000) - o  # linear part
    d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9; return d

parts = []
G = lambda p: to_game(p)
hc = None
HULL_SRC = _hullsrc
parts.append(pack('hull', hull, hc, G, smooth=55, src=HULL_SRC, faceclass=True))
parts.append(pack('hull_lo', hull_lo, None, G, smooth=55, src=HULL_SRC, faceclass=True))
rc = np.where(rudm.vertices[:,2] > 1000, PAL['wood'], PAL['red']).astype(np.uint8)
parts.append(pack('rudder', rudm, rc, G, smooth=50, src=sub(rud)))
parts.append(pack('board', brdm, np.full(len(brdm.vertices), PAL['dark'], np.uint8), G))

# spars (inches, lying along x)
K = 0.0254
def spar(fname, target=None):
    s = trimesh.load(A(fname) if os.path.exists(A(fname)) else fname, force='mesh')
    if target: s = decimate(s, target)
    return s
MAST_X = (4370 - XC)/1000
floor = HV[(np.abs(HV[:,0]-4370) < 80) & (np.abs(HV[:,1]) < 150)][:,2]
mast_foot_y = -0.17
ms = spar('mast_v2.stl', 4000)
x0 = ms.vertices[:,0].min(); yc = ms.vertices[:,1].mean(); zc = ms.vertices[:,2].mean()
parts.append(pack('mast', ms, np.full(len(ms.vertices), PAL['wood'], np.uint8), lambda p: np.c_[(p[:,1]-yc)*K + MAST_X, (p[:,0]-x0)*K + mast_foot_y, (p[:,2]-zc)*K], smooth=60))
mast_len = (ms.vertices[:,0].max()-x0)*K
bm = spar('giek_v2.stl', 2500); bx0 = bm.vertices[:,0].min(); byc = bm.vertices[:,1].mean(); bzc = bm.vertices[:,2].mean()
parts.append(pack('boom', bm, np.full(len(bm.vertices), PAL['wood'], np.uint8), lambda p: np.c_[-(p[:,0]-bx0)*K - 0.05, (p[:,2]-bzc)*K, (p[:,1]-byc)*K], smooth=60))
boom_len = (bm.vertices[:,0].max()-bx0)*K
gf = spar('Gaffel_v2.stl', 2000); gx1 = gf.vertices[:,0].max(); gyc = gf.vertices[:,1].mean(); gzc = gf.vertices[:,2].mean()
parts.append(pack('gaff', gf, np.full(len(gf.vertices), PAL['wood'], np.uint8), lambda p: np.c_[-(p[:,2]-gzc)*K, (gx1-p[:,0])*K - 0.05, (p[:,1]-gyc)*K], smooth=60))
gaff_len = (gx1-gf.vertices[:,0].min())*K
for nm, fn in [('oar', 'riem_v2.stl'), ('soar', 'Wrikriem_v2.stl')]:
    o = spar(fn); bb = o.bounds; ox, oy, oz = (bb[0] + bb[1]) / 2
    parts.append(pack(nm, o, np.full(len(o.vertices), PAL['wood'], np.uint8), lambda p, ox=ox, oy=oy, oz=oz: np.c_[(p[:,0]-ox)*K, (p[:,2]-oz)*K, -(p[:,1]-oy)*K], smooth=60))

# station table for crew, water mask, physics
stations = []
for xg in np.arange(-2.85, 2.9, 0.1):
    xm = xg*1000 + XC
    s = HV[np.abs(HV[:,0]-xm) < 50]
    if len(s) < 20: continue
    hb = np.abs(s[:,1]).max()/1000
    o = s[np.abs(s[:,1]) > hb*1000 - 120]
    top = o[:,2].max(); ys = top/1000 + YOFF
    # lower rubbing strake (the yellow stripe): densest band 120..330 mm below the gunwale
    band = o[(o[:,2] < top - 110) & (o[:,2] > top - 340)][:,2]
    if len(band) > 30:
        h, ed = np.histogram(band, bins=np.arange(band.min(), band.max() + 10, 10)); k = np.argmax(h)
        sel = band[(band > ed[k] - 25) & (band < ed[k] + 35)]; r2 = sel.mean()/1000 + YOFF
    else: r2 = ys - 0.25
    cl = s[np.abs(s[:,1]) < 80]
    yb = (cl[:,2].min() if len(cl) else s[:,2].min())/1000 + YOFF
    side = s[np.abs(np.abs(s[:,1]) - 0.6*hb*1000) < 40]
    ybs = (side[:,2].min() if len(side) else yb*1000)/1000 + YOFF if len(side) else yb
    stations.append([round(xg,3), round(hb,3), round(ys,3), round(yb,3), round(ybs,3), round(r2,3)])
# smooth the strake line and keep it parallel to the sheer where the data is missing
import scipy.ndimage as nd
off = np.array([st[2] - st[5] for st in stations]); xs_ = np.array([st[0] for st in stations])
good = (xs_ > -2.45) & (xs_ < 2.75) & (off > 0.1) & (off < 0.34)
off = np.interp(xs_, xs_[good], nd.median_filter(off[good], 5)); off = nd.uniform_filter1d(off, 5)
for st, o_ in zip(stations, off): st[5] = round(st[2] - float(o_), 3)
# hinge & pivot in game coords
hingeA = to_game(np.array([[1220, 0, 200]]))[0]; hingeB = to_game(np.array([[610, 0, 1020]]))[0]
pivot = to_game(np.array([[4300, 0, 12]]))[0]
meta = {'parts': [p[0] for p in parts], 'stations': stations, 'mastX': MAST_X, 'mastFoot': mast_foot_y, 'mastLen': mast_len, 'boomLen': boom_len, 'gaffLen': gaff_len,
        'hinge': [hingeA.tolist(), hingeB.tolist()], 'pivot': pivot.tolist(), 'stem': to_game(np.array([[6330, 0, 1045]]))[0].tolist(), 'yoff': YOFF}
blob = b''.join(b for p in parts for b in p[1])
# align each buffer to 4 bytes
out = bytearray(); offs = []
for p in parts:
    o = []
    for b in p[1]:
        while len(out) % 4: out.append(0)
        o.append(len(out)); out += b
    offs.append(o)
for i, p in enumerate(meta['parts']): p['off'] = offs[i]
hdr = json.dumps(meta).encode()
while (len(hdr) + 4) % 4: hdr += b' '
data = struct.pack('<I', len(hdr)) + hdr + bytes(out)
open(T('out', 'lelievlet.bin'), 'wb').write(data)
import base64; json.dump({'b64': base64.b64encode(data).decode()}, open(P('lelievlet.json'),'w'))
print('bytes', len(data), 'mast', MAST_X, mast_foot_y, mast_len, 'boom', boom_len, 'gaff', gaff_len)
print('stations', len(stations), stations[::6])
print('hinge', hingeA, hingeB, 'pivot', pivot, 'stem', meta['stem'])

