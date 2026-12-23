class_name RibFeel
extends RefCounted
## "Overpowered"-gevoel van de RIB (25 pk op 2,5 m): camera (beeldhoek groeit met de snelheid,
## schok bij een gasstoot, trillen op het water, klappen bij een landing), waarschuwingen
## (schroef slaat door, chine walk, stampen, te schuin) en een 0-40 km/u-stopwatch.
## TenderMode roept update() aan zolang je stuurt, reset() bij uitstappen.

var accel := 0.0                  # m/s², vooruit (gefilterd), voor de bestuurder en de camera
var shake := 0.0                  # kortstondige klap (landing, gasstoot)
var best_040 := -1.0
var last_040 := -1.0
var show_040 := 0.0               # s dat de laatste 0-40-tijd nog in beeld blijft
var _t040 := -1.0                 # loopt zodra je vanuit stilstand gas geeft
var _prev_u := 0.0
var _prev_vy := 0.0
var _t := 0.0


func update(dt: float, rib: RibPhysics, cam: Camera3D, throttle: float) -> void:
	if dt <= 0.0:
		return
	_t += dt
	var u := rib.vel.dot(rib.basis.x)
	accel = lerpf(accel, (u - _prev_u) / dt, minf(1.0, dt * 6.0))
	_prev_u = u
	# klap bij het neerkomen na een sprong of op een golf
	if _prev_vy < -1.0 and rib.vel.y - _prev_vy > 1.2 and not rib.airborne:
		shake = minf(1.0, shake + clampf(-_prev_vy * 0.18, 0.0, 0.8))
	_prev_vy = rib.vel.y
	# gasstoot: korte ruk
	if accel > 5.0:
		shake = maxf(shake, clampf((accel - 5.0) * 0.05, 0.0, 0.25))
	shake = move_toward(shake, 0.0, dt * 1.8)
	_stopwatch(dt, rib, throttle)
	if cam == null:
		return
	var v := clampf((rib.speed - 3.0) / 12.0, 0.0, 1.0)
	var fov_t: float = Grafisch.wil("kijkhoek") + 16.0 * v * v * (3.0 - 2.0 * v) + clampf(accel * 0.6, 0.0, 5.0)
	cam.fov = lerpf(cam.fov, fov_t, minf(1.0, dt * 3.0))
	var buzz := 0.0
	if not rib.airborne:
		buzz = 0.012 * v + 0.035 * rib.chine_walk + 0.03 * rib.porpoise + 0.02 * rib.vent
	var amp := buzz + 0.12 * shake * shake
	cam.h_offset = amp * (sin(_t * 31.0) * 0.6 + sin(_t * 17.3 + 1.1) * 0.4)
	cam.v_offset = amp * (sin(_t * 27.0 + 0.5) * 0.6 + sin(_t * 13.1) * 0.4)


func _stopwatch(dt: float, rib: RibPhysics, throttle: float) -> void:
	show_040 = maxf(0.0, show_040 - dt)
	var kmh := rib.speed * 3.6
	if kmh < 2.0 and throttle < 0.05:
		_t040 = 0.0                # klaar voor een start
	elif _t040 >= 0.0:
		if throttle > 0.05:
			_t040 += dt
		if kmh >= 40.0:
			last_040 = _t040
			best_040 = last_040 if best_040 < 0.0 else minf(best_040, last_040)
			show_040 = 4.0
			_t040 = -1.0
		elif _t040 > 15.0 or throttle < -0.05:
			_t040 = -1.0


## Rode waarschuwing voor in de HUD, of "" als alles rustig is.
func warning(rib: RibPhysics) -> String:
	var roll := rad_to_deg(asin(clampf(rib.basis.z.y, -1.0, 1.0)))
	if absf(roll) > 28.0 and not rib.airborne:
		return "HIJ GAAT OM! Gas eraf!"
	if rib.vent > 0.3:
		return "SCHROEF SLAAT DOOR (lucht) — even gas terug!"
	if rib.chine_walk > 0.35 and absf(roll) > 7.0:
		return "CHINE WALK — motor intrimmen (Q) of gas terug!"
	if rib.porpoise > 0.4 and absf(rib.omega.dot(rib.basis.z)) > 0.5:
		return "BOEG STAMPT — motor intrimmen (Q)!"
	if rib.wheelie > deg_to_rad(50.0):
		return "TE STEIL, GAS TERUG!"
	return ""


## Tekst voor de 0-40-stopwatch, of "".
func stopwatch_text() -> String:
	if show_040 > 0.0 and last_040 > 0.0:
		return "0–40 km/u in %.1f s%s" % [last_040, "  (record!)" if is_equal_approx(last_040, best_040) else "  (record %.1f s)" % best_040]
	if _t040 > 0.05:
		return "0–40 km/u … %.1f s" % _t040
	return ""


func reset(cam: Camera3D) -> void:
	shake = 0.0
	accel = 0.0
	_t040 = -1.0
	if cam != null:
		cam.fov = Grafisch.wil("kijkhoek")
		cam.h_offset = 0.0
		cam.v_offset = 0.0
