class_name ExplainOverlays
extends Node3D
## WP-1.3 — Aanzetbare 3D-uitlegpijlen die live meebewegen op de 6-DOF BoatPhysics:
## ware wind, schijnbare wind, zeilkracht, zwaardkracht, roerkracht en drifthoek (verlijeren).
##
## Gebruik (main.gd): `ExplainOverlays.new()`, `add_child(...)`, `setup(self)`. Daarna leest de node elke
## frame zelf `main.phys` en `main.env` (hij staat ná main in de boom, dus na de physics-stap).
## Losse logica zonder scène: `ExplainOverlays.compute(phys, env)` geeft alle pijlen als Dictionary.
##
## Toetsen: X = uitleg-pijlen aan/uit · F1–F6 = losse pijl aan/uit (ook aanklikbaar in het paneel).
## Kleuren volgen GAMEPLAN.md §3.1: blauw = ware wind, cyaan = schijnbare wind, groen = zeil, oranje = zwaard,
## rood = roer, geel = drift (met witte koerslijn als referentie).

signal changed(active: bool)

const LAYERS: Array[String] = ["ware_wind", "schijnbare_wind", "zeilkracht", "zwaardkracht", "roerkracht", "drift"]
const LAYER_INFO := {
	"ware_wind": {"naam": "Ware wind", "kleur": Color(0.22, 0.45, 1.0), "toets": KEY_F1},
	"schijnbare_wind": {"naam": "Schijnbare wind", "kleur": Color(0.2, 0.95, 1.0), "toets": KEY_F2},
	"zeilkracht": {"naam": "Zeilkracht", "kleur": Color(0.25, 0.9, 0.3), "toets": KEY_F3},
	"zwaardkracht": {"naam": "Zwaardkracht", "kleur": Color(1.0, 0.55, 0.1), "toets": KEY_F4},
	"roerkracht": {"naam": "Roerkracht", "kleur": Color(1.0, 0.2, 0.25), "toets": KEY_F5},
	"drift": {"naam": "Drifthoek", "kleur": Color(1.0, 0.9, 0.2), "toets": KEY_F6},
}
## Pijl-id -> laag. De drift-laag heeft twee pijlen: de vaarrichting (geel) en de koers/boeg (wit).
const ARROW_LAYER := {
	"ware_wind": "ware_wind", "schijnbare_wind": "schijnbare_wind", "zeilkracht": "zeilkracht",
	"zwaardkracht": "zwaardkracht", "roerkracht": "roerkracht", "drift": "drift", "koers": "drift",
}

const M_PER_MS := 0.55     # pijllengte (m) per m/s wind
const M_PER_N := 0.012     # pijllengte (m) per newton kracht
const MAX_LEN := 7.0
const MIN_LEN := 0.15      # kortere pijlen worden verborgen
const ZWAARD_X_OFFSET := 2.85  # VletSim-x (vanaf spiegel) -> boot-lokale x (zelfde als BoatPhysics.clr)

var active: bool = false
var layers_on: Dictionary = {}
var main: Node = null
var last: Dictionary = {}

var _arrows: Dictionary = {}   # id -> {root, shaft, head, label}
var _panel_layer: CanvasLayer
var _checks: Dictionary = {}   # laag -> CheckBox


func _init() -> void:
	name = "ExplainOverlays"
	for k in LAYERS:
		layers_on[k] = true
	for id in ARROW_LAYER:
		var col: Color = Color(0.95, 0.95, 0.95) if id == "koers" else LAYER_INFO[ARROW_LAYER[id]]["kleur"]
		_arrows[id] = _make_arrow(col, 0.035 if id == "koers" else 0.07)
		# Ware en schijnbare wind liggen vaak bijna over elkaar: tekst van de ware wind onder de pijl
		_arrows[id]["label_dy"] = -0.4 if id == "ware_wind" else 0.45
	_build_panel()
	_apply_visibility()


func setup(main_scene: Node) -> void:
	main = main_scene
	var btn: Variant = main.hud.get("btn_explain") if main.get("hud") != null else null
	if btn is Button:
		(btn as Button).pressed.connect(toggle)
	_sync_button()


# ---------------------------------------------------------------- publieke API

func toggle() -> void:
	set_active(not active)


func set_active(on: bool) -> void:
	active = on
	_apply_visibility()
	_sync_button()
	changed.emit(active)


func set_layer(key: String, on: bool) -> void:
	if not layers_on.has(key):
		return
	layers_on[key] = on
	var cb: CheckBox = _checks.get(key)
	if cb != null and cb.button_pressed != on:
		cb.set_pressed_no_signal(on)
	_apply_visibility()


func toggle_layer(key: String) -> void:
	set_layer(key, not bool(layers_on.get(key, false)))


func is_arrow_shown(id: String) -> bool:
	var a: Dictionary = _arrows.get(id, {})
	return not a.is_empty() and (a["root"] as Node3D).visible


func arrow_node(id: String) -> Node3D:
	return _arrows[id]["root"]


func label_text(id: String) -> String:
	return (_arrows[id]["label"] as Label3D).text


## Rekent alle pijlen uit (wereldcoördinaten). Per pijl-id: {from, to, vec (m/s of N, horizontaal), mag, text}.
static func compute(phys: BoatPhysics, env: EnvState) -> Dictionary:
	var out := {}
	var xf := phys.get_boat_transform()
	var basis := phys.get_boat_basis()
	var port := -phys.get_right_xz()
	var fwd := phys.get_forward_xz()
	var vel := phys.get_world_velocity()
	vel.y = 0.0

	# Ware wind: het (vlaag-)windveld op de plek van de boot, zoals de physics hem voelt (m/s, waait NAAR).
	var tw := Vector3(phys.awx_world, 0.0, phys.awz_world)
	if tw.length() < 0.01 and env != null:
		var wv := env.wind_vec()
		tw = Vector3(wv.x, 0.0, wv.y) * env.wind_speed
	var tw_tip := phys.pos + Vector3(0.0, 4.6, 0.0)
	out["ware_wind"] = _entry_into(tw_tip, tw, M_PER_MS, "Ware wind %.1f m/s" % tw.length())

	# Schijnbare wind = ware wind − eigen vaarsnelheid (wat de wimpel en het zeil voelen).
	var aw := tw - vel
	var mast_top := xf * Vector3(phys.mast_x_local, 4.9, 0.0)
	var awa := rad_to_deg(absf(atan2(aw.cross(-fwd).y, aw.dot(-fwd)))) if aw.length() > 0.01 else 0.0
	out["schijnbare_wind"] = _entry_into(mast_top, aw, M_PER_MS, "Schijnbare wind %.1f m/s (%d°)" % [aw.length(), roundi(awa)])

	# Zeilkracht (grootzeil + fok, VLM) in het zeildrukpunt.
	var sf := basis * phys.sail_force_vec
	sf.y = 0.0
	var ce := xf * phys.vlm.ce_local
	out["zeilkracht"] = _entry_from(ce, sf, M_PER_N, "Zeilkracht %d N (vooruit %d N)" % [roundi(sf.length()), roundi(sf.dot(fwd))])

	# Zwaard- en roerkracht: zijwaartse waterkracht (+ = naar bakboord), net onder de waterlijn getekend.
	var ah: Dictionary = phys.cfg.get("aanhangsels", {})
	var zx := float(ah.get("zwaard", {}).get("x", 3.08)) - ZWAARD_X_OFFSET
	var rx := float(ah.get("roer", {}).get("x", -0.1)) - ZWAARD_X_OFFSET
	var bf := port * phys.board_side_force
	out["zwaardkracht"] = _entry_from(xf * Vector3(zx, -0.15, 0.0), bf, M_PER_N, "Zwaardkracht %d N" % roundi(absf(phys.board_side_force)))
	var rf := port * phys.rudder_side_force
	out["roerkracht"] = _entry_from(xf * Vector3(rx, -0.05, 0.0), rf, M_PER_N, "Roerkracht %d N" % roundi(absf(phys.rudder_side_force)))

	# Drift: waar de boot écht heen vaart (geel) t.o.v. waar de boeg heen wijst (wit).
	var spd := vel.length()
	var bow := xf * Vector3(2.9, 0.35, 0.0)
	var drift_deg := rad_to_deg(absf(phys.leeway))
	var dvec := (vel / spd) if spd > 0.15 else Vector3.ZERO
	out["drift"] = _entry_from(bow, dvec * 3.5, 1.0, "Drift %.0f° (verlijeren)" % drift_deg)
	out["koers"] = _entry_from(bow, (fwd * 3.5) if spd > 0.15 else Vector3.ZERO, 1.0, "")
	out["drift"]["deg"] = drift_deg
	return out


# ---------------------------------------------------------------- per frame

func _process(_delta: float) -> void:
	if _panel_layer != null:
		_panel_layer.visible = active and _in_vlet()
	if active and main != null and main.get("phys") != null:
		update_from(main.phys, main.env)


func update_from(phys: BoatPhysics, env: EnvState) -> void:
	last = compute(phys, env)
	for id in _arrows:
		var a: Dictionary = _arrows[id]
		var e: Dictionary = last.get(id, {})
		var show := active and _in_vlet() and bool(layers_on[ARROW_LAYER[id]]) and not e.is_empty()
		if show:
			(a["label"] as Label3D).text = str(e["text"])
			show = _place_arrow(a, e["from"], e["to"])
		(a["root"] as Node3D).visible = show


## De pijlen horen bij het zeilen: niet als je te voet bent of in de RIB zit.
func _in_vlet() -> bool:
	return main == null or not main.has_method("in_vlet") or main.in_vlet()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo) or not _in_vlet():
		return
	if event.keycode == KEY_X:
		toggle()
		_handled()
		return
	for k in LAYERS:
		if event.keycode == int(LAYER_INFO[k]["toets"]):
			if not active:
				set_active(true)
			toggle_layer(k)
			_handled()
			return


# ---------------------------------------------------------------- intern

func _handled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()


static func _entry_into(tip: Vector3, vec: Vector3, scale: float, text: String) -> Dictionary:
	var l := minf(vec.length() * scale, MAX_LEN)
	var d := vec.normalized() if vec.length() > 1e-6 else Vector3.ZERO
	return {"from": tip - d * l, "to": tip, "vec": vec, "mag": vec.length(), "text": text}


static func _entry_from(origin: Vector3, vec: Vector3, scale: float, text: String) -> Dictionary:
	var l := minf(vec.length() * scale, MAX_LEN)
	var d := vec.normalized() if vec.length() > 1e-6 else Vector3.ZERO
	return {"from": origin, "to": origin + d * l, "vec": vec, "mag": vec.length(), "text": text}


func _make_arrow(col: Color, radius: float) -> Dictionary:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.no_depth_test = true
	mat.render_priority = 10
	var root := Node3D.new()
	var shaft := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 1.0
	cyl.radial_segments = 10
	cyl.material = mat
	shaft.mesh = cyl
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var head := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius * 3.0
	cone.height = radius * 6.0
	cone.radial_segments = 12
	cone.material = mat
	head.mesh = cone
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 11
	label.outline_render_priority = 10
	label.font_size = 40
	label.outline_size = 12
	label.pixel_size = 0.006
	label.modulate = col.lightened(0.35)
	label.outline_modulate = Color(0, 0, 0, 0.85)
	root.add_child(shaft)
	root.add_child(head)
	add_child(root)
	add_child(label)   # los van root: de tekst draait niet mee met de pijl
	root.visible = false
	label.visible = false
	return {"root": root, "shaft": shaft, "head": head, "label": label, "head_len": radius * 6.0}


## Zet de pijl van `from` naar `to`. Geeft false terug als hij te kort is om te tonen.
func _place_arrow(a: Dictionary, from: Vector3, to: Vector3) -> bool:
	var v := to - from
	var l := v.length()
	var label: Label3D = a["label"]
	if l < MIN_LEN:
		label.visible = false
		return false
	var y := v / l
	var ref := Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y)
	var root: Node3D = a["root"]
	root.transform = Transform3D(Basis(x, y, z), from)
	var hl := minf(float(a["head_len"]), l * 0.45)
	var shaft_len := l - hl
	var shaft: MeshInstance3D = a["shaft"]
	shaft.transform = Transform3D(Basis().scaled(Vector3(1.0, shaft_len, 1.0)), Vector3(0.0, shaft_len * 0.5, 0.0))
	var head: MeshInstance3D = a["head"]
	var hs := hl / float(a["head_len"])
	head.transform = Transform3D(Basis().scaled(Vector3(hs, hs, hs)), Vector3(0.0, shaft_len + hl * 0.5, 0.0))
	label.position = from + v * 0.5 + Vector3(0.0, float(a.get("label_dy", 0.45)), 0.0)
	label.visible = label.text != ""
	return true


func _apply_visibility() -> void:
	for id in _arrows:
		var a: Dictionary = _arrows[id]
		var on := active and bool(layers_on[ARROW_LAYER[id]])
		if not on:
			(a["root"] as Node3D).visible = false
			(a["label"] as Label3D).visible = false
	if _panel_layer != null:
		_panel_layer.visible = active


func _sync_button() -> void:
	if main == null or main.get("hud") == null:
		return
	var btn: Variant = main.hud.get("btn_explain")
	if btn is Button:
		(btn as Button).text = "Pijlen: AAN" if active else "Pijlen (X)"


func _build_panel() -> void:
	_panel_layer = CanvasLayer.new()
	_panel_layer.layer = 4
	add_child(_panel_layer)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.72)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	panel.offset_left = 12
	panel.offset_top = -120
	_panel_layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "Uitleg-pijlen (X)"
	title.add_theme_font_size_override("font_size", 15)
	box.add_child(title)
	for i in LAYERS.size():
		var k: String = LAYERS[i]
		var cb := CheckBox.new()
		cb.text = "F%d  %s" % [i + 1, LAYER_INFO[k]["naam"]]
		cb.button_pressed = true
		cb.focus_mode = Control.FOCUS_NONE
		var col: Color = LAYER_INFO[k]["kleur"]
		for st in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
			cb.add_theme_color_override(st, col.lightened(0.2))
		cb.add_theme_font_size_override("font_size", 14)
		cb.toggled.connect(func(on: bool): set_layer(k, on))
		box.add_child(cb)
		_checks[k] = cb
