class_name PadLagen
extends CanvasLayer
## Wat de controller zelf op het scherm zet: de gele rand om de gekozen knop, een korte tip en het uitlegscherm
## met alle knoppen voor wat je nu doet (zeilen, lopen, RIB, ...).

const UITLEG := {
	"zeilen": ["Zeilen met de controller", [
		[Pad.STICK_L, "sturen (roer)"], [Pad.STICK_R, "rondkijken"],
		[Pad.TRIGGER_R, "grootschoot aanhalen"], [JOY_BUTTON_RIGHT_SHOULDER, "grootschoot vieren"],
		[Pad.TRIGGER_L, "fokkenschoot aanhalen"], [JOY_BUTTON_LEFT_SHOULDER, "fokkenschoot vieren"],
		[JOY_BUTTON_A, "fok lijschoot / fok over"], [JOY_BUTTON_B, "zwaard op / neer"],
		[JOY_BUTTON_X, "uitstappen"], [JOY_BUTTON_Y, "andere camera"],
		[Pad.DPAD, "links/rechts uitzitten, op/neer bemanning naar voren/achteren"], [JOY_BUTTON_LEFT_STICK, "vasthouden = actiewiel (losgooien, zeilen hijsen, wrikken, trim, grafieken), tik = vanzelf uitzitten aan/uit"],
		[JOY_BUTTON_RIGHT_STICK, "zoomen"], [JOY_BUTTON_START, "menu: boordpaneel (wind, trim, uitleg), instellingen"]]],
	"lopen": ["Lopen met de controller", [
		[Pad.STICK_L, "lopen"], [Pad.STICK_R, "rondkijken"],
		[JOY_BUTTON_A, "springen"], [JOY_BUTTON_B, "vasthouden = rennen"], [Pad.TRIGGER_L, "vasthouden = bukken"],
		[JOY_BUTTON_X, "instappen, deur openen, iets gebruiken"], [JOY_BUTTON_Y, "andere camera"],
		[JOY_BUTTON_LEFT_STICK, "rennen aan/uit"], [JOY_BUTTON_RIGHT_STICK, "zoomen"],
		[JOY_BUTTON_START, "menu: boordpaneel, instellingen, hoofdmenu"]]],
	"klussen": ["Klussen met de controller", [
		[Pad.STICK_L, "lopen"], [Pad.STICK_R, "rondkijken"],
		[Pad.TRIGGER_R, "vasthouden = schuren, wassen of verven"], [Pad.TRIGGER_L, "vasthouden = bukken"], [JOY_BUTTON_X, "iets pakken of terugzetten"],
		[JOY_BUTTON_LEFT_SHOULDER, "vorige gereedschap"], [JOY_BUTTON_RIGHT_SHOULDER, "volgende gereedschap"],
		[JOY_BUTTON_Y, "vlet omdraaien (voor de andere kant)"], [JOY_BUTTON_B, "stoppen met klussen"], [JOY_BUTTON_START, "menu"]]],
	"rib": ["Varen met de RIB", [
		[Pad.STICK_L, "sturen"], [Pad.STICK_R, "rondkijken"],
		[Pad.TRIGGER_R, "gas"], [Pad.TRIGGER_L, "achteruit"],
		[JOY_BUTTON_RIGHT_SHOULDER, "motor uittrimmen (boeg omhoog)"], [JOY_BUTTON_LEFT_SHOULDER, "motor intrimmen"],
		[JOY_BUTTON_LEFT_STICK, "vasthouden = actiewiel (motor trimmen, camera, wind)"],
		[JOY_BUTTON_X, "uitstappen bij de kant"], [JOY_BUTTON_Y, "andere camera"],
		[JOY_BUTTON_RIGHT_STICK, "zoomen"], [JOY_BUTTON_START, "menu"]]],
	"schip": ["Varen met de motorboot", [
		[Pad.STICK_L, "stuurwiel"], [Pad.STICK_R, "rondkijken"],
		[Pad.TRIGGER_R, "handel naar voren"], [Pad.TRIGGER_L, "handel naar achteren"],
		[JOY_BUTTON_LEFT_STICK, "vasthouden = actiewiel (motor, trossen, hoorn, slepen, stuurhut)"],
		[JOY_BUTTON_RIGHT_SHOULDER, "motor starten of stoppen"], [JOY_BUTTON_LEFT_SHOULDER, "handel in neutraal"],
		[JOY_BUTTON_X, "stuurwiel loslaten"], [JOY_BUTTON_Y, "andere camera"],
		[JOY_BUTTON_RIGHT_STICK, "zoomen"], [JOY_BUTTON_START, "menu"]]],
	"lab": ["Nu jij! met de controller", [
		[Pad.STICK_L, "sturen (roer)"], [Pad.STICK_R, "rondkijken"],
		[Pad.TRIGGER_R, "grootschoot aanhalen"], [JOY_BUTTON_RIGHT_SHOULDER, "grootschoot vieren"],
		[Pad.TRIGGER_L, "fokkenschoot aanhalen"], [JOY_BUTTON_LEFT_SHOULDER, "fokkenschoot vieren"],
		[JOY_BUTTON_A, "fok lijschoot / fok over"], [JOY_BUTTON_B, "zwaard op / neer"],
		[JOY_BUTTON_X, "opnieuw proberen"], [JOY_BUTTON_Y, "andere camera"],
		[JOY_BUTTON_START, "aanwijzer aan, om knoppen op het scherm aan te klikken"]]],
	"demo": ["Manoeuvre-Lab", [
		[Pad.STICK_L, "aanwijzer bewegen"], [JOY_BUTTON_A, "klikken"],
		[JOY_BUTTON_X, "pauze / verder"], [JOY_BUTTON_Y, "andere camera"],
		[JOY_BUTTON_LEFT_SHOULDER, "vorige stap"], [JOY_BUTTON_RIGHT_SHOULDER, "volgende stap"],
		[Pad.STICK_R, "rondkijken"], [Pad.TRIGGER_R, "inzoomen"], [Pad.TRIGGER_L, "uitzoomen"],
		[JOY_BUTTON_B, "menu"]]],
	"aanwijzer": ["Aanwijzer", [
		[Pad.STICK_L, "aanwijzer bewegen"], [JOY_BUTTON_A, "klikken (vasthouden = slepen)"],
		[Pad.STICK_R, "rondkijken / kaart schuiven"], [Pad.TRIGGER_R, "inzoomen"], [Pad.TRIGGER_L, "uitzoomen"],
		[JOY_BUTTON_X, "gekozen boei of poort weghalen (parkoers maken)"], [JOY_BUTTON_B, "terug"]]],
}

var _rand: Panel
var _tip: PanelContainer
var _tip_txt: Label
var _tip_t := 0.0
var _bg: Control
var _titel: Label
var _lijst: GridContainer


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var m := CourseUiStyle.modal(640.0)
	_bg = m[0]
	var vb: VBoxContainer = m[1]
	_titel = CourseUiStyle.label("", 22, Color.WHITE)
	vb.add_child(_titel)
	_lijst = GridContainer.new()
	_lijst.columns = 2
	_lijst.add_theme_constant_override("h_separation", 18)
	_lijst.add_theme_constant_override("v_separation", 7)
	vb.add_child(_lijst)
	var ok := CourseUiStyle.button("Verder", 16, true)
	ok.pressed.connect(sluit_uitleg)
	vb.add_child(ok)
	_bg.visible = false
	add_child(_bg)
	PadController.meld_menu(_bg, sluit_uitleg)

	_tip = CourseUiStyle.glass_panel()
	_tip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip.offset_top = 64
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_txt = CourseUiStyle.label("", 15, CourseUiStyle.GOLD)
	_tip.add_child(_tip_txt)
	_tip.visible = false
	add_child(_tip)

	_rand = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = CourseUiStyle.GOLD
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(11)
	_rand.add_theme_stylebox_override("panel", sb)
	_rand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rand.visible = false
	add_child(_rand)


func _process(dt: float) -> void:
	if _tip.visible:
		_tip_t -= dt
		_tip.visible = _tip_t > 0.0


func tip(t: String) -> void:
	_tip_txt.text = t
	_tip.reset_size()
	_tip_t = 4.0
	_tip.visible = true


func ring(c: Control) -> void:
	_rand.visible = c != null and c.is_visible_in_tree()
	if _rand.visible:
		var xf := c.get_global_transform_with_canvas()
		var rect := Rect2(xf.origin, c.size * xf.get_scale()).grow(4.0)
		_rand.position = rect.position
		_rand.size = rect.size


func toon_uitleg(sit: String) -> void:
	var u: Array = UITLEG[sit]
	_titel.text = u[0]
	for c in _lijst.get_children():
		c.free()
	for r: Array in u[1]:
		var k := CourseUiStyle.label(Pad.naam(r[0]), 15, CourseUiStyle.GOLD)
		k.custom_minimum_size = Vector2(130, 0)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_lijst.add_child(k)
		var t := CourseUiStyle.label(r[1], 15)
		t.custom_minimum_size = Vector2(440, 0)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD
		_lijst.add_child(t)
	_bg.visible = true


func uitleg_open() -> bool:
	return _bg.visible


func sluit_uitleg() -> void:
	_bg.visible = false
