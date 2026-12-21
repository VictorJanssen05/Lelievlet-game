"""Leest b3dm-tegels (3D Tiles 1.0) van 3D Rotterdam: per gebouw (BAG-id) de driehoeken in RD (EPSG:28992)."""
import gzip, json, struct
import numpy as np
from pyproj import Transformer

_ECEF2RD = Transformer.from_crs(4978, 7415, always_xy=True)   # RD New + NAP-hoogte
_YUP2ZUP = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)
_CT = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
_NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}


def _accessor(gj, binb, i):
    a = gj['accessors'][i]
    bv = gj['bufferViews'][a['bufferView']]
    dt = np.dtype(_CT[a['componentType']])
    nc = _NC[a['type']]
    off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    stride = bv.get('byteStride', 0) or dt.itemsize * nc
    raw = np.frombuffer(binb, np.uint8, count=stride * (a['count'] - 1) + dt.itemsize * nc, offset=off)
    out = np.lib.stride_tricks.as_strided(raw, shape=(a['count'], dt.itemsize * nc), strides=(stride, 1))
    return np.ascontiguousarray(out).view(dt).reshape(a['count'], nc)


def lees(pad):
    """-> lijst van (bag_id, attributen, driehoeken[n,3,3] in RD x, y, NAP-hoogte)."""
    b = open(pad, 'rb').read()
    if b[:2] == b'\x1f\x8b':
        b = gzip.decompress(b)
    _, _, _, ftj, ftb, btj, btb = struct.unpack('<4s6I', b[:28])
    o = 28
    ft = json.loads(b[o:o + ftj]); o += ftj + ftb
    bt = json.loads(b[o:o + btj]) if btj else {}; o += btj + btb
    g = b[o:]
    jl = struct.unpack('<I', g[12:16])[0]
    gj = json.loads(g[20:20 + jl])
    binb = g[20 + jl + 8:]
    rtc = np.array(ft.get('RTC_CENTER', [0, 0, 0]), float)
    ids = bt.get('id', [])
    attrs = bt.get('attributes', [{}] * len(ids))
    uit = {}
    for node in gj['nodes']:
        if 'mesh' not in node:
            continue
        m = np.array(node.get('matrix', np.eye(4).ravel()), float).reshape(4, 4).T
        for prim in gj['meshes'][node['mesh']]['primitives']:
            if prim.get('mode', 4) != 4:
                continue
            pos = _accessor(gj, binb, prim['attributes']['POSITION']).astype(float)
            bid = _accessor(gj, binb, prim['attributes']['_BATCHID'])[:, 0].astype(int)
            idx = _accessor(gj, binb, prim['indices'])[:, 0].astype(int)
            p = pos @ m[:3, :3].T + m[:3, 3]
            p = p @ _YUP2ZUP.T + rtc
            x, y, z = _ECEF2RD.transform(p[:, 0], p[:, 1], p[:, 2])
            rd = np.c_[x, y, z]
            tri = idx.reshape(-1, 3)
            tb = bid[tri[:, 0]]
            for k in np.unique(tb):
                uit.setdefault(int(k), []).append(rd[tri[tb == k]])
    return [(ids[k] if k < len(ids) else f'{pad}#{k}', attrs[k] if k < len(attrs) else {}, np.concatenate(v))
            for k, v in uit.items()]
