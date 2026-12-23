class_name ThorPhysics
extends RefCounted
## Sleepboot Thor als motorboot: 7,8 m lang, 3 m breed, 3,5 ton, één schroef, één roer. Puur natuurkunde, geen beeld.
## Gebruikt door ThorMode (scripts/gameplay/thor_mode.gd).
##
## Uit het 3D-model (data/thor.bin, tools/build_thor.py): waterverplaatsing, spanten (oppervlak, breedte, diepte),
## roerblad (0,54 x 0,70 m), schroef (3 bladen, 0,51 m, spoed 0,33 m) en de plek van alles.
## Motor: ~43 pk (32 kW) bij 2700 tpm (opgave van de groep: 40 a 45 pk). Aannames: keerkoppeling 2,6 : 1, zwaartepunt
## 0,15 m boven water. De schroef is groot met weinig spoed (werkschroef): los varend houdt de regulateur de motor op
## toeren en is er vermogen over; pas met een sleep erachter trekt hij alle 43 pk weg (~4,6 kN aan de beting).
##
## Zes bewegingen: vooruit, opzij, draaien (krachten), rollen, stampen, deinen (veer van het water, met demping).
##  - Weerstand: wrijving (ITTC-57) + golfweerstand naar het getal van Froude. Die loopt vanaf ~10 km/u steil op: een
##    waterverplaatsende romp van 6,4 m zit dan in zijn eigen boeg- en hekgolf. Topsnelheid volgt uit stuwkracht =
##    weerstand: ~13 km/u. Er is geen begrenzer.
##  - Schroef: stuwkracht en koppel (Kt, Kq) naar de vaart; motor met regulateur en vollastkromme.
##  - Schroefeffect: LINKSDRAAIEND. Achteruit trekt het achterschip naar stuurboord (de boeg naar bakboord), vooruit
##    bij weinig vaart een beetje naar bakboord.
##  - Roer: 72% van het blad staat in de schroefstraal. Vooruit geeft een gasstoot met roer dus direct draai, ook stil.
##    Achteruit krijgt het roer geen schroefstraal: dan stuurt hij pas met vaart.
##  - Dwarskracht: slanke-romptheorie (Jones) met de echte diepte per spant, plus dwarsstroom per spant. De diepe scheg
##    achter geeft koersvastheid: het lateraalpunt ligt met vaart achterlijker en hij draait niet lang door.
##  - Golven: het water duwt per spant links en rechts omhoog naar hoe diep hij daar ligt (druk neemt af met de diepte,
##    Smith). Daaruit volgen deinen, stampen en rollen, en de golfhelling duwt hem vooruit, terug en opzij.
##  - Inzakken: het water stroomt sneller onder de romp door en de druk daalt (Tuck, ondiep water), en het hek zakt in
##    zijn eigen golf. Op topsnelheid ligt het achterschip ruim 20 cm dieper.
##  - Wind: oppervlak en zwaartepunt van het zijaanzicht uit het model; aangrijpingspunt per windhoek (Blendermann).
##
## Assen wereld: +X = oost, -Z = noord. Boot-lokaal: +X = boeg, +Z = stuurboord. yaw + = naar bakboord draaien.

const RHO := 1000.0
const RHO_A := 1.225
const NU := 1.14e-6
const G := 9.81

const LOA := 7.77
const LWL := 6.35
const BEAM := 2.99                # over het berghout
const BWL := 2.38
const DRAFT := 0.70               # gemiddeld, met de scheg (diepste punt 0,81 m)
const X_MID := 0.11               # midden van de lengte over alles (zwaartepunt = 0)
const MASS := 3480.0              # kg = waterverplaatsing van het model tot de waterlijn
const WET_S := 17.5               # m², romp + scheg + roer
const AWP := 11.0                 # m², waterlijnvlak
const FORM_K := 0.20
const ROUGH := 0.0008
const CD_CROSS := 1.2             # dwars op een romp met kim en scheg
## Restweerstand / gewicht naar het getal van Froude (zware waterverplaatser, lengte/volume^(1/3) = 4,2)
const FN_TAB := [0.0, 0.15, 0.20, 0.25, 0.30, 0.35, 0.40, 0.425, 0.45, 0.475, 0.50, 0.55, 0.60]
const RR_TAB := [0.0, 0.0003, 0.0008, 0.0020, 0.0050, 0.0115, 0.0240, 0.0340, 0.0450, 0.0560, 0.0660, 0.0800, 0.0900]

const RPM_TAB := [500.0, 800.0, 1200.0, 1600.0, 2000.0, 2400.0, 2700.0, 2900.0]
const NM_TAB := [79.0, 106.0, 121.0, 127.0, 124.0, 118.0, 112.0, 0.0]
const RPM_IDLE := 750.0
const RPM_MAX := 2700.0
const RPM_STALL := 380.0
const ENGINE_J := 0.55            # kg·m², vliegwiel + krukas + keerkoppeling
const FRICTION_NM := 9.0
const GEAR := 2.6
const GEAR_EFF := 0.95

const PROP_D := 0.507
const PROP_X := -2.83
const PROP_Y := -0.42
const PROP_R := PROP_D * 0.5
const PROP_STIL_A := 0.09           # m², Cd x blad van een stilstaande schroef in het water
const PROP_HAND := -1.0           # -1 = linksdraaiend (van achteren gezien tegen de klok in bij vooruit)
const KT0 := 0.265                # 3 bladen, spoed/diameter 0,64
const KQ0 := 0.0270
const J_T := 0.69
const J_Q := 0.79
const WAKE := 0.20
const THRUST_DED := 0.18
const ASTERN_EFF := 0.70
const PROPWALK_ASTERN := 0.12     # zijkracht als deel van de stuwkracht
const PROPWALK_AHEAD := 0.03

const RUDDER_A := 0.376
const RUDDER_X := -3.20
const RUDDER_Y := -0.37
const RUDDER_MAX := deg_to_rad(55.0)
const RUDDER_RATE := deg_to_rad(40.0)
const RUDDER_SLOPE := 2.24        # 6,13·Λ/(Λ+2,25), Λ = 0,70/0,54
const RUDDER_CN_MAX := 1.15       # overtrokken blad
const RUDDER_IN_PROP := 0.72
const SLIP_KAPPA := 0.6
const X_VR := 0.4                 # deel van het dwarswater dat in de bocht de vaart remt (MMG: m_y + X_vr, 0,2-0,75)

const RECHT := 0.5                # de scheg vlak voor het roer richt de stroom (MMG, 0,3-0,6)
const X_HIEL := -2.6              # m, achterkant van de scheg: daar laat het water de romp los
const X_BOEG := 2.55              # m, idem bij achteruitvaren
const DIEPTE := 2.5               # m water in de plas (data/vlet_physics.json)

const WIND_A_LAT := 8.1           # m², zijaanzicht boven water uit het model
const WIND_A_FRONT := 4.7
const WIND_X_CE := 0.38           # m, zwaartepunt van het zijaanzicht voor het zwaartepunt
const WIND_Y_CE := 0.69
const KG := 0.15                  # m, zwaartepunt boven de waterlijn
const NEUTRAL := 0.12
const VAKKEN := 7                 # stukken over de lengte waar hij het water voelt, elk links en rechts
const ZETA := 0.22                # demping van deinen en stampen (golven die hij zelf maakt)

var pos := Vector3.ZERO           # zwaartepunt, op de waterlijn
var yaw := 0.0
var u := 0.0                      # m/s vooruit
var v := 0.0                      # m/s naar stuurboord
var r := 0.0                      # rad/s, + = naar stuurboord
var rudder := 0.0                 # rad, + = roer naar stuurboord
var rudder_cmd := 0.0             # -1..1
var lever := 0.0                  # -1..1, midden = neutraal
var running := false
var rpm := 0.0
var fuel := 0.0
var gear := 0
var thrust := 0.0
var prop_q := 0.0                 # N·m op de schroefas
var prop_n := 0.0                 # omw/s van de schroef, + = vooruit
var y_walk := 0.0                 # N, zijkracht van het schroefeffect (+ = stuurboord)
var f_rudder := 0.0               # N, normaalkracht op het roer
var golf: GolfSporen.Voeler = null   # golven van andere boten
var r_hull := 0.0                 # N, langsweerstand
var speed := 0.0
var roll := 0.0                   # rad, + = stuurboord omhoog
var pitch := 0.0                  # rad, + = boeg omhoog
var heave := 0.0
var obstacles: Array = []
var trek: Array = []              # lijnen aan de boot: [[punt boot-lokaal, kracht wereld in N], ...]
var impact_count := 0
var last_impact := 0.0
var spanten: Array = []           # [x, oppervlak, breedte, diepte, drukpunt] uit het model
var _touch := false
var _m_rol_lijn := 0.0
var _m_stamp_lijn := 0.0
var _roll_v := 0.0
var _pitch_v := 0.0
var _heave_v := 0.0
var schroef_nat := 1.0            # deel van de schroef onder water
var _vak: Array = []              # [x, breedte x lengte, halve afstand links-rechts, inhoud, diepte van het drukpunt]
var _awp := 0.0
var _x_lcf := 0.0
var _k_stamp := 0.0               # N·m/rad
var _nat0 := PackedFloat32Array() # waterhoogte min romp van de vorige stap
var _nat_t := -1.0
var _golf_x := 0.0                # N, golven
var _golf_y := 0.0
var _golf_n := 0.0
var _ma_hiel := 0.0               # kg/m meebewegend water bij de achterkant van de scheg en bij de boeg
var _ma_boeg := 0.0
var _ma: Array = []               # [x, kg] per spant
var _dwars_m := 0.0               # meebewegend water bij schuiven en draaien
var _dwars_i := 0.0
var _gm := 0.0
var _omtrek := SchipBotsing.omtrek(LOA, BEAM, 2.6, 0.0, X_MID)


func _init() -> void:
	spanten = ThorData.kop()["spanten"]
	var dx := 0.25
	var i_wl := 0.0
	var kb := 0.0
	var vol := 0.0
	for s: Array in spanten:
		var d := _diep(s)
		_dwars_m += RHO * PI * 0.5 * d * d * 0.85 * dx
		_dwars_i += RHO * PI * 0.5 * d * d * 0.85 * dx * float(s[0]) * float(s[0])
		_ma.append([float(s[0]), RHO * PI * 0.5 * d * d * dx])
		i_wl += pow(float(s[2]), 3.0) / 12.0 * dx
		vol += float(s[1]) * dx
		kb += float(s[1]) * float(s[4]) * dx
	_gm = kb / vol + i_wl / vol - KG     # metacenterhoogte uit de spanten
	_ma_hiel = RHO * PI * 0.5 * pow(_diepte_bij(X_HIEL), 2.0)
	_ma_boeg = RHO * PI * 0.5 * pow(_diepte_bij(X_BOEG), 2.0)
	_maak_vakken(dx)


func _diepte_bij(x: float) -> float:
	var beste := 9.0
	var uit := 0.0
	for s: Array in spanten:
		if absf(float(s[0]) - x) < beste:
			beste = absf(float(s[0]) - x)
			uit = _diep(s)
	return uit


## De spanten samengenomen tot VAKKEN stukken. Links en rechts op 0,29 x de breedte: dan klopt ook het traagheidsmoment.
func _maak_vakken(dx: float) -> void:
	var n := spanten.size()
	for i in VAKKEN:
		var opp := 0.0; var mx := 0.0; var inh := 0.0; var z2 := 0.0; var kb := 0.0
		for j in range(n * i / VAKKEN, n * (i + 1) / VAKKEN):
			var s: Array = spanten[j]
			var b := float(s[2])
			opp += b * dx
			mx += b * dx * float(s[0])
			inh += float(s[1]) * dx
			z2 += b * dx * b * b / 12.0
			kb += float(s[1]) * dx * float(s[4])
		_vak.append([mx / opp, opp, sqrt(z2 / opp), inh, -kb / maxf(inh, 1e-4)])
		_awp += opp
		_x_lcf += mx
	_x_lcf /= _awp
	for k: Array in _vak:
		_k_stamp += RHO * G * float(k[1]) * pow(float(k[0]) - _x_lcf, 2.0)
	_nat0.resize(VAKKEN * 2)


## Diepte die bij dwars schuiven meedoet: romp plus scheg, het smalle roerstuk telt half.
static func _diep(s: Array) -> float:
	return float(s[3]) * (1.0 if float(s[2]) > 1.0 else 0.5)


func gm() -> float:
	return _gm


func reset_state(x: float, z: float, yaw_: float) -> void:
	pos = Vector3(x, 0.0, z)
	yaw = yaw_
	u = 0.0; v = 0.0; r = 0.0
	rudder = 0.0; roll = 0.0; pitch = 0.0; heave = 0.0
	_roll_v = 0.0; _pitch_v = 0.0; _heave_v = 0.0
	_nat_t = -1.0; schroef_nat = 1.0
	_golf_x = 0.0; _golf_y = 0.0; _golf_n = 0.0


func forward() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func starboard() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func get_transform() -> Transform3D:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, -roll)
	return Transform3D(b, pos + Vector3(0.0, heave, 0.0))


func compass_deg() -> float:
	return fposmod(90.0 - rad_to_deg(yaw), 360.0)


func capsule() -> Dictionary:
	var f := Vector2(cos(yaw), -sin(yaw))
	var c := Vector2(pos.x, pos.z) + f * X_MID
	var half := LOA * 0.5 - BEAM * 0.5
	var w := forward() * u + starboard() * v
	return {"a": c - f * half, "b": c + f * half, "r": BEAM * 0.5, "v": Vector2(w.x, w.z), "mat": "staal"}


static func _tabel(xs: Array, ys: Array, x: float) -> float:
	if x <= float(xs[0]):
		return ys[0]
	for i in xs.size() - 1:
		if x <= float(xs[i + 1]):
			return lerpf(ys[i], ys[i + 1], (x - float(xs[i])) / (float(xs[i + 1]) - float(xs[i])))
	return ys[-1]


## Vollastkoppel van de motor (N·m).
static func net_torque_nm(n: float) -> float:
	return _tabel(RPM_TAB, NM_TAB, n)


## Langsweerstand van de romp (N) bij vaart `vx`.
static func resistance(vx: float) -> float:
	var a := absf(vx)
	if a < 1e-4:
		return 0.0
	var re := maxf(a * LWL / NU, 1e5)
	var cf := 0.075 / pow(log(re) / log(10.0) - 2.0, 2.0)
	var fn := a / sqrt(G * LWL)
	return 0.5 * RHO * WET_S * (cf * (1.0 + FORM_K) + ROUGH) * a * a + _tabel(FN_TAB, RR_TAB, fn) * MASS * G


func rpm_setpoint() -> float:
	var a := absf(lever)
	if a <= NEUTRAL + 0.05:
		return RPM_IDLE
	return lerpf(RPM_IDLE, RPM_MAX, (a - NEUTRAL - 0.05) / (1.0 - NEUTRAL - 0.05))


func start_engine() -> bool:
	if running:
		return true
	if absf(lever) > NEUTRAL:
		return false
	running = true
	rpm = maxf(rpm, 500.0)
	return true


func stop_engine() -> void:
	running = false


func _motor_en_schroef(dt: float) -> void:
	gear = 0 if absf(lever) < NEUTRAL else (1 if lever > 0.0 else -1)
	prop_n = rpm / 60.0 / GEAR * float(gear)
	var va := u * (1.0 - WAKE)
	thrust = 0.0
	prop_q = 0.0
	if gear != 0 and absf(prop_n) > 0.05:
		var nn := absf(prop_n)
		var j := va / (nn * PROP_D) * signf(prop_n)
		var kt := KT0 * (1.0 - j / J_T)
		var kq := KQ0 * (1.0 - j / J_Q)
		if j < 0.0:                       # de boot vaart nog de andere kant op: meer last
			kt = KT0 * (1.0 - 0.4 * j)
			kq = KQ0 * (1.0 - 0.4 * j)
		thrust = kt * RHO * nn * nn * pow(PROP_D, 4.0) * signf(prop_n)
		prop_q = kq * RHO * nn * nn * pow(PROP_D, 5.0)
		if gear < 0:
			thrust *= ASTERN_EFF
		# komt de schroef in een golfdal boven water, dan pakt hij lucht: minder stuw en minder last
		thrust *= schroef_nat
		prop_q *= schroef_nat
	elif gear == 0 or rpm < 30.0:
		thrust = -0.5 * RHO * PROP_STIL_A * va * absf(va)     # stilstaande schroef: een rem
	fuel = clampf((rpm_setpoint() - rpm) * 0.015 + 0.18, 0.0, 1.0) if running else 0.0
	var fr := (FRICTION_NM * (0.4 + 0.6 * rpm / 1000.0) + (0.0 if running else 25.0)) if rpm > 1.0 else 0.0
	var omega := rpm / 60.0 * TAU + (fuel * net_torque_nm(rpm) - prop_q / GEAR / GEAR_EFF - fr) / ENGINE_J * dt
	rpm = maxf(omega * 60.0 / TAU, 0.0)
	if running and rpm < RPM_STALL:
		running = false


## Normaalkracht op het roer (N, + = kracht naar bakboord bij roer naar stuurboord): een deel van het blad staat in
## de schroefstraal, de rest in het volgwater van de romp.
func _roer() -> float:
	var va := u * (1.0 - WAKE)
	var vr := RECHT * (v + r * RUDDER_X)     # de romp en de scheg richten de stroom
	var uit := 0.0
	for deel: float in [RUDDER_IN_PROP, 1.0 - RUDDER_IN_PROP]:
		var ur := va
		if deel == RUDDER_IN_PROP and thrust > 0.0:
			# impulstheorie: ver achter de schroef is de straal sqrt(va² + 8T/(ρπD²)); vlak erachter, bij het roer, is
			# er 60% van die versnelling (MMG, κ = 0,6)
			var ver := sqrt(maxf(va * absf(va) + 8.0 * thrust / (RHO * PI * PROP_D * PROP_D), 0.0))
			ur = va + SLIP_KAPPA * (ver - va)
		var alfa := rudder + atan2(vr, absf(ur) + 1e-3) * signf(ur if ur != 0.0 else 1.0)
		var cn := clampf(RUDDER_SLOPE * sin(alfa), -RUDDER_CN_MAX, RUDDER_CN_MAX)
		# achteruit staat het blad met de scherpe achterkant in de stroom en is de scheg ervoor: slapper
		uit += 0.5 * RHO * RUDDER_A * deel * (ur * ur + vr * vr) * cn * (1.0 if ur >= 0.0 else -0.6)
	return uit


func step(env: EnvState, lake: LakeData, dt: float) -> void:
	pos.y = 0.0
	_stap(env, lake, dt)
	if lake != null:
		pos.y = lake.peil(pos.x, pos.z, env.sim_time + dt)      # voorbij de sluis staat het water hoger


func _stap(env: EnvState, lake: LakeData, dt: float) -> void:
	rudder = move_toward(rudder, rudder_cmd * RUDDER_MAX, RUDDER_RATE * dt)
	_motor_en_schroef(dt)

	# Romp
	r_hull = resistance(u) * signf(u)
	# Slanke romp: het meebewegende water laat los waar de romp ophoudt (de scheg, achteruit de boeg). De rest is het
	# Munk-moment, dat hem juist dwars wil zetten.
	var x_los := X_HIEL if u >= 0.0 else X_BOEG
	var y_hull := -absf(u) * (_ma_hiel if u >= 0.0 else _ma_boeg) * (v + r * x_los)
	var n_hull := y_hull * x_los
	for m: Array in _ma:
		n_hull -= u * float(m[1]) * (v + r * float(m[0]))
	for s: Array in spanten:
		var x := float(s[0])
		var vl := v + r * x
		var f := -0.5 * RHO * _diep(s) * 0.25 * CD_CROSS * vl * absf(vl)
		y_hull += f
		n_hull += f * x

	f_rudder = _roer()
	var x_rud := -absf(f_rudder * sin(rudder)) * 0.7 * (1.0 if u >= 0.0 else -1.0)
	var y_rud := -1.15 * f_rudder * cos(rudder)
	var n_rud := y_rud * RUDDER_X

	# Schroefeffect: linksdraaiend loopt het achterschip achteruit naar stuurboord
	y_walk = 0.0
	if gear < 0:
		y_walk = -PROP_HAND * PROPWALK_ASTERN * absf(thrust)
	elif gear > 0:
		y_walk = PROP_HAND * PROPWALK_AHEAD * absf(thrust) * clampf(1.0 - absf(u) / 2.0, 0.0, 1.0)

	# Wind
	var f3 := forward()
	var s3 := starboard()
	var w2 := Vector2.ZERO
	if env != null:
		w2 = env.wind_vec_at(pos.x, pos.z, env.sim_time) * env.wind_speed * env.gust_at(pos.x, pos.z, env.sim_time)
	var vwx := w2.x * f3.x + w2.y * f3.z - u
	var vwy := w2.x * s3.x + w2.y * s3.z - v
	var vw := sqrt(vwx * vwx + vwy * vwy)
	var y_w := 0.5 * RHO_A * WIND_A_LAT * 0.9 * vw * vwy
	# wind van voren grijpt voorlijk aan, van achteren achterlijk (Blendermann)
	var x_w := WIND_X_CE - 0.18 * (absf(atan2(vwy, -vwx)) - PI * 0.5) * LOA

	var bots := SchipBotsing.krachten(pos, f3, s3, Vector3(u, v, r), _omtrek, obstacles, lake, 8.0e4, 9.0e3)
	if bots["raak"] and not _touch:
		impact_count += 1
		last_impact = bots["klap"]
	_touch = bots["raak"]

	# Sleeplijn en anker. De beting staat achter het zwaartepunt en hoog: een lijn die dwars trekt, helt de boot, en
	# hij laat het achterschip vrij zwaaien (daarom staat een sleephaak niet helemaal achterop).
	var x_t := 0.0; var y_t := 0.0; var n_t := 0.0
	_m_rol_lijn = 0.0; _m_stamp_lijn = 0.0
	for l: Array in trek:
		var p: Vector3 = l[0]
		var k: Vector3 = l[1]
		var kx := k.dot(f3)
		var ky := k.dot(s3)
		x_t += kx
		y_t += ky
		n_t += p.x * ky - p.z * kx
		_m_rol_lijn -= ky * (p.y - KG)
		_m_stamp_lijn += -kx * (p.y - KG) + k.y * p.x

	var fx: float = x_t + (1.0 - THRUST_DED) * thrust - r_hull + x_rud + 0.5 * RHO_A * WIND_A_FRONT * 0.8 * vw * vwx + float(bots["x"]) + _golf_x
	var fy: float = y_t + y_hull + y_rud + y_walk + y_w + float(bots["y"]) + _golf_y
	var nz: float = n_t + n_hull + n_rud + y_walk * PROP_X + y_w * x_w + float(bots["n"]) + _golf_n
	var mx := MASS * 1.06
	var my := MASS + _dwars_m
	var iz := MASS * pow(0.25 * LOA, 2.0) + _dwars_i
	var du := (fx + (MASS + X_VR * _dwars_m) * v * r) / mx
	var dv := (fy - mx * u * r) / my
	u += du * dt
	v += dv * dt
	r += nz / iz * dt
	if is_nan(u) or is_nan(v) or is_nan(r):
		u = 0.0; v = 0.0; r = 0.0
	var vel := f3 * u + s3 * v
	pos += vel * dt
	yaw -= r * dt
	speed = vel.length()
	_deinen(env, dt, y_hull, y_rud + y_walk, y_w)


## Rollen, stampen en deinen. Per vak links en rechts: hoeveel hoger het water daar staat dan de romp gewend is, maal
## het waterlijnvlak = opwaartse kracht. Traagheid is de massa van het schip plus het water dat meebeweegt.
func _deinen(env: EnvState, dt: float, y_hull: float, y_achter: float, y_wind: float) -> void:
	var f3 := forward()
	var s3 := starboard()
	var sp := sin(pitch)
	var sr := sin(roll)
	var t := env.sim_time if env != null else 0.0
	var volgend := _nat_t >= 0.0 and absf(t - _nat_t - dt) < 0.002     # vorige stap bekend? (na een sprong niet)
	_nat_t = t
	var fz := 0.0; var m_st := 0.0; var m_ro := 0.0
	var m_h := MASS * 1.8
	var i_y := MASS * pow(0.25 * LOA, 2.0) * 1.8
	var c_h := 2.0 * ZETA * sqrt(RHO * G * _awp * m_h) / _awp      # demping per m² waterlijn
	var eta: Array[float] = []
	var pr := pos + f3 * PROP_X
	var eta_schroef := 0.0
	for i in VAKKEN:
		var k: Array = _vak[i]
		var x := float(k[0])
		var z := float(k[2])
		var d := float(k[4])
		var som := 0.0
		for kant in 2:
			var zz := z if kant == 1 else -z
			var h := 0.0
			if env != null:
				var p := pos + f3 * x + s3 * zz
				h = env.golfdruk(p.x, p.z, d, t)
				if golf != null:
					h += golf.hoogte(x, zz)
			var nat := h - (heave + x * sp + zz * sr)
			var dn := clampf((nat - _nat0[i * 2 + kant]) / dt, -1.5, 1.5) if volgend else 0.0
			_nat0[i * 2 + kant] = nat
			var f := float(k[1]) * 0.5 * (RHO * G * nat + c_h * dn)
			fz += f
			m_st += f * x
			m_ro += f * zz
			som += h * 0.5
			if kant == 1 and env != null:
				eta.append(som)
				# dwarse golfhelling duwt de romp opzij
				var hl := som * 2.0 - h
				_golf_y = (0.0 if i == 0 else _golf_y) - RHO * G * float(k[3]) * (h - hl) / (2.0 * z)
				_golf_n = (0.0 if i == 0 else _golf_n) - RHO * G * float(k[3]) * (h - hl) / (2.0 * z) * x
	_golf_x = 0.0
	for i in eta.size():
		var a := maxi(i - 1, 0)
		var b := mini(i + 1, VAKKEN - 1)
		_golf_x -= RHO * G * float(_vak[i][3]) * (eta[b] - eta[a]) / (float(_vak[b][0]) - float(_vak[a][0]))
	if env != null:
		eta_schroef = env.water_height(pr.x, pr.z, t) + (golf.hoogte(PROP_X, 0.0) if golf != null else 0.0)
	# deel van de schroefcirkel onder water
	var diep := clampf((eta_schroef - (heave + PROP_X * sp + PROP_Y * cos(roll))) / PROP_R, -1.0, 1.0)
	schroef_nat = 1.0 - (acos(diep) - diep * sqrt(1.0 - diep * diep)) / PI

	# Inzakken (Tuck): 1,46·inhoud/L²·F²/sqrt(1-F²), F = vaart / golfsnelheid in dit ondiepe water
	var fd := minf(absf(u) / sqrt(G * DIEPTE), 0.85)
	fz -= RHO * G * _awp * 1.46 * MASS / RHO / (LWL * LWL) * fd * fd / sqrt(1.0 - fd * fd)
	for l: Array in trek:
		fz += (l[1] as Vector3).y
	_heave_v += fz / m_h * dt
	heave += _heave_v * dt

	# rollen: zijkrachten onder het zwaartepunt laten de boot in de bocht naar buiten hellen; het schroefkoppel helt mee
	var i_x := MASS * pow(0.40 * BWL, 2.0) * 1.2
	var k_rol := MASS * G * (_gm + KG)          # wat de vakken hierboven al geven, plus het drukpunt
	var i_vlak := 0.0
	for k: Array in _vak:
		i_vlak += RHO * G * float(k[1]) * float(k[2]) * float(k[2])
	var m_rol := m_ro - (MASS * G * _gm - i_vlak) * sr + y_hull * (KG + 0.28) + y_achter * (KG - RUDDER_Y) - y_wind * (WIND_Y_CE - KG) + PROP_HAND * prop_q * float(gear) + _m_rol_lijn
	_roll_v += (m_rol - 2.0 * 0.07 * sqrt(k_rol * i_x) * _roll_v) / i_x * dt
	roll = clampf(roll + _roll_v * dt, -0.6, 0.6)

	# stampen: boven Fn 0,35 klimt de boeg op de boeggolf en zakt het hek in het dal. Gas geven of afstoppen duwt onder
	# het zwaartepunt en trekt de boeg omhoog of omlaag.
	var fn := absf(u) / sqrt(G * LWL)
	var trim_vaart := deg_to_rad(_tabel([0.0, 0.25, 0.35, 0.45, 0.55], [0.0, 0.1, 0.6, 2.4, 3.6], fn)) * (1.0 if u > 0.0 else 0.3)
	var m_gas := ((1.0 - THRUST_DED) * thrust - r_hull) * (KG - PROP_Y)
	_pitch_v += (m_st + _k_stamp * trim_vaart + m_gas + _m_stamp_lijn) / i_y * dt
	pitch += _pitch_v * dt
	if is_nan(pitch) or is_nan(roll) or is_nan(heave):
		pitch = 0.0; roll = 0.0; heave = 0.0
		_pitch_v = 0.0; _roll_v = 0.0; _heave_v = 0.0


## Hoe hoog zijn golven zijn ten opzichte van de golftheorie voor een smalle romp (BoatWaves): de energie moet kloppen
## met de golfweerstand hierboven (wortel van echte / berekende golfweerstand).
func golf_deel() -> float:
	return _tabel([2.0, 2.5, 3.0, 3.3, 3.62], [1.0, 0.96, 0.95, 0.72, 0.71], absf(u))


## Diepste kuil naast de romp (m): het water stroomt er hooguit ~1,2 x zo hard langs (Bernoulli).
func golf_kuil(vaart: float) -> float:
	return maxf(0.44 * vaart * vaart / (2.0 * G), 0.05)
