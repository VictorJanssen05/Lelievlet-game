import cv2, numpy as np, json, base64
import os, gzip, shutil
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
A = lambda *p: os.path.join(ROOT, 'assets-src', *p)
T = lambda *p: os.path.join(ROOT, 'tools', *p)
P = lambda *p: os.path.join(ROOT, 'public', *p)
im = cv2.imread(A('kralingse-plas-kaart.png')); H, W = im.shape[:2]
mask = cv2.imread('mask.png', 0)
MPP = np.sqrt(1.0e6 / (mask > 0).sum())
ys, xs = np.nonzero(mask); cx, cy = xs.mean(), ys.mean()
print('m/px', MPP, 'centre px', cx, cy)
N, SIZE = 512, 2400.0; CELL = SIZE / N
# smooth, high-res mask -> signed distance (metres, + on land)
up = 6
big = cv2.resize(mask, (W*up, H*up), interpolation=cv2.INTER_LINEAR)
big = cv2.GaussianBlur(big, (0, 0), up * 0.9)
bw = (big > 127).astype(np.uint8)
din = cv2.distanceTransform(bw, cv2.DIST_L2, 5) * MPP / up
dout = cv2.distanceTransform(1 - bw, cv2.DIST_L2, 5) * MPP / up
sdf_img = dout - din
# sample onto the world grid
gx = (np.arange(N) * CELL - SIZE/2 + CELL/2) / MPP + cx
gy = (np.arange(N) * CELL - SIZE/2 + CELL/2) / MPP + cy
MX, MY = np.meshgrid(gx * up, gy * up)
sdf = cv2.remap(sdf_img.astype(np.float32), MX.astype(np.float32), MY.astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=400)
# outside the image: far from water
inside = (MX >= 0) & (MX < W*up) & (MY >= 0) & (MY < H*up)
sdf[~inside] = np.maximum(sdf[~inside], 300)
# land use: 0 water 1 forest 2 grass 3 urban 4 path 5 sand 6 sport
b, g, r = [im[:,:,i].astype(int) for i in range(3)]
L = r + g + b
lu = np.full((H, W), 1, np.uint8)
lu[(g > r + 4) & (L >= 290)] = 2
lu[(g > r + 4) & (L < 290)] = 1
grayish = (np.abs(r - g) < 18) & (np.abs(g - b) < 22) & (L > 180) & (L < 470)
lu[grayish | ((r >= g) & (L > 150) & (L < 420) & ~(g > r + 4))] = 3
lu[(r > 150) & (g > 150) & (b > 140) & (np.abs(r - b) < 40)] = 4
lu[(r > 140) & (g > 125) & (b < r - 25) & (r > g)] = 5
lu[(r > 160) & (g < 120) & (b < 100)] = 6
lu[mask > 0] = 0
# map labels & pins -> surrounding land use
for (x0, y0, x1, y1, v) in [(30, 70, 170, 120, 1), (160, 85, 190, 125, 1), (125, 215, 210, 255, 1), (405, 140, 580, 192, 1), (545, 145, 580, 185, 1), (608, 125, 631, 165, 1), (60, 595, 260, 626, 3), (120, 560, 150, 590, 3), (0, 20, 20, 60, 3)]:
    sub = lu[y0:y1, x0:x1]; sub[sub != 0] = v
lu = cv2.medianBlur(lu, 3)
LX = np.clip(np.round(gx).astype(int), 0, W - 1); LY = np.clip(np.round(gy).astype(int), 0, H - 1)
lug = lu[np.ix_(LY, LX)]
def w(px, py): return [round((px - cx) * MPP, 1), round((py - cy) * MPP, 1)]
poi = {'scout': w(147, 233), 'marina': w(150, 300), 'pannenkoek': w(545, 175), 'klimbos': w(160, 95), 'mills': [w(478, 520), w(503, 528)], 'tennis': w(203, 448)}
q = np.clip(np.round(sdf * 10), -32000, 32000).astype(np.int16)
json.dump({'n': N, 'size': SIZE, 'sdf': base64.b64encode(q.tobytes()).decode(), 'lu': base64.b64encode(lug.astype(np.uint8).tobytes()).decode(), 'poi': poi, 'mpp': MPP}, open(P('plas.json'), 'w'))
print('counts', np.bincount(lug.ravel(), minlength=7), 'poi', poi)
col = np.array([[150,90,40],[40,90,30],[90,170,70],[150,150,150],[220,220,210],[200,180,120],[220,100,40]], np.uint8)
viz = col[lug]; viz[sdf < 0] = [170, 80, 30]
cv2.imwrite('landuse.png', cv2.resize(viz, (768, 768), interpolation=cv2.INTER_NEAREST))
