class_name WsaMode
extends Node
## Een WSA-les varen in het echte spel: zoekt open water, legt boeien en steiger neer, laat de hulp meesturen en zet uitleg,
## opdracht en uitslag in beeld. De les zelf zit in LesLoop. main.gd roept voor() en na() aan rond de toetsen van de boot.

const WAAROM := 8.0          # s dat de tip na een mislukte poging blijft staan
const RUIMTE := 100.0        # m open water rond het midden van het veld

var main: Node
var les: Dictionary
var veld: Oefenveld
var loop: LesLoop
var kaarten: LesKaarten
var balk: LesBalk
var props: CourseProps
var coach := LesCoach.new()
var voordoen := false        # de robot vaart
var _robot: LesRobot
var _sim_was := 0.0
var _waarom := ""            # na een mislukte poging: wat je nu anders doet
var _waarom_t := 0.0
var _klaar_t := -1.0         # even wachten met de uitslag


func setup(m: Node, id: String) -> bool:
	main = m
	les = Leerlijn.les(id)
	if les.is_empty() or not les.has("opdrachten"):
		return false
	# alleen op het water: geen andere boten die door de les heen varen
	for a: Dictionary in main.world_builder.ai_boats:
		(a["b"]["group"] as Node3D).visible = false
	main.world_builder.ai_boats.clear()
	props = CourseProps.new()
	props.name = "LesSpullen"
	main.add_child(props)
	balk = LesBalk.new()
	add_child(balk)
	balk.zelf.connect(func() -> void: begin(false))
	kaarten = LesKaarten.new()
	add_child(kaarten)
	kaarten.begin.connect(func() -> void: begin(false))
	kaarten.kijk.connect(func() -> void: begin(true))
	kaarten.opnieuw.connect(func() -> void: begin(false))
	kaarten.volgende.connect(naar_les)
	kaarten.terug.connect(naar_lessen)
	main.hud.minimap.overlay_cb = _teken_kaart
	main.phys.impact.connect(func(v: float, _s: String, _w: Vector2) -> void: loop.stoot(v))
	main.hud.zet_les(true)
	_zet_les(les)
	return true


func _zet_les(l: Dictionary) -> void:
	les = l
	voordoen = false
	_klaar_t = -1.0
	var env: EnvState = main.env
	env.wind_speed = float(les["wind"])
	env.wind_from = env.wind_base_from
	env.gust_enabled = bool(les.get("vlagen", false))
	env.reset_rng(7)
	env.rebuild_waves()
	main.water_sys.sync_wave_uniforms()
	main.wind_level = main.WIND_LEVELS.find(env.wind_speed)
	if veld == null or not is_equal_approx(veld.wind_van, env.wind_base_from):
		veld = Oefenveld.zoek(main.lake, env.wind_base_from, RUIMTE)
	_leg_klaar()
	kaarten.uitleg(les)


func _leg_klaar() -> void:
	_robot = LesRobot.new() if voordoen else null
	loop = LesLoop.new(les, veld)
	loop.gebeurd.connect(_op_gebeurd)
	main.phys.obstacles = loop.obstakels()
	loop.begin(main.phys, main.env, main.input_state)
	_na_neerleggen()
	_toon_opdracht()


func _na_neerleggen() -> void:
	coach.reset()
	_sim_was = main.env.sim_time
	main.water_sys.clear_wake()
	main.cam_tgt = main.phys.pos + Vector3(0.0, 1.3, 0.0)
	var f: Vector3 = main.phys.get_forward_xz()
	main.cam_yaw = atan2(-f.z, f.x) + PI


## Varen, of eerst laten voordoen.
func begin(robot: bool) -> void:
	voordoen = robot
	_waarom_t = 0.0
	_klaar_t = -1.0
	kaarten.dicht()
	_leg_klaar()


## Staat de boot stil omdat er iets te lezen is?
func stil() -> bool:
	return kaarten.is_open()


## R of "Opdracht opnieuw": terug naar het begin van deze opdracht.
func opnieuw() -> void:
	if kaarten.is_open() or loop.af:
		return
	loop.opnieuw(main.phys, main.env, main.input_state)
	_na_neerleggen()
	_toon_opdracht()
	var w := loop.opdracht().oorzaak
	if not w.is_empty():
		_waarom = "Nu beter: " + str(w["beter"])
		_waarom_t = WAAROM


## Voor de toetsen: de speler krijgt zijn eigen schoten terug.
func voor() -> void:
	if not stil():
		loop.hulp.voor(main.input_state)


## Na de toetsen, en voordat de volgende stappen gerekend worden.
func na(dt: float) -> void:
	var inp: Dictionary = main.input_state
	props.update_props(main.env, main.beeld_t)
	if stil():
		return
	var verstreken: float = main.env.sim_time - _sim_was
	_sim_was = main.env.sim_time
	if verstreken > 0.0:
		loop.stap(main.phys, main.env, inp, verstreken)
	if loop.opdracht().mislukt:
		opnieuw()
		return
	var kr := roer(inp)
	if voordoen:
		loop.stand.lees(main.phys, main.env, veld, inp)
		kr = _robot.stuur(inp, loop.opdracht(), loop.stand, main.phys, dt)
		inp["player"] = kr
		inp["rudder"] = kr
		inp["free_helm"] = false
	loop.hulp.na(inp, kr, loop.stand, main.phys, dt, loop.tot_steiger(), loop.stil_mag())
	_ververs(dt)
	if _klaar_t >= 0.0:
		_klaar_t -= dt
		if _klaar_t < 0.0:
			_uitslag()


## Wat de speler zelf stuurt, -1..1.
static func roer(inp: Dictionary) -> float:
	if bool(inp["touch_rudder"]):
		return float(inp["touch_rudder_val"])
	return clampf(float(Toetsen.ingedrukt("roer_sb")) - float(Toetsen.ingedrukt("roer_bb")) + Pad.stuur, -1.0, 1.0)


func _ververs(dt: float) -> void:
	var o := loop.opdracht()
	var zin := coach.stap(o, loop.stand, loop.hulp, loop.tot_steiger(), int(les["tips"]), dt)
	if voordoen:
		zin = "Kijk goed hoe het gaat. Straks mag jij."
	elif _waarom_t > 0.0:
		_waarom_t -= dt
		zin = _waarom
	var naar := pijl(main, veld.naar_wereld(o.doel())) if o.heeft_doel() and not loop.af else Vector2(0, -1)
	balk.ververs(o.deel, zin, naar.x, naar.y)


## Pijl naar een plek op het water, gezien vanaf de camera: (hoek, meters).
static func pijl(m: Node, w: Vector2) -> Vector2:
	var d := w - Vector2(m.phys.pos.x, m.phys.pos.z)
	var kijk: Vector3 = -m.camera.global_basis.z
	if m.cam_mode == 3:      # recht van boven: noorden boven
		kijk = Vector3(0, 0, -1)
	return Vector2(wrapf(atan2(d.x, -d.y) - atan2(kijk.x, -kijk.z), -PI, PI), d.length())


func _op_gebeurd(soort: String, tekst: String) -> void:
	match soort:
		"klaar":
			balk.roep("Goed zo!")
			_toon_opdracht()
		"opnieuw":
			balk.roep(tekst)
		"einde":
			balk.roep("Klaar!")
			_klaar_t = 1.6


func _uitslag() -> void:
	if voordoen:      # gezien hoe het moet: nu zelf
		kaarten.uitleg(les)
		kaarten._blader((les["uitleg"] as Array).size() - 1)
		voordoen = false
		return
	var gehaald := loop.geslaagd()
	var nieuw := Leerlijn.bewaar(les, loop.sterren(), gehaald)
	if nieuw:
		kaarten.diploma(les, loop.sterren())
	else:
		kaarten.uitslag(les, loop.sterren(), gehaald, loop.tips(), loop.oorzaak())


# ---------------------------------------------------------------- in beeld

func _toon_opdracht() -> void:
	coach.reset()
	var n := loop.opdrachten.size()
	var kop := str(les["titel"]) if n == 1 else "%s   %d van %d" % [les["titel"], loop.nu + 1, n]
	balk.opdracht(kop, str(loop.opdracht().d["tekst"]), wie_doet_wat(loop.hulp), voordoen)
	_bouw_spullen()


## Linksonder: wat jij doet en wat de computer doet.
static func wie_doet_wat(h: ZeilHulp) -> String:
	var jij: Array[String] = []
	var pc: Array[String] = []
	if is_nan(h.stuur_vast):
		jij.append("sturen  {sturen}")
	else:
		pc.append("sturen")
	match h.zeilen:
		"auto": pc.append("de zeilen")
		"samen": jij.append("zeilen aan / los  {schoot_aan} / {schoot_los}")
		"fok":
			jij.append("grootzeil aan / los  {schoot_aan} / {schoot_los}")
			pc.append("de fok")
		_:
			jij.append("grootzeil aan / los  {schoot_aan} / {schoot_los}")
			jij.append("fok aan / los  {fok_aan} / {fok_los}")
			jij.append("fok over  {fok_over}")
	if h.fok_zelf:
		jij.append("fok bak en terug  {fok_over}")
	if h.wending:
		pc.append("helpen bij de draai")
	if h.koers and is_nan(h.stuur_vast):
		pc.append("rechtdoor varen als je loslaat")
	return "Jij\n   " + "\n   ".join(jij) + ("\nComputer\n   " + "\n   ".join(pc) if not pc.is_empty() else "")


## Boeien, steigers en de drenkeling; het doel van nu krijgt de lichtkolom.
func _bouw_spullen() -> void:
	var poorten: Array = []
	var nu := -1
	for i in loop.opdrachten.size():
		var o := loop.opdrachten[i]
		if not o.heeft_doel() or (o.soort == "drenkeling" and i != loop.nu) or (o.soort == "stop" and i != loop.nu):
			continue
		if i == loop.nu:
			nu = poorten.size()
		poorten.append(poort(veld, o))
	for o in loop.opdrachten:
		if o.d.has("geul"):
			poorten.append_array(_geul(o))
	var s: Dictionary = les["start"]
	props.build({"start": {"pos": veld.naar_wereld(Vector2(s["op"][0], s["op"][1]))}, "gates": poorten, "obstacles": loop.obstakels()})
	props.set_next(nu)


## Een doel als onderdeel van CourseProps.
static func poort(veld: Oefenveld, o: LesOpdracht) -> Dictionary:
	var w := veld.naar_wereld(o.doel())
	if o.soort == "aanleg":
		var kant := 1.0 if o.d["wal"] == "hoger" else -1.0
		return {"type": "dock", "center": w, "left": w - veld.rechts * 5.0, "right": w + veld.rechts * 5.0, "dir": veld.rechts, "normal": -veld.op * kant,
			"depth": 5.0, "length": 10.0, "side": "port", "wal": "hoger", "label": "Steiger", "tekst": "Steiger"}
	return {"type": "mob" if o.soort == "drenkeling" else "mark", "center": w, "dir": veld.op, "rounding": "port", "label": "Boei",
		"tekst": "Man over boord" if o.soort == "drenkeling" else "Hier"}


## Rode en groene boeien langs de vaargeul. Tegen de wind in: rood links.
func _geul(o: LesOpdracht) -> Array:
	var uit := []
	var x := float(o.d.get("geul_x", 0.0))
	for y in range(-70, 56, 25):
		var m := veld.naar_wereld(Vector2(x, y))
		uit.append({"type": "gate", "center": m, "left": m - veld.rechts * float(o.d["geul"]), "right": m + veld.rechts * float(o.d["geul"]), "dir": veld.op, "label": ""})
	return uit


func _teken_kaart(canvas: CanvasItem, nul: float, schaal: float) -> void:
	var o := loop.opdracht()
	if o.heeft_doel():
		var w := veld.naar_wereld(o.doel())
		canvas.draw_circle(Vector2(nul + w.x * schaal, nul + w.y * schaal), 4.0, MenuStijl.GEEL)


# ---------------------------------------------------------------- verder

func menu_regels() -> Array:
	return [["Opdracht opnieuw", opnieuw], ["Uitleg", func() -> void: kaarten.uitleg(les)], ["Andere les", naar_lessen]]


## Meteen door naar een andere les, zonder opnieuw te laden als er gevaren wordt.
func naar_les(l: Dictionary) -> void:
	if l.has("opdrachten"):
		_zet_les(l)
	else:      # alleen uitleg en vragen
		les = l
		kaarten.uitleg(l)


func naar_lessen() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.naar_lessen(int(les["niveau"]))
