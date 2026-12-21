class_name WachtschipPhysics
extends RefCounted
## Wachtschip Avontuur als motorschip: 40 ton, 25 m, Bedford 466 diesel (6 cilinders, 7634 cc, 1968).
## Puur natuurkunde, geen UI. Gebruikt door WachtschipMode (scripts/gameplay/wachtschip_mode.gd).
##
## Model (vlak, 3 vrijheidsgraden: vooruit, opzij, draaien; stampen/rollen/deinen alleen voor het beeld):
##  - Motor: netto koppelkromme uit het Bedford-werkplaatsboek (466 cu. in., netto koppel, 17:1), met een
##    mechanische regulateur: de handel zet het gewenste toerental (stationair 575 → 2800 tpm), de regulateur
##    geeft brandstof tot de vollastkromme. Traagheid van motor + vliegwiel + as.
##  - Keerkoppeling 3:1 (vooruit / neutraal / achteruit) met één handel (zoals aan boord: midden = neutraal).
##  - Schroef: linksdraaiend, D = 0,75 m, open-water Kt/Kq lineair in J (B-serie, P/D ≈ 0,6), volgstroom en
##    zuiging. Afgesteld op de meting van Casper: 2100 tpm ≈ 9 km/u.
##  - Romp: weerstand 0,5·ρ·S·V²·(Cf(1+k) + Cr), dwarsafgeleiden volgens Clarke (1983) plus dwarsstroomweerstand
##    in stroken (draaien op de plaats), toegevoegde massa van een slanke romp.
##  - Roer in de schroefstroom (Fujii-normaalkracht, MMG-koppeling): ook bij stilstand kun je met een gasstoot
##    het achterschip wegzetten.
##  - Schroefeffect: de Avontuur heeft een linksdraaiende schroef: achteruit trekt het achterschip licht naar
##    stuurboord (boeg naar bakboord), vooruit bij weinig vaart een klein beetje naar bakboord.
##  - Wind op romp en opbouw, botsen met wal, kade, steigers en boten.
##
## Assen wereld: +X = oost, -Z = noord. Boot-lokaal: +X = boeg, +Z = stuurboord.
## yaw = 0 → boeg naar oost, + = tegen de klok in (naar bakboord draaien).

const RHO := 1000.0
const RHO_A := 1.225
const NU := 1.14e-6

const LEN := 25.0                 # lengte over alles (zelfde als MaasgroepSite.WACHT_LEN)
const LWL := 23.6
const BEAM := 4.6
const DRAFT := 0.95
const MASS := 40000.0
const WET_S := 118.0              # m², nat oppervlak
const CB := 0.70
const CR := 0.0125                # restweerstand (volle ronde kop en kont), afgesteld op 2100 tpm ≈ 9 km/u
const FORM_K := 0.30
const ROUGH := 0.0006             # aangroei / oude klinknagelhuid
const CD_CROSS := 1.25            # dwarsstroom per strook

# Motor (Bedford 466 diesel, netto koppel in lb·ft per 200 tpm, uit de kromme op blz. 8)
const RPM_TAB := [400.0, 600.0, 800.0, 1000.0, 1200.0, 1400.0, 1600.0, 1800.0, 2000.0, 2200.0, 2400.0, 2600.0, 2800.0, 3000.0]
const NET_LBFT := [200.0, 255.0, 278.0, 295.0, 308.0, 316.0, 320.0, 318.0, 310.0, 298.0, 285.0, 268.0, 250.0, 0.0]
const LBFT := 1.3558
const RPM_IDLE := 575.0
const RPM_MAX := 2800.0           # regulateur (vollast op de kaart: 143 bhp bruto bij 2800)
const RPM_STALL := 330.0
const ENGINE_J := 2.4             # kg·m², krukas + vliegwiel + keerkoppeling (aan de motorzijde)
const FRICTION_NM := 34.0         # wrijving/pompverlies (stationair vasthouden)
const GOV_GAIN := 0.012           # brandstof per tpm toerenfout

const GEAR := 3.0
const GEAR_EFF := 0.95
const PROP_D := 0.75
const KT0 := 0.25
const KQ0 := 0.0276
const J_T := 0.72                 # J waar de stuwkracht nul wordt
const J_Q := 0.88
const WAKE := 0.25
const THRUST_DED := 0.20
const ASTERN_EFF := 0.65          # een schroef slaat achteruit slechter

# Roer
const RUDDER_A := 0.95            # m²
const RUDDER_X := -12.0           # m, roer achter het midden
const RUDDER_MAX := deg_to_rad(35.0)
const RUDDER_RATE := deg_to_rad(9.0)   # rad/s, mechanisch stuurwerk: ~4 omwentelingen van boord tot boord
const RUDDER_LIFT := 1.6          # 6,13·Λ/(Λ+2,25) bij Λ ≈ 0,8
const SLIP_FRAC := 0.45            # deel van het roer in de schroefstroom
const PROPWALK_AHEAD := 0.015
const PROPWALK_ASTERN := 0.06     # licht, volgens Casper aan boord
const PROP_HAND := -1.0           # +1 = rechtsdraaiend, -1 = linksdraaiend (Avontuur)

# Wind
const WIND_A_LAT := 58.0          # m², zijaanzicht boven water
const WIND_A_FRONT := 12.0
const WIND_X_CE := -1.2           # m, drukpunt van de wind (opbouw iets achter)

var pos := Vector3.ZERO           # midscheeps op de waterlijn
var yaw := 0.0
var u := 0.0                      # m/s vooruit
var v := 0.0                      # m/s naar stuurboord
var r := 0.0                      # rad/s naar stuurboord draaiend (positief = rechtsom)
var rudder := 0.0                 # rad, + = roer naar stuurboord (boeg gaat naar stuurboord)
var rudder_cmd := 0.0             # -1..1 (stuurwiel)
var lever := 0.0                  # -1..1: handel; |lever| < NEUTRAL = neutraal, daarbuiten in de koppeling en gas
var running := false              # motor draait
var rpm := 0.0
var fuel := 0.0                   # 0..1 regulateurstand (brandstofpomp-heugel)
var engine_q := 0.0               # N·m, netto motorkoppel
var prop_q := 0.0                 # N·m, schroefkoppel aan de motorzijde
var thrust := 0.0                 # N, schroefstuw
var gear := 0                     # -1 achteruit, 0 neutraal, 1 vooruit
var heave := 0.0
var roll := 0.0
var pitch := 0.0
var speed := 0.0
var obstacles: Array = []         # {a: Vector2, b: Vector2, r: float} (kade, steigers, boten)
var impact_count := 0
var last_impact := 0.0            # m/s, snelheid van de laatste botsing
var _touch := false
var _roll_v := 0.0
var _pitch_v := 0.0
var t := 0.0

const NEUTRAL := 0.12


func reset_state(x: float, z: float, yaw_: float) -> void:
	pos = Vector3(x, 0.0, z)
	yaw = yaw_
	u = 0.0; v = 0.0; r = 0.0
	rudder = 0.0; heave = 0.0; roll = 0.0; pitch = 0.0
	_roll_v = 0.0; _pitch_v = 0.0


func forward() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func starboard() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func get_transform() -> Transform3D:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, -roll)
	return Transform3D(b, pos + Vector3(0.0, heave, 0.0))


## Kompaskoers in graden (0 = noord, rechtsom).
func compass_deg() -> float:
	return fposmod(90.0 - rad_to_deg(yaw), 360.0)


static func net_torque_nm(n_rpm: float) -> float:
	var n := clampf(n_rpm, RPM_TAB[0], RPM_TAB[RPM_TAB.size() - 1])
	for i in RPM_TAB.size() - 1:
		if n <= RPM_TAB[i + 1]:
			var f: float = (n - RPM_TAB[i]) / (RPM_TAB[i + 1] - RPM_TAB[i])
			return lerpf(NET_LBFT[i], NET_LBFT[i + 1], f) * LBFT
	return 0.0


## Gewenst toerental bij deze handelstand (regulateur): neutraal en net in de koppeling = stationair.
func rpm_setpoint() -> float:
	var a := absf(lever)
	if a <= NEUTRAL + 0.05:
		return RPM_IDLE
	return lerpf(RPM_IDLE, RPM_MAX, (a - NEUTRAL - 0.05) / (1.0 - NEUTRAL - 0.05))


func start_engine() -> bool:
	if running:
		return true
	if absf(lever) > NEUTRAL:
		return false              # alleen starten in neutraal
	running = true
	rpm = maxf(rpm, 420.0)
	return true


func stop_engine() -> void:
	running = false


# ------------------------------------------------------------------ één stap
func step(env: EnvState, lake: LakeData, dt: float) -> void:
	t += dt
	# Stuurwerk: het roer volgt het stuurwiel met een vaste snelheid
	rudder = move_toward(rudder, rudder_cmd * RUDDER_MAX, RUDDER_RATE * dt)
	gear = 0 if absf(lever) < NEUTRAL else (1 if lever > 0.0 else -1)

	# Schroef (aan de schroefzijde)
	var n_prop := rpm / 60.0 / GEAR * float(gear)          # omw/s, teken = draairichting
	var va := u * (1.0 - WAKE)
	thrust = 0.0
	var q_prop := 0.0
	if gear != 0 and absf(n_prop) > 0.05:
		var nn := absf(n_prop)
		var j := va / (nn * PROP_D) * signf(n_prop)        # J > 0: schroef "loopt mee"
		var kt := KT0 * (1.0 - j / J_T)
		var kq := KQ0 * (1.0 - j / J_Q)
		if j < 0.0:                                         # schip vaart tegen de schroef in: meer last
			kt = KT0 * (1.0 - 0.4 * j)
			kq = KQ0 * (1.0 - 0.4 * j)
		thrust = kt * RHO * nn * nn * pow(PROP_D, 4.0) * signf(n_prop)
		q_prop = kq * RHO * nn * nn * pow(PROP_D, 5.0)
		if gear < 0:
			thrust *= ASTERN_EFF
	prop_q = q_prop / GEAR / GEAR_EFF

	# Motor: regulateur + vollastkromme
	if running:
		var want := rpm_setpoint()
		fuel = clampf((want - rpm) * GOV_GAIN + 0.18, 0.0, 1.0)
	else:
		fuel = 0.0
	engine_q = fuel * net_torque_nm(rpm) if running else 0.0
	var fr := FRICTION_NM * (0.4 + 0.6 * clampf(rpm / 1000.0, 0.0, 2.5)) + (0.0 if running else 90.0) if rpm > 1.0 else 0.0   # uit: compressie remt
	var omega := rpm / 60.0 * TAU
	omega += (engine_q - prop_q - fr) / ENGINE_J * dt
	rpm = maxf(omega * 60.0 / TAU, 0.0)
	if running and rpm < RPM_STALL:
		running = false                                     # afgeslagen (overbelast)

	# Romp
	var U := sqrt(u * u + v * v)
	var re := maxf(absf(u) * LWL / NU, 1e5)
	var cf := 0.075 / pow(log(re) / log(10.0) - 2.0, 2.0)
	var fn := absf(u) / sqrt(9.81 * LWL)
	var cr := CR * (1.0 + pow(fn / 0.30, 4.0))
	var x_hull := -0.5 * RHO * WET_S * (cf * (1.0 + FORM_K) + ROUGH + cr) * u * absf(u)
	# Clarke (1983) lineaire afgeleiden, dimensieloos met ½ρL²U en ½ρL³U
	var tl := DRAFT / LWL
	var pt := PI * tl * tl
	var yv := -pt * (1.0 + 0.40 * CB * BEAM / DRAFT)
	var yr := -pt * (-0.5 + 2.2 * BEAM / LWL - 0.080 * BEAM / DRAFT)
	var nv := -pt * (0.5 + 2.4 * tl)
	var nr := -pt * (0.25 + 0.039 * BEAM / DRAFT - 0.56 * BEAM / LWL)
	var q1 := 0.5 * RHO * LWL * LWL * U
	var y_hull := q1 * (yv * v + yr * r * LWL)
	var n_hull := q1 * LWL * (nv * v + nr * r * LWL)
	# Dwarsstroom in stroken (zijwaarts schuiven en draaien op de plaats)
	const STROKEN := 10
	var dx := LWL / STROKEN
	for i in STROKEN:
		var x := -LWL * 0.5 + dx * (i + 0.5)
		var vl := v + r * x
		var d := DRAFT * (0.55 if absf(x) > LWL * 0.42 else 1.0)
		var f := -0.5 * RHO * d * dx * CD_CROSS * vl * absf(vl)
		y_hull += f
		n_hull += f * x

	# Roer in de schroefstroom
	var u_r := va
	if thrust > 0.0:
		var slip := 8.0 * thrust / (RHO * PI * PROP_D * PROP_D)
		var z := va * absf(va) + SLIP_FRAC * slip
		u_r = signf(z) * sqrt(absf(z))
	var v_r := 0.5 * (v + r * RUDDER_X)                     # stroming rechtgetrokken door de romp
	var ur2 := u_r * u_r + v_r * v_r
	var beta := atan2(v_r, maxf(absf(u_r), 1e-3))
	var alpha := rudder + beta if u_r >= 0.0 else rudder - beta     # dwarsstroom aan het roer (zwaaien dempt)
	alpha = clampf(alpha, -0.55, 0.55)                      # overtrek
	# Roer naar stuurboord (+) bij vooruit: kracht naar bakboord op het achterschip, boeg naar stuurboord.
	# Achteruit (water van achteren) werkt het omgekeerd en slapper.
	var f_n := 0.5 * RHO * RUDDER_A * ur2 * RUDDER_LIFT * sin(alpha) * (1.0 if u_r >= 0.0 else -0.5)
	var x_rud := -0.3 * f_n * sin(rudder)
	var y_rud := -1.2 * f_n * cos(rudder)
	var n_rud := -(RUDDER_X + 0.2 * -0.45 * LWL) * f_n * cos(rudder)

	# Schroefeffect: rechtsdraaiend loopt het achterschip achteruit naar bakboord, linksdraaiend naar stuurboord
	var y_pw := 0.0
	if gear < 0:
		y_pw = -PROP_HAND * PROPWALK_ASTERN * absf(thrust)
	elif gear > 0:
		y_pw = PROP_HAND * PROPWALK_AHEAD * absf(thrust) * clampf(1.0 - absf(u) / 1.5, 0.0, 1.0)
	var n_pw := y_pw * RUDDER_X

	# Wind (relatief, in bootassen)
	var w2 := Vector2.ZERO
	if env != null:
		var g := env.gust_at(pos.x, pos.z, env.sim_time)
		w2 = env.wind_vec_at(pos.x, pos.z, env.sim_time) * env.wind_speed * g
	var f3 := forward()
	var s3 := starboard()
	var vw_x := w2.x * f3.x + w2.y * f3.z - u
	var vw_y := w2.x * s3.x + w2.y * s3.z - v
	var vw := sqrt(vw_x * vw_x + vw_y * vw_y)
	var x_w := 0.5 * RHO_A * WIND_A_FRONT * 0.7 * vw * vw_x
	var y_w := 0.5 * RHO_A * WIND_A_LAT * 0.9 * vw * vw_y
	var n_w := y_w * WIND_X_CE

	# Botsen: punten langs de romp tegen capsules en de wal
	var x_c := 0.0
	var y_c := 0.0
	var n_c := 0.0
	var touching := false
	for p: Vector2 in _hull_pts():
		var wp := Vector2(pos.x, pos.z) + Vector2(f3.x, f3.z) * p.x + Vector2(s3.x, s3.z) * p.y
		var push := Vector2.ZERO
		var depth := 0.0
		for ob: Dictionary in obstacles:
			var a: Vector2 = ob["a"]
			var b: Vector2 = ob["b"]
			var ab := b - a
			var tt := clampf((wp - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var dv := wp - (a + ab * tt)
			var dd := dv.length()
			var rr := float(ob["r"])
			if dd < rr and dd > 1e-5 and rr - dd > depth:
				depth = rr - dd
				push = dv / dd
		if lake != null:
			var sdf := lake.land_sdf(wp.x, wp.y)
			if sdf > -0.6 and sdf + 0.6 > depth:
				depth = sdf + 0.6
				var gr := lake.land_grad(wp.x, wp.y)
				push = -gr.normalized() if gr.length() > 1e-5 else Vector2.ZERO
		if depth <= 0.0 or push == Vector2.ZERO:
			continue
		touching = true
		# snelheid van dit punt (boot-assen) langs de normaal
		var pvx := u - r * p.y
		var pvy := v + r * p.x
		var nb := Vector2(push.x * f3.x + push.y * f3.z, push.x * s3.x + push.y * s3.z)
		var vn := pvx * nb.x + pvy * nb.y
		if vn < -0.3 and not _touch:
			last_impact = -vn
		var fm := maxf(0.0, 6.0e5 * depth - 6.0e4 * vn)
		x_c += nb.x * fm
		y_c += nb.y * fm
		n_c += (p.x * nb.y - p.y * nb.x) * fm
		# wrijving langs de wand (stootkussens, wrijfhout)
		var vt := Vector2(pvx, pvy) - nb * vn
		var ft := -vt * minf(0.3 * fm, 2.0e4 * vt.length()) / maxf(vt.length(), 1e-4)
		x_c += ft.x
		y_c += ft.y
		n_c += p.x * ft.y - p.y * ft.x
	if touching and not _touch:
		impact_count += 1
	_touch = touching

	# Bewegingsvergelijkingen met toegevoegde massa
	var mx := MASS * 0.05
	var my := 0.5 * RHO * PI * DRAFT * DRAFT * LWL * 0.9
	var iz := MASS * pow(0.25 * LWL, 2.0)
	var jz := my * LWL * LWL / 12.0 * 0.7
	var fx := x_hull + (1.0 - THRUST_DED) * thrust + x_rud + x_w + x_c
	var fy := y_hull + y_rud + y_pw + y_w + y_c
	var nz := n_hull + n_rud + n_pw + n_w + n_c
	u += (fx + (MASS + my) * v * r) / (MASS + mx) * dt
	v += (fy - (MASS + mx) * u * r) / (MASS + my) * dt
	r += nz / (iz + jz) * dt
	if is_nan(u) or is_nan(v) or is_nan(r):
		u = 0.0; v = 0.0; r = 0.0
	# Positie en koers (r naar stuurboord = yaw omlaag)
	var vel := f3 * u + s3 * v
	pos += vel * dt
	yaw -= r * dt
	speed = vel.length()

	_deinen(env, dt, y_rud + y_w, fx)


## Deinen, rollen en stampen alleen voor het beeld: vier punten op het water, plus wat hellen in de bocht.
func _deinen(env: EnvState, dt: float, side_f: float, fx: float) -> void:
	if env == null:
		return
	var f3 := forward()
	var s3 := starboard()
	var h := func(a: float, b: float) -> float:
		var p := pos + f3 * a + s3 * b
		return env.water_height(p.x, p.z, env.sim_time)
	var hv: float = h.call(LWL * 0.35, 0.0)
	var ha: float = h.call(-LWL * 0.35, 0.0)
	var hs: float = h.call(0.0, BEAM * 0.4)
	var hp: float = h.call(0.0, -BEAM * 0.4)
	heave = lerpf(heave, (hv + ha + hs + hp) * 0.25, minf(1.0, dt * 1.5))
	var roll_t := clampf(atan2(hs - hp, BEAM * 0.8) * 0.4 + side_f / 2.6e6 - u * r * 0.05, -0.08, 0.08)
	var pitch_t := clampf(atan2(hv - ha, LWL * 0.7) * 0.3 - fx / 9.0e6 + 0.004 * u, -0.03, 0.03)
	_roll_v += ((roll_t - roll) * 1.4 - _roll_v * 0.9) * dt
	roll += _roll_v * dt
	_pitch_v += ((pitch_t - pitch) * 2.0 - _pitch_v * 1.6) * dt
	pitch += _pitch_v * dt


## Punten langs de rand van de romp (boot-assen x = boeg, y = stuurboord), voor botsen.
static func _hull_pts() -> Array:
	var out := []
	for k in 11:
		var x := lerpf(-LEN * 0.5 + 1.0, LEN * 0.5 - 1.0, k / 10.0)
		var f := 1.0
		if absf(x) > LEN * 0.5 - 2.6:
			f = sqrt(maxf(1.0 - pow((absf(x) - (LEN * 0.5 - 2.6)) / 2.6, 2.0), 0.0))
		out.append(Vector2(x, BEAM * 0.5 * f))
		out.append(Vector2(x, -BEAM * 0.5 * f))
	out.append(Vector2(LEN * 0.5, 0.0))
	out.append(Vector2(-LEN * 0.5, 0.0))
	return out


## Capsule van de romp (voor botsen van andere boten met de Avontuur).
func capsule() -> Dictionary:
	var f := Vector2(cos(yaw), -sin(yaw))
	var c := Vector2(pos.x, pos.z)
	var half := LEN * 0.5 - BEAM * 0.5
	return {"a": c - f * half, "b": c + f * half, "r": BEAM * 0.5}
