class_name BaldurPhysics
extends RibPhysics
## 6-DOF fysica van motorboot Baldur: 4 m staal (3 mm), 550 kg met stuurman, Mercury 25 pk aan een steun achter de spiegel.
##
## De huid komt uit het echte 3D-model, verdeeld in ~150 panelen (tools/build_baldur.py). Per nat paneel:
##   * waterdruk rho g d op het paneel: drijfvermogen, stabiliteit en trim volgen daaruit
##   * stuwdruk van water dat tegen het paneel stroomt (bodem: planeerlift; zijkanten: grip tegen wegglijden)
##   * zuiging waar de bodem naar achteren oploopt: die trekt de spiegel omlaag, ook op topsnelheid
##   * wrijving, en golfweerstand zolang de romp in het water hangt
## Onder de spiegel zaten eerst twee vlakke platen (de vinnen of kimplaten). Die zijn eraf; met vinnen = true rekent hij ze nog mee.
## Achteruit klapt hij vanaf ongeveer 3 km/u door: hij draait dan om zijn achterdek (KLAP).
##
## Afgesteld op wat Victor van de echte boot vertelt: hij haalt 36 km/u, stabiel, met de neus uit het water en
## de kont diep: het water staat achter tussen de waterlijn en de gele rand. Bij gas los valt hij binnen een
## paar seconden terug tot de rompsnelheid; daarna loopt hij rustig uit op de weerstand van zijn romp. In een bocht leunt hij naar binnen; dat volgt uit de krachten (C_SCHUIN, HANG, zijkanten).
## Met een sleep (sleept) staat de motor recht en hangt de stuurman tegen de lijn in; zo blijft het achterdek droog.
## Assen en gebruik als RibPhysics, zodat water, golven en camera hetzelfde werken.

const MASSA := 550.0
const LANG := 4.0
const BREED := 1.61
const STATISCH := 1350.0           # N trekkracht bij stilstand (zelfde motor als de RIB)
const VERMOGEN := 18640.0          # W (25 pk)
const SCHROEF_ETA := 0.43          # gewone schroef; hiermee komt hij op de 36 km/u die Victor opgeeft
const ACHTERUIT := 0.35
const NEUTRAL := 0.06              # deel van de handel dat neutraal is
const ROER_MAX := 0.5              # rad
const NEER := Vector3(-0.125, -0.77, 0.0)      # van de klem van de motor naar de schroef
const KLEM := Vector3(0.0, -286.0, 693.0)      # in het 3D-model (mm)
const VIN_OPP := 0.108             # m², per plaat
const VIN_LIFT := 2.6              # per rad, twee korte platen naast elkaar
const VIN_PLAAT := Vector3(262.0, 100.0, 188.0)
const VIN_HOEK := 0.02            # rad, de platen staan iets omlaag
const NEERSTROOM := 0.95           # de romp ervoor drukt het water omlaag: dit deel van de invalshoek voelen de vinnen niet
const KANTEL := -0.24              # rad, de motor staat uitgetrimd: de schroef trekt de spiegel omlaag en duwt de neus op
const KANTEL_SLEEP := 0.0          # rad, met een sleep staat de motor recht: anders trekt hij de spiegel nog dieper
const STAART := 0.0034             # m², weerstand van de staart onder water
const REM := 0.02                  # m², erbij zonder gas: de schroef wordt dan door het water rondgeduwd en remt
const REM_LOS := 0.022             # m², daar nog bij in neutraal boven de rompsnelheid: van het gas af valt hij meteen terug (Victor)
const UITLOOP := 200.0             # N·s/m, ook alleen boven de rompsnelheid, zonder gas en zonder lijn (Victor)
const ROMP_VAN := 2.4              # m/s, hieronder is hij een gewone waterverplaatser en loopt hij uit op zijn eigen weerstand
const ROMP_TOT := 3.2              # m/s, hierboven werkt de rem van het gas-los helemaal
const LANG_DEMP := 0.0             # deel van C_DEMP dat onder de rompsnelheid ook rechtuit remt; dat hoort bij golven, niet bij uitlopen
const C_DRUK := 1.15
const C_PLANEER := 0.2
const C_ZIJ := 1.0                 # hetzelfde voor de schuine zijkanten: die geven in de bocht grip en duwen de buitenkant omhoog
const C_ZUIG := 4.0
const ZUIG_MAX := 8.0              # keer de waterdruk ter plekke, daarna komt er lucht bij
const C_SCHUIN := 8.0              # per m naast het midden: in de bocht komt het water schuin aan en draagt de buitenkant meer
const C_DEMP := 420.0              # N·s/m per m² huid: golven door op en neer bewegen
const C_GRIP := 0.1
const C_WRIJF := 0.0025
const POOT := 0.05                 # m², zijvlak van de motorpoot
const LUCHT := 0.65                # m², Cd·A met een staande stuurman
const STUURMAN := 75.0             # kg, zit al in MASSA
const KLAP := 2.0                   # m², achteruit snijdt de brede spiegel in het water: het achterdek houdt zijn spoor en de boeg zwaait vrij om
const KLAP_MUNK := 2700.0          # kg per m² KLAP; een romp die scheef achteruit gaat, wil verder scheef (afgesteld op wat Victor vertelt)
const KLAP_X := -1.2               # m, midden van het achterdek
const KLAP_VAN := 0.55             # m/s achteruit; vanaf ongeveer 3 km/u klapt hij door (Victor)
const KLAP_TOT := 1.0
const HANG_SLEEP := 0.3            # m die hij tegenhangt als de sleeplijn de boot scheef trekt
const HANG := 0.2                  # m die de stuurman in een stevige bocht naar binnen leunt
## Golfweerstand per gewicht tegen v / wortel(g L): de bult waar hij overheen moet om op te stijgen.
const FN := [0.0, 0.2, 0.3, 0.4, 0.5, 0.65, 0.8, 1.0, 1.3, 2.5]
const RW := [0.0, 0.002, 0.010, 0.032, 0.062, 0.066, 0.054, 0.030, 0.010, 0.003]
const STIL_ROL := 220.0            # N·m·s, demping door water langs de kimmen

var u := 0.0                       # m/s vooruit
var lever := 0.0                   # gashendel -1 .. 1
var rudder_cmd := 0.0              # stuurwiel -1 .. 1
var rudder := 0.0                  # rad, stand van de motor
var running := false
var rpm := 0.0
var trek: Array = []               # sleeplijn: [[plek in de boot, kracht in N (wereld)]]
var sleept := false                # er hangt een sleep aan de beting (zet BaldurMode)
var kantel := KANTEL
var last_impact := 0.0
var vinnen := false                # Victor (2026-12-29): kimplaten eraf
var vin_kracht := 0.0
var water_weerstand := 0.0        # N, wat de romp aan golven en opspattend water verliest (voor tools/kielzog/reken_weerstand.gd)
var schroef_plek := Vector3.ZERO
## Wat per boot verschilt (soort: Bijboot.SOORTEN). Hier de Baldur; BijbootPhysics zet ze voor de Whaly en de Animal.
var soort := Bijboot.BALDUR
var massa_kg := MASSA
var lang := LANG
var breed := BREED
var statisch := STATISCH
var vermogen := VERMOGEN
var schroef_eta := SCHROEF_ETA
var kantel_vrij := KANTEL
var staart := STAART
var lucht := LUCHT
var c_zuig := C_ZUIG
var c_wrijf := C_WRIJF
var c_schuin := C_SCHUIN
var c_grip := C_GRIP
var c_zij := C_ZIJ
var poot := POOT
var rem_los := REM_LOS
var uitloop := UITLOOP
var lang_demp := LANG_DEMP
var klap := KLAP
var golf_lang := 3.6               # m, waterlijn voor de golfweerstand
var golf_deel := 1.0               # golfweerstand van deze romp naast die van de Baldur
var water_z := 0.42                # m uit het midden: daar meet hij de hoogte van het water
var rem_v := 11.0                  # m/s waarbij de motor op toeren is
var _vin: Array[Vector3] = []
var _paneel_v: Array[Vector3] = [] # oppervlak als vector, naar buiten
var _sectie := PackedInt32Array()
var _x0 := 0.0
var stil := 0.0                    # rad, zo ligt hij stil


func _build_points() -> void:
	inertia_body = Vector3(135.0, 760.0, 720.0)
	_druk.resize(SECTIES)
	_pts.clear(); _nrm.clear(); _area.clear(); _paneel_v.clear(); _vin.clear()
	var k := BaldurData.kop()
	schroef_plek = BaldurData.plek(KLEM.x, KLEM.y, KLEM.z) + NEER
	for z: float in [-1.0, 1.0]:
		_vin.append(BaldurData.plek(VIN_PLAAT.x * z, VIN_PLAAT.y, VIN_PLAAT.z))
	_lees_huid(k)


## De panelen van de huid uit de kop van het 3D-model.
func _lees_huid(k: Dictionary) -> void:
	stil = float(k["stil"])
	_x0 = -float(k["y0"])
	_sectie.clear()
	for p: Array in k["panelen"]:
		var plek := Vector3(p[0], p[1], p[2])
		var v := Vector3(p[3], p[4], p[5])
		_pts.append(plek)
		_paneel_v.append(v)
		_nrm.append(v.normalized())
		_area.append(v.length())
		_sectie.append(clampi(int((plek.x - _x0) / lang * SECTIES), 0, SECTIES - 1))


func reset_state(x: float, z: float, compass_heading: float, y: float = 0.0) -> void:
	super(x, z, compass_heading, y)
	basis = basis * Basis(Vector3.BACK, stil)      # zo ligt hij stil: kont iets dieper
	u = 0.0
	lever = 0.0
	rudder_cmd = 0.0
	rudder = 0.0
	rpm = 0.0
	trek = []
	sleept = false
	kantel = kantel_vrij


func start_engine() -> bool:
	running = running or absf(lever) < NEUTRAL
	return running


func stop_engine() -> void:
	running = false


func starboard() -> Vector3:
	return basis.z


func yaw_hoek() -> float:
	return atan2(-basis.x.z, basis.x.x)


func massa() -> float:
	return massa_kg


func schroef() -> Vector3:
	return schroef_plek


func stuw_vol() -> float:
	return statisch


func lengte() -> float:
	return lang


## De druk per stuk van de romp zetten, uit een ontvangen stand.
func zet_drukken(m3: PackedFloat32Array) -> void:
	for j in SECTIES:
		_druk[j] = Vector4(_x0 + (j + 0.5) / SECTIES * lang, 0.0, 0.0, 1.0) * m3[j]


func uitslag() -> float:
	return rudder


func capsule() -> Dictionary:
	var f := Vector2(basis.x.x, basis.x.z).normalized()
	var c := Vector2(pos.x, pos.z)
	return {"a": c + f * (_x0 + breed * 0.5), "b": c + f * (_x0 + lang - 0.45), "r": breed * 0.5, "v": Vector2(vel.x, vel.z), "boot": true, "mat": "staal"}


## Gas dat de motor krijgt, na het neutrale stukje van de handel.
func gas() -> float:
	return 0.0 if absf(lever) < NEUTRAL or not running else signf(lever) * (absf(lever) - NEUTRAL) / (1.0 - NEUTRAL)


func step(env: EnvState, lake: LakeData, dt: float) -> void:
	throttle = move_toward(throttle, gas(), dt * 1.8)
	rudder = move_toward(rudder, rudder_cmd * ROER_MAX, dt * 1.1)
	kantel = move_toward(kantel, KANTEL_SLEEP if sleept else kantel_vrij, dt * 0.2)
	super(env, lake, dt)
	u = vel.dot(basis.x)
	var doel := 0.0 if not running else 850.0 + 4850.0 * absf(throttle) * (0.72 + 0.28 * clampf(absf(u) / rem_v, 0.0, 1.0))
	rpm = lerpf(rpm, doel, 1.0 - exp(-dt * 6.0))


func _substep(env: EnvState, lake: LakeData, dt: float) -> void:
	var force := Vector3(0.0, -massa_kg * G, 0.0)
	var torque := Vector3.ZERO
	var t := env.sim_time
	var last := PackedVector4Array()
	last.resize(SECTIES)
	# het water onder de boot: hoogte op 7 x 2 plekken, daartussen is het vlak genoeg
	var hoog := PackedFloat32Array()
	hoog.resize(SECTIES * 2)
	for j in SECTIES * 2:
		var q := Vector3(_x0 + (j / 2 + 0.5) / SECTIES * lang, 0.0, water_z if j % 2 == 1 else -water_z)
		var w := pos + basis * q
		hoog[j] = env.water_height(w.x, w.z, t) + (golf.hoogte(q.x, q.z) if golf != null else 0.0)
	var nat := 0.0
	water_weerstand = 0.0
	var alles := 0.0
	var vlak := Vector2(vel.x, vel.z).length()
	var hard := smoothstep(ROMP_VAN, ROMP_TOT, vlak)      # 0 onder de rompsnelheid, 1 erboven
	var kalm := (1.0 - lang_demp) * (1.0 - hard) * vel.dot(basis.x)
	var schuin := vel.dot(basis.z) / maxf(vel.length(), 2.0)      # > 0: hij glijdt naar stuurboord weg
	for i in _pts.size():
		var a := _area[i]
		alles += a
		var rw := basis * _pts[i]
		var d := hoog[_sectie[i] * 2 + (1 if _pts[i].z > 0.0 else 0)] - pos.y - rw.y
		if d <= -0.05:
			continue
		var deel := clampf((d + 0.05) / 0.1, 0.0, 1.0)      # een paneel gaat niet in één keer onder
		d = maxf(d, 0.0)
		nat += a * deel
		var n := basis * _nrm[i]
		var vp := vel + omega.cross(rw)
		var vn := vp.dot(n)
		var vt := vp - n * vn
		var vl := vt.length()
		var f := Vector3(0.0, -n.y * RHO * G * minf(d, 0.6) * a, 0.0)      # opgeteld precies het gewicht van het weggedrukte water
		var stuw := 0.0
		if _nrm[i].y > -0.7:      # zijkant: het water glijdt er in de lengte langs, alleen dwars bewegen geeft druk
			var vd := (vp - basis.x * vp.dot(basis.x)).dot(n)
			if vd > 0.0:
				stuw = -0.5 * RHO * a * C_DRUK * vd * (vd + c_zij * vl)
		elif vn > 0.0:
			stuw = -0.5 * RHO * a * C_DRUK * vn * (vn + C_PLANEER * vl) * clampf(1.0 + c_schuin * schuin * _pts[i].z, 0.2, 2.0)
		else:
			stuw = minf(0.5 * RHO * a * c_zuig * -vn * vl, ZUIG_MAX * RHO * G * a * d + 60.0 * a)
		f += n * (stuw - C_DEMP * a * (vn - kalm * basis.x.dot(n))) * deel
		if _nrm[i].y <= -0.7:      # kiel, kimmen en vinnen snijden in het water: grip in de bocht
			var dw := vp.dot(basis.z)
			f -= basis.z * (0.5 * RHO * a * c_grip * dw * (absf(dw) + 0.35 * vl) * deel)
		water_weerstand -= f.x * basis.x.x + f.z * basis.x.z
		f -= vt * (0.5 * RHO * a * c_wrijf * vl * deel)
		last[_sectie[i]] += Vector4(_pts[i].x, _pts[i].y, _pts[i].z, 1.0) * maxf(f.y, 0.0) / (RHO * G)
		force += f
		torque += rw.cross(f)
	wet_frac = nat / alles
	for j in SECTIES:
		_druk[j] = _druk[j].lerp(last[j], 1.0 - exp(-dt / 0.3)) if nat > 0.0 else Vector4.ZERO

	# golfweerstand: hoe verder hij uit het water is, hoe minder
	if nat > 0.0 and vlak > 0.05:
		var rust := 0.0
		for m in _druk:
			rust += m.w
		var r := massa_kg * G * ThorPhysics._tabel(FN, RW, vlak / sqrt(G * golf_lang)) * golf_deel * clampf(rust * RHO / massa_kg, 0.0, 1.5)
		force -= Vector3(vel.x, 0.0, vel.z) / vlak * r
		water_weerstand += r

	# de vinnen
	vin_kracht = 0.0
	if vinnen:
		var neer := cos(VIN_HOEK) * basis.y - sin(VIN_HOEK) * basis.x
		for p in _vin:
			var r := basis * p
			var w := pos + r
			var diep := env.water_height(w.x, w.z, t) + (golf.hoogte(p.x, p.z) if golf != null else 0.0) - w.y
			if diep < 0.0:
				continue
			var v := vel + omega.cross(r)
			var vx := v.dot(basis.x)
			var vy := v.dot(neer)
			var alfa := clampf(-vy / maxf(absf(vx), 0.5) * (1.0 - NEERSTROOM), -0.30, 0.30)
			var q := 0.5 * RHO * vx * vx * VIN_OPP
			var half := clampf(diep / 0.03, 0.0, 1.0) * (0.5 + 0.5 * clampf(diep / 0.25, 0.0, 1.0))      # vlak onder het oppervlak draagt een plaat half
			var lift := q * VIN_LIFT * alfa * half - 0.5 * RHO * VIN_OPP * 1.2 * vy * absf(vy) * half
			var f := neer * lift - basis.x * signf(vx) * q * 0.007 * half
			vin_kracht += lift
			force += f
			torque += r.cross(f)

	# motor
	var pr := basis * schroef_plek
	var pw := pos + pr
	var onder := env.water_height(pw.x, pw.z, t) + (golf.hoogte(schroef_plek.x, schroef_plek.z) if golf != null else 0.0) - pw.y
	thrust = 0.0
	if onder > 0.0:
		var ux := vel.dot(basis.x)
		var happen := clampf(onder / 0.12, 0.0, 1.0)      # te dicht bij het oppervlak hapt de schroef lucht
		thrust = throttle * minf(statisch, vermogen * schroef_eta / maxf(vlak, 0.5)) * happen
		if throttle < 0.0:
			thrust = throttle * statisch * ACHTERUIT * happen
		var ri := Vector3(cos(rudder) * cos(kantel), sin(kantel), -sin(rudder) * cos(kantel))
		var f := basis * ri * thrust
		# de poot is ook een roer: hij draait mee met het stuur
		var v := vel + omega.cross(pr)
		var zij := basis * Vector3(sin(rudder), 0.0, cos(rudder))
		var lang_ := absf(v.dot(basis.x))
		var dwars := clampf(v.dot(zij), -0.3 * lang_ - 0.5, 0.3 * lang_ + 0.5)
		f -= zij * (0.5 * RHO * poot * (3.2 * lang_ * dwars + 1.2 * dwars * absf(dwars)))
		# van het gas af; met een lijn eraan loopt hij langer uit, anders vaart de sleep hem achterop
		var los := maxf(0.0, 1.0 - absf(throttle) / 0.1) if trek.is_empty() and not sleept else 0.0
		los *= hard
		f -= basis.x * (0.5 * RHO * (staart + REM * maxf(0.0, 1.0 - absf(throttle) / 0.35) + rem_los * los) * ux * absf(ux))
		force -= basis.x * (uitloop * los * clampf(wet_frac / 0.4, 0.0, 1.0) * ux)
		force += f
		torque += pr.cross(f)

	force -= vel * (0.6 * lucht * vel.length())
	var scheef := 0.0      # N·m waarmee de lijn hem opzij trekt
	for l: Array in trek:
		var m := (basis * (l[0] as Vector3)).cross(l[1])
		force += l[1]
		torque += m
		scheef += m.dot(basis.x)
	torque += _hang(dt, STUURMAN, HANG, clampf(-scheef / 300.0, -1.0, 1.0) * HANG_SLEEP if sleept else 0.0)
	torque -= basis.x * omega.dot(basis.x) * STIL_ROL * wet_frac * 3.0
	var weg := klap * wet_frac * smoothstep(KLAP_VAN, KLAP_TOT, -vel.dot(basis.x))
	if weg > 0.0:
		var hek := basis.x * KLAP_X
		var glijdt := (vel + omega.cross(hek)).dot(basis.z)
		var houdt := basis.z * (-0.5 * RHO * weg * glijdt * (2.5 * absf(vel.dot(basis.x)) + 1.2 * absf(glijdt)))
		force += houdt
		torque += hek.cross(houdt)
		torque -= basis.y * (KLAP_MUNK * weg * absf(vel.dot(basis.x)) * vel.dot(basis.z))
	torque -= omega * (60.0 + 260.0 * wet_frac)

	var stoot := _rand(lake)
	force += stoot[0]
	torque += stoot[1]

	vel += force / massa_kg * dt
	omega += _inv_inertia_world() * torque * dt
	pos += vel * dt
	if omega.length_squared() > 1e-10:
		basis = Basis(omega.normalized(), omega.length() * dt) * basis
	basis = basis.orthonormalized()
	airborne = nat <= 0.0
	air_time = air_time + dt if airborne else 0.0
	planing = vlak > 6.0 and wet_frac < 0.36
	if is_nan(pos.x) or is_nan(vel.x):
		vel = Vector3.ZERO; omega = Vector3.ZERO; pos.y = 0.0; basis = Basis.IDENTITY


## Kracht en moment van de wal en van alles waar je tegenaan kunt varen.
func _rand(lake: LakeData) -> Array:
	var force := Vector3.ZERO
	var torque := Vector3.ZERO
	on_land = false
	if lake != null and not (water_override.is_valid() and bool(water_override.call(pos.x, pos.z))):
		var s := lake.land_sdf(pos.x, pos.z)
		if s > -1.6:
			on_land = true
			var g := lake.land_grad(pos.x, pos.z)
			var duw := 12000.0 * (s + 1.6)
			force += Vector3(-g.x * duw, 0.0, -g.y * duw) - Vector3(vel.x, 0.0, vel.z) * 900.0
	var raakt := false
	var c := capsule()
	for ob: Dictionary in obstacles:
		var cp := BoatPhysics.closest_points_segments(c["a"], c["b"], ob["a"], ob["b"])
		var dv: Vector2 = cp[0] - cp[1]
		var ver := dv.length()
		var reik := float(ob["r"]) + breed * 0.5
		if ver >= reik or ver < 1e-5:
			continue
		var n := dv / ver
		var arm := Vector3(cp[0].x - pos.x, 0.0, cp[0].y - pos.z)
		var ov: Vector2 = ob.get("v", Vector2.ZERO)
		var v := vel + omega.cross(arm) - Vector3(ov.x, 0.0, ov.y)
		var vn := v.x * n.x + v.z * n.y
		if not raakt and not _was_touching:
			last_impact = maxf(-vn, 0.0)
		raakt = true
		var f := Vector3(n.x, 0.0, n.y) * maxf(0.0, 30000.0 * (reik - ver) - 3500.0 * vn)
		force += f
		torque += arm.cross(f)
	if raakt and not _was_touching:
		impact_count += 1
	_was_touching = raakt
	return [force, torque]
