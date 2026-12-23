class_name GolfSporen
extends RefCounted
## De golven die boten maken, zoals andere boten ze VOELEN. Zelfde theorie en tabel als het getekende golfveld
## (BoatWaves: Havelock / Cauchy-Poisson, tools/build_wave_green.py), maar op de processor en op de vaste
## klokslag. De server en alle spelers rekenen zo dezelfde golven uit, wat hun videokaart of beeldniveau ook is.
##
## Elke 0,2 s (DRUK_ELKE stappen) laat een varende boot zijn druk op het water achter op zijn spoor. Op hetzelfde
## moment begint elke voelende boot uit te rekenen hoe hoog al die drukken het water 0,4 s later maken, op 15 punten waar
## hij dan ligt. Tussendoor loopt de hoogte vloeiend van de vorige naar de volgende waarde.
##
## Een speler hoort de stand van een ander een fractie later. Daarom telt een druk pas mee als hij 0,8 s oud is; dan
## kent iedereen hem. Dat scheelt alleen vlak naast de romp, binnen de eerste 3 m.

const DRUK_ELKE := 12                # stappen van 1/60 s
const DT := DRUK_ELKE / 60.0
const BRONNEN := 7
const HOUD := 100                    # drukken per boot: 20 s
const JONG := 4                      # zoveel drukken wachten we tot iedereen hem kent
const VER := 45.0                    # m, verder weg zijn golven van deze boten onmeetbaar klein
const STIL := 0.25                   # m/s, langzamer maakt een boot geen golven
const KLEIN := 4.0e-4                # 1/m²: kleinere waarden uit de tabel slaan we over (samen < 0,3 mm)
const NX := 5
const NZ := 3
const EIGEN_BIN := "res://data/bootgolf_green.bin"    # bredere druk: de fysica van de vlet is hierop afgesteld
const EIGEN_TAU := 2.0               # s, zie BoatWaves.PROFILE_TAU

## Hoe hoog de golven zijn ten opzichte van de lineaire theorie: [vaart in m/s], [factor]. Niet gekozen maar uitgerekend met
## tools/reken_golfhoogte.gd: de golven nemen precies de energie mee die de boot in zijn eigen fysica aan golfweerstand kwijt
## is, en die energie gaat met het kwadraat van de hoogte. Verandert de weerstand of de druk van een boot, draai dat script dan
## opnieuw. Onder de laagste vaart zijn golven te klein om te vergelijken; daar loopt de factor vlak door. De weerstand van de
## RIB bevat ook opspattend water, dus zijn golven zijn hiermee eerder iets te hoog dan te laag.
## Geldt voor het beeld (BoatWaves) en voor wat ANDERE boten voelen; niet voor de eigen golven van de vlet.
const HOGER := {
	"vlet": [[1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75, 3.0, 3.5], [0.15, 0.34, 0.45, 0.71, 0.60, 0.75, 0.83, 0.91, 1.11]],
	"thor": [[2.0, 2.5, 3.0, 3.3, 3.62], [0.63, 0.58, 0.69, 0.75, 0.76]],     # komt bovenop ThorPhysics.golf_deel
	"avontuur": [[2.0, 2.5, 3.0], [0.51, 0.64, 0.61]],
	"rib": [[0.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 7.0, 9.0, 11.0], [1.0, 2.39, 1.36, 1.38, 1.85, 2.47, 3.06, 3.69, 4.61, 5.90]],
	"baldur": [[0.5, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 7.0, 9.0, 11.0], [1.0, 1.91, 2.06, 1.08, 0.96, 1.05, 1.17, 1.26, 1.29, 1.38, 1.53]],
}


## Een vlet duwt met zijn volle kop water op. Dat extra deel van zijn gewicht drukt bij de boeg, en geeft de V.
const BOEG := 0.13


## De druk zoals het beeld en andere boten hem krijgen. bronnen: [x, z, m³], van hek naar boeg.
static func naar_buiten(soort: String, bronnen: Array, vaart: float, op_hoogte := true) -> Array:
	var f := hoger(soort, vaart) if op_hoogte else 1.0
	var som := 0.0
	var uit := []
	for b: Vector3 in bronnen:
		som += b.z
		uit.append(Vector3(b.x, b.y, b.z * f))
	if soort == "vlet" and not uit.is_empty():
		uit[-1].z += som * f * BOEG * smoothstep(0.3, 1.0, vaart)
	return uit


static func hoger(soort: String, vaart: float) -> float:
	return ThorPhysics._tabel(HOGER[soort][0], HOGER[soort][1], vaart) if HOGER.has(soort) else 1.0

class Spoor extends RefCounted:
	var nr := PackedInt32Array()          # welke klokslag er in elk vakje staat, -1 = niets
	var x := PackedFloat32Array()
	var z := PackedFloat32Array()
	var v := PackedFloat32Array()         # m³·s
	var stand := PackedVector3Array()     # x, z en richting van de romp (voor de eigen golven)
	var buiten := PackedFloat32Array()    # m³·s, zoals anderen hem voelen (naar_buiten)
	var snel := PackedByteArray()         # 1 = de zeven drukken liggen verdeeld over de afgelegde baan (RIB)
	var laatst := -1
	var stil := 0
	var kuil := 0.0
	var eigen_vel := Vector2.ZERO         # gemiddelde vaart in het eigen assenstelsel

	func _init() -> void:
		nr.resize(HOUD); nr.fill(-1)
		x.resize(HOUD * BRONNEN); z.resize(HOUD * BRONNEN); v.resize(HOUD * BRONNEN)
		stand.resize(HOUD); snel.resize(HOUD); buiten.resize(HOUD * BRONNEN)


## Wat één boot voelt. hoogte() geeft het extra water op een plek in zijn eigen assen (x = boeg, z = stuurboord).
class Voeler extends RefCounted:
	var half_l: float
	var half_b: float
	var diep: float                       # m, zo diep voelt de romp de golf (0 = aan het oppervlak)
	var x_mid: float
	var vorig := PackedFloat32Array()
	var volgend := PackedFloat32Array()
	var tik0 := -1
	var nu := PackedFloat32Array()        # de 15 hoogtes op deze stap
	var iets := false
	# het lopende rekenwerk
	var stuk := DRUK_ELKE
	var gevuld := false
	var n := 0
	var midden := Vector2.ZERO
	var richting := 0.0
	var px := PackedFloat32Array()
	var pz := PackedFloat32Array()
	var eigen: Spoor = null
	var anderen: Array[Spoor] = []
	var sommen: Array[PackedFloat32Array] = []
	var som_eigen := PackedFloat32Array()

	func _init(half_lengte: float, half_breedte: float, diepte := 0.0, midden := 0.0) -> void:
		half_l = half_lengte
		half_b = half_breedte
		diep = diepte
		x_mid = midden
		vorig.resize(NX * NZ); volgend.resize(NX * NZ); nu.resize(NX * NZ)
		px.resize(NX * NZ); pz.resize(NX * NZ); som_eigen.resize(NX * NZ)

	func punt(i: int) -> Vector2:
		return Vector2(x_mid + half_l * (float(i % NX) * 2.0 / (NX - 1) - 1.0), half_b * (float(i / NX) * 2.0 / (NZ - 1) - 1.0))

	func bezig() -> bool:
		return tik0 >= 0 and stuk < DRUK_ELKE and not (anderen.is_empty() and eigen == null)

	func leeg() -> void:
		vorig.fill(0.0); volgend.fill(0.0); nu.fill(0.0)
		tik0 = -1
		stuk = DRUK_ELKE
		gevuld = false
		iets = false

	## De hoogtes voor deze stap klaarzetten.
	func op(tik: int) -> PackedFloat32Array:
		if not iets:
			return nu
		var f := clampf(float(tik - tik0) / DRUK_ELKE, 0.0, 1.0)
		for i in NX * NZ:
			nu[i] = vorig[i] + (volgend[i] - vorig[i]) * f
		return nu

	func hoogte(lx: float, lz: float) -> float:
		if not iets:
			return 0.0
		var fx := clampf(((lx - x_mid) / half_l + 1.0) * 0.5 * (NX - 1), 0.0, NX - 1.001)
		var fz := clampf((lz / half_b + 1.0) * 0.5 * (NZ - 1), 0.0, NZ - 1.001)
		var ix := int(fx)
		var iz := int(fz)
		var k := iz * NX + ix
		return lerpf(lerpf(nu[k], nu[k + 1], fx - ix), lerpf(nu[k + NX], nu[k + NX + 1], fx - ix), fz - iz)


static var _slot := Mutex.new()
static var _tabel := PackedFloat32Array()
static var _tabel_eigen := PackedFloat32Array()
static var _nr := 0
static var _nt := 0
static var _dr := 0.0                     # m per vakje in de tabel
static var _t_max := 0.0
static var _rijen := {}                   # diepte in cm -> {rij, van, tot} voor langzame boten
static var _rijen_snel := {}
static var _rijen_eigen := {}
static var _profielen := {}               # boottype -> verdeling van het gewicht per helling (0, 10, 20, 30 graden)

var sporen := {}                          # id -> Spoor
var voelers := {}                         # id -> Voeler


# ---------------------------------------------------------------- drukken

## Een boot drukt op het water. Alleen op een klokslag die deelbaar is door DRUK_ELKE.
## bronnen: [x, z, m³] in de wereld. snel: verdeel de druk over de baan van de laatste 0,2 s (RIB).
func druk(id: String, tik: int, bronnen: Array, vaart: Vector2, richting: float, midden: Vector2, snel := false, kuil := 0.0, soort := "") -> void:
	var n := tik / DRUK_ELKE
	var s: Spoor = sporen.get(id)
	if s != null and s.laatst == n:
		return
	var nieuw := s == null
	if nieuw:
		if vaart.length() < STIL:
			return
		s = Spoor.new()
		sporen[id] = s
	elif n < s.laatst or n - s.laatst > 5 or Vector2(s.stand[posmod(s.laatst, HOUD)].x, s.stand[posmod(s.laatst, HOUD)].y).distance_to(midden) > 8.0 * (n - s.laatst):
		nieuw = true      # klok versprongen, lang weg geweest of verplaatst: zijn golven van daarvoor vervallen
		s.nr.fill(-1)
	s.stil = s.stil + 1 if vaart.length() < STIL else 0
	if s.stil > HOUD:
		sporen.erase(id)      # ligt al 20 s stil: geen golven meer
		return
	s.kuil = kuil
	var eigen := vaart.rotated(-richting)
	s.eigen_vel = eigen if nieuw else s.eigen_vel.lerp(eigen, 1.0 - exp(-DT / EIGEN_TAU))
	var vorige := s.laatst
	s.laatst = n
	_zet(s, n, bronnen, vaart, richting, midden, snel, s.v)
	_zet(s, n, naar_buiten(soort, bronnen, vaart.length()), vaart, richting, midden, snel, s.buiten)
	if nieuw:
		# doe alsof hij al 20 s zo voer. Een druk die er opeens is, zou een plons zijn.
		for k in range(1, HOUD):
			_verschuif(s, n, n - k, vaart * (-k * DT))
	else:
		for m in range(vorige + 1, n):      # gemiste berichten: ertussenin
			_verschuif(s, n, m, vaart * ((m - n) * DT))


func _verschuif(s: Spoor, van: int, naar: int, weg: Vector2) -> void:
	var a := posmod(van, HOUD)
	var b := posmod(naar, HOUD)
	s.nr[b] = naar
	s.snel[b] = s.snel[a]
	s.stand[b] = s.stand[a] + Vector3(weg.x, weg.y, 0.0)
	for j in BRONNEN:
		s.x[b * BRONNEN + j] = s.x[a * BRONNEN + j] + weg.x
		s.z[b * BRONNEN + j] = s.z[a * BRONNEN + j] + weg.y
		s.v[b * BRONNEN + j] = s.v[a * BRONNEN + j]
		s.buiten[b * BRONNEN + j] = s.buiten[a * BRONNEN + j]


func _zet(s: Spoor, n: int, bronnen: Array, vaart: Vector2, richting: float, midden: Vector2, snel: bool, volume: PackedFloat32Array) -> void:
	var vak := posmod(n, HOUD)
	s.nr[vak] = n
	s.stand[vak] = Vector3(midden.x, midden.y, richting)
	snel = snel and vaart.length() * DT > 0.9
	s.snel[vak] = 1 if snel else 0
	var o := vak * BRONNEN
	if snel:
		var som := Vector3.ZERO
		for b: Vector3 in bronnen:
			som += Vector3(b.x * b.z, b.y * b.z, b.z)
		var c := Vector2(som.x, som.y) / som.z if som.z > 1e-8 else midden
		for j in BRONNEN:
			var p := c - vaart * (DT * (1.0 - (j + 0.5) / BRONNEN))
			s.x[o + j] = p.x
			s.z[o + j] = p.y
			volume[o + j] = som.z * DT / BRONNEN
		return
	for j in BRONNEN:
		var b: Vector3 = bronnen[j] if j < bronnen.size() else Vector3.ZERO
		s.x[o + j] = b.x
		s.z[o + j] = b.y
		volume[o + j] = b.z * DT


## Boten die er niet meer zijn, laten geen spoor meer na.
func ruim(tik: int) -> void:
	for id: String in sporen.keys():
		if tik / DRUK_ELKE - (sporen[id] as Spoor).laatst > 5:
			sporen.erase(id)


## Een lelievlet: zijn gewicht, langs de romp verdeeld zoals het echte onderwaterschip bij deze helling.
func druk_vlet(id: String, tik: int, xf: Transform3D, vaart: Vector2, helling: float, massa: float, soort := BootType.VLET) -> void:
	druk(id, tik, vlet_bronnen(xf, helling, massa, soort), vaart, atan2(xf.basis.x.z, xf.basis.x.x), Vector2(xf.origin.x, xf.origin.z), false, 0.0, "vlet")


func druk_rib(id: String, tik: int, bronnen: Array, pos: Vector3, vel: Vector3, voor: Vector3) -> void:
	druk(id, tik, bronnen, Vector2(vel.x, vel.z), atan2(voor.z, voor.x), Vector2(pos.x, pos.z), true, 0.0, "rib")


## Motorboot Baldur: snel zoals de RIB, met zijn eigen vorm en golfhoogte.
func druk_baldur(id: String, tik: int, b: BaldurPhysics) -> void:
	druk(id, tik, BaldurPhysics.bronnen_van(b.get_transform(), b.drukken()), Vector2(b.vel.x, b.vel.z), atan2(b.basis.x.z, b.basis.x.x), Vector2(b.pos.x, b.pos.z), true, 0.0, "baldur")


func druk_thor(id: String, tik: int, t: ThorPhysics) -> void:
	var f := t.forward()
	var vel := f * t.u + t.starboard() * t.v
	druk(id, tik, BoatWaves.generic_sources(t.get_transform(), ThorPhysics.MASS / 1000.0 * t.golf_deel(), ThorPhysics.LWL),
		Vector2(vel.x, vel.z), atan2(f.z, f.x), Vector2(t.pos.x, t.pos.z), false, t.golf_kuil(absf(t.u)), "thor")


func druk_avontuur(id: String, tik: int, a: WachtschipPhysics) -> void:
	var f := a.forward()
	var vel := f * a.u + a.starboard() * a.v
	druk(id, tik, avontuur_bronnen(a), Vector2(vel.x, vel.z), atan2(f.z, f.x), Vector2(a.pos.x, a.pos.z), false, 0.0, "avontuur")


## Weg of verplaatst: zijn golven van daarvoor vervallen.
func vergeet(id: String) -> void:
	sporen.erase(id)
	if voelers.has(id):
		(voelers[id] as Voeler).leeg()


func leeg() -> void:
	sporen.clear()
	for v: Voeler in voelers.values():
		v.leeg()


## Zet voor deze stap bij elke voelende boot het water klaar.
func op(tik: int) -> void:
	for v: Voeler in voelers.values():
		v.op(tik)


static func voeler_vlet() -> Voeler:
	return Voeler.new(2.85, 0.95)      # dezelfde 15 punten als HullHydrostatics.patch_point


static func voeler_rib() -> Voeler:
	return Voeler.new(RibPhysics.LENGTH * 0.5 + 0.2, RibPhysics.BEAM * 0.5, 0.0, RibPhysics.CG_AFT)


static func voeler_baldur() -> Voeler:
	return Voeler.new(BaldurPhysics.LANG * 0.5, BaldurPhysics.BREED * 0.4)


static func voeler_thor() -> Voeler:
	return Voeler.new(ThorPhysics.LWL * 0.5, ThorPhysics.BWL * 0.5, 0.35)


static func voeler_avontuur() -> Voeler:
	return Voeler.new(WachtschipPhysics.LWL * 0.5, WachtschipPhysics.BEAM * 0.4, WachtschipPhysics.DRAFT * 0.7)


func voel_vlet(id: String, tik: int, p: BoatPhysics) -> void:
	var w: Voeler = voelers[id]      # de vijf monsters langs de romp liggen bij elk boottype net anders
	w.half_l = p.hydro.golf_dx * 2.0
	w.x_mid = p.hydro.golf_x0 + w.half_l
	var v := p.get_world_velocity()
	voel(id, tik, p.get_boat_transform(), Vector2(v.x, v.z), p.r, true)


func voel_rib(id: String, tik: int, r: RibPhysics) -> void:
	voel(id, tik, r.get_transform(), Vector2(r.vel.x, r.vel.z), r.omega.y)


func voel_thor(id: String, tik: int, t: ThorPhysics) -> void:
	var v := t.forward() * t.u + t.starboard() * t.v
	voel(id, tik, t.get_transform(), Vector2(v.x, v.z), -t.r)


func voel_avontuur(id: String, tik: int, a: WachtschipPhysics) -> void:
	var v := a.forward() * a.u + a.starboard() * a.v
	voel(id, tik, a.get_transform(), Vector2(v.x, v.z), -a.r)


# ---------------------------------------------------------------- voelen

## Begin aan de hoogtes voor over 0,4 s. xf en vaart: de stand nu; draai: rad/s om de verticale as (+ = tegen de klok
## in, als yaw). eigen: voelt hij ook zijn eigen oude kielzog (alleen de vlet)?
## Het rekenwerk gaat in DRUK_ELKE gelijke stukken (reken), één per stap: zo hapert er nooit een beeldje. Bij de volgende
## slag schuift de uitkomst door en loopt het water er in 0,2 s vloeiend naartoe.
func voel(id: String, tik: int, xf: Transform3D, vaart: Vector2, draai: float, eigen := false) -> void:
	var w: Voeler = voelers[id]
	var sluit := w.tik0 == tik - DRUK_ELKE
	if sluit:
		while w.stuk < DRUK_ELKE:
			_reken_stuk(w)
		var klaar := _tel_op(w)
		w.vorig = w.volgend if w.gevuld else klaar.duplicate()
		w.volgend = klaar
		w.gevuld = true
		w.iets = true
	else:
		w.vorig.fill(0.0); w.volgend.fill(0.0)
		w.gevuld = false
		w.iets = false
	w.tik0 = tik
	w.n = tik / DRUK_ELKE + 2
	w.stuk = 0
	w.midden = Vector2(xf.origin.x, xf.origin.z) + vaart * (2.0 * DT)
	var bas := Basis(Vector3.UP, draai * 2.0 * DT) * xf.basis
	w.richting = atan2(bas.x.z, bas.x.x)
	for i in NX * NZ:
		var l := w.punt(i)
		var q := bas * Vector3(l.x, 0.0, l.y)
		w.px[i] = w.midden.x + q.x
		w.pz[i] = w.midden.y + q.z
	w.eigen = sporen.get(id) if eigen else null
	w.som_eigen.fill(0.0)
	w.anderen.clear()
	w.sommen.clear()
	for ander: String in sporen:
		if ander == id:
			continue
		var s: Spoor = sporen[ander]
		var laatst := Vector2(s.stand[posmod(s.laatst, HOUD)].x, s.stand[posmod(s.laatst, HOUD)].y)
		if laatst.distance_to(w.midden) > VER + s.eigen_vel.length() * HOUD * DT:
			continue
		w.anderen.append(s)
		var leeg := PackedFloat32Array()
		leeg.resize(NX * NZ)
		w.sommen.append(leeg)


## Eén twaalfde van het rekenwerk van een boot. Elke stap aanroepen (mag voor elke boot op een andere kern).
func reken(id: String) -> void:
	var w: Voeler = voelers[id]
	if w.tik0 >= 0 and w.stuk < DRUK_ELKE:
		_reken_stuk(w)


func _reken_stuk(w: Voeler) -> void:
	for a in w.anderen.size():
		_ander(w, w.anderen[a], a)
	if w.eigen != null:
		_eigen(w, w.eigen)
	w.stuk += 1


func _tel_op(w: Voeler) -> PackedFloat32Array:
	var uit := w.som_eigen.duplicate()
	for a in w.anderen.size():
		var kuil: float = w.anderen[a].kuil
		var deel: PackedFloat32Array = w.sommen[a]
		for i in NX * NZ:
			# lineaire theorie kent geen bodem: een zwaar schip kan geen diepere kuil maken dan zijn vaart toelaat
			uit[i] += deel[i] if kuil <= 0.0 or deel[i] >= 0.0 else -kuil * tanh(-deel[i] / kuil)
	return uit


func _ander(w: Voeler, s: Spoor, welke: int) -> void:
	var gewoon := _rij_set(w.diep, false)
	var snelle := {}
	var schaal := 1.0 / _dr
	var rand := sqrt(w.half_l * w.half_l + w.half_b * w.half_b) + absf(w.x_mid) + 3.5
	var px := w.px
	var pz := w.pz
	var lang := px.size()
	var uit: PackedFloat32Array = w.sommen[welke]
	for k in range(JONG + posmod(w.stuk - JONG, DRUK_ELKE), HOUD, DRUK_ELKE):
		var vak := posmod(w.n - k, HOUD)
		if s.nr[vak] != w.n - k:
			continue
		var o := vak * BRONNEN
		var r0 := w.midden.distance_to(Vector2(s.x[o + 3], s.z[o + 3]))
		if r0 > VER + rand:
			continue
		var snel := s.snel[vak] == 1
		if snel and snelle.is_empty():
			snelle = _rij_set(w.diep, true)
		var stel: Dictionary = snelle if snel else gewoon
		var ri := k * BRONNEN if snel else k
		if r0 > stel["tot"][ri] + rand or r0 < stel["van"][ri] - rand:
			continue
		var rij: PackedFloat32Array = stel["rij"][ri]
		var eind := rij.size() - 2
		for j in BRONNEN:
			if snel:      # eerdere delen van de baan zijn iets ouder
				rij = stel["rij"][ri + BRONNEN - 1 - j]
			var bx := s.x[o + j]
			var bz := s.z[o + j]
			var v := s.buiten[o + j]
			if v <= 0.0:
				continue
			for i in lang:
				var dx := px[i] - bx
				var dz := pz[i] - bz
				var fr := sqrt(dx * dx + dz * dz) * schaal
				var ir := int(fr)
				if ir > eind:
					continue
				var a := rij[ir]
				uit[i] -= v * (a + (rij[ir + 1] - a) * (fr - ir))
	w.sommen[welke] = uit


## Hoe hoog één spoor het water op vier punten rond p maakt op klokslag n (BootDeining). Zelfde som als _ander.
static func hoogtes(nr: PackedInt32Array, sx: PackedFloat32Array, sz: PackedFloat32Array, sv: PackedFloat32Array,
		snel: PackedByteArray, n: int, p: Vector2, punten: PackedVector2Array) -> Vector4:
	var uit := Vector4.ZERO
	var schaal := 1.0 / _dr
	var rand := p.distance_to(punten[0]) + 3.5
	var gewoon := _rij_set(0.0, false)
	var snelle := _rij_set(0.0, true)
	for k in range(JONG, HOUD):
		var vak := posmod(n - k, HOUD)
		if nr[vak] != n - k:
			continue
		var o := vak * BRONNEN
		var r0 := p.distance_to(Vector2(sx[o + 3], sz[o + 3]))
		if r0 > VER + rand:
			continue
		var is_snel := snel[vak] == 1
		var stel: Dictionary = snelle if is_snel else gewoon
		var ri := k * BRONNEN if is_snel else k
		if r0 > stel["tot"][ri] + rand or r0 < stel["van"][ri] - rand:
			continue
		var rij: PackedFloat32Array = stel["rij"][ri]
		var eind := rij.size() - 2
		for j in BRONNEN:
			if is_snel:
				rij = stel["rij"][ri + BRONNEN - 1 - j]
			var v := sv[o + j]
			if v <= 0.0:
				continue
			var bron := Vector2(sx[o + j], sz[o + j])
			for i in 4:
				var fr := punten[i].distance_to(bron) * schaal
				var ir := int(fr)
				if ir > eind:
					continue
				var a := rij[ir]
				uit[i] -= v * (a + (rij[ir + 1] - a) * (fr - ir))
	return uit


## De eigen golven van een vlet: zijn echte drukken min die van een rechte koers op zijn huidige vaart. Dat rechte deel is
## de golfweerstand, die al in de fysica zit.
func _eigen(w: Voeler, s: Spoor) -> void:
	var stel := _rij_set(0.0, false, true)
	var schaal := 1.0 / _dr
	var vel := s.eigen_vel.rotated(w.richting)
	var px := w.px
	var pz := w.pz
	var lang := px.size()
	var uit := w.som_eigen
	for k in range(2 + posmod(w.stuk - 2, DRUK_ELKE), HOUD, DRUK_ELKE):
		var vak := posmod(w.n - k, HOUD)
		if s.nr[vak] != w.n - k:
			continue
		var st := s.stand[vak]
		var recht := w.midden - vel * (k * DT)
		var draai := w.richting - st.z
		var toen := Vector2(st.x, st.y)
		if toen.distance_to(recht) + 2.4 * absf(angle_difference(0.0, draai)) < 0.04:
			continue      # rechtdoor: valt tegen elkaar weg
		var tot: float = stel["tot"][k] + 5.5
		var van: float = stel["van"][k] - 5.5
		var ra := w.midden.distance_to(toen)
		var rb := w.midden.distance_to(recht)
		if (ra > tot or ra < van) and (rb > tot or rb < van):
			continue
		var rij: PackedFloat32Array = stel["rij"][k]
		var eind := rij.size() - 2
		var o := vak * BRONNEN
		var cd := cos(draai)
		var sd := sin(draai)
		for j in BRONNEN:
			var v := s.v[o + j]
			if v <= 0.0:
				continue
			var bx := s.x[o + j]
			var bz := s.z[o + j]
			var qx := bx - st.x
			var qz := bz - st.y
			var cx := recht.x + qx * cd - qz * sd
			var cz := recht.y + qx * sd + qz * cd
			for i in lang:
				var dx := px[i] - bx
				var dz := pz[i] - bz
				var fr := sqrt(dx * dx + dz * dz) * schaal
				var ir := int(fr)
				if ir <= eind:
					var a := rij[ir]
					uit[i] -= v * (a + (rij[ir + 1] - a) * (fr - ir))
				dx = px[i] - cx
				dz = pz[i] - cz
				fr = sqrt(dx * dx + dz * dz) * schaal
				ir = int(fr)
				if ir <= eind:
					var a := rij[ir]
					uit[i] += v * (a + (rij[ir + 1] - a) * (fr - ir))
	w.som_eigen = uit


# ---------------------------------------------------------------- bronnen

static func vlet_bronnen(xf: Transform3D, helling: float, massa: float, soort := BootType.VLET) -> Array[Vector3]:
	var profielen := _profielen_van(soort)
	var f := clampf(absf(rad_to_deg(helling)) / 10.0, 0.0, 2.999)
	var a: PackedVector2Array = profielen[int(f)]
	var b: PackedVector2Array = profielen[int(f) + 1]
	var uit: Array[Vector3] = []
	for j in BRONNEN:
		var m := a[j].lerp(b[j], f - int(f))
		var w := xf * Vector3(m.x, 0.0, 0.0)
		uit.append(Vector3(w.x, w.z, massa / 1000.0 * m.y))
	return uit


## De Avontuur is 24 m lang en vaart hooguit ~3 m/s: alleen de boeg en het hek maken dan golven. Hoeveel volgt uit zijn eigen
## golfweerstand (WachtschipPhysics.CR): de golven nemen precies die energie mee.
static func avontuur_bronnen(a: WachtschipPhysics) -> Array[Vector3]:
	var v := ThorPhysics._tabel(AVONTUUR_V, AVONTUUR_M3, absf(a.u))
	var xf := a.get_transform()
	var uit: Array[Vector3] = []
	for x: float in [10.3, 10.9, 11.5, -11.5, -10.9, -10.3]:
		var w := xf * Vector3(x, 0.0, 0.0)
		uit.append(Vector3(w.x, w.z, v / 3.0))
	return uit


const AVONTUUR_V := [1.0, 1.5, 2.0, 2.5, 3.0]
const AVONTUUR_M3 := [0.0, 0.30, 0.45, 0.38, 0.58]


## Hoe het gewicht van een vlet of schouw langs de romp verdeeld is, uit het 3D-model op vlak water, per helling.
static func _profielen_van(soort: String) -> Array:
	_slot.lock()
	if not _profielen.has(soort):
		var p := BoatPhysics.new()
		p.load_config(BootType.van(soort)["config"])
		var m := ModelData.new()
		m.load_from_file(BootType.van(soort)["model"])
		p.init_geometry(m)
		var uit := []
		for g in 4:
			uit.append(_profiel(p.hydro, deg_to_rad(10.0 * g)))
		_profielen[soort] = uit
	var klaar: Array = _profielen[soort]
	_slot.unlock()
	return klaar


static func _profiel(h: HullHydrostatics, helling: float) -> PackedVector2Array:
	var vlak := VlakWater.new()
	var bas := Basis(Vector3.RIGHT, helling)
	var laag := -0.8
	var hoog := 0.8
	for i in 24:
		var y := (laag + hoog) * 0.5
		h.integrate_hydrostatics(Vector3(0.0, y, 0.0), bas, Vector3.ZERO, Vector3.ZERO, vlak)
		if h.buoy_force_world.y > h.total_mass * HullHydrostatics.G:
			laag = y
		else:
			hoog = y
	var uit := PackedVector2Array()
	var per := ceili(float(h.LAT_BINS) / BRONNEN)
	var tot := 0.0
	for j in BRONNEN:
		var a := 0.0
		var xs := 0.0
		for b in range(j * per, mini((j + 1) * per, h.LAT_BINS)):
			a += h.lat_bin_area[b]
			xs += h.lat_bin_xsum[b]
		uit.append(Vector2(xs / a if a > 1e-5 else -2.35 + 4.7 * (j + 0.5) / BRONNEN, a))
		tot += a
	for j in BRONNEN:
		uit[j].y /= maxf(tot, 1e-6)
	return uit


class VlakWater extends EnvState:
	func water_height(_x: float, _z: float, _t: float) -> float:
		return 0.0


# ---------------------------------------------------------------- tabel

## Tabel vast inlezen (tijdens het laden, dan hapert het varen niet).
static var _taak := -1

## Begin vast op een andere rekenkern (het menu doet dat), zodat laad() straks niet hoeft te rekenen.
static func laad_vast() -> void:
	if _taak < 0:
		_taak = WorkerThreadPool.add_task(_laad, false, "Golftabellen")


static func laad_klaar() -> bool:
	return _taak < 0 or WorkerThreadPool.is_task_completed(_taak)


static func laad() -> void:
	if _taak >= 0:
		WorkerThreadPool.wait_for_task_completion(_taak)
		_taak = -1
	_laad()


static func _laad() -> void:
	_rij_set(0.0, false)
	_rij_set(0.0, true)
	_rij_set(0.0, false, true)
	for soort: String in BootType.GEGEVENS:
		_profielen_van(soort)


## Per leeftijd van een druk: de hoogte tegen de afstand, en het stuk waar die er toe doet. Op diepte d voelt een romp een
## golf exp(-k d) keer zo sterk (Smith); op afstand r en leeftijd t heeft het water daar golfgetal k = g t² / (4 r²).
static func _rij_set(diep: float, snel: bool, eigen := false) -> Dictionary:
	var sleutel := roundi(diep * 100.0)
	var bak := _rijen_eigen if eigen else _rijen_snel if snel else _rijen
	_slot.lock()
	if not bak.has(sleutel):
		_lees_tabel()
		var per := BRONNEN if snel else 1
		var rijen := []
		var van := PackedFloat32Array()
		var tot := PackedFloat32Array()
		for i in HOUD * per:
			var oud := i * DT if not snel else (i / BRONNEN + (i % BRONNEN + 0.5) / BRONNEN) * DT
			var rij := _rij(oud, diep, _tabel_eigen if eigen else _tabel)
			var a := 0
			var b := rij.size() - 1
			while a < b and absf(rij[a]) < KLEIN:
				a += 1
			while b > a and absf(rij[b]) < KLEIN:
				b -= 1
			rijen.append(rij)
			van.append(a * _dr if b > a else 1.0e6)
			tot.append(b * _dr if b > a else -1.0e6)
		bak[sleutel] = {"rij": rijen, "van": van, "tot": tot}
	var uit: Dictionary = bak[sleutel]
	_slot.unlock()
	return uit


static func _lees_tabel() -> void:
	if not _tabel.is_empty():
		return
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BoatWaves.GREEN_JSON))
	_nr = int(meta["nr"])
	_nt = int(meta["nt"])
	_dr = float(meta["r_max"]) / (_nr - 1)
	_t_max = float(meta["tau_max"])
	_tabel_eigen = FileAccess.get_file_as_bytes(EIGEN_BIN).to_float32_array()      # zelfde afmetingen
	_tabel = FileAccess.get_file_as_bytes(BoatWaves.GREEN_BIN).to_float32_array()


static func _rij(oud: float, diep: float, tabel: PackedFloat32Array) -> PackedFloat32Array:
	var uit := PackedFloat32Array()
	var lang := mini(_nr, int(VER / _dr) + 2)
	uit.resize(lang)
	var w := 1.0 - smoothstep(_t_max - 5.0, _t_max, oud)
	var ft := clampf(oud / _t_max * (_nt - 1), 0.0, _nt - 1.001)
	var it := int(ft)
	var at := ft - it
	for i in lang:
		var h := lerpf(tabel[it * _nr + i], tabel[(it + 1) * _nr + i], at) * w
		if diep > 0.0:
			var r := maxf(i * _dr, 0.3)
			h *= exp(-9.81 * oud * oud / (4.0 * r * r) * diep)
		uit[i] = h
	return uit
