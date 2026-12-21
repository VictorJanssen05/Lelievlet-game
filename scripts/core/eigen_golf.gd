class_name EigenGolf
extends RefCounted
## De eigen golf van een varende boot: port van froude.m, golfgetal_stil.m, kelvinhoek.m, kochin.m en
## golfweerstand.m (dunne-romptheorie van Michell, Wigley-romp). Gebruikt als controle op de bootgolven
## (scripts/render/boat_waves.gd: tijdsdomein, drukbronnen, eindige diepte) en op de golfweerstand van de
## fysica: kielzoghoek in ondiep water, Froude-getallen, rompsnelheid en golfweerstand.

const G := 9.81
const RHO := 1000.0       # zoet water (de plas); de MATLAB-versie rekent met zeewater (1025)


## [Fn, Fh, V_romp]: lengte- en diepte-Froudegetal en rompsnelheid (Fn = 0.4).
static func froude(v: float, l: float, h: float = INF) -> Vector3:
	return Vector3(v / sqrt(G * l), v / sqrt(G * h) if h < INF else 0.0, 0.4 * sqrt(G * l))


## Golfgetal van een golf die stilstaat t.o.v. de boot (fasesnelheid cx = V cos theta) op diepte h.
## NAN als die golf in dit ondiepe water niet bestaat (cx^2 >= g h).
static func golfgetal_stil(cx: float, h: float = INF) -> float:
	if cx <= 0.0:
		return NAN
	var k := G / (cx * cx)
	if h == INF:
		return k
	if cx * cx >= G * h:
		return NAN
	for _it in range(100):
		var t := tanh(k * h)
		var f := G * t - cx * cx * k
		if absf(f) <= 1e-12 * G:
			break
		var df := G * h * (1.0 - t * t) - cx * cx
		k -= f / df
	return k if k > 0.0 else NAN


## Halve openingshoek van het kielzog (graden) bij diepte-Froudegetal Fh. Diep: asin(1/3) = 19.47.
static func kelvinhoek(fh: float) -> float:
	if fh <= 1e-3:
		return rad_to_deg(asin(1.0 / 3.0))
	var h := 1.0
	var v := fh * sqrt(G * h)
	var best := 0.0
	var n_th := 4000
	for i in range(n_th):
		var th := lerpf(1e-4, PI * 0.5 - 1e-4, float(i) / (n_th - 1))
		var k := golfgetal_stil(v * cos(th), h)
		if is_nan(k):
			continue
		var kh := k * h
		var n := 0.5 if kh > 20.0 else 0.5 * (1.0 + 2.0 * kh / sinh(2.0 * kh))
		var a := rad_to_deg(atan2(n * sin(th) * cos(th), 1.0 - n * cos(th) * cos(th)))
		best = maxf(best, a)
	return best


## Kochin-functie |H| van een Wigley-romp (L, B, T) voor golfgetallen kx (vaarrichting) en k; h = diepte.
## H = integraal over de romp van dy/dx exp(-i kx x) x dieptefactor.
static func kochin(kx: float, k: float, l: float, b: float, t: float, h: float = INF) -> Vector2:
	var nx := maxi(400, int(ceil(2.0 * kx * l)))
	var re := 0.0
	var im := 0.0
	var dxs := l / (nx - 1)
	for i in range(nx):
		var x := -l * 0.5 + i * dxs
		var w := 0.5 if i == 0 or i == nx - 1 else 1.0
		var dydx := (b * 0.5) * (-8.0 * x / (l * l))
		re += w * dydx * cos(kx * x) * dxs
		im -= w * dydx * sin(kx * x) * dxs
	var nz := 60
	var iz := 0.0
	var dz := t / (nz - 1)
	for j in range(nz):
		var z := j * dz
		var w := 0.5 if j == 0 or j == nz - 1 else 1.0
		var diep := exp(-k * z) if h == INF else cosh(k * (h - z)) / cosh(k * h)
		iz += w * (1.0 - (z / t) * (z / t)) * diep * dz
	return Vector2(re * iz, im * iz)


## Golfweerstand (N) van een Wigley-romp L x B x T bij snelheid v, diep water (Michell-integraal):
## Rw = 4 rho g^2 / (pi V^2) int |H|^2 lam^2 / sqrt(lam^2 - 1) dlam, lam = cosh(u).
## Dunne-romptheorie overschat de bulten (20-50 %) en geldt niet meer bij planeren (Fn > ~0.6).
static func golfweerstand(v: float, l: float, b: float, t: float) -> float:
	if v <= 0.0:
		return 0.0
	var k0 := G / (v * v)
	var lmax := sqrt(maxf(40.0 / (k0 * t), 4.0))
	var umax := log(lmax + sqrt(lmax * lmax - 1.0))
	var nu := 600
	var som := 0.0
	var du := umax / (nu - 1)
	for i in range(nu):
		var lam := cosh(i * du)
		var hk := kochin(lam * k0, lam * lam * k0, l, b, t)
		var w := 0.5 if i == 0 or i == nu - 1 else 1.0
		som += w * hk.length_squared() * lam * lam * du
	return 4.0 * RHO * G * G / (PI * v * v) * som
