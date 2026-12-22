class_name AvontuurStuurhut
extends RefCounted
## Stuurhut van de Avontuur, naar de foto's van Casper. Hoort bij AvontuurBuilder.
##  - Onder: rode opbouw met vloer en de stuurstand (vast).
##  - Boven: bruine wanden met ramen en het witte dak. Die kunnen omlaag (voor lage bruggen):
##    het dak gaat eraf (achterop de reling van de roef achter), de voorste ramen klappen naar voren,
##    de achterste naar achteren, de zijwanden zakken in de onderbouw. Dan stuur je in de open lucht.
##    zet_stand(0) = omhoog, zet_stand(1) = omlaag; alles daartussen is de beweging.
##  - Binnen: stuurwiel, één handel (vooruit / neutraal / achteruit + gas) met een zwarte knop,
##    aan stuurboord het aluminium meterpaneel in een houten lessenaar (olie, toeren, ampère, Hobbs-urenteller,
##    temperatuur, oliedruklampje, contactsleutel), aan bakboord het kastje met de marifoons.
## Assen als in AvontuurBuilder: +X = boeg, +Y = omhoog (0 = waterlijn), +Z = stuurboord.

const X0 := -7.75                # achterwand
const X1 := -5.35                # voorwand
const B := 1.28                  # halve breedte
const RAAM_Y := 2.02             # bovenkant van de rode onderbouw = scharnier van de ramen
const Y1 := 3.22                 # onderkant van het dak
const VLOER := 1.14
const WIEL := Vector3(-6.12, 2.06, 0.0)
const OOG := Vector3(-6.62, VLOER + 1.60, 0.0)     # ogen van de stuurman (first person)
const VOOR_MAX := PI * 0.5        # voorste ramen liggen plat op de beugel voor de hut
const ACHTER_MAX := deg_to_rad(80.0)   # achterste ramen rusten schuin op de roef achter
const DAK_ACHTER := 3.0           # m, zo ver schuift het dak naar achteren
const DAK_OMLAAG := 0.52          # m, en zo veel zakt het (ligt dan op de reling van de roef achter)
const ZAK := 1.12                 # m, zo diep zakken de zijwanden

var o: AvontuurBuilder
var m: Dictionary
var t: Dictionary
var fijn := true

var dak: Node3D
var voor: Array[Node3D] = []
var achter: Array[Node3D] = []
var zijen: Array[Node3D] = []
var deuren: Array = []           # per kant (BB, SB): [onderste helft, bovenste helft]; draaien om y
const DEUR_X := [-6.72, -5.95]   # deuropening in de zijwanden
const DEUR_OPEN := 1.75          # rad, zo ver zwaait een open deur naar buiten
var wiel: Node3D
var handel: Node3D
var naalden := {}                # "olie", "toeren", "amp", "temp" -> Node3D (draait om z)
var hobbs: Label3D
var olielamp: StandardMaterial3D
var marifoon_scherm: Label3D
var stand := 0.0


func _init(schip: AvontuurBuilder) -> void:
	o = schip
	m = schip.m
	t = schip.tm.m
	fijn = schip.fijn


func bouw() -> void:
	_onderbouw()
	_zijwanden()
	_voor_en_achter()
	_dak()
	_stuurstand()
	_meterpaneel()
	_marifoons()
	zet_stand(0.0)


## Koppelt de bewegende stuurhutdelen uit het Blender-model (assets/schepen/avontuur.glb) en plaatst
## de bewegende meternaalden, Hobbs-urenteller, oliedruklamp en marifoon-kanaalweergave op het paneel.
func koppel(model: Node3D) -> void:
	dak = model.find_child("Dak", true, false) as Node3D
	voor.clear()
	achter.clear()
	for k in 3:
		voor.append(model.find_child("Voorraam%d" % k, true, false) as Node3D)
		achter.append(model.find_child("Achterraam%d" % k, true, false) as Node3D)
	zijen = [
		model.find_child("ZijwandBB", true, false) as Node3D,
		model.find_child("ZijwandSB", true, false) as Node3D,
	]
	deuren = [
		[model.find_child("DeurOnderBB", true, false) as Node3D, model.find_child("DeurBovenBB", true, false) as Node3D],
		[model.find_child("DeurOnderSB", true, false) as Node3D, model.find_child("DeurBovenSB", true, false) as Node3D],
	]
	wiel = model.find_child("Stuurwiel", true, false) as Node3D
	handel = model.find_child("Handel", true, false) as Node3D
	_meterpaneel_dynamisch()
	_marifoon_tekst()
	zet_stand(0.0)


# ------------------------------------------------------------------ hulpjes
## Losse bouwer voor een onderdeel dat beweegt: pivot staat op `as_`, de inhoud wordt in scheepsmaten gebouwd.
func _deel(naam: String, as_: Vector3) -> Dictionary:
	var pivot := Node3D.new()
	pivot.name = naam
	pivot.position = as_
	o.g.add_child(pivot)
	var inhoud := Node3D.new()
	inhoud.position = -as_
	pivot.add_child(inhoud)
	var bw := TerreinBouwer.new()
	bw.facet = o.tm.facetten()
	return {"pivot": pivot, "inhoud": inhoud, "b": bw, "v": BouwVormen.new(bw, t.rubber, fijn)}


func _klaar(d: Dictionary) -> Node3D:
	(d["b"] as TerreinBouwer).klaar(d["inhoud"])
	return d["pivot"]


static func _sm(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


# ------------------------------------------------------------------ vast deel
func _onderbouw() -> void:
	var b := o.b
	const D := 0.04
	b.doos(X0, X1, 1.10, VLOER, -B, B, m.binnen)
	for zij: float in [-1.0, 1.0]:
		# rode onderwand met een deuropening (DEUR_X), drempel en een rand bovenop waar de zijwand in zakt
		for stuk: Array in [[X0, DEUR_X[0]], [DEUR_X[1], X1]]:
			b.doos(stuk[0], stuk[1], 0.75, RAAM_Y, zij * (B - D), zij * B, m.rood)
			b.doos(stuk[0], stuk[1], RAAM_Y - 0.02, RAAM_Y + 0.01, zij * (B - 0.10), zij * (B + 0.02), m.bruin)
		b.doos(DEUR_X[0], DEUR_X[1], 0.75, VLOER + 0.04, zij * (B - D), zij * B, m.bruin)
		b.buis(Vector3(X1, 0.75, zij * B), Vector3(X1, RAAM_Y, zij * B), 0.03, 0.03, m.rood, 8)
		_deur_onder(zij)
	for x: float in [X0 + D * 0.5, X1 - D * 0.5]:
		b.doos(x - D * 0.5, x + D * 0.5, 0.75, RAAM_Y, -B + D, B - D, m.rood)
	b.doos(X1, X1 + 0.025, 1.10, 1.92, -0.35, 0.35, m.rood)
	b.buis(Vector3(X1, 1.62, 0.62), Vector3(X1 + 0.05, 1.62, 0.62), 0.085, 0.085, t.rubber, 16)
	b.doos(X1, X1 + 0.03, RAAM_Y - 0.03, RAAM_Y + 0.02, -B - 0.02, B + 0.02, m.bruin)
	b.doos(X0 - 0.03, X0, RAAM_Y - 0.03, RAAM_Y + 0.02, -B - 0.02, B + 0.02, m.bruin)


# ------------------------------------------------------------------ zijwanden (zakken)
func _zijwanden() -> void:
	for zij: float in [-1.0, 1.0]:
		var d := _deel("Zijwand" + ("SB" if zij > 0.0 else "BB"), Vector3(-6.55, RAAM_Y, zij * B))
		var b: TerreinBouwer = d["b"]
		var v: BouwVormen = d["v"]
		var op := func(p: Vector2, uit: float) -> Vector3: return Vector3(p.x, p.y, zij * (B + uit))
		var n := Vector3(0, 0, zij)
		for deel: Array in [[X0, DEUR_X[0]], [DEUR_X[1], X1]]:
			var a: float = deel[0]
			var c: float = deel[1]
			v.wand([Vector2(a, RAAM_Y), Vector2(c, RAAM_Y), Vector2(c, Y1), Vector2(a, Y1)],
				v.rond([Vector2(a + 0.10, RAAM_Y + 0.16), Vector2(c - 0.10, RAAM_Y + 0.16), Vector2(c - 0.10, Y1 - 0.13), Vector2(a + 0.10, Y1 - 0.13)], 0.10), op, n, m.bruin, m.binnen, m.ruit)
		for x: float in [X0, X1]:
			b.buis(Vector3(x, RAAM_Y, zij * B), Vector3(x, Y1, zij * B), 0.03, 0.03, m.bruin, 8)
		for x: float in DEUR_X:
			b.doos(x - 0.025, x + 0.025, RAAM_Y, Y1 - 0.02, zij * B, zij * (B + 0.03), m.bruin)
		b.doos(DEUR_X[0], DEUR_X[1], Y1 - 0.04, Y1, zij * (B - 0.02), zij * (B + 0.03), m.bruin)
		var wand := _klaar(d)
		zijen.append(wand)
		_deur_boven(zij, d["inhoud"])


## Deur in de zijwand: draait om zijn voorkant (scharnier op DEUR_X[1]) naar buiten. Onderste helft zit vast aan de
## onderbouw, bovenste helft (met raam) aan de zijwand, zodat hij meezakt als de stuurhut omlaag gaat.
func _deur_onder(zij: float) -> void:
	var d := _deel("DeurOnder" + ("SB" if zij > 0.0 else "BB"), Vector3(DEUR_X[1], 0.0, zij * (B + 0.01)))
	var b: TerreinBouwer = d["b"]
	b.doos(DEUR_X[0] + 0.03, DEUR_X[1] - 0.03, VLOER + 0.05, RAAM_Y, zij * (B - 0.005), zij * (B + 0.03), m.bruin)
	b.doos(DEUR_X[0] + 0.10, DEUR_X[1] - 0.10, VLOER + 0.20, RAAM_Y - 0.15, zij * (B + 0.03), zij * (B + 0.04), m.bruin)
	b.buis(Vector3(DEUR_X[0] + 0.12, 1.85, zij * (B + 0.04)), Vector3(DEUR_X[0] + 0.12, 1.85, zij * (B + 0.10)), 0.011, 0.011, t.rvs, 8)
	b.buis(Vector3(DEUR_X[0] + 0.12, 1.85, zij * (B + 0.10)), Vector3(DEUR_X[0] + 0.24, 1.85, zij * (B + 0.10)), 0.012, 0.012, t.rvs, 8)
	b.buis(Vector3(DEUR_X[0] + 0.12, 1.85, zij * (B - 0.01)), Vector3(DEUR_X[0] + 0.12, 1.85, zij * (B - 0.07)), 0.011, 0.011, t.rvs, 8)
	deuren.append([_klaar(d)])


func _deur_boven(zij: float, wand_inhoud: Node3D) -> void:
	var d := _deel("DeurBoven" + ("SB" if zij > 0.0 else "BB"), Vector3(DEUR_X[1], 0.0, zij * (B + 0.01)))
	var v: BouwVormen = d["v"]
	var a: float = DEUR_X[0] + 0.03
	var c: float = DEUR_X[1] - 0.03
	v.wand([Vector2(a, RAAM_Y), Vector2(c, RAAM_Y), Vector2(c, Y1 - 0.04), Vector2(a, Y1 - 0.04)],
		v.rond([Vector2(a + 0.08, RAAM_Y + 0.16), Vector2(c - 0.08, RAAM_Y + 0.16), Vector2(c - 0.08, Y1 - 0.15), Vector2(a + 0.08, Y1 - 0.15)], 0.08),
		func(p: Vector2, uit: float) -> Vector3: return Vector3(p.x, p.y, zij * (B + 0.02 + uit)), Vector3(0, 0, zij), m.bruin, m.binnen, m.ruit)
	var piv := _klaar(d)
	# onder de zijwand hangen (in scheepsmaten), zodat hij meezakt
	o.g.remove_child(piv)
	wand_inhoud.add_child(piv)
	(deuren[0 if zij < 0.0 else 1] as Array).append(piv)


# ------------------------------------------------------------------ voor- en achterramen (klappen)
func _voor_en_achter() -> void:
	var br := 2.0 * B / 3.0
	for k in 3:
		var z0 := -B + br * k
		var paneel := [Vector2(z0, RAAM_Y), Vector2(z0 + br, RAAM_Y), Vector2(z0 + br, Y1), Vector2(z0, Y1)]
		var raam := [Vector2(z0 + 0.10, RAAM_Y + 0.16), Vector2(z0 + br - 0.10, RAAM_Y + 0.16), Vector2(z0 + br - 0.10, Y1 - 0.13), Vector2(z0 + 0.10, Y1 - 0.13)]
		for r: float in [1.0, -1.0]:
			var x := X1 if r > 0.0 else X0
			var d := _deel(("Voorraam" if r > 0.0 else "Achterraam") + str(k), Vector3(x, RAAM_Y, z0 + br * 0.5))
			var v: BouwVormen = d["v"]
			v.wand(paneel, v.rond(raam, 0.10), func(p: Vector2, uit: float) -> Vector3: return Vector3(x + r * uit, p.y, p.x), Vector3(r, 0, 0), m.bruin, m.binnen, m.ruit)
			var b: TerreinBouwer = d["b"]
			b.doos(x - 0.02, x + 0.02, Y1 - 0.04, Y1, z0 + 0.02, z0 + br - 0.02, m.bruin)
			for z: float in [z0 + 0.25, z0 + br - 0.25]:       # scharnieren
				b.buis(Vector3(x + r * 0.01, RAAM_Y, z - 0.05), Vector3(x + r * 0.01, RAAM_Y, z + 0.05), 0.018, 0.018, t.rvs, 8)
			(voor if r > 0.0 else achter).append(_klaar(d))


# ------------------------------------------------------------------ dak (gaat eraf)
func _dak() -> void:
	var d := _deel("Dak", Vector3(-6.55, Y1, 0.0))
	var b: TerreinBouwer = d["b"]
	var v: BouwVormen = d["v"]
	b.doos(X0 - 0.16, X1 + 0.20, Y1, Y1 + 0.035, -B - 0.17, B + 0.17, m.bruin)
	# licht bol wit dak
	var n := 12 if fijn else 6
	var x0 := X0 - 0.18
	var x1 := X1 + 0.22
	var half := B + 0.19
	var y := Y1 + 0.095
	for j in n:
		var a := -1.0 + 2.0 * j / n
		var c := -1.0 + 2.0 * (j + 1) / n
		var ya := y + 0.05 * (1.0 - a * a)
		var yc := y + 0.05 * (1.0 - c * c)
		var na := Vector3(0, 1, 0.1 * a / half).normalized()
		var nc := Vector3(0, 1, 0.1 * c / half).normalized()
		b._vlak([Vector3(x0, ya, a * half), Vector3(x1, ya, a * half), Vector3(x1, yc, c * half), Vector3(x0, yc, c * half)], Vector3.UP, m.wit, [na, na, nc, nc])
		for x: float in [x0, x1]:
			b._vlak([Vector3(x, y - 0.06, a * half), Vector3(x, ya, a * half), Vector3(x, yc, c * half), Vector3(x, y - 0.06, c * half)], Vector3(signf(x - x0 - 0.01), 0, 0), m.wit)
	for zij: float in [-1.0, 1.0]:
		b.doos(x0, x1, Y1 + 0.035, Y1 + 0.10, zij * (B + 0.17), zij * (B + 0.19), m.wit)
		b.doos(-6.40, -5.35, Y1 + 0.17, Y1 + 0.20, zij * 0.06, zij * 1.12, t.zonnepaneel)
		for z: float in [0.06, 1.12]:
			b.doos(-6.42, -5.33, Y1 + 0.13, Y1 + 0.205, zij * z - 0.015, zij * z + 0.015, t.zink)
		# navigatielichten aan de dakrand: groen stuurboord, rood bakboord
		b.doos(-5.75, -5.50, 3.05, 3.20, zij * 1.30, zij * 1.43, t.rubber)
		var licht := BinkBuilder._lak(Color(0.0, 0.35, 0.10) if zij > 0.0 else Color(0.65, 0.02, 0.02), 0.2, 0.5)
		b.buis(Vector3(-5.56, 3.07, zij * 1.44), Vector3(-5.56, 3.18, zij * 1.44), 0.045, 0.045, licht, 12)
	# twee gele zwaailichten en antennes (marifoon en GPS)
	for z: float in [-0.12, 0.12]:
		b.buis(Vector3(-7.0, Y1 + 0.12, z), Vector3(-7.0, Y1 + 0.22, z), 0.035, 0.03, t.rubber, 10)
		b.buis(Vector3(-7.0, Y1 + 0.22, z), Vector3(-7.0, Y1 + 0.32, z), 0.045, 0.04, m.geel, 12)
	b.buis(Vector3(-7.3, Y1 + 0.1, -1.1), Vector3(-7.3, Y1 + 2.0, -1.1), 0.012, 0.005, m.wit, 6)
	b.buis(Vector3(-7.6, Y1 + 0.1, 0.8), Vector3(-7.6, Y1 + 1.5, 0.8), 0.010, 0.005, m.wit, 6)
	v.ring(Vector3(-6.55, Y1 + 0.02, 0.0), Vector3.UP, 0.02, 0.01, m.wit, 6)
	dak = _klaar(d)


# ------------------------------------------------------------------ stuurstand: stuurwiel en handel
func _stuurstand() -> void:
	var b := o.b
	# middenkast voor het stuurwiel (stuurkolom) en een lage lessenaar aan stuurboord
	b.doos(-5.95, X1 - 0.04, VLOER, 2.06, -0.62, 0.30, m.binnen)
	b.doos(-5.93, X1 - 0.04, VLOER, 1.66, 0.48, B - 0.04, m.binnen)
	# stuurwiel met spaken en handgrepen, draait om de x-as
	var d := _deel("Stuurwiel", WIEL)
	var wb: TerreinBouwer = d["b"]
	var wv: BouwVormen = d["v"]
	wv.ring(WIEL, Vector3.RIGHT, 0.36, 0.02, t.bord, 32 if fijn else 16)
	wb.buis(WIEL + Vector3(-0.06, 0, 0), WIEL + Vector3(0.10, 0, 0), 0.06, 0.06, t.bord, 14)
	for k in 8:
		var r := Vector3(0, cos(TAU * k / 8.0), sin(TAU * k / 8.0))
		wb.buis(WIEL, WIEL + r * 0.36, 0.014, 0.018, t.bord, 6)
		wb.buis(WIEL + r * 0.37, WIEL + r * 0.50, 0.020, 0.016, t.bord, 8)
	wb.buis(WIEL + Vector3(0.10, 0, 0), WIEL + Vector3(0.18, 0, 0), 0.04, 0.04, t.staal, 10)
	wiel = _klaar(d)
	# handel (één handel voor koppeling en gas): chromen arm met zwarte bol, links naast het meterpaneel
	var hp := Vector3(-5.84, 1.62, 0.40)
	b.doos(hp.x - 0.07, hp.x + 0.07, VLOER, hp.y, hp.z - 0.07, hp.z + 0.07, m.binnen)
	b.doos(hp.x - 0.09, hp.x + 0.09, hp.y, hp.y + 0.06, hp.z - 0.06, hp.z + 0.06, t.staal)
	var hd := _deel("Handel", hp + Vector3(0, 0.06, 0))
	var hb: TerreinBouwer = hd["b"]
	var top := hp + Vector3(-0.04, 0.42, -0.03)
	hb.buis(hp + Vector3(0, 0.06, 0), top, 0.018, 0.014, t.rvs, 10)
	hb.buis(top + Vector3(0, -0.02, 0), top + Vector3(0, 0.07, 0), 0.055, 0.045, BinkBuilder._lak(Color(0.05, 0.05, 0.05), 0.35), 14)
	handel = _klaar(hd)


# ------------------------------------------------------------------ meterpaneel aan stuurboord
## Paneelassen: R = naar rechts (stuurboord), U = omhoog langs de schuine plaat, N = naar de stuurman.
var _pc := Vector3.ZERO
var _pr := Vector3.BACK
var _pu := Vector3.UP
var _pn := Vector3.LEFT


func _p(x: float, y: float, uit := 0.0) -> Vector3:
	return _pc + _pr * x + _pu * y + _pn * uit


func _meterpaneel() -> void:
	var b := o.b
	var lage := Vector3(-5.86, 1.66, 0.0)
	var hoge := Vector3(-5.46, 1.94, 0.0)
	_pu = (hoge - lage).normalized()
	_pr = Vector3.BACK
	_pn = _pr.cross(_pu).normalized()
	if _pn.x > 0.0:
		_pn = -_pn
	_pc = (lage + hoge) * 0.5 + Vector3(0, 0, 0.87)
	# houten lessenaar (schuin blad met lijst) en de aluminium plaat met schroeven
	var kast_l := Vector3(-5.93, 1.60, 0.0)
	for zij: float in [0.50, B - 0.05]:
		b._vlak([Vector3(kast_l.x, VLOER, zij), Vector3(X1 - 0.04, VLOER, zij), Vector3(X1 - 0.04, 2.0, zij), Vector3(-5.46, 1.98, zij), Vector3(-5.93, 1.66, zij)], Vector3(0, 0, -1.0 if zij < 1.0 else 1.0), m.binnen)
	b.balk_as(_p(0, 0, -0.02), _pr * 0.37, _pu * 0.26, _pn * 0.02, m.binnen)
	var alu := TerreinMaterialen.std(Color(0.70, 0.71, 0.72), 0.32, 0.85)
	b.balk_as(_p(0, 0, 0.004), _pr * 0.33, _pu * 0.205, _pn * 0.004, alu)
	for hx: float in [-0.31, 0.31]:
		for hy: float in [-0.185, 0.185]:
			b.buis(_p(hx, hy, 0.008), _p(hx, hy, 0.014), 0.008, 0.008, t.staal, 6)
	# meters (plaats op de plaat in m, straal)
	_meter("olie", Vector2(-0.21, 0.07), 0.068, [[0, "0"], [1, "1"], [2, "2"], [3, "3"], [4, "4"], [5, "5"]], 0.0, 5.0, -60.0, 60.0, "bar")
	_meter("toeren", Vector2(0.0, 0.08), 0.098, [[200, "2"], [500, "5"], [1000, "10"], [1500, "15"], [2000, "20"], [2500, "25"], [3000, "30"]], 0.0, 3000.0, -132.0, 120.0, "U/min ×100")
	_meter("amp", Vector2(0.215, 0.07), 0.066, [[-30, "30"], [0, "0"], [30, "30"]], -30.0, 30.0, -50.0, 50.0, "AMPS")
	_meter("temp", Vector2(0.215, -0.11), 0.064, [[40, "40"], [60, "60"], [80, "80"], [100, "100"], [130, "130"]], 40.0, 130.0, -55.0, 55.0, "°C")
	# Hobbs-urenteller
	b.buis(_p(0.0, -0.115, 0.0), _p(0.0, -0.115, 0.012), 0.078, 0.078, t.rvs, 24)
	b.buis(_p(0.0, -0.115, 0.012), _p(0.0, -0.115, 0.016), 0.066, 0.066, BinkBuilder._lak(Color(0.10, 0.14, 0.25), 0.5), 24)
	hobbs = _tekst("671152", _p(0.0, -0.11, 0.018), 0.019, Color(0.95, 0.93, 0.85))
	_tekst("Hobbs", _p(0.0, -0.07, 0.018), 0.012, Color(0.85, 0.85, 0.9))
	_tekst("TOTAL HOURS", _p(0.0, -0.145, 0.018), 0.008, Color(0.85, 0.85, 0.9))
	# oliedruklampje, contactsleutel, startknop en schakelaar
	olielamp = TerreinMaterialen.std(Color(0.35, 0.02, 0.02), 0.3)
	olielamp.emission_enabled = true
	olielamp.emission = Color(1.0, 0.05, 0.03)
	olielamp.emission_energy_multiplier = 0.0
	b.buis(_p(-0.26, -0.15, 0.0), _p(-0.26, -0.15, 0.018), 0.022, 0.020, olielamp, 14)
	_tekst("OIL", _p(-0.26, -0.19, 0.006), 0.010, Color(0.15, 0.15, 0.15))
	b.buis(_p(-0.16, -0.155, 0.0), _p(-0.16, -0.155, 0.03), 0.03, 0.026, t.staal, 14)
	b.balk_as(_p(-0.16, -0.155, 0.04), _pr * 0.006, _pu * 0.03, _pn * 0.012, t.rvs)
	b.buis(_p(-0.18, -0.06, 0.0), _p(-0.18, -0.06, 0.04), 0.03, 0.03, BinkBuilder._lak(Color(0.05, 0.05, 0.05), 0.5), 16)
	b.buis(_p(0.12, -0.14, 0.0), _p(0.12, -0.14, 0.05), 0.006, 0.008, t.rvs, 8)


## Bewegende wijzerplaten, naalden, urenteller en oliedruklamp bovenop het Blender-meterpaneel.
func _meterpaneel_dynamisch() -> void:
	var b := o.b
	var lage := Vector3(-5.86, 1.66, 0.0)
	var hoge := Vector3(-5.46, 1.94, 0.0)
	_pu = (hoge - lage).normalized()
	_pr = Vector3.BACK
	_pn = _pr.cross(_pu).normalized()
	if _pn.x > 0.0:
		_pn = -_pn
	_pc = (lage + hoge) * 0.5 + Vector3(0, 0, 0.87)
	_meter("olie", Vector2(-0.21, 0.07), 0.068, [[0, "0"], [1, "1"], [2, "2"], [3, "3"], [4, "4"], [5, "5"]], 0.0, 5.0, -60.0, 60.0, "bar", false)
	_meter("toeren", Vector2(0.0, 0.08), 0.098, [[200, "2"], [500, "5"], [1000, "10"], [1500, "15"], [2000, "20"], [2500, "25"], [3000, "30"]], 0.0, 3000.0, -132.0, 120.0, "U/min ×100", false)
	_meter("amp", Vector2(0.215, 0.07), 0.066, [[-30, "30"], [0, "0"], [30, "30"]], -30.0, 30.0, -50.0, 50.0, "AMPS", false)
	_meter("temp", Vector2(0.215, -0.11), 0.064, [[40, "40"], [60, "60"], [80, "80"], [100, "100"], [130, "130"]], 40.0, 130.0, -55.0, 55.0, "°C", false)
	hobbs = _tekst("671152", _p(0.0, -0.11, 0.019), 0.019, Color(0.95, 0.93, 0.85))
	_tekst("Hobbs", _p(0.0, -0.07, 0.019), 0.012, Color(0.85, 0.85, 0.9))
	_tekst("TOTAL HOURS", _p(0.0, -0.145, 0.019), 0.008, Color(0.85, 0.85, 0.9))
	olielamp = TerreinMaterialen.std(Color(0.35, 0.02, 0.02), 0.3)
	olielamp.emission_enabled = true
	olielamp.emission = Color(1.0, 0.05, 0.03)
	olielamp.emission_energy_multiplier = 0.0
	b.buis(_p(-0.26, -0.15, 0.0), _p(-0.26, -0.15, 0.019), 0.022, 0.020, olielamp, 14)
	_tekst("OIL", _p(-0.26, -0.19, 0.007), 0.010, Color(0.15, 0.15, 0.15))


func _marifoon_tekst() -> void:
	var zb := -B + 0.045
	marifoon_scherm = Label3D.new()
	marifoon_scherm.text = "16"
	marifoon_scherm.font_size = 48
	marifoon_scherm.pixel_size = 0.04 / 48.0
	marifoon_scherm.modulate = Color(0.12, 0.05, 0.0)
	marifoon_scherm.outline_size = 0
	marifoon_scherm.position = Vector3(-7.37, 1.733, zb + 0.308)
	o.g.add_child(marifoon_scherm)


func _tekst(s: String, p: Vector3, hoog: float, kleur: Color) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font_size = 48
	l.pixel_size = hoog / 48.0
	l.modulate = kleur
	l.outline_size = 0
	l.double_sided = false
	l.transform = Transform3D(Basis(_pr, _pu, _pn), p)
	o.g.add_child(l)
	return l


## Meter met wijzerplaat, streepjes, cijfers en een naald (Node3D die om z draait).
func _meter(naam: String, c2: Vector2, r: float, cijfers: Array, lo: float, hi: float, a_lo: float, a_hi: float, eenheid: String, met_huis := true) -> void:
	var b := o.b
	var c := _p(c2.x, c2.y, 0.0)
	if met_huis:
		var zwart := BinkBuilder._lak(Color(0.03, 0.03, 0.035), 0.4)
		b.buis(c, c + _pn * 0.014, r * 1.18, r * 1.12, BinkBuilder._lak(Color(0.12, 0.11, 0.08), 0.5, 0.6), 28 if fijn else 16)
		b.buis(c + _pn * 0.014, c + _pn * 0.016, r, r, zwart, 28 if fijn else 16)
	var wit := TerreinMaterialen.std(Color(0.92, 0.92, 0.88), 0.5)
	var hoek := func(w: float) -> float: return deg_to_rad(lerpf(a_lo, a_hi, (w - lo) / (hi - lo)))
	var stappen := 12
	for i in stappen + 1:
		var a: float = lerpf(deg_to_rad(a_lo), deg_to_rad(a_hi), float(i) / stappen)
		var dir := _pu * cos(a) + _pr * sin(a)
		var lang := 0.20 if i % 2 == 0 else 0.12
		b.buis(c + _pn * 0.017 + dir * r * (0.92 - lang), c + _pn * 0.017 + dir * r * 0.92, 0.0022, 0.0022, wit, 4)
	for q: Array in cijfers:
		var a: float = hoek.call(float(q[0]))
		var dir := _pu * cos(a) + _pr * sin(a)
		_tekst(str(q[1]), c + _pn * 0.018 + dir * r * 0.58, r * 0.26, Color(0.95, 0.95, 0.92))
	_tekst(eenheid, c + _pn * 0.018 - _pu * r * 0.45, r * 0.16, Color(0.9, 0.9, 0.88))
	# naald: pivot in het midden, wijst langs +U bij hoek 0
	var nd := Node3D.new()
	nd.name = "Naald_" + naam
	nd.transform = Transform3D(Basis(_pr, _pu, _pn), c + _pn * 0.020)
	o.g.add_child(nd)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(r * 0.05, r * 0.95, 0.003)
	mi.mesh = bm
	mi.position = Vector3(0, r * 0.38, 0)
	var nm := TerreinMaterialen.std(Color(0.95, 0.78, 0.45) if naam == "toeren" else Color(0.95, 0.95, 0.9), 0.5)
	nm.emission_enabled = true
	nm.emission = nm.albedo_color
	nm.emission_energy_multiplier = 0.25
	mi.material_override = nm
	nd.add_child(mi)
	var dop := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.10
	cm.bottom_radius = r * 0.10
	cm.height = 0.006
	dop.mesh = cm
	dop.rotation.x = PI * 0.5
	dop.material_override = nm
	nd.add_child(dop)
	naalden[naam] = {"node": nd, "lo": lo, "hi": hi, "a_lo": deg_to_rad(a_lo), "a_hi": deg_to_rad(a_hi)}


# ------------------------------------------------------------------ marifoons aan bakboord
func _marifoons() -> void:
	var b := o.b
	var eik := BinkBuilder._lak(Color(0.80, 0.64, 0.42), 0.7)
	var hout := BinkBuilder._lak(Color(0.62, 0.36, 0.17), 0.6)
	var zw := BinkBuilder._lak(Color(0.06, 0.06, 0.07), 0.45)
	var groen := BinkBuilder._lak(Color(0.36, 0.45, 0.30), 0.55)
	var zb := -B + 0.04                 # binnenkant van de bakboordwand
	const XA := -7.66
	const XB := -6.82
	# eiken kastje: bodem, plank, blad en achterwand van gelakte planken
	b.doos(XA, XB, 1.38, 1.40, zb, zb + 0.46, eik)
	b.doos(XA, XB, 1.92, 1.95, zb, zb + 0.52, eik)
	b.doos(XA, XA + 0.02, 1.38, 1.92, zb, zb + 0.46, hout)
	b.doos(XB - 0.02, XB, 1.38, 1.92, zb, zb + 0.46, eik)
	b.doos(XA, XB, 1.38, 1.92, zb, zb + 0.015, hout)
	b.doos(XA, XB, VLOER, 1.38, zb + 0.40, zb + 0.42, eik)
	# Sailor RT144 (groen, rond kanaalwiel)
	b.doos(-7.58, -7.18, 1.40, 1.68, zb + 0.06, zb + 0.32, groen)
	b.buis(Vector3(-7.47, 1.53, zb + 0.32), Vector3(-7.47, 1.53, zb + 0.335), 0.085, 0.085, zw, 24 if fijn else 12)
	b.buis(Vector3(-7.47, 1.53, zb + 0.335), Vector3(-7.47, 1.53, zb + 0.34), 0.078, 0.078, TerreinMaterialen.std(Color(0.85, 0.85, 0.82), 0.4), 24 if fijn else 12)
	b.buis(Vector3(-7.25, 1.62, zb + 0.32), Vector3(-7.25, 1.62, zb + 0.35), 0.014, 0.014, zw, 10)
	b.buis(Vector3(-7.25, 1.48, zb + 0.32), Vector3(-7.25, 1.48, zb + 0.35), 0.014, 0.014, zw, 10)
	for x: float in [-7.565, -7.195]:
		b.buis(Vector3(x, 1.44, zb + 0.35), Vector3(x, 1.64, zb + 0.35), 0.006, 0.006, t.rvs, 6)
	# Icom bovenop, met oranje scherm
	b.doos(-7.50, -7.24, 1.68, 1.78, zb + 0.08, zb + 0.30, zw)
	var oranje := TerreinMaterialen.std(Color(0.95, 0.55, 0.10), 0.3)
	oranje.emission_enabled = true
	oranje.emission = Color(1.0, 0.55, 0.12)
	oranje.emission_energy_multiplier = 0.8
	b.doos(-7.46, -7.33, 1.70, 1.765, zb + 0.30, zb + 0.305, oranje)
	marifoon_scherm = Label3D.new()
	marifoon_scherm.text = "16"
	marifoon_scherm.font_size = 48
	marifoon_scherm.pixel_size = 0.04 / 48.0
	marifoon_scherm.modulate = Color(0.12, 0.05, 0.0)
	marifoon_scherm.outline_size = 0
	marifoon_scherm.position = Vector3(-7.37, 1.733, zb + 0.307)
	o.g.add_child(marifoon_scherm)
	# Explorer A4 (zwart, grijs scherm) rechts ernaast
	b.doos(-7.12, -6.88, 1.70, 1.86, zb + 0.10, zb + 0.20, zw)
	var lcd := TerreinMaterialen.std(Color(0.62, 0.66, 0.62), 0.3)
	lcd.emission_enabled = true
	lcd.emission = Color(0.55, 0.62, 0.58)
	lcd.emission_energy_multiplier = 0.35
	b.doos(-7.06, -6.94, 1.73, 1.83, zb + 0.20, zb + 0.205, lcd)
	b.buis(Vector3(-6.91, 1.74, zb + 0.20), Vector3(-6.91, 1.74, zb + 0.23), 0.018, 0.018, zw, 12)
	# hoorn aan de achterwand met krulsnoer, en de handmarifoon in zijn houder
	b.doos(-7.66, -7.62, 1.46, 1.70, zb + 0.12, zb + 0.20, zw)
	b.balk(Vector3(-7.61, 1.68, zb + 0.16), Vector3(-7.61, 1.47, zb + 0.16), 0.05, 0.035, zw)
	var vorig := Vector3(-7.61, 1.47, zb + 0.16)
	for i in (40 if fijn else 16):
		var f := float(i + 1) / (40 if fijn else 16)
		var h := f * TAU * 7.0
		var p := Vector3(-7.56 + 0.10 * f, 1.47 - 0.40 * f, zb + 0.20) + Vector3(cos(h), 0, sin(h)) * 0.018
		b.buis(vorig, p, 0.004, 0.004, zw, 5)
		vorig = p
	b.doos(-6.98, -6.90, 1.40, 1.56, zb + 0.30, zb + 0.36, zw)
	b.doos(-6.965, -6.915, 1.56, 1.66, zb + 0.32, zb + 0.34, zw)


# ------------------------------------------------------------------ bewegen
## 0 = stuurhut omhoog (dicht), 1 = omlaag (open, dak eraf).
func zet_stand(f: float) -> void:
	stand = clampf(f, 0.0, 1.0)
	var d := _sm(0.0, 0.35, stand)
	dak.position = Vector3(-6.55 - DAK_ACHTER * d, Y1 + 0.30 * sin(PI * minf(d * 1.15, 1.0)) - DAK_OMLAAG * d, 0.0)
	var k := _sm(0.30, 0.70, stand)
	for p: Node3D in voor:
		p.rotation.z = -VOOR_MAX * k
	for p: Node3D in achter:
		p.rotation.z = ACHTER_MAX * k
	var z := _sm(0.65, 1.0, stand)
	for i in zijen.size():
		var zij := -1.0 if i == 0 else 1.0
		zijen[i].position = Vector3(-6.55, RAAM_Y - ZAK * z, zij * (B - 0.06 * minf(z * 6.0, 1.0)))
		zijen[i].visible = z < 0.999


## Deur open (0..1) per kant: 0 = bakboord, 1 = stuurboord.
func zet_deur(kant: int, f: float) -> void:
	var zij := -1.0 if kant == 0 else 1.0
	for p: Node3D in deuren[kant]:
		p.rotation.y = zij * DEUR_OPEN * clampf(f, 0.0, 1.0)


## Stuurwiel (rad), handel -1..1 en meters bijwerken.
func toon(wiel_hoek: float, handel_f: float, meters: Dictionary) -> void:
	wiel.rotation.x = wiel_hoek
	handel.rotation.z = -0.55 * handel_f
	for naam: String in naalden:
		if not meters.has(naam):
			continue
		var n: Dictionary = naalden[naam]
		var f := clampf((float(meters[naam]) - float(n["lo"])) / (float(n["hi"]) - float(n["lo"])), 0.0, 1.0)
		(n["node"] as Node3D).rotation.z = -lerpf(float(n["a_lo"]), float(n["a_hi"]), f)
	if meters.has("uren"):
		hobbs.text = "%06d" % int(float(meters["uren"]) * 10.0)
	if meters.has("olielamp"):
		olielamp.emission_energy_multiplier = 2.5 if bool(meters["olielamp"]) else 0.0
