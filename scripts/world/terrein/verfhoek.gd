class_name Verfhoek
extends Node3D
## De verfhoek in de botenloods, naar Caspers foto's: werkbank met potten, de rode verfkast naast de roeiriemen en
## de losse spullen om mee te klussen (KlusSpullen). Rommel is weggelaten.
##
## Eigen assen (= terrein-assen, verschoven): x = 0 is de wand, je staat aan de kant van -x; z loopt van -1,2 (links)
## tot +1,2 (rechts, bij de riemen); y = 0 is de vloer.

const DIEP := 0.78
const BREED := 2.4
const BANK_H := 0.80
const KAST_Z0 := 0.32

## id -> plek waar het ligt
const PLEK := {
	"p80": Vector3(-0.44, BANK_H, -1.02), "p120": Vector3(-0.44, BANK_H, -0.80),
	"p150": Vector3(-0.44, BANK_H, -0.58), "p240": Vector3(-0.44, BANK_H, -0.36),
	"ammonia": Vector3(-0.40, BANK_H, -0.12), "water": Vector3(-0.64, 0.0, 0.06),
	"rood": Vector3(-0.34, 1.10, 0.50), "geel": Vector3(-0.34, 1.10, 0.76), "beige": Vector3(-0.34, 1.10, 1.02),
	"grond": Vector3(-0.30, BANK_H, 0.13), "hamer": Vector3(-0.66, BANK_H, -0.47), "brander": Vector3(-0.28, 0.0, -0.80),
	"lak": Vector3(-0.38, 0.63, 0.76),
}

var spullen := {}                 # id -> Node3D


func bouw(tm: TerreinMaterialen) -> void:
	name = "Verfhoek"
	var rood: Material = tm.m.roodlat
	var hout: Material = tm.m.oud_hout
	var plaat: Material = tm.m.wit
	var staal := TerreinMaterialen.std(Color(0.62, 0.63, 0.64), 0.35, 0.8)
	var b := TerreinBouwer.new()
	b.facet = {rood: 0.006, hout: 0.004}
	# werkbank
	b.doos(-0.58, 0.0, BANK_H - 0.04, BANK_H, -1.2, KAST_Z0 - 0.02, hout)
	b.doos(-0.55, -0.52, BANK_H - 0.13, BANK_H - 0.04, -1.18, KAST_Z0 - 0.04, hout)
	for z: float in [-1.16, KAST_Z0 - 0.08]:
		for x: float in [-0.53, -0.05]:
			b.doos(x - 0.03, x + 0.03, 0.0, BANK_H - 0.04, z - 0.03, z + 0.03, hout)
	b.doos(-0.50, -0.02, 0.24, 0.265, -1.16, KAST_Z0 - 0.08, hout)
	# rekje aan de wand met kwasten en potjes
	b.doos(-0.13, 0.0, 1.34, 1.36, -1.1, 0.1, tm.m.donker)
	b.doos(-0.13, -0.12, 1.36, 1.39, -1.1, 0.1, tm.m.donker)
	# rode verfkast
	for z: float in [KAST_Z0, 1.17]:
		b.doos(-0.50, 0.0, 0.0, 2.15, z, z + 0.03, rood)
	b.doos(-0.02, 0.0, 0.0, 2.15, KAST_Z0, 1.2, tm.m.bruinplaat)
	for y: float in [0.08, 0.60, 1.07, 1.52, 2.12]:
		b.doos(-0.50, -0.02, y, y + 0.03, KAST_Z0 + 0.03, 1.17, rood)
		b.doos(-0.515, -0.50, y - 0.03, y + 0.04, KAST_Z0, 1.2, rood)
	b.klaar(self)
	# gewone potten: op de bank achterin, in de kast en gestapeld eronder
	var kleuren := [Color(0.12, 0.25, 0.45), Color(0.80, 0.80, 0.78), Color(0.55, 0.10, 0.09), Color(0.72, 0.74, 0.76), Color(0.13, 0.35, 0.22), Color(0.85, 0.62, 0.08)]
	var i := 0
	for rij: Array in [[BANK_H, -0.13, -1.05, 0.2, 7], [1.55, -0.16, 0.45, 1.08, 5], [1.55, -0.34, 0.50, 1.03, 4], [0.63, -0.20, 0.46, 1.06, 4], [0.11, -0.25, 0.48, 1.03, 3]]:
		for j: int in rij[4]:
			var s := [0.8, 1.0, 0.7, 0.9, 0.75][(i * 3) % 5] * (1.35 if rij[0] < 0.5 else 1.0) as float
			_pot(Vector3(rij[1] + 0.02 * ((i * 7) % 3 - 1), rij[0], lerpf(rij[2], rij[3], float(j) / (int(rij[4]) - 1))), s, kleuren[(i * 5 + j) % 6], staal, plaat)
			i += 1
	for q: Array in [[-0.28, 0.265, -0.95], [-0.28, 0.265, -0.62], [-0.28, 0.265, -0.28]]:
		_pot(Vector3(q[0], q[1], q[2]), 1.7, Color(0.80, 0.82, 0.84), staal, plaat)
	# kwasten in een blik
	var kw := TerreinBouwer.new()
	kw.buis(Vector3(-0.065, 1.36, -0.5), Vector3(-0.065, 1.47, -0.5), 0.045, 0.045, staal, 16)
	for h: Array in [[-0.02, 0.02, 0.0], [0.015, -0.01, 0.6], [0.0, 0.02, 1.4]]:
		kw.buis(Vector3(-0.065 + h[0] * 0.5, 1.38, -0.5 + h[1] * 0.5), Vector3(-0.065 + h[0] * 1.6, 1.58, -0.5 + h[1] * 2.5), 0.008, 0.011, tm.m.vers_hout, 8)
	kw.klaar(self)
	_spetters()
	for id: String in KlusSpullen.LIJST:
		var s := maak_spul(id)
		s.position = PLEK[id]
		if KlusSpullen.soort(id) == "schuur":
			s.rotation.y = 0.12 * (KlusSpullen.LIJST.find(id) - 1.5)
		add_child(s)
		spullen[id] = s
	# een werklamp boven de bank: je moet de kleuren kunnen zien
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.95, 2.3, 0.0)
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.light_energy = 0.9
	lamp.omni_range = 3.2
	lamp.shadow_enabled = false
	add_child(lamp)


func _pot(p: Vector3, s: float, kleur: Color, staal: Material, plaat: Material) -> void:
	var b := TerreinBouwer.new()
	var r := 0.056 * s
	var h := 0.13 * s
	b.buis(p, p + Vector3(0, h, 0), r, r, staal, 16)
	b.buis(p + Vector3(0, h * 0.12, 0), p + Vector3(0, h * 0.84, 0), r + 0.0012, r + 0.0012, TerreinMaterialen.std(kleur, 0.55), 16)
	b.buis(p + Vector3(0, h * 0.36, 0), p + Vector3(0, h * 0.66, 0), r + 0.002, r + 0.002, plaat, 16)
	b.buis(p + Vector3(0, h, 0), p + Vector3(0, h + 0.006, 0), r * 0.93, r * 0.90, staal, 16)
	b.klaar(self)


## Oude verfspetters op de vloer, in de kleuren van de boten.
func _spetters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 18
	for id: String in ["rood", "geel", "beige"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 26:
			var c := Vector3(-0.75 - absf(rng.randfn(0.0, 0.55)), 0.004 + 0.0002 * i, rng.randf_range(-1.3, 1.3))
			var r := 0.006 + 0.022 * pow(rng.randf(), 3.0)
			for k in 8:
				var h0 := TAU * k / 8.0
				var h1 := TAU * (k + 1) / 8.0
				for q: Vector3 in [c, c + Vector3(cos(h0), 0, sin(h0) * 0.8) * r, c + Vector3(cos(h1), 0, sin(h1) * 0.8) * r]:
					st.set_normal(Vector3.UP)
					st.add_vertex(q)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = TerreinMaterialen.std(KlusSpullen.kleur(id), 0.6)
		(mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## Eén van de spullen als 3D-model; onderkant op y = 0. Ook gebruikt in je handen (KlusHanden).
static func maak_spul(id: String) -> Node3D:
	var g := Node3D.new()
	g.name = id
	var b := TerreinBouwer.new()
	var kl := KlusSpullen.kleur(id)
	var staal := TerreinMaterialen.std(Color(0.66, 0.67, 0.68), 0.3, 0.85)
	var wit := TerreinMaterialen.std(Color(0.86, 0.86, 0.83), 0.6)
	match KlusSpullen.soort(id):
		"schuur":
			# stapeltje vellen met de korrel erop
			for i in 4:
				var d := 0.004 * ((i * 7) % 3 - 1)
				b.doos(-0.075 + d, 0.075 + d, 0.003 * i, 0.003 * i + 0.0026, -0.09 - d, 0.09 - d, TerreinMaterialen.std(kl * (0.9 + 0.05 * i), 1.0))
			_tekst(g, str(KlusSpullen.korrel(id)), Vector3(0, 0.0125, 0), 0.0011, Color(0.08, 0.05, 0.03), true)
		"sop":
			var glas := TerreinMaterialen.std(kl, 0.25)
			b.buis(Vector3.ZERO, Vector3(0, 0.19, 0), 0.042, 0.042, glas, 18)
			b.buis(Vector3(0, 0.19, 0), Vector3(0, 0.235, 0), 0.042, 0.016, glas, 18)
			b.buis(Vector3(0, 0.235, 0), Vector3(0, 0.265, 0), 0.018, 0.018, TerreinMaterialen.std(Color(0.75, 0.08, 0.06), 0.4), 14)
			b.buis(Vector3(0, 0.045, 0), Vector3(0, 0.155, 0), 0.0432, 0.0432, wit, 18)
			_tekst(g, "AMMONIA", Vector3(-0.0445, 0.10, 0), 0.00033, Color(0.1, 0.25, 0.4), false)
		"water":
			b.buis(Vector3.ZERO, Vector3(0, 0.25, 0), 0.105, 0.14, TerreinMaterialen.std(Color(0.12, 0.13, 0.14), 0.5), 24)
			b.buis(Vector3(0, 0.235, 0), Vector3(0, 0.252, 0), 0.146, 0.146, TerreinMaterialen.std(Color(0.15, 0.16, 0.17), 0.5), 24)
			b.buis(Vector3(0, 0.24, 0), Vector3(0, 0.2535, 0), 0.128, 0.130, TerreinMaterialen.std(Color(0.30, 0.42, 0.46), 0.04, 0.1), 24)
			_beugel(b, 0.146, 0.24, staal)
			b.doos(-0.05, 0.05, 0.245, 0.285, -0.035, 0.035, TerreinMaterialen.std(Color(0.93, 0.74, 0.18), 0.95))
		"verf":
			# open pot: blik, wit etiket met een kleurvlak en de verf zelf
			b.buis(Vector3.ZERO, Vector3(0, 0.165, 0), 0.075, 0.075, staal, 24)
			b.buis(Vector3(0, 0.02, 0), Vector3(0, 0.145, 0), 0.0765, 0.0765, wit, 24)
			b.buis(Vector3(0, 0.035, 0), Vector3(0, 0.080, 0), 0.0775, 0.0775, TerreinMaterialen.std(kl, 0.5), 24)
			b.buis(Vector3(0, 0.16, 0), Vector3(0, 0.1675, 0), 0.066, 0.066, TerreinMaterialen.std(kl, 0.08), 24)
			_beugel(b, 0.0765, 0.14, staal)
			_tekst(g, KlusSpullen.kort(id).to_upper(), Vector3(-0.079, 0.112, 0), 0.0005, Color(0.1, 0.1, 0.12), false)
		"brander":      # gasfles met de brander aan de slang eroverheen
			var blauw := TerreinMaterialen.std(kl, 0.45, 0.2)
			var zwart := TerreinMaterialen.std(Color(0.06, 0.06, 0.07), 0.7)
			b.buis(Vector3.ZERO, Vector3(0, 0.34, 0), 0.115, 0.115, blauw, 22)
			b.buis(Vector3(0, 0.34, 0), Vector3(0, 0.40, 0), 0.115, 0.045, blauw, 22)
			b.buis(Vector3(0, 0.40, 0), Vector3(0, 0.45, 0), 0.022, 0.022, staal, 12)
			b.buis(Vector3(-0.05, 0.44, 0), Vector3(0.05, 0.44, 0), 0.012, 0.012, zwart, 10)
			b.buis(Vector3(-0.13, 0.12, 0.02), Vector3(-0.13, 0.38, 0.02), 0.013, 0.013, zwart, 10)
			b.buis(Vector3(-0.13, 0.38, 0.02), Vector3(-0.13, 0.52, 0.02), 0.007, 0.007, staal, 8)
			b.buis(Vector3(-0.13, 0.52, 0.02), Vector3(-0.13, 0.58, 0.02), 0.018, 0.020, staal, 12)
		"hamer":
			b.buis(Vector3(-0.13, 0.016, 0), Vector3(0.13, 0.016, 0), 0.011, 0.013, TerreinMaterialen.std(Color(0.62, 0.40, 0.17), 0.45), 12)
			b.buis(Vector3(0.12, 0.018, -0.055), Vector3(0.12, 0.018, 0.055), 0.017, 0.017, staal, 16)
			b.buis(Vector3(0.12, 0.018, 0.045), Vector3(0.12, 0.018, 0.062), 0.024, 0.024, staal, 16)
	b.klaar(g)
	return g


static func _beugel(b: TerreinBouwer, r: float, y: float, m: Material) -> void:
	for i in 10:      # hangt opzij
		var h0 := PI * i / 10.0
		var h1 := PI * (i + 1) / 10.0
		b.buis(Vector3(-sin(h0) * r * 0.8, y - sin(h0) * r * 0.75, cos(h0) * r), Vector3(-sin(h1) * r * 0.8, y - sin(h1) * r * 0.75, cos(h1) * r), 0.0025, 0.0025, m, 6)


static func _tekst(g: Node3D, t: String, p: Vector3, maat: float, kleur: Color, plat: bool) -> void:
	var l := Label3D.new()
	l.text = t
	l.font_size = 64
	l.pixel_size = maat
	l.modulate = kleur
	l.outline_size = 0
	l.position = p
	l.shaded = true
	# leesbaar voor wie aan de kant van -x staat
	l.rotation = Vector3(-PI * 0.5, -PI * 0.5, 0.0) if plat else Vector3(0.0, -PI * 0.5, 0.0)
	g.add_child(l)


## Wereldplek van een ding (het midden, voor het vizier).
func plek_van(id: String) -> Vector3:
	return to_global(PLEK[id] + Vector3(0, {"schuur": 0.01, "sop": 0.13, "water": 0.2, "verf": 0.09, "hamer": 0.02, "brander": 0.30}[KlusSpullen.soort(id)], 0))


func ligt_er(id: String) -> bool:
	return (spullen[id] as Node3D).visible


func zet_weg(id: String, terug: bool) -> void:
	(spullen[id] as Node3D).visible = terug
