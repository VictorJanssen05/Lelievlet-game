import cv2, numpy as np
import os, gzip, shutil
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
A = lambda *p: os.path.join(ROOT, 'assets-src', *p)
T = lambda *p: os.path.join(ROOT, 'tools', *p)
P = lambda *p: os.path.join(ROOT, 'public', *p)
im = cv2.imread(A('kralingse-plas-kaart.png'))
b, g, r = [im[:,:,i].astype(int) for i in range(3)]
water = (b - r > 22) & (r < 80) & (b >= g) & (b < 140)
marina = (b - r > 12) & (b < 150) & (b >= g - 2)
H, W = r.shape; yy, xx = np.mgrid[0:H, 0:W]
mz = (xx > 95) & (xx < 215) & (yy > 255) & (yy < 345)
m = ((water) | (marina & mz)).astype(np.uint8) * 255
# map label "Maasgroep 18 Scouting / Onlangs bekeken" over the lake
m[(xx >= 208) & (xx <= 350) & (yy >= 215) & (yy <= 252)] = 255
m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((2,2), np.uint8))
n, lab, stats, cen = cv2.connectedComponentsWithStats(m)
keep = np.zeros_like(m)
order = np.argsort(-stats[1:, cv2.CC_STAT_AREA]) + 1
main = order[0]; keep[lab == main] = 255
# bridge footpaths: close, then keep components touching the main lake region or the southern lobe
c = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((7,7), np.uint8))
n2, lab2, st2, _ = cv2.connectedComponentsWithStats(c)
mainc = lab2[lab == main][0]
lake = ((lab2 == mainc) & ((m > 0) | (cv2.dilate(keep, np.ones((9,9), np.uint8)) == 0) | True)).astype(np.uint8) * 255
lake = cv2.morphologyEx(lake, cv2.MORPH_CLOSE, np.ones((3,3), np.uint8))
inv = 255 - lake
n3, lab3, st3, _ = cv2.connectedComponentsWithStats(inv)
isl = []
for i in range(1, n3):
    a = st3[i, cv2.CC_STAT_AREA]
    if a < 30: lake[lab3 == i] = 255
    elif a < 30000: isl.append((a, st3[i, :4].tolist()))
print('lake px', (lake > 0).sum(), 'islands', isl)
cv2.imwrite('mask.png', lake)
vis = im.copy(); cnts, _ = cv2.findContours(lake, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
cv2.drawContours(vis, cnts, -1, (0, 0, 255), 1)
cv2.imwrite('overlay.png', cv2.resize(vis[60:560, 80:560], None, fx=2, fy=2, interpolation=cv2.INTER_NEAREST))
