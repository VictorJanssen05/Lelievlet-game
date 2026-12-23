class_name RibPhysics
extends RefCounted
## 6-DOF fysica van een kleine RIB (2,5 m) met een (veel te grote) 25 pk buitenboordmotor.
##
## De romp is een rij druk-/liftpunten onder een V-bodem (deadrise). Per punt dat onder het
## (golvende) wateroppervlak zit:
##   * hydrostatisch drijfvermogen   rho g A d            (d = onderdompeling, begrensd)
##   * hydrodynamische druk          0,5 rho A Cn |v_n| v_n langs de bodemnormaal, alleen als
##                                   het water tegen de bodem "aanstroomt" (v_n < 0). Bij een romp
##                                   die met trim vooruit glijdt geeft dit vanzelf planeerlift
##                                   (∝ V² sin τ) én de bijbehorende geïnduceerde weerstand.
##   * huidwrijving                  0,5 rho A Cf |v_t| v_t langs de bodem (ITTC-achtige Cf)
##   * dwarsweerstand (chines/V)     extra grip tegen wegglijden
## Zodra de romp door de lift omhoogkomt, wordt het natte oppervlak kleiner: dat ís planeren.
## Geen punt meer onder water = alleen zwaartekracht en luchtweerstand: de boot vliegt.
##
## Stuwkracht: schroef op de motorpoot achter, richting = stuurhoek (helmstok) + trimhoek
## van de motor; alleen als de schroef onder water zit. T = min(T_statisch, eta·P / v).
##
## Assen (zoals BoatPhysics): boot-lokaal +X = boeg, +Y = omhoog, +Z = stuurboord.
## Wereld: +X Oost, +Y omhoog, -Z Noord.

const RHO := 1000.0
const G := 9.81

# --- Boot (RIB 2,5 m, ~40 kg romp + 52 kg motor + benzine + 1 bestuurder) ---
const SECTIES := 7
const DWARS := 4
const LENGTH := 2.5
const BEAM := 1.5
const MASS := 175.0
const DEADRISE := 0.26            # rad (~15°) V-bodem
const P_MAX := 18640.0            # W (25 pk)
const PROP_EFF := 0.55            # schroefrendement bij planeren
const T_STATIC := 1350.0          # N trekkracht bij stilstand (vol gas)
const P_TURBO := 73550.0          # W (100 pk), alleen met turbo aan
const T_TURBO := 2200.0           # N, idem bij stilstand
## In het echt slaat 2,5 m boot met 100 pk meteen achterover. Turbo houdt hem daarom kunstmatig recht: de motor kantelt de boot
## niet, een veer en demper trekken hem vlak, en op snelheid slaat het roer minder ver uit.
const TURBO_VEER := 9000.0        # N·m/rad
const TURBO_DEMP := 1500.0        # N·m·s
const TURBO_BOEG := 0.03          # rad, boeg omhoog in planee: genoeg lift om bijna los van het water te lopen
const TURBO_STUUR_V := 20.0       # m/s, daarboven neemt de uitslag af
const REVERSE_FRAC := 0.35
const STEER_MAX := 0.55           # rad helmstok-uitslag
const CN := 1.25                  # druk-coëfficiënt op de bodem
const CF := 0.0036                # huidwrijving (incl. ruwheid/spray)
const CLAT := 1.4                 # dwarsweerstand (chines, motorpoot)
const D_MAX := 0.45               # m, maximale onderdompeling per punt (daarboven = tube onder)
const AIR_CDA := 0.55             # m², Cd·A van boot + bestuurder
const DYN_LIFT := 0.40            # lineaire planeerlift ∝ |v_t|·|v_n| (vlakke-plaat/Wagner)
const CG_AFT := 0.30              # m, zwaartepunt achter het midden (motor + bestuurder achterin)
const SCHROEF := Vector3(-LENGTH * 0.5 - 0.15 + CG_AFT, -0.42, 0.0)
const LEG_AREA := 0.06            # m², zijvlak van de motorpoot/skeg (koersstabiliteit)
const LOW_DRAG := 28.0            # N·s/m per m² nat oppervlak (golfmaken bij lage snelheid)
const SUBSTEPS := 2
# --- In de bocht ---
const BESTUURDER := 75.0          # kg, zit al in MASS
const LEUN := 0.30                # m die hij in een stevige bocht naar binnen leunt
const LEUN_G := 0.4               # g opzij waarbij hij helemaal leunt
const SCHUIN := 2.0               # per m naast het midden: het water komt schuin aan en de buitenkant draagt meer
# --- Wheelie ("vliegen"): boeg hoog op de spiegel door gas te geven met de motor uitgetrimd ---
# Een uitgetrimde motor duwt de spiegel omlaag en de boeg omhoog (stuwlijn onder en schuin achter het
# draaipunt), de bestuurder zit achterin en leunt achterover, en zodra de boeg uit het water komt
# drukt er geen water meer op de voorkant: positieve terugkoppeling. Net als bij een fiets-wheelie
# is dat een labiel evenwicht: met het gas doseer je de hoek, te veel gas = achterover.
const WHEELIE_ARM := 0.85         # m, effectieve hefboom van de stuwkracht bij volledig uitgetrimd
const PUNCH_K := 0.30             # extra moment (N·m per N stuw per 1/s gasstoot): de "hole shot"
const WHEELIE_DAMP := 160.0      # N·m·s, stampdemping zodra de boeg omhoog staat
# --- Overpowered: 25 pk op 2,5 m (fabrikanten keuren hier 6-10 pk voor) ---
const PROP_Q := 75.0              # N·m schroefkoppel bij vol gas: rolt de boot naar bakboord
const PROP_WALK := 0.015          # zijdelingse schroefkracht (deel van de stuw): trekt de boeg naar bakboord
const VENT_DEPTH := 0.16          # m, ondieper dan dit begint de schroef lucht te happen
const VENT_LOSS := 0.75           # deel van de stuw dat wegvalt als de schroef doorslaat
const CW_K := 135.0               # N·m·s, chine walk: negatieve rolldemping op topsnelheid met de motor uitgetrimd
const PP_K := 120.0               # N·m·s, stampen (porpoising) idem in de stamprichting
const BOW_AIR := 1.6              # m², luchtlift onder de opstaande bodem (lift ∝ q·sin 2θ)

var pos := Vector3.ZERO
var basis := Basis.IDENTITY
var vel := Vector3.ZERO           # wereld
var omega := Vector3.ZERO         # wereld
var inertia_body := Vector3(28.0, 95.0, 78.0)   # roll (X), yaw (Y), pitch (Z) in kg m²

# Bediening
var throttle := 0.0               # -1 .. 1 (negatief = achteruit)
var steer := 0.0                  # -1 .. 1 (+ = boeg naar stuurboord)
var trim := 0.0                   # 0 = motor ingetrimd, 1 = uitgetrimd (boeg omhoog)
var turbo := false                # ontwikkeloptie: 100 pk in plaats van 25 (TenderMode zet hem, nooit bij samen zeilen)

# Uitlezing
# Per langssectie de eerste momenten in lokale coördinaten en F_y/(rho*g).
var _druk := PackedVector4Array()
var golf: GolfSporen.Voeler = null   # golven van andere boten
var speed := 0.0                  # m/s over grond, horizontaal
var airborne := false
var air_time := 0.0
var wet_frac := 0.0               # deel van de bodempunten dat nat is
var planing := false
var trim_angle := 0.0             # rad, boeg omhoog = +
var thrust := 0.0
var impact_count := 0
var on_land := false
var hang := 0.0                   # m, zo ver leunt de stuurman nu opzij (+ = stuurboord)
## Optioneel: func(x, z) -> bool, true = hier is water ook al zegt de meerdata land (bv. een insteekhaventje)
var water_override: Callable

# Bodempunten (boot-lokaal) en hun oppervlak/normaal
var _pts: Array[Vector3] = []
var _nrm: Array[Vector3] = []
var _area: Array[float] = []
var obstacles: Array = []         # zelfde capsule-formaat als BoatPhysics.obstacles
var _was_touching := false
var _prev_throttle := 0.0
var vent := 0.0                   # 0..1, schroef slaat door (lucht in de schroef): toeren omhoog, stuw weg
var chine_walk := 0.0             # 0..1, hoe sterk de rol-instabiliteit nu speelt
var porpoise := 0.0               # 0..1, idem stampen
var _leg_slip := 0.0
var wheelie := 0.0                # rad, boeghoek t.o.v. het wateroppervlak wanneer de boeg los is (anders 0)


func _init() -> void:
	_build_points()


func _build_points() -> void:
	_pts.clear(); _nrm.clear(); _area.clear()
	var nx := SECTIES
	var nz := DWARS
	_druk.resize(nx)
	var half_b := BEAM * 0.5 - 0.12
	for i in nx:
		var fx := (float(i) + 0.5) / float(nx)            # 0 = spiegel, 1 = boeg
		var x := -LENGTH * 0.5 + fx * LENGTH + CG_AFT
		var narrow := 1.0 if fx < 0.65 else lerpf(1.0, 0.35, (fx - 0.65) / 0.35)
		var rocker := 0.0 if fx < 0.6 else 0.22 * pow((fx - 0.6) / 0.4, 1.6)   # boeg loopt op
		for k in nz:
			var fz := (float(k) + 0.5) / float(nz) * 2.0 - 1.0
			var z := fz * half_b * narrow
			var y := -0.18 + absf(z) * tan(DEADRISE) + rocker
			_pts.append(Vector3(x, y, z))
			var n := Vector3(0.0, cos(DEADRISE), -signf(z) * sin(DEADRISE))
			if rocker > 0.0:
				n = (n + Vector3(-0.6 * (fx - 0.6), 0.0, 0.0)).normalized()
			_nrm.append(n.normalized())
			_area.append(LENGTH / float(nx) * (2.0 * half_b * narrow) / float(nz))


func reset_state(x: float, z: float, compass_heading: float, y: float = 0.0) -> void:
	pos = Vector3(x, y, z)
	basis = Basis(Vector3.UP, PI * 0.5 - compass_heading)
	vel = Vector3.ZERO
	omega = Vector3.ZERO
	throttle = 0.0; steer = 0.0; _prev_throttle = 0.0; vent = 0.0; _leg_slip = 0.0
	air_time = 0.0
	airborne = false
	hang = 0.0
	_druk.fill(Vector4.ZERO)
	speed = 0.0
	thrust = 0.0


func forward() -> Vector3:
	return basis.x


# Maten die het water en de golven nodig hebben; de Baldur (BaldurPhysics) heeft andere.
func massa() -> float:
	return MASS


func schroef() -> Vector3:
	return SCHROEF


func stuw_vol() -> float:
	return T_STATIC


func lengte() -> float:
	return LENGTH


func get_transform() -> Transform3D:
	return Transform3D(basis, pos)


func get_compass_heading() -> float:
	var f := basis.x
	return atan2(f.x, -f.z)


func step(env: EnvState, lake: LakeData, dt: float) -> void:
	var h := dt / float(SUBSTEPS)
	var sluis := lake != null and lake.route != null and pos.x < Vaarroute.BRUG_OOST      # zie BoatPhysics.step
	if sluis:
		pos.y -= lake.peil(pos.x, pos.z, env.sim_time)
	for _s in SUBSTEPS:
		_substep(env, lake, h)
	if sluis:
		pos.y += lake.peil(pos.x, pos.z, env.sim_time + dt)
	speed = Vector2(vel.x, vel.z).length()
	var f := basis.x
	trim_angle = asin(clampf(f.y, -1.0, 1.0))


func _substep(env: EnvState, lake: LakeData, dt: float) -> void:
	var force := Vector3(0.0, -MASS * G, 0.0)
	var torque := Vector3.ZERO
	var t := env.sim_time
	var wet := 0
	var last := PackedVector4Array()
	last.resize(SECTIES)
	var schuin := 0.0 if turbo else vel.dot(basis.z) / maxf(vel.length(), 2.0)      # > 0: hij glijdt naar stuurboord weg
	for i in _pts.size():
		var rw := basis * _pts[i]
		var pw := pos + rw
		var wh := env.water_height(pw.x, pw.z, t) + (golf.hoogte(_pts[i].x, _pts[i].z) if golf != null else 0.0)
		var d := wh - pw.y
		if d <= 0.0:
			continue
		wet += 1
		var a := _area[i]
		var n := basis * _nrm[i]
		var v_pt := vel + omega.cross(rw)
		var f := Vector3.ZERO
		# hydrostatisch (alleen verticaal) + zachte demping
		f.y += RHO * G * a * minf(d, D_MAX)
		# hydrodynamische druk langs de normaal (water stroomt tegen de bodem aan)
		var vn := v_pt.dot(n)
		var vt := v_pt - n * vn
		var vtl := vt.length()
		if vn < 0.0:
			f += n * (0.5 * RHO * a * CN * (-vn) * (-vn + DYN_LIFT * vtl) * clampf(1.0 + SCHUIN * schuin * _pts[i].z, 0.2, 2.0))
		# Reactie op het water, inclusief planeerlift. Geen motor- of luchtkracht.
		var volume := maxf(f.y, 0.0) / (RHO * G)
		var q := _pts[i]
		last[floori(float(i) / DWARS)] += Vector4(q.x, q.y, q.z, 1.0) * volume
		# wrijving langs de bodem + golfmaken bij lage snelheid
		f -= vt * (0.5 * RHO * a * CF * vtl + a * LOW_DRAG)
		# dwarsweerstand (boot-lokaal z)
		var side := basis.z
		var vs := v_pt.dot(side)
		f -= side * (0.5 * RHO * a * CLAT * vs * absf(vs) * 0.25)
		# verticale demping (golfmaking/spray) zodat hij niet blijft stuiteren
		f.y -= (260.0 if v_pt.y < 0.0 else 30.0) * a * v_pt.y   # water zuigt niet
		force += f
		torque += rw.cross(f)
	# Filter de pulserende puntlasten bij planeren in het bewegende bootstelsel.
	for j in SECTIES:
		_druk[j] = _druk[j].lerp(last[j], 1.0 - exp(-dt / 0.3)) if wet > 0 else Vector4.ZERO
	wet_frac = float(wet) / float(_pts.size())

	# Motor: schroef onder de spiegel
	var prop_local := SCHROEF
	var prop_w := pos + basis * prop_local
	thrust = 0.0
	var prop_depth := env.water_height(prop_w.x, prop_w.z, t) + (golf.hoogte(prop_local.x, prop_local.z) if golf != null else 0.0) - prop_w.y
	# Doorslaan (ventilatie): schroef te dicht bij het oppervlak, of de poot glijdt dwars in een
	# krappe bocht op snelheid en zuigt lucht mee. Blijft hangen tot je gas terugneemt.
	var load_k := clampf((throttle - 0.4) / 0.4, 0.0, 1.0)
	var v_k := clampf((speed - 5.0) / 4.0, 0.0, 1.0)
	var trig := maxf(clampf((VENT_DEPTH - prop_depth) / 0.12, 0.0, 1.0), clampf((_leg_slip - 0.16) / 0.14, 0.0, 1.0) * v_k)
	if basis.x.y < 0.1:   # in een wheelie zit de schroef juist diep
		trig = maxf(trig, clampf((trim - 0.85) / 0.15, 0.0, 1.0) * clampf((speed - 12.0) / 2.0, 0.0, 1.0) * 0.5)
	trig *= 0.0 if turbo else load_k
	if trig > vent:
		vent = move_toward(vent, trig, dt * 8.0)
	else:
		vent = move_toward(vent, trig, dt * (2.0 if throttle < 0.5 else 0.35))
	if prop_depth > 0.03:
		var u_fwd := vel.dot(basis.x)
		var p_eff := (P_TURBO if turbo else P_MAX) * PROP_EFF
		var tmag := 0.0
		if throttle >= 0.0:
			tmag = throttle * minf(T_TURBO if turbo else T_STATIC, p_eff / maxf(absf(u_fwd), 0.5))
		else:
			tmag = throttle * T_STATIC * REVERSE_FRAC
		var steer_ang := uitslag()                    # + = schroef duwt de spiegel naar bakboord = boeg naar stuurboord
		var trim_ang := lerpf(-0.05, 0.12, trim)
		var dir_local := Vector3(cos(steer_ang) * cos(trim_ang), sin(trim_ang), -sin(steer_ang) * cos(trim_ang))
		if tmag > 0.0:
			tmag *= 1.0 - VENT_LOSS * vent
		var tw := basis * dir_local * tmag
		thrust = tmag
		if tmag > 0.0:
			# schroefkoppel (rechtsdraaiend: boot rolt naar bakboord) en zijkracht van de schroef
			torque -= basis.x * PROP_Q * throttle * (1.0 - 0.6 * vent)
			var fw := basis.z * PROP_WALK * tmag
			force += fw
			torque += (basis * prop_local).cross(fw)
		force += tw
		torque += (basis * prop_local).cross(tw)
		# wheelie-moment: alleen vooruit, groeit sterk met de trim, plus een gasstoot
		if tmag > 0.0:
			var punch := clampf((throttle - _prev_throttle) / dt, 0.0, 3.0)
			# hoe steiler, hoe meer de stuwlijn door het draaipunt (de spiegel) gaat: het moment valt weg
			var p_now := asin(clampf(basis.x.y, -1.0, 1.0))
			var arm_k := clampf(cos(clampf(p_now, 0.0, PI) * 2.0), 0.0, 1.0)
			var m_w := lerpf(tmag, throttle * T_STATIC, 0.6) * (WHEELIE_ARM * trim * trim + PUNCH_K * punch * trim) * arm_k
			torque += basis.z * m_w
	_prev_throttle = throttle
	if turbo:
		var om := basis.y.cross(Vector3.UP) * TURBO_VEER - (omega - Vector3.UP * omega.y) * TURBO_DEMP
		om += basis.z * TURBO_VEER * TURBO_BOEG * clampf(speed / 8.0, 0.0, 1.0)
		torque = Vector3.UP * torque.y + om
	# luchtlift onder de opstaande bodem (alleen met boeg omhoog en vaart vooruit)
	var pitch := asin(clampf(basis.x.y, -1.0, 1.0))
	var u_air := vel.dot(basis.x)
	if pitch > 0.05 and u_air > 2.0 and not turbo:
		var lift := 0.5 * 1.2 * u_air * u_air * BOW_AIR * sin(2.0 * pitch)
		var lp := basis * Vector3(0.35, 0.0, 0.0)
		var lf := Vector3.UP * lift
		force += lf
		torque += lp.cross(lf)

	# Motorpoot/skeg als kielvlak: zijkracht achterin houdt hem op koers (vinlift ~ 4/rad)
	var leg_local := Vector3(-LENGTH * 0.5 - 0.15 + CG_AFT, -0.3, 0.0)
	var leg_r := basis * leg_local
	var leg_w := pos + leg_r
	if leg_w.y < env.water_height(leg_w.x, leg_w.z, t) + (golf.hoogte(leg_local.x, leg_local.z) if golf != null else 0.0):
		var vl := vel + omega.cross(leg_r)
		# de poot draait mee met het stuur: invalshoek = drift + stuuruitslag (overtrekt bij ~20°)
		var sa := uitslag()
		var leg_side := basis * Vector3(sin(sa), 0.0, cos(sa))
		var uf := absf(vl.dot(basis.x))
		var vs_l := clampf(vl.dot(leg_side), -0.35 * uf - 0.5, 0.35 * uf + 0.5)
		_leg_slip = absf(vl.dot(leg_side)) / (uf + 1.0)
		# een poot vol lucht heeft weinig grip: de spiegel glijdt weg (spin-out)
		var fl := -leg_side * (0.5 * RHO * LEG_AREA * (4.0 * uf * vs_l + 1.2 * vs_l * absf(vs_l))) * (1.0 - 0.6 * vent)
		force += fl
		torque += leg_r.cross(fl)

	# Luchtweerstand
	var vmag := vel.length()
	force -= vel * (0.5 * 1.2 * AIR_CDA * vmag)

	# Wal (land_sdf) en vaste obstakels (kade, steigers, boten)
	on_land = false
	if lake != null and not (water_override.is_valid() and bool(water_override.call(pos.x, pos.z))):
		var s := lake.land_sdf(pos.x, pos.z)
		if s > -1.2:
			on_land = true
			var g := lake.land_grad(pos.x, pos.z)
			var push := 4000.0 * (s + 1.2)
			force += Vector3(-g.x * push, 0.0, -g.y * push) - Vector3(vel.x, 0.0, vel.z) * 300.0
	var touching := false
	var hull_a := Vector2(pos.x - basis.x.x * 0.75, pos.z - basis.x.z * 0.75)
	var hull_b := Vector2(pos.x + basis.x.x * 0.75, pos.z + basis.x.z * 0.75)
	for ob: Dictionary in obstacles:
		var cp := BoatPhysics.closest_points_segments(hull_a, hull_b, ob["a"], ob["b"])
		var dv: Vector2 = cp[0] - cp[1]
		var dist := dv.length()
		var reach := float(ob["r"]) + BEAM * 0.5
		if dist >= reach or dist < 1e-5:
			continue
		touching = true
		var nn := dv / dist
		var rel := Vector3(cp[0].x - pos.x, 0.0, cp[0].y - pos.z)
		var ov: Vector2 = ob.get("v", Vector2.ZERO)      # snelheid van een varende boot
		var vp := vel + omega.cross(rel) - Vector3(ov.x, 0.0, ov.y)
		var vn2 := vp.x * nn.x + vp.z * nn.y
		var fmag := maxf(0.0, 9000.0 * (reach - dist) - 900.0 * vn2)
		var fw := Vector3(nn.x, 0.0, nn.y) * fmag
		force += fw
		torque += rel.cross(fw)
	if touching and not _was_touching:
		impact_count += 1
	_was_touching = touching

	# Wheelie: de bestuurder vangt het stampen op met zijn lijf (extra stampdemping met de boeg los)
	var pitch_now := asin(clampf(basis.x.y, -1.0, 1.0))
	if pitch_now > 0.12:
		var wq := basis.z * omega.dot(basis.z)
		torque -= wq * WHEELIE_DAMP * clampf((pitch_now - 0.12) / 0.2, 0.0, 1.0)
	# Chine walk en stampen: een korte V-bodem die op topsnelheid met de motor uitgetrimd alleen nog op
	# zijn kiel loopt, heeft bijna geen rol- en stampstabiliteit: kleine schommelingen groeien aan
	# tot de tubes het water raken. Gas terug of intrimmen haalt het eruit.
	var hi := clampf((speed - 12.5) / 2.5, 0.0, 1.0) * clampf(1.6 - wet_frac * 2.0, 0.0, 1.0)
	chine_walk = 0.0 if turbo else hi * clampf((trim - 0.55) / 0.3, 0.0, 1.0)
	porpoise = 0.0 if turbo else clampf((speed - 11.0) / 3.0, 0.0, 1.0) * clampf((trim - 0.65) / 0.3, 0.0, 1.0)
	if chine_walk > 0.0:
		torque += basis.x * (CW_K * omega.dot(basis.x) + 10.0 * sin(t * 5.1)) * chine_walk
	if porpoise > 0.0 and pitch_now < 0.12:
		torque += basis.z * (PP_K * omega.dot(basis.z) + 8.0 * sin(t * 6.3)) * porpoise
	if not turbo:
		torque += _hang(dt, BESTUURDER, LEUN)
	# Rotatiedemping (water + lucht)
	torque -= omega * (40.0 + 260.0 * wet_frac)

	# Integratie (semi-impliciet Euler)
	vel += force / MASS * dt
	var i_world := _inv_inertia_world()
	omega += i_world * torque * dt
	pos += vel * dt
	if omega.length_squared() > 1e-10:
		basis = Basis(omega.normalized(), omega.length() * dt) * basis
	basis = basis.orthonormalized()

	airborne = wet == 0
	air_time = air_time + dt if airborne else 0.0
	planing = speed > 5.0 and wet_frac < 0.6
	var pa := asin(clampf(basis.x.y, -1.0, 1.0))
	wheelie = pa if pa > deg_to_rad(10.0) and air_time < 0.4 else 0.0   # korte hupjes tellen mee
	# Veiligheidsnet: nooit NaN of eindeloos zinken
	if is_nan(pos.x) or is_nan(vel.x):
		vel = Vector3.ZERO; omega = Vector3.ZERO; pos.y = 0.0; basis = Basis(Vector3.UP, 0.0)


## Moment van de stuurman die de bocht in leunt. Hij reageert op de kracht opzij, dus vanzelf meer bij meer snelheid.
func _hang(dt: float, kg: float, ver: float) -> Vector3:
	var opzij := -omega.y * vel.dot(basis.x) / (LEUN_G * G)      # > 0: bocht naar stuurboord
	hang = lerpf(hang, clampf(opzij, -1.0, 1.0) * ver, 1.0 - exp(-dt * 4.0))
	return (basis.z * hang).cross(Vector3(0.0, -kg * G, 0.0))


## Hoek van de motorpoot (rad).
func uitslag() -> float:
	return steer * STEER_MAX * (minf(1.0, TURBO_STUUR_V / maxf(speed, 0.1)) if turbo else 1.0)


func _inv_inertia_world() -> Basis:
	var inv := Basis.from_scale(Vector3(1.0 / inertia_body.x, 1.0 / inertia_body.y, 1.0 / inertia_body.z))
	return basis * inv * basis.transposed()


## Kapseisd? (te ver op zijn kant of ondersteboven)
func is_capsized() -> bool:
	return basis.y.y < 0.15


## Drukmiddelpunt per sectie, in wereldcoördinaten. Houd lege secties op nul
## zodat een sprong de oude golven niet uit de geschiedenis wist.
## Hoeveel water elke langssectie wegdrukt (m³). Reist mee over het netwerk, zodat iedereen dezelfde golven rekent.
func drukken() -> PackedFloat32Array:
	var uit := PackedFloat32Array()
	for m in _druk:
		uit.append(m.w)
	return uit


## Golfbronnen uit een ontvangen stand: elke druk in het midden van zijn sectie.
static func bronnen_uit(xf: Transform3D, m3: PackedFloat32Array) -> Array[Vector3]:
	var uit: Array[Vector3] = []
	for j in mini(m3.size(), SECTIES):
		var w := xf * Vector3(-LENGTH * 0.5 + (j + 0.5) / SECTIES * LENGTH + CG_AFT, 0.0, 0.0)
		uit.append(Vector3(w.x, w.z, m3[j]))
	return uit


func golfbronnen() -> Array[Vector3]:
	var uit: Array[Vector3] = []
	for m in _druk:
		var w := pos
		if m.w > 1e-8:
			w += basis * (Vector3(m.x, m.y, m.z) / m.w)
		uit.append(Vector3(w.x, w.z, m.w))
	return uit


## Voorste belaste sectie in de bewegingsrichting, ook bij achteruitvaren.
func golfstart(richting: Vector2) -> Vector2:
	var begin := Vector2(pos.x, pos.z)
	var voor := -INF
	for m in _druk:
		if m.w < massa() / RHO * 0.01:
			continue
		var r := basis * (Vector3(m.x, m.y, m.z) / m.w)
		voor = maxf(voor, Vector2(r.x, r.z).dot(richting))
	return begin + richting * (voor + lengte() / (2.0 * SECTIES)) if is_finite(voor) else begin
