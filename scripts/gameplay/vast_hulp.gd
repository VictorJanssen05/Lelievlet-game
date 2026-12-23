class_name VastHulp
extends RefCounted
## Lig je klem tegen een steiger, een paal of een andere boot en kom je niet weg, dan zegt dit hoe je loskomt.

const NA := 5.0            # s stil tegen iets aan
const STIL := 0.25         # m/s
const RUST := 40.0         # s tot de tip nog een keer mag

var _t := 0.0
var _rust := 0.0


func update(dt: float, m: Node) -> void:
	_rust = maxf(0.0, _rust - dt)
	var ph: BoatPhysics = m.phys
	var los: bool = m.walker == null or m.walker.moor == null
	var race: bool = m.net != null and m.net.soort == "race"      # daar mag je niet wrikken
	var parkoers: bool = m.course_mode != null and m.course_mode.is_active()      # aanleggen kan daar de opdracht zijn
	if not (m.in_vlet() and los and not race and not parkoers and ph.afduw_t > 0.0 and Vector2(ph.u, ph.v).length() < STIL):
		_t = 0.0
		return
	_t += dt
	if _t < NA or _rust > 0.0:
		return
	_t = 0.0
	_rust = RUST
	m.hud.flash_tip(tip(bool(m.input_state.get("wrikstand", false))), 7.0)


static func tip(gestreken: bool) -> String:
	return "Lig je vast? " + ("Houd S ingedrukt om af te duwen." if gestreken else "Strijk de zeilen (7 en 8) en houd S ingedrukt om af te duwen.")
