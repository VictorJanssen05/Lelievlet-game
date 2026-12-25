class_name Vaarregels
extends CanvasLayer
## Voorrang op het water (WP-5.2 in het spel): BPRReferee kijkt mee als je bij een computerboot in de buurt komt. Je ziet
## wie moet wijken en waarom, en daarna of het goed ging. De computerboten houden zich er ook aan, en je vaart niet meer
## door ze heen. Werkt bij vrij zeilen en in een wedstrijd; daar kost een overtreding tijd (signaal `beoordeeld`).

signal beoordeeld(gebeurtenis: Dictionary)      # {soort, regel, tekst, straf, met} uit BPRReferee

const ELKE := 0.1                # s tussen twee keer kijken
const VER := 80.0                # m, verder weg doet een boot niet mee
const AI_AFSTAND := 7.0          # m, een computerboot wijkt als hij dichterbij zou komen
const AI_TIJD := 12.0            # s vooruit
const BLIJFT := 6.0              # s een oordeel in beeld
const NABOTSEN := 10.0           # s waarin nog een tik van dezelfde boot bij dezelfde aanvaring hoort
const ORANJE := Color("#ffc27a")
const GROEN := Color("#7dffb0")
const ROOD := Color("#ff8a7a")

var main: Node
var scheids := BPRReferee.new()
## Wedstrijd: overtredingen tellen, ook als de hulp uitstaat.
var streng := false
## Vlak bij deze punten (boeien, startlijn) gelden de wedstrijdregels en niet het BPR: daar telt alleen een aanvaring.
var rustig: Array[Vector2] = []
const RUSTIG_R := 25.0
var _t := 0.0
var _oordeel := 0.0
var _tik := {}                   # naam van de boot -> sim_time van de laatste aanvaring
var _kaart: PanelContainer
var _tekst: Label


func setup(m: Node) -> void:
	main = m


func _ready() -> void:
	layer = 5
	_kaart = CourseUiStyle.glass_panel()
	_kaart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kaart.anchor_left = 0.5
	_kaart.anchor_right = 0.5
	_kaart.anchor_top = 1.0
	_kaart.anchor_bottom = 1.0
	_kaart.offset_left = -270.0
	_kaart.offset_right = 270.0
	_kaart.offset_bottom = -212.0      # boven het kompas
	_kaart.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_kaart)
	_tekst = CourseUiStyle.label("", 15)
	_tekst.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_kaart.add_child(_tekst)
	_kaart.visible = false


## Elk beeld, als er niets op een andere kern rekent (main._process, na Rekendraad.wacht).
func update(dt: float) -> void:
	if main.course_mode != null and main.course_mode.is_active():      # een parkoers heeft zijn eigen obstakels
		_stil()
		return
	var boten := _computerboten()
	_obstakels(boten)
	_oordeel -= dt
	_t -= dt
	if _t > 0.0:
		return
	_t = ELKE
	var ik := _speler()
	_laat_wijken(boten, ik)
	var wind: Vector2 = main.env.wind_vec()
	scheids.learn_mode = bool(Voorkeuren.wil("vaarregels"))
	if ik.is_empty() or not (streng or scheids.learn_mode):
		scheids.reset()
		_kaart.visible = false
		return
	var geraakt := []
	for b in boten:
		if _romp_afstand(ik, b) < 1.9:
			geraakt.append(b["name"])
	var uit := scheids.update(ik, boten, wind, geraakt)
	for e: Dictionary in uit["events"]:
		if e["soort"] != "aanvaring" and rustig.any(func(p: Vector2) -> bool: return p.distance_to(ik["pos"]) < RUSTIG_R):
			continue
		if e["soort"] == "aanvaring":
			var vorige: float = _tik.get(e["met"], -INF)
			_tik[e["met"]] = main.env.sim_time
			if main.env.sim_time - vorige < NABOTSEN:
				continue
		if not streng:
			e["straf"] = 0.0
		_toon(str(e["tekst"]) + (" +%d s straf." % int(e["straf"]) if e["straf"] > 0.0 else ""), GROEN if e["soort"] == "goed" else ROOD)
		_oordeel = BLIJFT
		beoordeeld.emit(e)
	if _oordeel > 0.0:
		return
	var hint: Dictionary = uit["hint"]
	if hint.is_empty():
		_kaart.visible = false
	else:
		_toon(str(hint["tekst"]), ORANJE if hint["kleur"] == "oranje" else GROEN)


func _toon(t: String, kleur: Color) -> void:
	_tekst.text = t
	_tekst.add_theme_color_override("font_color", kleur)
	_kaart.visible = true


func _stil() -> void:
	_kaart.visible = false
	scheids.reset()
	for a: Dictionary in main.world_builder.ai_boats:
		(a["sk"] as AISkipper).wijk_koers = NAN


## De snelle motorboot die je vaart (RIB, Baldur, Whaly of Animal), of null.
func _motorboot() -> RibPhysics:
	for m: BaldurMode in main.motorboten:
		if m.driving:
			return m.ship
	return main.tender.rib if main.tender != null and main.tender.driving else null


## Jouw vaartuig: de vlet (zeil, of spierkracht met gestreken zeilen), de RIB of een motorboot. Leeg: te voet, of op een groter schip.
func _speler() -> Dictionary:
	var r := _motorboot()
	if r != null:
		var v := BPRReferee.make_vessel("ik", Vector2(r.pos.x, r.pos.z), atan2(-r.forward().z, r.forward().x), 0.0, "motor", 4.0)
		v["vel"] = Vector2(r.vel.x, r.vel.z)
		return v
	if not main.in_vlet() or (main.walker != null and main.walker.moor != null):
		return {}
	var p: BoatPhysics = main.phys
	var zeilt := float(main.input_state["main_hoist"]) > 0.5 or float(main.input_state["jib_hoist"]) > 0.5
	var ik := BPRReferee.make_vessel("ik", Vector2(p.pos.x, p.pos.z), p.yaw, 0.0, "zeil" if zeilt else "spier")
	var w := p.get_world_velocity()
	ik["vel"] = Vector2(w.x, w.z)
	return ik


func _computerboten() -> Array:
	var uit := []
	var hier := Vector2(main.phys.pos.x, main.phys.pos.z)
	var r := _motorboot()
	if r != null:
		hier = Vector2(r.pos.x, r.pos.z)
	for i in main.world_builder.ai_boats.size():
		var sk: AISkipper = main.world_builder.ai_boats[i]["sk"]
		var v := BPRReferee.make_vessel("computer %d" % (i + 1), sk.pos2(), sk.phys.yaw, 0.0)
		v["vel"] = sk.velocity()
		v["sk"] = sk
		v["ver"] = sk.pos2().distance_to(hier) > VER
		uit.append(v)
	return uit


## Botsvorm van de boten vlak bij je, voor de fysica van je eigen vlet.
func _obstakels(boten: Array) -> void:
	var uit := []
	var hier := Vector2(main.phys.pos.x, main.phys.pos.z)
	for b: Dictionary in boten:
		if (b["pos"] as Vector2).distance_to(hier) < 15.0:
			var cap := MaasgroepSite.vlet_cap(b["pos"].x, b["pos"].y, PI * 0.5 - float(b["yaw"]))
			cap["v"] = b["vel"]
			cap["id"] = b["name"]
			uit.append(cap)
	main.phys.obstacles = uit


static func _romp_afstand(a: Dictionary, b: Dictionary) -> float:
	var fa := BPRReferee.forward(a["yaw"]) * 1.6
	var fb := BPRReferee.forward(b["yaw"]) * 1.6
	var q := Geometry2D.get_closest_points_between_segments(a["pos"] - fa, a["pos"] + fa, b["pos"] - fb, b["pos"] + fb)
	return q[0].distance_to(q[1])


## Computerboten wijken als het moet. Ze gaan achterlangs, of draaien weg als ze naast elkaar varen.
func _laat_wijken(boten: Array, ik: Dictionary) -> void:
	var wind: Vector2 = main.env.wind_vec()
	for a: Dictionary in boten:
		var sk: AISkipper = a["sk"]
		sk.wijk_koers = NAN
		var eerst := AI_TIJD
		for b: Dictionary in boten + ([ik] if not ik.is_empty() else []):
			if b["name"] == a["name"]:
				continue
			var c := BPRReferee.cpa(a, b)
			if not c["approaching"] or c["d"] > AI_AFSTAND or c["t"] > eerst:
				continue
			# wie voorrang heeft houdt koers, tot het echt misgaat
			if BPRReferee.decide(a, b, wind)["wijkt"] == "b" and float(c["now"]) > 9.0:
				continue
			eerst = c["t"]
			sk.wijk_koers = wijk_koers(a, b)


static func wijk_koers(a: Dictionary, b: Dictionary) -> float:
	var va := BPRReferee.forward(a["yaw"])
	var vb := BPRReferee.forward(b["yaw"])
	var naar: Vector2 = b["pos"] - a["pos"]
	if va.dot(vb) > 0.7:      # ongeveer dezelfde kant op: van de ander af
		return CourseLoader.dir_to_compass(va.rotated(-signf(va.cross(naar)) * deg_to_rad(25.0)))
	return CourseLoader.dir_to_compass(naar - vb * 11.0)
