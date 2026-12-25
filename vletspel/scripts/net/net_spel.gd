class_name NetSpel
extends Node3D
## Samen zeilen in beeld (WP-8.1): de boten van de anderen, hun namen, de spelerslijst en de minikaart.
## main.gd roept werk_bij/voor_stap/na_stap van NetClient aan rond zijn gewone rekenstap.

const NAMEN_TOT := 350.0        # m
const ZEIL_BEWEEGT := 70.0      # m, verder weg is het te klein om te zien

## Kleur per plek: zeilen, ringen op mast en giek, en het stipje in de lijst en op de kaart.
const KLEUREN: Array[String] = ["#7d1f24", "#1b468c", "#c87a14", "#2f7a3d", "#6b3a8c", "#1f8a8a", "#b8456f", "#8a8f2a"]

var main: Node
var net: NetClient
var vloot := {}                 # id -> {groep, parts, st, label, plek}
var _lijst: RichTextLabel
var _tip: Label
var _t := 0.0
var _ribs := {}                 # id -> {node, model, zeiler, label}
var _wie_waar := []
var passen: NetPassen           # de persoonlijke vletten: naam, nummer, kleur en schade
var voet: NetVoet               # te voet: jij naar de anderen, en de anderen in beeld
## Race (soort "race"): boeien en startlijn, en een bordje met aftellen, volgend doel en uitslag.
var _props: CourseProps = null
var _baan_ruw := {}
var _baan := {}
var _race_bord: RichTextLabel = null
var _laatste_tel := -1


static func boot_opties(plek: int) -> Dictionary:
	var k := KLEUREN[plek % KLEUREN.size()]
	return {"sail_col": k, "bak_kleur": k}


## Hoe de boot van deze speler eruitziet: beslag en nummer van zijn boot, zeilen in zijn eigen kleur.
func _opties_van(id: int) -> Dictionary:
	var uit := boot_opties(int(net.spelers[id]["plek"]))
	if net.boot_van(id) >= 0:
		uit.merge(Vloot.opties(net.boot_van(id)), true)
	return uit


## Opties voor je eigen boot: de kleur die de anderen ook zien.
static func eigen_opties(c: NetClient) -> Dictionary:
	if Vloot.bij_zeilschool():      # daar heeft elke boot al een eigen kleur en zijn alle zeilen wit
		return {}
	return boot_opties(int(c.spelers.get(c.mijn_id, {}).get("plek", 0)))


func setup(m: Node, c: NetClient) -> void:
	main = m
	net = c
	main.env.gust_enabled = net.soort != "race"   # wedstrijd: vaste wind, gelijk aan de server
	NetWereld.zet_wind(main.env, main.lake, int(net.wind["stand"]), float(net.wind["van"]))
	_wind_naar_spel()
	net.spelers_anders.connect(_vloot_bijwerken)
	net.wind_anders.connect(_wind_naar_spel)
	net.vloot_anders.connect(_vloot_bijwerken)
	voet = NetVoet.new()
	add_child(voet)
	voet.setup(self)
	net.mislukt.connect(_weg)
	passen = NetPassen.new()
	add_child(passen)
	_bouw_lijst()
	_vloot_bijwerken()
	passen.setup(self)
	main.hud.minimap.overlay_cb = _teken_kaart
	if net.soort == "race":
		_props = CourseProps.new()
		_props.name = "RaceBaan"
		main.add_child(_props)
		tree_exiting.connect(_props.queue_free)
		net.race_anders.connect(_race_bijwerken)
		_race_bijwerken()


func _exit_tree() -> void:
	main.env.gust_enabled = true
	Vloot.samen = 0
	Vloot.passen = {}
	net.stop()


func _weg(_reden: String) -> void:
	main.game_state.back_to_menu.call_deferred()


func _wind_naar_spel() -> void:
	main.wind_level = int(net.wind["stand"])
	main.water_sys.sync_wave_uniforms()


func vraag_wind(stand: int, van: float) -> void:
	if net.beheerder:
		net.vraag_wind(clampi(stand, 0, NetWereld.WINDKRACHT.size() - 1), van)
	else:
		main.hud.flash_tip("De wind wordt ingesteld door wie het spel openzette")


func _bouw_lijst() -> void:
	var laag := CanvasLayer.new()
	laag.layer = 4
	add_child(laag)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.18, 0.78)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 64
	laag.add_child(p)
	_lijst = RichTextLabel.new()
	_lijst.bbcode_enabled = true
	_lijst.fit_content = true
	_lijst.autowrap_mode = TextServer.AUTOWRAP_OFF
	_lijst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lijst.add_theme_font_size_override("normal_font_size", 14)
	p.add_child(_lijst)
	_race_bord = RichTextLabel.new()
	_race_bord.bbcode_enabled = true
	_race_bord.fit_content = true
	_race_bord.autowrap_mode = TextServer.AUTOWRAP_OFF
	_race_bord.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_race_bord.add_theme_font_size_override("normal_font_size", 18)
	_race_bord.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_race_bord.add_theme_constant_override("outline_size", 5)
	_race_bord.anchor_left = 0.5
	_race_bord.anchor_right = 0.5
	_race_bord.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_race_bord.offset_top = 130
	_race_bord.visible = false
	laag.add_child(_race_bord)
	_tip = Label.new()
	_tip.add_theme_font_size_override("font_size", 22)
	_tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_tip.add_theme_constant_override("outline_size", 6)
	_tip.set_anchors_preset(Control.PRESET_CENTER)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	laag.add_child(_tip)


## Wie er nog meer zijn. Jezelf niet (Victor, 2026-12-23): vaar je alleen, dan staat er niets in beeld.
func _ververs_lijst() -> void:
	var t := ""
	for id: int in net.spelers:
		if id == net.mijn_id:
			continue
		var s: Dictionary = net.spelers[id]
		t += "[color=%s]■[/color] %s%s   " % [Color.html(KLEUREN[int(s["plek"]) % KLEUREN.size()]).lightened(0.35).to_html(false),
			str(s["naam"]).replace("[", "[lb]"), _waar(id)]
	_lijst.text = t.strip_edges()
	(_lijst.get_parent() as Control).visible = t != ""


## Voor de host, in het boordpaneel: waar anderen je spel vinden. Leeg als je te gast bent.
func adres_tekst() -> String:
	if not net.beheerder:
		return ""
	var t := ""
	var a := NetProtocol.eigen_adressen()
	var ts := NetProtocol.tailscale_adres()
	var poort := ":" + net.adres.get_slice(":", 1) if ":" in net.adres else ""
	if not a.is_empty():
		t = "Anderen kiezen Samen zeilen. Niet te vinden? Adres: %s" % (a[0] + poort)
	if ts != "":
		t += "\nVia Tailscale: %s" % (ts + poort)
	return t.strip_edges()


func _waar(id: int) -> String:
	if int(net.thor_nu().get("stuurman", 0)) == id:
		return " (Thor)"
	if int(net.avontuur_nu().get("stuurman", 0)) == id:
		return " (Avontuur)"
	if net.motorboot_van(id) != "":
		return " (%s)" % Bijboot.naam(net.motorboot_van(id))
	var oef: Dictionary = net.spelers[id].get("oefen", {})
	if not oef.is_empty():
		return " (%s)" % PontonOefening.naam_van(oef["wat"]).to_lower()
	return " (RIB)" if net.in_rib(id) else (" (te voet)" if net.loper_standen.has(id) else "")


func _vloot_bijwerken() -> void:
	_ververs_lijst()
	for id: int in vloot.keys():
		if not net.spelers.has(id) or id == net.mijn_id:
			vloot[id]["groep"].queue_free()
			vloot.erase(id)
		elif net.soort_van(id) != vloot[id]["soort"]:      # van vlet naar schouw of terug: ander model
			vloot[id]["groep"].queue_free()
			vloot.erase(id)
		elif net.boot_van(id) != vloot[id]["boot"]:
			vloot[id]["boot"] = net.boot_van(id)
			_bouwer(id).restyle(vloot[id], _opties_van(id))
			passen.zet(id)
	for id: int in net.spelers:
		if vloot.has(id):
			(vloot[id]["label"] as Label3D).text = str(net.spelers[id]["naam"])      # de beheerder kan een naam veranderen
		if id == net.mijn_id or vloot.has(id):
			continue
		var s: Dictionary = net.spelers[id]
		var opts := {"logo": true, "crew": true, "low_detail": true, "helm_look": Sailor.clean_look(s.get("look", {})), "crew_seed": id}
		opts.merge(_opties_van(id))
		var b: Dictionary = _bouwer(id).build_lelievlet(opts)
		b["group"].visible = false
		add_child(b["group"])
		var l := Label3D.new()
		l.text = str(s["naam"])
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 40
		l.outline_size = 12
		l.pixel_size = 0.0009
		l.fixed_size = true
		l.modulate = Color.html(KLEUREN[int(s["plek"]) % KLEUREN.size()]).lightened(0.6)
		l.visible = false
		l.layers = Sailor.LAYER      # deze laag ziet de spiegelcamera van het water niet
		add_child(l)
		b["group"].tree_exiting.connect(l.queue_free)
		vloot[id] = {"groep": b["group"], "parts": b["parts"], "st": {}, "label": l, "plek": int(s["plek"]),
			"group": b["group"], "soort": net.soort_van(id), "boot": net.boot_van(id)}      # "group": zo heet hij voor BoatBuilder.restyle
		if passen.net != null:
			passen.zet(id)


## Sta je naast de persoonlijke vlet waar een ander mee vaart?
func naast(p: Vector3) -> bool:
	for id: int in vloot:
		if net.passen.has(int(vloot[id]["boot"])) and (vloot[id]["groep"] as Node3D).visible:
			var q := (vloot[id]["groep"] as Node3D).global_transform.affine_inverse() * p
			if absf(q.y) < 2.0 and Vector2(maxf(0.0, absf(q.x) - 2.3), q.z).length() < VlootHaven.BOARD_R:
				return true
	return false


func _bouwer(id: int) -> BoatBuilder:
	return main.haven.bouwers[net.soort_van(id)] if main.haven != null else main.boat_builder


## Use precisely the interpolated transform on screen, not the latest server tick.
func golf_boten() -> Array:
	var result := []
	for id: int in vloot:
		var b: Dictionary = vloot[id]
		var g: Node3D = b["groep"]
		if g.visible and b.has("golf_vel") and id != net.mijn_id:
			result.append({"id": "net%d" % id, "xf": g.global_transform, "vel": b["golf_vel"]})
	for id: int in _ribs:
		var n: Node3D = _ribs[id]["node"]
		if n.visible:
			result.append({"id": "nrib%d" % id, "xf": n.global_transform, "vel": _ribs[id]["vel"], "soort": "rib", "voor": 1.0,
				"sterk": GolfSporen.op_water(_ribs[id]["druk"])})
	return result


## De schroeven van de RIB's van de anderen, voor het schroefwater.
func schroeven() -> Array:
	var uit := []
	for id: int in _ribs:
		var r: Dictionary = _ribs[id]
		if (r["node"] as Node3D).visible and r.has("stand"):
			var s: Dictionary = r["stand"]
			uit.append(SchroefBronnen.buitenboord("nrib%d" % id, "rib", (r["node"] as Node3D).global_transform, RibPhysics.SCHROEF,
				float(s["throttle"]) if s["bemand"] else 0.0, float(s["steer"]) * RibPhysics.STEER_MAX, s["vel"], float(s["vent"])))
	return uit


## Elk beeldje na de rekenstappen.
func toon(dt: float) -> void:
	_t += dt
	var cam: Vector3 = main.camera.global_position
	var env: EnvState = main.env
	for id: int in vloot:
		var v: Dictionary = vloot[id]
		var s := net.kijk(id)
		var g: Node3D = v["groep"]
		g.visible = not s.is_empty()
		v["label"].visible = false
		if s.is_empty():
			continue
		var basis_b := Basis(Vector3.UP, s["yaw"]) * Basis(Vector3.BACK, s["pitch"]) * Basis(Vector3.RIGHT, s["phi"])
		# het water in beeld is iets verder in de tijd dan deze boot: hoogte daarop bijstellen
		var dy: float = main.lake.water_y(env, s["x"], s["z"], env.sim_time) - main.lake.water_y(env, s["x"], s["z"], net.kijk_tik * NetProtocol.TIK)
		g.transform = Transform3D(basis_b, Vector3(s["x"], float(s["y"]) + (0.0 if s["droog"] else dy), s["z"]))
		var wind := env.wind_vec_at(s["x"], s["z"], env.sim_time) * env.wind_speed
		var vooruit := Vector2(cos(s["yaw"]), -sin(s["yaw"]))
		var rechts := Vector2(sin(s["yaw"]), cos(s["yaw"]))
		v["golf_vel"] = vooruit * float(s["u"]) - rechts * float(s["v"])
		var st: Dictionary = v["st"]
		st.merge({"boom": s["boom"], "jib": s["jib"], "rudder": s["rudder"], "board": s["board"], "rif": s["rif"], "stormfok": s["stormfok"], "sail_force": s["kracht"],
			"side": s["side"], "jside": s["jside"], "flap": s["flap"], "jflap": s["jflap"], "jib_f": s["jib_f"], "heel": -float(s["phi"]),
			"fa": wind.dot(vooruit) - float(s["u"]), "fr": wind.dot(rechts) + float(s["v"])}, true)
		var ver := g.position.distance_to(cam)
		var bouwer := _bouwer(id)
		bouwer.update_wrik(v["parts"], s["wrikstand"], -1.0 if float(s["u"]) < -0.1 else 1.0, s["rudder"], dt)
		bouwer.pose_boat(v["parts"], st, _t + id % 7, ver < ZEIL_BEWEEGT)
		v["parts"]["main"]["node"].visible = float(s["main_hoist"]) > 0.3
		v["parts"]["jib"]["node"].visible = float(s["jib_hoist"]) > 0.3
		_bemanning(v, s)
		v["label"].visible = ver < NAMEN_TOT and not bool(s["onbemand"])
		v["label"].position = g.transform * Vector3(0.6, 7.0, 0.0)
	_toon_ribs(dt, cam)
	voet.toon(dt, cam)
	passen.update(dt)
	if _props != null:
		_props.update_props(env, env.sim_time)
		_toon_race()
	var stil := net.stilte()
	_tip.text = "" if net.gestart and stil < 2.0 else ("Wachten op de server..." if net.gestart else "Het spel wordt klaargezet...")


## Wie is er aan boord, en staan mast en roer erop? (In de loods en op de kar over het erf gaan die eraf.)
func _bemanning(v: Dictionary, s: Dictionary) -> void:
	v["droog"] = s["droog"]
	var crew: Array = v["parts"].get("crew", [])
	for i in crew.size():
		if s["droog"] or (i == 0 and s["onbemand"]):
			(crew[i]["node"] as Node3D).visible = false
	if bool(s["kaal"]):
		if not v.has("zicht"):
			v["zicht"] = {}
			for c in (v["groep"] as Node3D).get_children():
				if c is Node3D:
					v["zicht"][c] = (c as Node3D).visible
		VlootHaven.kaal(v["groep"])
	elif v.has("zicht"):
		for c: Node3D in v["zicht"]:
			c.visible = v["zicht"][c]
		v.erase("zicht")


## De RIB's van de anderen, ook als er niemand in zit.
func _toon_ribs(dt: float, cam: Vector3) -> void:
	var waar: Array = net.rib_standen.keys()
	var wie := waar.filter(net.in_rib) + net.loper_standen.keys()
	if wie != _wie_waar:
		_wie_waar = wie
		_ververs_lijst()
	for id: int in _ribs.keys():
		if not net.rib_standen.has(id) or not vloot.has(id):
			_ribs[id]["node"].queue_free()
			_ribs.erase(id)
	for id: int in waar:
		if id == net.mijn_id or not vloot.has(id):
			continue
		if not _ribs.has(id):
			var m := RibBuilder.new()
			var n := m.build()
			add_child(n)
			var z := Sailor.new(Sailor.clean_look(net.spelers[id].get("look", {})))
			z.word_mens()
			n.add_child(z)
			_ribs[id] = {"node": n, "model": m, "zeiler": z, "vel": Vector2.ZERO}
		var s := net.kijk_rib(id)
		var r: Dictionary = _ribs[id]
		var g: Node3D = r["node"]
		var p: Vector3 = s["pos"]
		p.y += main.lake.water_y(main.env, p.x, p.z, main.env.sim_time) - main.lake.water_y(main.env, p.x, p.z, net.kijk_tik * NetProtocol.TIK)
		g.transform = Transform3D(Basis(s["q"] as Quaternion), p)
		r["vel"] = Vector2(s["vel"].x, s["vel"].z)
		r["druk"] = s["druk"]
		r["stand"] = s
		(r["model"] as RibBuilder).pose(float(s["steer"]) * RibPhysics.STEER_MAX, lerpf(-0.05, 0.12, float(s["trim"])), 900.0 + 4800.0 * absf(float(s["throttle"])), dt)
		TenderMode.zet_bestuurder(r["zeiler"], r["model"], float(s["steer"]), _t)
		(r["zeiler"] as Sailor).visible = s["bemand"]
		if not bool(s["bemand"]):
			continue
		var l: Label3D = vloot[id]["label"]
		l.visible = p.distance_to(cam) < NAMEN_TOT
		l.position = p + Vector3(0, 2.6, 0)


# ---------------------------------------------------------------- race

## Ligt iedereen klaar en wacht de race tot de host op Start drukt?
func wacht_op_start() -> bool:
	return net.soort == "race" and int(net.race.get("fase", -1)) == NetRace.Fase.WACHT and bool(net.race.get("zelf_start", false))


func _race_bijwerken() -> void:
	var r: Dictionary = net.race
	var ruw: Variant = r.get("baan", {})
	if ruw is Dictionary and ruw != _baan_ruw:
		_baan_ruw = ruw
		_baan = CourseLoader.parse(ruw, main.lake) if not (ruw as Dictionary).is_empty() else {}
		if _baan.is_empty() or not bool(_baan.get("valid", false)):
			_baan = {}
			_props.clear()
		else:
			_props.build(_baan)
	if not _baan.is_empty():
		_props.set_next(_mijn_doel())


## Volgend doel van onze boot: de startlijn tijdens het aftellen, -1 als we niet meedoen of binnen zijn.
func _mijn_doel() -> int:
	var st: Variant = net.race.get("stand", {}).get(net.mijn_id)
	if not (st is Array) or (st as Array).size() < 2:
		return -1
	if int(st[1]) in [CourseRunner.State.FINISHED, CourseRunner.State.FAILED]:
		return -1
	return int(st[0])


func _toon_race() -> void:
	var r: Dictionary = net.race
	var fase := int(r.get("fase", NetRace.Fase.WACHT))
	var mee: bool = r.get("stand", {}).has(net.mijn_id)
	var t := ""
	match fase:
		NetRace.Fase.WACHT:
			if not wacht_op_start():
				t = "Race: wachten op zeilers..."
			elif net.beheerder:
				t = "[b]Iedereen er? Druk op %s om te starten[/b]\nWind, afstand en aftellen: boordpaneel (%s)" % [Toetsen.naam("instappen"), Toetsen.naam("boordpaneel")]
			else:
				t = "[b]Je ligt klaar in het startvak[/b]\nDe host start de race."
		NetRace.Fase.AFTELLEN:
			var over := ceili(float(int(r.get("start_tik", 0)) - net.tik) * NetProtocol.TIK)
			t = "[b]Start over %d s[/b]" % maxi(0, over) if mee else "Je kijkt deze race toe: de volgende doe je mee."
			if mee:
				t += "\nOver de startlijn ná het startschot, dan loefboei en ontwijkboei\nallebei links van je houden, en terug door dezelfde lijn."
			if over != _laatste_tel and over in [30, 10, 5, 3, 2, 1]:
				main.hud.flash_tip("%d" % over if over <= 5 else "Nog %d seconden tot de start" % over)
			if over <= 0 and _laatste_tel > 0:
				main.hud.flash_tip("Start!")
			_laatste_tel = over
		NetRace.Fase.BEZIG:
			var tijd := maxf(0.0, float(net.tik - int(r.get("start_tik", 0))) * NetProtocol.TIK)
			t = "Racetijd %d:%02d" % [int(tijd) / 60, int(tijd) % 60]
			var doel := _mijn_doel()
			var gates: Array = _baan.get("gates", [])
			if doel >= 0 and doel < gates.size():
				t += "   volgende: [b]%s[/b]" % gates[doel]["label"]
				if doel == 0:
					t += " (nog niet over de lijn)"
			elif mee:
				t += "   [b]binnen![/b]"
			t += _uitslag_tekst(r, 3)
		NetRace.Fase.UITSLAG:
			t = "[b]Uitslag[/b]" + _uitslag_tekst(r, 8) + "\n[color=#9aa3b8]Zo begint de volgende race.[/color]"
	_race_bord.visible = t != ""
	_race_bord.text = "[center]%s[/center]" % t


func _uitslag_tekst(r: Dictionary, max_n: int) -> String:
	var t := ""
	var n := 0
	for u: Variant in r.get("uitslag", []):
		if not (u is Dictionary) or n >= max_n:
			continue
		n += 1
		var tijd := float(u.get("tijd", -1.0))
		var wie := str(u.get("naam", "?")).replace("[", "[lb]")
		if int(u.get("id", 0)) == net.mijn_id:
			wie = "[b]%s (jij)[/b]" % wie
		t += "\n%d. %s   %s" % [n, wie, "%d:%02d" % [int(tijd) / 60, int(tijd) % 60] if tijd >= 0.0 else "niet binnen"]
	return t


func _teken_kaart(doek: CanvasItem, midden: float, schaal: float) -> void:
	if _props != null and not _baan.is_empty():
		_props.draw_minimap(doek, midden, schaal)
	var th := net.kijk_thor()
	if not th.is_empty():
		var pt := Vector2(midden + float(th["x"]) * schaal, midden + float(th["z"]) * schaal)
		doek.draw_rect(Rect2(pt - Vector2(5, 5), Vector2(10, 10)), Color.WHITE)
		doek.draw_rect(Rect2(pt - Vector2(3.8, 3.8), Vector2(7.6, 7.6)), ThorBuilder.ROOD)
	for id: int in vloot:
		var s := net.kijk(id)
		if not s.is_empty():
			var p := Vector2(midden + float(s["x"]) * schaal, midden + float(s["z"]) * schaal)
			doek.draw_circle(p, 5.0, Color.WHITE)
			doek.draw_circle(p, 3.8, Color.html(KLEUREN[int(vloot[id]["plek"]) % KLEUREN.size()]).lightened(0.15))
