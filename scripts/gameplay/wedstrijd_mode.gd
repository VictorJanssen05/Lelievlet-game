class_name WedstrijdMode
extends Node
## Wedstrijd in je eentje tegen computerboten (WP-7.2 en WP-7.3): baan leggen, aftellen, starten, boeien ronden, stand
## en uitslag. Elke boot, ook de jouwe, heeft een eigen CourseRunner met dezelfde regels. De computerboten zijn de
## AISkippers die anders over de plas rondvaren: echte fysica, geen vooraf bedachte snelheid.

const MARK_R := 7.0              # m, zo dicht vaart een computerboot langs zijn punten
const RUIMTE := 9.0              # m tussen een computerboot en de boei die hij rondt
const WACHT_ACHTER := 30.0       # m achter de lijn, daar varen ze heen en weer tot de start
const NAAR_LIJN := 1.3           # m/s, waarmee ze schatten wanneer ze naar de lijn moeten
const AAN_DE_WIND := deg_to_rad(57.0)  # wat ze aan de wind echt over de grond halen, met verlijeren
const KLEUREN := ["rood", "blauw", "oranje", "wit"]      # zeilen, zie WorldBuilder._build_ai_and_swans

var main: Node
var baan := {}
var runner: CourseRunner
var tegen: Array = []            # [{naam, ai, sk, runner, poort, tijd, thuis, lat}]
var regels: Vaarregels
var props: CourseProps
var klaar := false               # jij bent binnen
var _gestart := false
var _straf_regels := 0
var _bord: Label
var _uitslag: DebriefWedstrijd
var _t := 0.0


## Geeft false als er bij deze wind geen baan past.
func setup(m: Node, id: String, aantal: int, vaarregels: Vaarregels) -> bool:
	main = m
	regels = vaarregels
	var ruw := WedstrijdBaan.maak(id, main.lake, main.env.wind_base_from)
	if ruw.is_empty():
		return false
	ruw["name"] = str(main.game_state.selection_info.get("naam", id))
	baan = CourseLoader.parse(ruw, main.lake)
	if not baan["valid"]:
		push_warning("Wedstrijdbaan %s: %s" % [id, baan["errors"]])
		return false
	main.env.gust_enabled = false      # overal dezelfde wind, zoals bij de parkoersen en Samen zeilen
	main.env.wind_from = main.env.wind_base_from
	props = CourseProps.new()
	props.name = "WedstrijdBaan"
	main.add_child(props)
	props.build(baan)
	for i in mini(aantal, main.world_builder.ai_boats.size()):
		var sk: AISkipper = main.world_builder.ai_boats[i]["sk"]
		tegen.append({"naam": "Zeil " + str(KLEUREN[i % KLEUREN.size()]), "ai": main.world_builder.ai_boats[i], "sk": sk, "thuis": sk.marks.duplicate(), "lat": [-12.0, 12.0, -4.0, 4.0][i % 4], "achter": [18.0, 23.0, 28.0, 20.0][i % 4]})
	regels.streng = true
	regels.beoordeeld.connect(_op_oordeel)
	regels.rustig.assign(_boeien())
	main.hud.minimap.overlay_cb = _teken_kaart
	main.course_mode.course_started.connect(func(_c: Dictionary) -> void: stop())
	_bouw_bord()
	leg_klaar()
	return true


func _boeien() -> Array:
	var uit := []
	for g: Dictionary in baan["gates"]:
		uit.append_array([g["center"]] if g["type"] == "mark" else [g["center"], g["left"], g["right"]])
	return uit


## Iedereen achter de startlijn en opnieuw aftellen.
func leg_klaar() -> void:
	_gestart = false
	klaar = false
	_straf_regels = 0
	_uitslag.visible = false
	runner = CourseRunner.new(baan)
	runner.event.connect(_op_gebeurtenis)
	regels.scheids.reset()
	var s := startplek(0)
	main.phys.reset_state(s["x"], s["z"], s["koers"])
	if main.phys4 != null:
		main.phys4.reset_state(s["x"], s["z"], s["koers"])
	main.water_sys.clear_wake()
	main.cam_tgt = main.phys.pos + Vector3(0.0, 1.3, 0.0)
	var f: Vector3 = main.phys.get_forward_xz()
	main.cam_yaw = atan2(-f.z, f.x) + PI
	for i in tegen.size():
		var a: Dictionary = tegen[i]
		var sk: AISkipper = a["sk"]
		a["runner"] = CourseRunner.new(baan)
		a["poort"] = -1
		a["tijd"] = -1.0
		var p := startplek(i + 1)
		sk.phys.reset_state(p["x"], p["z"], p["koers"])
		sk.phys.solver.dt_fixed = sk.solver_dt
		sk.phys.solver.u = 1.0
		sk.rudder = 0.0
		sk.mark_r = MARK_R
		sk.lane = 35.0
		a["ai"]["vel"] = Vector2.ZERO
		_wachtrondje(a)
	props.set_next(0)


## Rij van vier achter de lijn, 9 m uit elkaar, met de wind van opzij.
func startplek(n: int) -> Dictionary:
	var g: Dictionary = baan["gates"][0]
	var op: Vector2 = g["dir"]
	var p: Vector2 = g["center"] - op * (NetRace.ACHTER_LIJN + n / 5 * 12.0) + Vector2(-op.y, op.x) * ([0, 1, -1, 2, -2][n % 5] * 9.0)
	return {"x": p.x, "z": p.y, "koers": main.env.wind_base_from + PI * 0.5}


## Elk beeld, als er niets op een andere kern rekent.
func update(dt: float) -> void:
	var klok: RaceClock = main.mode_banner.clock
	var over := klok.to_start()
	var tijd := klok.race_time()
	if klok.phase == RaceClock.Phase.GESTART and not _gestart:
		_gestart = true
		_startschot()
	if _gestart and not runner.is_done():
		var f: Vector3 = main.phys.get_forward_xz()
		runner.update(Vector2(main.phys.pos.x, main.phys.pos.z), Vector2(f.x, f.z), tijd)
	for a in tegen:
		_stuur(a, over, tijd)
	props.update_props(main.env, main.env.sim_time)
	_t -= dt
	if _t <= 0.0:
		_t = 0.25
		_ververs(tijd)


func _startschot() -> void:
	var g: Dictionary = baan["gates"][0]
	if (Vector2(main.phys.pos.x, main.phys.pos.z) - (g["center"] as Vector2)).dot(g["dir"]) > 0.0:
		main.hud.flash_tip("Te vroeg! Vaar terug achter de startlijn en start opnieuw.", 6.0)
	else:
		main.hud.flash_tip("Start! Vaar over de lijn, dan naar %s." % baan["gates"][1]["label"], 4.0)


# ---------------------------------------------------------------- de computerboten

func _wachtrondje(a: Dictionary) -> void:
	var g: Dictionary = baan["gates"][0]
	var midden: Vector2 = g["center"] - g["dir"] * WACHT_ACHTER
	if _in_de_wind(g["dir"]):
		_route(a, [_aanloop(a, 1.0), _aanloop(a, -1.0)])
		return
	# heen en weer met de wind van opzij, dat kan altijd
	var langs := CourseLoader.compass_to_dir(main.env.wind_base_from + PI * 0.5)
	_route(a, [midden + langs * 22.0, midden - langs * 22.0])


func _route(a: Dictionary, punten: Array) -> void:
	var sk: AISkipper = a["sk"]
	sk.marks.assign(punten)
	sk.mark_i = 0
	sk._from = sk.pos2()
	sk.nieuw_punt = true


func _stuur(a: Dictionary, over: float, tijd: float) -> void:
	var sk: AISkipper = a["sk"]
	var r: CourseRunner = a["runner"]
	if _gestart and not r.is_done():
		r.update(sk.pos2(), BPRReferee.forward(sk.phys.yaw), tijd)
		if r.is_done():
			a["tijd"] = tijd + r.penalty_s if r.state == CourseRunner.State.FINISHED else -1.0
			sk.mark_r = AISkipper.MARK_R
			_route(a, a["thuis"])
			sk.lane = AISkipper.LANE
			return
	if r.is_done():
		return
	if int(a["poort"]) < 0:
		var g: Dictionary = baan["gates"][0]
		var nog := ((g["center"] as Vector2) - sk.pos2()).dot(g["dir"])
		if _in_de_wind(g["dir"]):
			nog = sk.pos2().distance_to(sk.marks[sk.mark_i]) + float(a["achter"]) / cos(AAN_DE_WIND)
		if over > 0.5 + nog / NAAR_LIJN:
			return
		if _in_de_wind(g["dir"]):
			a["poort"] = 0
			_route(a, _over_een_boeg(a, signf((sk.marks[sk.mark_i] - (g["center"] as Vector2)).dot(_rechts(g["dir"])))))
			return
	_schuif_op(sk, r.next_gate())
	if r.next_index != int(a["poort"]):
		a["poort"] = r.next_index
		_route(a, _punten(a, r.next_index) + _punten(a, r.next_index + 1).slice(0, 1))
	elif sk.mark_i >= sk.marks.size() - 1 or sk.marks.size() == 1 or _lijn_gemist(sk, r.next_gate()):
		# alle punten gehad en toch niet door de poort of om de boei: nog een keer, met aanloop
		var g: Dictionary = baan["gates"][r.next_index]
		if g["type"] != "mark" and _in_de_wind(g["dir"]):
			_route(a, _over_een_boeg(a, 1.0 if (sk.pos2() - (g["center"] as Vector2)).dot(_rechts(g["dir"])) >= 0.0 else -1.0))
			return
		var heen := _bezeild(_heen(r.next_index))
		var aanloop: Vector2 = g["center"] - heen * 30.0
		if g["type"] == "mark":
			# recht op zijn punt naast de boei af, zodat hij er niet aan de verkeerde kant langs kruist
			var naast: Vector2 = g["center"] + _rechts(heen) * RUIMTE
			_route(a, [naast - heen * 32.0, naast] + _punten(a, r.next_index).slice(1) + _punten(a, r.next_index + 1).slice(0, 1))
			return
		_route(a, [aanloop] + _punten(a, r.next_index) + _punten(a, r.next_index + 1).slice(0, 1))


## Een lijn die in de wind ligt: begin schuin erachter (kant +1 = rechts), dan haalt hij hem over een boeg.
func _aanloop(a: Dictionary, kant: float) -> Vector2:
	var g: Dictionary = baan["gates"][(a["runner"] as CourseRunner).next_index]
	return g["center"] - g["dir"] * float(a["achter"]) + _rechts(g["dir"]) * kant * float(a["achter"]) * tan(AAN_DE_WIND)


func _over_een_boeg(a: Dictionary, kant: float) -> Array:
	var i: int = (a["runner"] as CourseRunner).next_index
	var g: Dictionary = baan["gates"][i]
	var over: float = 4.0 + MARK_R
	return [_aanloop(a, kant), g["center"] + (g["dir"] - _rechts(g["dir"]) * kant * tan(AAN_DE_WIND)) * over] + _punten(a, i + 1).slice(0, 1)


## De richting zelf, of de dichtstbijzijnde koers aan de wind als hij te hoog ligt om te zeilen.
func _bezeild(d: Vector2) -> Vector2:
	if not _in_de_wind(d):
		return d
	var w: float = main.env.wind_base_from
	var rel := wrapf(CourseLoader.dir_to_compass(d) - w, -PI, PI)
	return CourseLoader.compass_to_dir(w + (AAN_DE_WIND if rel >= 0.0 else -AAN_DE_WIND))


func _in_de_wind(d: Vector2) -> bool:
	return d.dot(CourseLoader.compass_to_dir(main.env.wind_base_from)) > cos(AISkipper.NO_GO)


## Al voorbij de lijn of poort zonder dat het telde (te vroeg, of ernaast) en niet al op weg terug.
func _lijn_gemist(sk: AISkipper, g: Dictionary) -> bool:
	if g["type"] == "mark":
		return false
	var c: Vector2 = g["center"]
	return (sk.pos2() - c).dot(g["dir"]) > 3.0 and (sk.marks[sk.mark_i] - c).dot(g["dir"]) > 0.0


## Bij een boei telt niet of hij precies over zijn punt voer, maar of hij er al omheen is. Anders draait hij rondjes.
func _schuif_op(sk: AISkipper, g: Dictionary) -> void:
	if g.is_empty() or g["type"] != "mark" or sk.mark_i >= sk.marks.size() - 1:
		return
	var c: Vector2 = g["center"]
	var bij := sk.pos2() - c
	var punt := sk.marks[sk.mark_i] - c
	if bij.length() < float(g["radius"]) and punt.length() < RUIMTE * 1.5:
		var verder := -wrapf(bij.angle() - punt.angle(), -PI, PI)      # boei links = tegen de klok in, z wijst naar het zuiden
		if verder > 0.0 and verder < PI * 0.6:
			sk.mark_i += 1


## Waar een computerboot langs moet voor poort of boei i. Boeien liggen links: eerst rechts ernaast, dan erachterlangs.
func _punten(a: Dictionary, i: int) -> Array:
	var poorten: Array = baan["gates"]
	if i >= poorten.size():
		return [(poorten[-1]["center"] as Vector2) + _heen(poorten.size() - 1) * 40.0]
	var g: Dictionary = poorten[i]
	var c: Vector2 = g["center"]
	if g["type"] != "mark":
		var zij: Vector2 = _rechts(g["dir"]) * float(a["lat"])
		return [c + zij + g["dir"] * 4.0 + g["dir"] * MARK_R]
	var uit := [c + _rechts(_heen(i)) * RUIMTE]
	uit.append(c + (_rechts(_heen(i)) + _rechts(_heen(i + 1))).normalized() * RUIMTE * 1.1)
	uit.append(c + _rechts(_heen(i + 1)) * RUIMTE)
	return uit


## Richting waarin je bij poort i aankomt.
func _heen(i: int) -> Vector2:
	var poorten: Array = baan["gates"]
	if i >= poorten.size() or i <= 0:
		return poorten[clampi(i, 0, poorten.size() - 1)]["dir"]
	return ((poorten[i]["center"] as Vector2) - (poorten[i - 1]["center"] as Vector2)).normalized()


static func _rechts(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)


# ---------------------------------------------------------------- jouw race

func _op_gebeurtenis(soort: String, tekst: String) -> void:
	match soort:
		"start":
			main.hud.flash_tip("Goed gestart. Nu naar %s." % baan["gates"][1]["label"], 4.0)
			props.set_next(runner.next_index)
		"finish", "fail":
			klaar = true
			props.set_next(-1)
			_uitslag.toon(stand(), runner, _straf_regels)
		_:
			main.hud.flash_tip(tekst, 4.0)
			props.set_next(runner.next_index)


func _op_oordeel(e: Dictionary) -> void:
	if _gestart and not runner.is_done() and float(e["straf"]) > 0.0:
		runner.penalty_s += float(e["straf"])
		_straf_regels += int(e["straf"])


## Iedereen op volgorde: wie binnen is op tijd (met straf), de rest op hoe ver hij is.
func stand() -> Array:
	var uit := [_regel("Jij", runner, Vector2(main.phys.pos.x, main.phys.pos.z), runner.end_time + runner.penalty_s if runner.state == CourseRunner.State.FINISHED else -1.0)]
	uit[0]["jij"] = true
	for a in tegen:
		uit.append(_regel(a["naam"], a["runner"], (a["sk"] as AISkipper).pos2(), a["tijd"]))
	uit.sort_custom(func(p: Dictionary, q: Dictionary) -> bool:
		if (p["tijd"] >= 0.0) != (q["tijd"] >= 0.0):
			return p["tijd"] >= 0.0
		if p["tijd"] >= 0.0:
			return p["tijd"] < q["tijd"]
		if p["poort"] != q["poort"]:
			return p["poort"] > q["poort"]
		return p["nog"] < q["nog"])
	return uit


func _regel(naam: String, r: CourseRunner, p: Vector2, tijd: float) -> Dictionary:
	var g := r.next_gate()
	return {"naam": naam, "tijd": tijd, "poort": r.next_index, "nog": p.distance_to(g["center"]) if not g.is_empty() else 0.0, "jij": false}


func _bouw_bord() -> void:
	var laag := CanvasLayer.new()
	laag.layer = 5
	add_child(laag)
	var vak := CourseUiStyle.glass_panel()
	vak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vak.anchor_top = 0.5
	vak.anchor_bottom = 0.5
	vak.offset_left = 12.0
	vak.grow_vertical = Control.GROW_DIRECTION_BOTH
	laag.add_child(vak)
	_bord = CourseUiStyle.label("", 15)
	vak.add_child(_bord)
	_uitslag = DebriefWedstrijd.new()
	add_child(_uitslag)
	_uitslag.opnieuw.connect(main.terug_naar_start)
	_uitslag.verder.connect(stop)


func _ververs(tijd: float) -> void:
	var t := ""
	if not _gestart:
		t = "Blijf achter de startlijn\ntot de toeter.\n\n"
	elif not runner.is_done():
		var g := runner.next_gate()
		t = "Nu: %s\n%d m%s\n\n" % [g["label"], int(Vector2(main.phys.pos.x, main.phys.pos.z).distance_to(g["center"])),
			", houd hem links van je" if g["type"] == "mark" else ""]
	var st := stand()
	for i in st.size():
		t += "%d. %s%s\n" % [i + 1, st[i]["naam"], "  " + Scoring.format_time(st[i]["tijd"]) if st[i]["tijd"] >= 0.0 else ""]
	if runner.penalty_s > 0.0:
		t += "\nJouw straf: +%d s" % int(runner.penalty_s)
	_bord.text = t.strip_edges()
	if _uitslag.visible:
		_uitslag.toon(st, runner, _straf_regels)


func _teken_kaart(doek: CanvasItem, midden: float, schaal: float) -> void:
	props.draw_minimap(doek, midden, schaal)
	for i in tegen.size():
		var p: Vector2 = (tegen[i]["sk"] as AISkipper).pos2() * schaal + Vector2(midden, midden)
		doek.draw_circle(p, 5.0, Color.WHITE)
		doek.draw_circle(p, 3.8, Color(["#7d1f24", "#1b468c", "#c87a14", "#ede2cc"][i % 4]))


## Klaar met racen: vrij verder zeilen. De computerboten gaan hun eigen gang.
func stop() -> void:
	if main.wedstrijd != self:
		return
	main.wedstrijd = null
	main.env.gust_enabled = not main.course_mode.is_active()
	for a in tegen:
		(a["sk"] as AISkipper).mark_r = AISkipper.MARK_R
		(a["sk"] as AISkipper).lane = AISkipper.LANE
		_route(a, a["thuis"])
	regels.streng = false
	regels.rustig.clear()
	props.queue_free()
	main.mode_banner.queue_free()
	main.mode_banner = null
	var cm: CourseMode = main.course_mode
	main.hud.minimap.overlay_cb = func(doek: CanvasItem, o: float, s: float) -> void:
		if cm.is_active():
			cm.props.draw_minimap(doek, o, s)
	queue_free()
