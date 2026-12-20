class_name RibPhysics
extends RefCounted
## 6-DOF fysica van een kleine RIB (2,5 m) met een 25 pk buitenboordmotor.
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
const LENGTH := 2.5
const BEAM := 1.5
const MASS := 175.0
const DEADRISE := 0.26            # rad (~15°) V-bodem
const P_MAX := 18640.0            # W (25 pk)
const PROP_EFF := 0.55            # schroefrendement bij planeren
const T_STATIC := 1350.0          # N trekkracht bij stilstand (vol gas)
const REVERSE_FRAC := 0.35
const STEER_MAX := 0.55           # rad helmstok-uitslag
const CN := 1.25                  # druk-coëfficiënt op de bodem
const CF := 0.0036                # huidwrijving (incl. ruwheid/spray)
const CLAT := 1.4                 # dwarsweerstand (chines, motorpoot)
const D_MAX := 0.45               # m, maximale onderdompeling per punt (daarboven = tube onder)
const AIR_CDA := 0.55             # m², Cd·A van boot + bestuurder
const DYN_LIFT := 0.40            # lineaire planeerlift ∝ |v_t|·|v_n| (vlakke-plaat/Wagner)
const CG_AFT := 0.30              # m, zwaartepunt achter het midden (motor + bestuurder achterin)
const LEG_AREA := 0.06            # m², zijvlak van de motorpoot/skeg (koersstabiliteit)
const LOW_DRAG := 28.0            # N·s/m per m² nat oppervlak (golfmaken bij lage snelheid)
const SUBSTEPS := 2

var pos := Vector3.ZERO
var basis := Basis.IDENTITY
var vel := Vector3.ZERO           # wereld
var omega := Vector3.ZERO         # wereld
var inertia_body := Vector3(28.0, 95.0, 78.0)   # roll (X), yaw (Y), pitch (Z) in kg m²

# Bediening
var throttle := 0.0               # -1 .. 1 (negatief = achteruit)
var steer := 0.0                  # -1 .. 1 (+ = boeg naar stuurboord)
var trim := 0.0                   # 0 = motor ingetrimd, 1 = uitgetrimd (boeg omhoog)

# Uitlezing
var speed := 0.0                  # m/s over grond, horizontaal
var airborne := false
var air_time := 0.0
var wet_frac := 0.0               # deel van de bodempunten dat nat is
var planing := false
var trim_angle := 0.0             # rad, boeg omhoog = +
var thrust := 0.0
var impact_count := 0
var on_land := false
## Optioneel: func(x, z) -> bool, true = hier is water ook al zegt de meerdata land (bv. een insteekhaventje)
var water_override: Callable

# Bodempunten (boot-lokaal) en hun oppervlak/normaal
var _pts: Array[Vector3] = []
var _nrm: Array[Vector3] = []
var _area: Array[float] = []
var obstacles: Array = []         # zelfde capsule-formaat als BoatPhysics.obstacles
var _was_touching := false


func _init() -> void:
	_build_points()


func _build_points() -> void:
	_pts.clear(); _nrm.clear(); _area.clear()
	var nx := 7
	var nz := 4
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
	throttle = 0.0; steer = 0.0
	air_time = 0.0
	airborne = false


func forward() -> Vector3:
	return basis.x


func get_transform() -> Transform3D:
	return Transform3D(basis, pos)


func get_compass_heading() -> float:
	var f := basis.x
	return atan2(f.x, -f.z)


func step(env: EnvState, lake: LakeData, dt: float) -> void:
	var h := dt / float(SUBSTEPS)
	for _s in SUBSTEPS:
		_substep(env, lake, h)
	speed = Vector2(vel.x, vel.z).length()
	var f := basis.x
	trim_angle = asin(clampf(f.y, -1.0, 1.0))


func _substep(env: EnvState, lake: LakeData, dt: float) -> void:
	var force := Vector3(0.0, -MASS * G, 0.0)
	var torque := Vector3.ZERO
	var t := env.sim_time
	var wet := 0
	for i in _pts.size():
		var rw := basis * _pts[i]
		var pw := pos + rw
		var wh := env.water_height(pw.x, pw.z, t)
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
			f += n * (0.5 * RHO * a * CN * (-vn) * (-vn + DYN_LIFT * vtl))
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
	wet_frac = float(wet) / float(_pts.size())

	# Motor: schroef onder de spiegel
	var prop_local := Vector3(-LENGTH * 0.5 - 0.15 + CG_AFT, -0.42, 0.0)
	var prop_w := pos + basis * prop_local
	thrust = 0.0
	if prop_w.y < env.water_height(prop_w.x, prop_w.z, t) - 0.03:
		var u_fwd := vel.dot(basis.x)
		var p_eff := P_MAX * PROP_EFF
		var tmag := 0.0
		if throttle >= 0.0:
			tmag = throttle * minf(T_STATIC, p_eff / maxf(absf(u_fwd), 0.5))
		else:
			tmag = throttle * T_STATIC * REVERSE_FRAC
		var steer_ang := steer * STEER_MAX                    # + = schroef duwt de spiegel naar bakboord = boeg naar stuurboord
		var trim_ang := lerpf(-0.05, 0.12, trim)
		var dir_local := Vector3(cos(steer_ang) * cos(trim_ang), sin(trim_ang), -sin(steer_ang) * cos(trim_ang))
		var tw := basis * dir_local * tmag
		thrust = tmag
		force += tw
		torque += (basis * prop_local).cross(tw)

	# Motorpoot/skeg als kielvlak: zijkracht achterin houdt hem op koers (vinlift ~ 4/rad)
	var leg_local := Vector3(-LENGTH * 0.5 - 0.15 + CG_AFT, -0.3, 0.0)
	var leg_r := basis * leg_local
	var leg_w := pos + leg_r
	if leg_w.y < env.water_height(leg_w.x, leg_w.z, t):
		var vl := vel + omega.cross(leg_r)
		# de poot draait mee met het stuur: invalshoek = drift + stuuruitslag (overtrekt bij ~20°)
		var sa := steer * STEER_MAX
		var leg_side := basis * Vector3(sin(sa), 0.0, cos(sa))
		var uf := absf(vl.dot(basis.x))
		var vs_l := clampf(vl.dot(leg_side), -0.35 * uf - 0.5, 0.35 * uf + 0.5)
		var fl := -leg_side * (0.5 * RHO * LEG_AREA * (4.0 * uf * vs_l + 1.2 * vs_l * absf(vs_l)))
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
		var vp := vel + omega.cross(rel)
		var vn2 := vp.x * nn.x + vp.z * nn.y
		var fmag := maxf(0.0, 9000.0 * (reach - dist) - 900.0 * vn2)
		var fw := Vector3(nn.x, 0.0, nn.y) * fmag
		force += fw
		torque += rel.cross(fw)
	if touching and not _was_touching:
		impact_count += 1
	_was_touching = touching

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
	# Veiligheidsnet: nooit NaN of eindeloos zinken
	if is_nan(pos.x) or is_nan(vel.x):
		vel = Vector3.ZERO; omega = Vector3.ZERO; pos.y = 0.0; basis = Basis(Vector3.UP, 0.0)


func _inv_inertia_world() -> Basis:
	var inv := Basis.from_scale(Vector3(1.0 / inertia_body.x, 1.0 / inertia_body.y, 1.0 / inertia_body.z))
	return basis * inv * basis.transposed()


## Kapseisd? (te ver op zijn kant of ondersteboven)
func is_capsized() -> bool:
	return basis.y.y < 0.15
