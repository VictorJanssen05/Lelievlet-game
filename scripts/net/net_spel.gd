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


static func boot_opties(plek: int) -> Dictionary:
	var k := KLEUREN[plek % KLEUREN.size()]
	return {"sail_col": k, "bak_kleur": k}


## Opties voor je eigen boot: de kleur die de anderen ook zien.
static func eigen_opties(c: NetClient) -> Dictionary:
	return boot_opties(int(c.spelers.get(c.mijn_id, {}).get("plek", 0)))


func setup(m: Node, c: NetClient) -> void:
	main = m
	net = c
	NetWereld.zet_wind(main.env, main.lake, int(net.wind["stand"]), float(net.wind["van"]))
	_wind_naar_spel()
	net.spelers_anders.connect(_vloot_bijwerken)
	net.wind_anders.connect(_wind_naar_spel)
	net.mislukt.connect(_weg)
	_bouw_lijst()
	_vloot_bijwerken()
	main.hud.minimap.overlay_cb = _teken_kaart
	main.hud.zonder_parkoersen()


func _exit_tree() -> void:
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
		main.hud.flash_tip("Alleen wie het spel openzette kan de wind veranderen")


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
	_tip = Label.new()
	_tip.add_theme_font_size_override("font_size", 22)
	_tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_tip.add_theme_constant_override("outline_size", 6)
	_tip.set_anchors_preset(Control.PRESET_CENTER)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	laag.add_child(_tip)


func _ververs_lijst() -> void:
	var t := ""
	for id: int in net.spelers:
		var s: Dictionary = net.spelers[id]
		t += "[color=%s]■[/color] %s%s   " % [Color.html(KLEUREN[int(s["plek"]) % KLEUREN.size()]).lightened(0.35).to_html(false),
			str(s["naam"]).replace("[", "[lb]"), " (jij)" if id == net.mijn_id else ""]
	if net.beheerder:
		var a := NetProtocol.eigen_adressen()
		var ts := NetProtocol.tailscale_adres()
		var poort := ":" + net.adres.get_slice(":", 1) if ":" in net.adres else ""
		if not a.is_empty():
			t += "\n[color=#9aa3b8]Anderen kiezen Samen zeilen. Niet te vinden? Adres: %s[/color]" % (a[0] + poort)
		if ts != "":
			t += "\n[color=#9aa3b8]Via Tailscale: %s[/color]" % (ts + poort)
	_lijst.text = t.strip_edges()


func _vloot_bijwerken() -> void:
	_ververs_lijst()
	for id: int in vloot.keys():
		if not net.spelers.has(id) or id == net.mijn_id:
			vloot[id]["groep"].queue_free()
			vloot.erase(id)
	for id: int in net.spelers:
		if id == net.mijn_id or vloot.has(id):
			continue
		var s: Dictionary = net.spelers[id]
		var opts := {"logo": true, "crew": true, "low_detail": true, "helm_look": Sailor.clean_look(s.get("look", {})), "crew_seed": id}
		opts.merge(boot_opties(int(s["plek"])))
		var b: Dictionary = main.boat_builder.build_lelievlet(opts)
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
		add_child(l)
		b["group"].tree_exiting.connect(l.queue_free)
		vloot[id] = {"groep": b["group"], "parts": b["parts"], "st": {}, "label": l, "plek": int(s["plek"])}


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
		var dy := env.water_height(s["x"], s["z"], env.sim_time) - env.water_height(s["x"], s["z"], net.kijk_tik * NetProtocol.TIK)
		g.transform = Transform3D(basis_b, Vector3(s["x"], float(s["y"]) + dy, s["z"]))
		var wind := env.wind_vec_at(s["x"], s["z"], env.sim_time) * env.wind_speed
		var vooruit := Vector2(cos(s["yaw"]), -sin(s["yaw"]))
		var rechts := Vector2(sin(s["yaw"]), cos(s["yaw"]))
		var st: Dictionary = v["st"]
		st.merge({"boom": s["boom"], "jib": s["jib"], "rudder": s["rudder"], "board": s["board"], "sail_force": s["kracht"],
			"side": s["side"], "jside": s["jside"], "flap": s["flap"], "heel": -float(s["phi"]),
			"fa": wind.dot(vooruit) - float(s["u"]), "fr": wind.dot(rechts) + float(s["v"])}, true)
		var ver := g.position.distance_to(cam)
		main.boat_builder.pose_boat(v["parts"], st, _t + id % 7, ver < ZEIL_BEWEEGT)
		v["parts"]["main"]["node"].visible = float(s["main_hoist"]) > 0.3
		v["parts"]["jib"]["node"].visible = float(s["jib_hoist"]) > 0.3
		v["label"].visible = ver < NAMEN_TOT
		v["label"].position = g.transform * Vector3(0.6, 7.0, 0.0)
	var stil := net.stilte()
	_tip.text = "" if net.gestart and stil < 2.0 else ("Wachten op de server..." if net.gestart else "Het spel wordt klaargezet...")


func _teken_kaart(doek: CanvasItem, midden: float, schaal: float) -> void:
	for id: int in vloot:
		var s := net.kijk(id)
		if not s.is_empty():
			var p := Vector2(midden + float(s["x"]) * schaal, midden + float(s["z"]) * schaal)
			doek.draw_circle(p, 5.0, Color.WHITE)
			doek.draw_circle(p, 3.8, Color.html(KLEUREN[int(vloot[id]["plek"]) % KLEUREN.size()]).lightened(0.15))
