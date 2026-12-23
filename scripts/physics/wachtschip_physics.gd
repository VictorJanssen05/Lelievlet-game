class_name WachtschipPhysics
extends RefCounted
## Wachtschip Avontuur als motorschip: 40 ton, 25 m, Bedford 466 diesel (6 cilinders, 7634 cc, 1968).
## Puur natuurkunde, geen UI. Gebruikt door WachtschipMode (scripts/gameplay/wachtschip_mode.gd).
##
## Model (vlak, 3 vrijheidsgraden: vooruit, opzij, draaien; stampen/rollen/deinen alleen voor het beeld):
##  - Motor: netto koppelkromme uit het Bedford-werkplaatsboek (466 cu. in., netto koppel, 17:1), met een
##    mechanische regulateur: de handel zet het gewenste toerental (stationair 575 → 2100 tpm), de regulateur
##    geeft brandstof tot de vollastkromme. Traagheid van motor + vliegwiel + as.
##  - Keerkoppeling 3:1 (vooruit / neutraal / achteruit) met één handel (zoals aan boord: midden = neutraal).
##  - Schroef: linksdraaiend, D = 0,75 m, open-water Kt/Kq lineair in J (B-serie, P/D ≈ 0,6), volgstroom en
##    zuiging. Afgesteld op 2100 tpm ≈ 10 km/u (Victor, 2026-12-23; eerder ≈ 9, Casper).
##  - Romp, roer en windvang: rechtstreeks ingescand uit het echte 3D-model (assets/schepen/avontuur.glb via
##    AvontuurVorm): nat oppervlak, waterlijn, blokcoëfficiënt, dwarsstroomstroken met echte loefbijter voor en
##    achterscheg achter, gekoppelde toegevoegde massa (my, myr, Jz -> echt draaipunt), roeroppervlak/positie en
##    windvangstroken (inclusief gestreken stuurhut).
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
const CR := 0.0102                # restweerstand (volle ronde kop en kont), afgesteld met gescand nat oppervlak (~132 m²)
const FORM_K := 0.30
const ROUGH := 0.0006             # aangroei / oude klinknagelhuid
const CD_CROSS := 1.10            # dwarsstroom ronde romp (vlakke bodem met ronde kim)
const CD_FIN := 1.80              # dwarsstroom scherpe stalen vinnen (loefbijter voor & achterscheg achter)

# Motor (Bedford 466 diesel, netto koppel in lb·ft per 200 tpm, uit de kromme op blz. 8)
const RPM_TAB := [400.0, 600.0, 800.0, 1000.0, 1200.0, 1400.0, 1600.0, 1800.0, 2000.0, 2200.0, 2400.0, 2600.0, 2800.0, 3000.0]
const NET_LBFT := [200.0, 255.0, 278.0, 295.0, 308.0, 316.0, 320.0, 318.0, 310.0, 298.0, 285.0, 268.0, 250.0, 0.0]
const LBFT := 1.3558
const RPM_IDLE := 575.0
const RPM_MAX := 2100.0           # regulateur aan boord afgesteld op 2100 (Victor, 2026-12-23); op de kaart kan de motor 2800
const RPM_STALL := 330.0
const ENGINE_J := 2.4             # kg·m², krukas + vliegwiel + keerkoppeling (aan de motorzijde)
const FRICTION_NM := 34.0         # wrijving/pompverlies (stationair vasthouden)
const GOV_GAIN := 0.020           # brandstof per tpm toerenfout

const GEAR := 2.6                  # aanname; hiermee haalt hij 10 km/u op 2100 tpm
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
var lijn_kracht := Vector3.ZERO   # van buiten (landvasten): x vooruit N, y stuurboord N, z moment N·m (+ = naar stuurboord)
var obstacles: Array = []         # {a: Vector2, b: Vector2, r: float} (kade, steigers, boten)
var impact_count := 0
var last_impact := 0.0            # m/s, snelheid van de laatste botsing
var _touch := false
var _roll_v := 0.0
var _pitch_v := 0.0
var t := 0.0

const NEUTRAL := 0.12
var golf: GolfSporen.Voeler = null   # golven van andere boten
var hut_f := 0.0                     # 0 = stuurhut omhoog, 1 = stuurhut gestreken (past windvang aan)
var vorm: Dictionary = {}            # 3D-gescande romp-, roer-, schroef- en windvanggegevens (AvontuurVorm)


func _init() -> void:
	vorm = AvontuurVorm.haal()


## Actuele x-positie van het draaipunt (m t.o.v. midscheeps, + = richting boeg).
## Bij draaien: -v / r; bij stilstand het theoretische draaipunt van een roer-/schroefstoot uit de 3D-romp.
func draaipunt_x() -> float:
	if absf(r) > 1e-4:
		return clampf(-v / r, -LEN, LEN)
	var lwl: float = vorm["lwl"]
	var my: float = vorm["my"]
	var myr: float = vorm["myr"]
	var jz: float = vorm["jz"]
	var iz := MASS * pow(0.25 * lwl, 2.0)
	var m_yy := MASS + my
	var i_zz := iz + jz
	var rx_eff: float = (float(vorm["rudder_x"]) + 0.2 * -0.45 * lwl) / 1.2
	var dv_f := i_zz - myr * rx_eff
	var dr_f := m_yy * rx_eff - myr
	return -dv_f / dr_f if absf(dr_f) > 1e-4 else 0.0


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

	# Romp (alle maten, nat oppervlak, loefbijter, achterscheg en toegevoegde massa uit het 3D-model via AvontuurVorm)
	var lwl: float = vorm["lwl"]
	var bwl: float = vorm["bwl"]
	var wet_s: float = vorm["wet_s"]
	var cb: float = vorm["cb"]
	var a_lat_uw: float = vorm["a_lat_uw"]
	var x_clr: float = vorm["x_clr"]
	var my: float = vorm["my"]
	var myr: float = vorm["myr"]
	var jz: float = vorm["jz"]
	var rud_a: float = vorm["rudder_a"]
	var rud_x: float = vorm["rudder_x"]
	var rud_lift: float = vorm["rudder_lift"]

	var U := sqrt(u * u + v * v)
	var re := maxf(absf(u) * lwl / NU, 1e5)
	var cf := 0.075 / pow(log(re) / log(10.0) - 2.0, 2.0)
	var fn := absf(u) / sqrt(9.81 * lwl)
	var cr := CR * (1.0 + pow(fn / 0.30, 4.0))
	var x_hull := -0.5 * RHO * wet_s * (cf * (1.0 + FORM_K) + ROUGH + cr) * u * absf(u)
	# Clarke (1983) lineaire afgeleiden op de gescande 3D-romp + verschuiving naar echt lateraal drukpunt x_clr (loefbijter!)
	var t_eff := a_lat_uw / maxf(lwl, 1.0)
	var tl := t_eff / lwl
	var pt := PI * tl * tl
	var yv := -pt * (1.0 + 0.40 * cb * bwl / t_eff)
	var yr := -pt * (-0.5 + 2.2 * bwl / lwl - 0.080 * bwl / t_eff)
	var nv := -pt * (0.5 + 2.4 * tl)
	var nr := -pt * (0.25 + 0.039 * bwl / t_eff - 0.56 * bwl / lwl)
	var q1 := 0.5 * RHO * lwl * lwl * U
	var y_lin := q1 * (yv * v + yr * r * lwl)
	var n_lin := q1 * lwl * (nv * v + nr * r * lwl) + y_lin * x_clr
	var y_hull := y_lin
	var n_hull := n_lin
	# Dwarsstroom langs de 3D-gescande stroken (ronde romp + diepe loefbijter voor + achterscheg achter)
	var strips: Array = vorm["strips"]
	for st: Vector4 in strips:
		var sx := st.x
		var vl := v + r * sx
		var f := -0.5 * RHO * st.y * (CD_CROSS * st.z + CD_FIN * st.w) * vl * absf(vl)
		y_hull += f
		n_hull += f * sx

	# Roer in de schroefstroom (oppervlak, positie en Fujii-lift direct uit het gescande 3D-roer)
	var u_r := va
	if thrust > 0.0:
		var slip := 8.0 * thrust / (RHO * PI * PROP_D * PROP_D)
		var z := va * absf(va) + SLIP_FRAC * slip
		u_r = signf(z) * sqrt(absf(z))
	var v_r := 0.5 * (v + r * rud_x)                        # stroming rechtgetrokken door de romp
	var ur2 := u_r * u_r + v_r * v_r
	var beta := atan2(v_r, maxf(absf(u_r), 1e-3))
	var alpha := rudder + beta if u_r >= 0.0 else rudder - beta     # dwarsstroom aan het roer (zwaaien dempt)
	alpha = clampf(alpha, -0.55, 0.55)                      # overtrek
	# Roer naar stuurboord (+) bij vooruit: kracht naar bakboord op het achterschip, boeg naar stuurboord.
	# Achteruit (water van achteren) werkt het omgekeerd en slapper.
	var f_n := 0.5 * RHO * rud_a * ur2 * rud_lift * sin(alpha) * (1.0 if u_r >= 0.0 else -0.5)
	var x_rud := -0.3 * f_n * sin(rudder)
	var y_rud := -1.2 * f_n * cos(rudder)
	var n_rud := -(rud_x + 0.2 * -0.45 * lwl) * f_n * cos(rudder)

	# Schroefeffect: rechtsdraaiend loopt het achterschip achteruit naar bakboord, linksdraaiend naar stuurboord
	var y_pw := 0.0
	if gear < 0:
		y_pw = -PROP_HAND * PROPWALK_ASTERN * absf(thrust)
	elif gear > 0:
		y_pw = PROP_HAND * PROPWALK_AHEAD * absf(thrust) * clampf(1.0 - absf(u) / 1.5, 0.0, 1.0)
	var n_pw := y_pw * rud_x

	# Wind (relatief, per 3D-gescande windvangstrook; past zich aan als de stuurhut gestreken is)
	var w2 := Vector2.ZERO
	if env != null:
		var g := env.gust_at(pos.x, pos.z, env.sim_time)
		w2 = env.wind_vec_at(pos.x, pos.z, env.sim_time) * env.wind_speed * g
	var f3 := forward()
	var s3 := starboard()
	var vw_x := w2.x * f3.x + w2.y * f3.z - u
	var vw_y0 := w2.x * s3.x + w2.y * s3.z - v
	var vw := sqrt(vw_x * vw_x + vw_y0 * vw_y0)
	var a_front := lerpf(float(vorm["wind_a_front_up"]), float(vorm["wind_a_front_dn"]), clampf(hut_f, 0.0, 1.0))
	var x_w := 0.5 * RHO_A * a_front * 0.7 * vw * vw_x
	var y_w := 0.0
	var n_w := 0.0
	var hf := clampf(hut_f, 0.0, 1.0)
	var w_strips: Array = vorm["wind_strips"]
	for ws: Vector3 in w_strips:
		var wa := lerpf(ws.y, ws.z, hf)
		var vw_yi := vw_y0 - r * ws.x
		var vwi := sqrt(vw_x * vw_x + vw_yi * vw_yi)
		var dfy := 0.5 * RHO_A * wa * 0.9 * vwi * vw_yi
		y_w += dfy
		n_w += dfy * ws.x

	# Botsen: punten langs de gescande 3D-romprand tegen capsules en de wal
	var bots := SchipBotsing.krachten(pos, f3, s3, Vector3(u, v, r), vorm["hull_pts"], obstacles, lake, 6.0e5, 6.0e4)
	var x_c: float = bots["x"]
	var y_c: float = bots["y"]
	var n_c: float = bots["n"]
	var touching: bool = bots["raak"]
	if float(bots["klap"]) > 0.3 and not _touch:
		last_impact = bots["klap"]
	if touching and not _touch:
		impact_count += 1
	_touch = touching

	# Gekoppelde bewegingsvergelijkingen met 3D-gescande toegevoegde massa (my, myr door loefbijter/scheg, Jz)
	var mx := MASS * 0.05
	var iz := MASS * pow(0.25 * lwl, 2.0)
	var m_yy := MASS + my
	var i_zz := iz + jz
	var det := maxf(m_yy * i_zz - myr * myr, 1.0)
	var fx := x_hull + (1.0 - THRUST_DED) * thrust + x_rud + x_w + x_c + lijn_kracht.x
	var fy := y_hull + y_rud + y_pw + y_w + y_c + lijn_kracht.y
	var nz := n_hull + n_rud + n_pw + n_w + n_c + lijn_kracht.z
	var rhs_v := fy - (MASS + mx) * u * r
	var rhs_r := nz - myr * u * r
	u += (fx + (MASS + my) * v * r + myr * r * r) / (MASS + mx) * dt
	v += (i_zz * rhs_v - myr * rhs_r) / det * dt
	r += (m_yy * rhs_r - myr * rhs_v) / det * dt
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
		return env.water_height(p.x, p.z, env.sim_time) + (golf.hoogte(a, b) if golf != null else 0.0)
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


## Punten langs de rand van de romp (boot-assen x = boeg, y = stuurboord), direct uit het 3D-model.
static func _hull_pts() -> Array:
	return AvontuurVorm.haal()["hull_pts"]


## Capsule van de romp (voor botsen van andere boten met de Avontuur).
func capsule() -> Dictionary:
	var f := Vector2(cos(yaw), -sin(yaw))
	var c := Vector2(pos.x, pos.z)
	var half := LEN * 0.5 - BEAM * 0.5
	return {"a": c - f * half, "b": c + f * half, "r": BEAM * 0.5, "mat": "staal"}     # zwemmers: AvontuurLopen.mag houdt ze buiten de romp
