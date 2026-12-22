class_name Botenloods
extends Node3D
## Binnenkant van de botenloods (begane grond van het hoofdgebouw) naar Caspers foto's: schuifdeuren van donkere delen,
## betonvloer, rode stijlen en balken, masten en een ladder aan het plafond, verfkast met riemen, werkbank, olievat, ramen
## en nooduitgang. De losse rommel van de foto's is weggelaten. Assen van Terrein: X = d, Z = a - SCHETS_A, y = 0 op de tegels.

const Z := MaasgroepSite.SCHETS_A
const DEUR_H := 2.72

var _deuren: Array[Node3D] = []
var _open := 0.0
var _bokken: Array[Node3D] = []
var _merken: Array[Label3D] = []


func bouw(tm: TerreinMaterialen) -> void:
	name = "Botenloods"
	var s := MaasgroepSite.LOODS
	var x0 := float(s["d0"]) + 0.16
	var x1 := float(s["d1"]) - 0.12
	var z0 := float(s["a0"]) - Z + 0.16
	var z1 := float(s["a1"]) - Z - 0.12
	var hg := float(s["h"])
	var dx0 := float(s["deur"][0])
	var dx1 := float(s["deur"][1])
	var m := tm.m
	var wit := TerreinMaterialen.std(Color(0.80, 0.78, 0.72), 0.9)
	var grijs := TerreinMaterialen.std(Color(0.42, 0.45, 0.47), 0.85)
	var creme := TerreinMaterialen.std(Color(0.84, 0.76, 0.62), 0.9)
	var rood := TerreinMaterialen.std(Color(0.26, 0.055, 0.045), 0.6)
	var delen := tm.hout(Color(0.20, 0.13, 0.09), {"ruw": 0.9, "nerf": 1.5, "slijt": 0.35})
	var lak := tm.hout(Color(0.52, 0.24, 0.08), {"ruw": 0.3, "nerf": 0.8, "slijt": 0.0})
	var riem := tm.hout(Color(0.60, 0.40, 0.18), {"ruw": 0.5, "nerf": 1.0, "slijt": 0.1})
	var alu := TerreinMaterialen.std(Color(0.62, 0.63, 0.64), 0.4, 0.8)
	var b := TerreinBouwer.new()

	# vloer, plafond en wanden (wit, onderaan grijs)
	b.doos(x0 - 0.1, x1 + 0.1, 0.03, 0.05, z0 - 0.1, z1 + 0.12, tm.wand("beton", 2.6, Color(0.62, 0.50, 0.46), {}))
	b.doos(x0 - 0.1, x1 + 0.1, hg, hg + 0.03, z0 - 0.1, z1 + 0.1, creme)
	for y in [[0.05, 0.95, grijs], [0.95, hg, wit]]:
		b.doos(x0 - 0.04, x0, y[0], y[1], z0, z1, y[2])
		b.doos(x1, x1 + 0.04, y[0], y[1], z0, z1, y[2])
		b.doos(x0, x1, y[0], y[1], z0 - 0.04, z0, y[2])
		b.doos(x0, dx0 - 2.0, y[0], y[1], z1, z1 + 0.04, y[2])
		b.doos(dx1 + 2.0, x1, y[0], y[1], z1, z1 + 0.04, y[2])
	b.doos(x0, x1, 0.94, 0.97, z0, z0 + 0.03, rood)
	# aan weerszijden van de deur zie je de achterkant van de delen
	for v in [[dx0 - 2.0, dx0 - 0.08], [dx1 + 0.08, dx1 + 2.0]]:
		for i in 17:
			b.doos(v[0], v[1], 0.05 + i * 0.16, 0.05 + i * 0.16 + 0.15, z1, z1 + 0.05, delen)
		for t in [0.3, 0.7]:
			var xs: float = lerpf(v[0], v[1], t)
			b.doos(xs - 0.04, xs + 0.04, 0.05, hg, z1 - 0.02, z1, alu)
	for x in [dx0 - 0.04, dx1 + 0.04]:
		b.doos(x - 0.08, x + 0.08, 0, hg + 0.1, z1 - 0.06, z1 + 0.16, rood)
	b.doos(dx0, dx1, DEUR_H, hg + 0.1, z1, z1 + 0.1, rood)
	# doorgang naar de werkplaats (donker)
	b.doos(x0 + 0.002, x0 + 0.01, 0.05, 2.15, -4.75, -3.75, m.donker)

	# stijlen en balken
	for g: Dictionary in [{"d": -13.66, "a": 8.0}, {"d": -18.4, "a": 8.0}]:
		b.doos(g["d"] - 0.06, g["d"] + 0.06, 0.05, hg, g["a"] - Z - 0.06, g["a"] - Z + 0.06, rood)
	b.doos(x0, x1, hg - 0.2, hg, 8.0 - Z - 0.05, 8.0 - Z + 0.05, rood)
	for x in [-18.4, -16.03, -13.66]:
		b.doos(x - 0.05, x + 0.05, hg - 0.14, hg, z0, z1, rood)

	# waterkant: ramen met licht erachter, schoolbord, en de nooduitgang met duwstang
	var lucht := StandardMaterial3D.new()
	lucht.albedo_color = Color(0.16, 0.36, 0.72)
	lucht.emission_enabled = true
	lucht.emission = Color(0.10, 0.28, 0.62)
	lucht.emission_energy_multiplier = 0.6
	for i in 3:
		var za := -5.15 + i * 1.7
		b.doos(x1 - 0.05, x1, 0.95, 2.35, za, za + 1.6, rood)
		b.doos(x1 - 0.06, x1 - 0.045, 1.04, 2.26, za + 0.09, za + 1.51, lucht)
	b.doos(x1 - 0.05, x1, 1.15, 2.05, 0.1, 1.05, lak)
	b.doos(x1 - 0.06, x1 - 0.04, 1.20, 2.00, 0.15, 1.00, m.donker)
	b.doos(x1 - 0.06, x1, 0.05, 2.15, -6.25, -5.3, tm.hout(Color(0.17, 0.075, 0.045), {"ruw": 0.7, "nerf": 1.2, "slijt": 0.3}))
	b.doos(x1 - 0.13, x1 - 0.09, 1.02, 1.07, -6.2, -5.35, TerreinMaterialen.std(Color(0.55, 0.05, 0.05), 0.5))

	# de riemen rechtop, tussen de verfhoek en de nooduitgang
	for i in 9:
		var zr := 4.95 - Z + i * 0.08
		var xr := x1 - 0.12 - 0.12 * (i % 3)
		b.buis(Vector3(xr - 0.12, 0.62, zr), Vector3(xr, 2.68, zr + 0.03), 0.024, 0.022, riem, 8)
		b.balk(Vector3(xr - 0.16, 0.06, zr), Vector3(xr - 0.12, 0.72, zr), 0.03, 0.12, riem, Vector3.RIGHT)

	# werkbank tegen de landkant, olievat, plank met zeilzakken langs de noordmuur
	b.doos(x0 + 0.02, x0 + 0.72, 0.84, 0.91, -8.35, -5.45, lak)
	for zz in [-8.25, -5.55]:
		for xx in [x0 + 0.08, x0 + 0.66]:
			b.doos(xx - 0.04, xx + 0.04, 0.05, 0.84, zz - 0.04, zz + 0.04, delen)
	b.doos(x0 + 0.02, x0 + 0.6, 0.3, 0.34, -8.3, -5.5, delen)
	var vat := TerreinMaterialen.std(Color(0.05, 0.16, 0.42), 0.45, 0.2)
	var vz := 2.78 - Z
	b.buis(Vector3(-18.67, 0.05, vz), Vector3(-18.67, 0.93, vz), 0.29, 0.29, vat, 20)
	for y in [0.35, 0.65]:
		b.buis(Vector3(-18.67, y, vz), Vector3(-18.67, y + 0.03, vz), 0.302, 0.302, vat, 20)
	b.doos(-17.6, -12.3, 2.0, 2.04, z0, z0 + 0.5, wit)
	for i in 5:
		b.buis(Vector3(-17.4 + i, 2.13, z0 + 0.25), Vector3(-16.6 + i, 2.13, z0 + 0.25), 0.09, 0.09,
			TerreinMaterialen.std([Color(0.42, 0.16, 0.45), Color(0.62, 0.72, 0.10), Color(0.12, 0.40, 0.65), Color(0.75, 0.73, 0.68), Color(0.50, 0.10, 0.10)][i], 0.95), 12)
	# oude foto's van de groep aan de muur
	for i in 6:
		b.doos(-19.6 + i * 0.95, -19.25 + i * 0.95, 1.45 + 0.12 * (i % 2), 1.70 + 0.12 * (i % 2), z0, z0 + 0.012, m.donker)

	# aan het plafond: masten en gieken in lussen, en de aluminium ladder
	for q in [[-6.6, 0.065, 6.4, lak], [-6.2, 0.055, 5.9, lak], [-5.75, 0.06, 6.2, lak], [-5.3, 0.04, 5.0, riem], [-1.1, 0.05, 5.6, riem], [-0.75, 0.04, 4.4, riem]]:
		var lang: float = q[2]
		b.buis(Vector3(-16.0 - lang * 0.5, hg - 0.3, q[0]), Vector3(-16.0 + lang * 0.5, hg - 0.3, q[0]), q[1], float(q[1]) * 0.75, q[3], 12)
	for x in [-18.2, -13.9]:
		for zz in [-6.65, -5.25, -1.15, -0.7]:
			b.buis(Vector3(x, hg - 0.4, zz), Vector3(x, hg, zz), 0.008, 0.008, riem, 6)
	for zz in [-3.45, -3.05]:
		b.doos(-18.6, -13.2, hg - 0.34, hg - 0.26, zz - 0.02, zz + 0.02, alu)
	for i in 18:
		b.doos(-18.45 + i * 0.3, -18.41 + i * 0.3, hg - 0.32, hg - 0.28, -3.45, -3.05, alu)

	# tl-balken
	var tl := StandardMaterial3D.new()
	tl.albedo_color = Color.WHITE
	tl.emission_enabled = true
	tl.emission = Color(1.0, 0.97, 0.9)
	tl.emission_energy_multiplier = 1.6
	for q in [Vector2(-17.2, -7.6), Vector2(-14.6, -7.6), Vector2(-17.2, -2.2), Vector2(-14.6, -2.2)]:
		b.doos(q.x - 0.6, q.x + 0.6, hg - 0.05, hg - 0.01, q.y - 0.05, q.y + 0.05, tl)
	b.klaar(self)
	for q in [Vector3(-16.0, 2.3, -7.0), Vector3(-16.0, 2.3, -1.8)]:
		var l := OmniLight3D.new()
		l.position = q
		l.omni_range = 9.0
		l.light_energy = 2.6
		l.light_color = Color(1.0, 0.95, 0.86)
		add_child(l)
	_schuifdeuren(delen, rood, alu, dx0, dx1)
	_plekken(m)
	_verfkast(x1, z0 + 0.02, rood)


## Kast met verfblikken in de verfhoek (MaasgroepSite.VERFHOEK).
func _verfkast(x1: float, kz: float, rood: Material) -> void:
	var b := TerreinBouwer.new()
	b.doos(x1 - 0.5, x1 - 0.02, 0.05, 2.4, kz, kz + 0.04, rood)
	b.doos(x1 - 0.5, x1 - 0.02, 0.05, 2.4, kz + 0.86, kz + 0.9, rood)
	var blik := [Color(0.8, 0.8, 0.78), Color(0.12, 0.25, 0.55), Color(0.55, 0.08, 0.07), Color(0.75, 0.62, 0.12)]
	for r in 5:
		var y := 0.1 + r * 0.46
		b.doos(x1 - 0.48, x1 - 0.02, y, y + 0.03, kz + 0.04, kz + 0.86, rood)
		for i in 6:
			if (r * 7 + i * 5) % 4 == 3:
				continue
			var zb := kz + 0.12 + i * 0.13
			b.buis(Vector3(x1 - 0.27, y + 0.03, zb), Vector3(x1 - 0.27, y + 0.17 + 0.04 * (i % 3), zb), 0.055, 0.055, TerreinMaterialen.std(blik[(r + i) % 4], 0.4, 0.3), 10)
	b.klaar(self)


## Twee deuren van overnaadse delen aan een rail; ze schuiven elk naar hun eigen kant over de gevel.
func _schuifdeuren(delen: Material, rood: Material, alu: Material, dx0: float, dx1: float) -> void:
	var br := (dx1 - dx0) * 0.5
	for k in [-1.0, 1.0]:
		var g := Node3D.new()
		add_child(g)
		g.set_meta("dicht", Vector3((dx0 + dx1) * 0.5 + k * br * 0.5, 0.0, float(MaasgroepSite.LOODS["a1"]) - Z + 0.04))
		g.set_meta("kant", float(k) * br)
		var b := TerreinBouwer.new()
		b.nerf = Vector3.RIGHT
		var h := br * 0.5 + 0.01
		for i in 17:
			var y := 0.04 + i * 0.157
			# elk deel hangt over het deel eronder: onderkant naar voren
			b.vlak([Vector3(-h, y, 0.055), Vector3(h, y, 0.055), Vector3(h, y + 0.16, 0.025), Vector3(-h, y + 0.16, 0.025)], Vector3(0, 0.18, 1).normalized(), delen)
			b.vlak([Vector3(-h, y, 0.025), Vector3(h, y, 0.025), Vector3(h, y, 0.055), Vector3(-h, y, 0.055)], Vector3.DOWN, delen)
		b.doos(-h, h, 0.04, DEUR_H, 0.0, 0.024, delen)
		b.doos(-k * h - 0.02, -k * h + 0.02, 0.04, DEUR_H, 0.0, 0.06, rood)
		b.buis(Vector3(-k * (h - 0.12), 1.0, 0.09), Vector3(-k * (h - 0.12), 1.22, 0.09), 0.012, 0.012, alu, 8)
		for y in [1.0, 1.22]:
			b.buis(Vector3(-k * (h - 0.12), y, 0.04), Vector3(-k * (h - 0.12), y, 0.09), 0.01, 0.01, alu, 8)
		b.klaar(g)
		_deuren.append(g)
	werk_bij(false, 0.0)


## Per plek twee bokken (te zien als er een vlet op staat) en een geschilderd nummer op de vloer.
func _plekken(m: Dictionary) -> void:
	for i in MaasgroepSite.LOODS_PLEKKEN.size():
		var s: Dictionary = MaasgroepSite.LOODS_PLEKKEN[i]
		var g := Node3D.new()
		g.position = Vector3(s["d"], 0.05, float(s["a"]) - Z)
		g.rotation.y = s["hoek"]
		add_child(g)
		var b := TerreinBouwer.new()
		for x in [-HellingKar.AS, HellingKar.AS]:
			# het vlak loopt naar de spiegel (+x) op, dus daar is de bok hoger
			var top := HellingKar.HOOG - 0.05 + (0.165 if x > 0.0 else 0.04)
			b.doos(x - 0.05, x + 0.05, top - 0.1, top, -0.7, 0.7, m.paal)
			for z in [-0.6, 0.6]:
				for k in [-1.0, 1.0]:
					b.balk(Vector3(x, top - 0.1, z), Vector3(x + 0.24 * k, 0.0, z), 0.04, 0.04, m.staal)
		b.klaar(g)
		g.visible = false
		_bokken.append(g)
		var l := Label3D.new()
		l.text = "PLEK %d" % (i + 1)
		l.font_size = 120
		l.pixel_size = 0.004
		l.outline_size = 0
		l.shaded = true
		l.position = Vector3(s["d"], 0.056, float(s["a"]) - Z)
		l.rotation = Vector3(-PI * 0.5, float(s["hoek"]) + PI, 0.0)
		add_child(l)
		_merken.append(l)


## bezet[i] = staat er een vlet op plek i: 0 = nee, 1 = met de boeg naar voren, -1 = andersom; doel = de plek waar je heen kunt (geel), -1 = geen.
func toon_plekken(bezet: Array, doel: int) -> void:
	for i in _bokken.size():
		_bokken[i].visible = bezet[i] != 0
		_bokken[i].rotation.y = float(MaasgroepSite.LOODS_PLEKKEN[i]["hoek"]) + (PI if bezet[i] < 0 else 0.0)
		_merken[i].visible = bezet[i] == 0
		_merken[i].modulate = Color(1.0, 0.8, 0.1) if i == doel else Color(0.75, 0.74, 0.70, 0.55)


func werk_bij(open: bool, dt: float) -> void:
	_open = move_toward(_open, 1.0 if open else 0.0, dt * 0.8)
	for g in _deuren:
		g.position = (g.get_meta("dicht") as Vector3) + Vector3(float(g.get_meta("kant")) * smoothstep(0.0, 1.0, _open), 0.0, 0.0)
