class_name MenuKaart
extends Button
## Eén vaargebied als plaatje om op te klikken, met de naam eronder. De twee staan naast elkaar in het scherm vóór het
## uitvaren. Het gekozen gebied heeft een vinkje, de knop waar je op staat een gele rand (net als MenuKnop).

const HOOG := 132.0
const BALK := 44.0

var kaart := Kaart.PLAS
var lees: Callable
var titel := ""        # leeg: de naam van het gebied
var onder := ""        # leeg: de plaats
var _beeld: Texture2D


## Een rij met alle vaargebieden. lees geeft de gekozen kaart, zet krijgt de nieuwe.
static func rij(haal: Callable, bewaar: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	for id: String in Kaart.LIJST:
		var b := MenuKaart.new()
		b.kaart = id
		b.lees = haal
		b._bouw()
		b.pressed.connect(func() -> void:
			bewaar.call(id)
			for x in h.get_children():
				x.queue_redraw())
		h.add_child(b)
	return h


func _bouw() -> void:
	custom_minimum_size = Vector2(0, HOOG)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	set_meta("eigen_rand", true)
	tooltip_text = Kaart.titel(kaart)
	var pad: String = Kaart.LIJST[kaart]["beeld"]
	if ResourceLoader.exists(pad):
		_beeld = load(pad)
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	mouse_entered.connect(grab_focus)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	var vak := Rect2(Vector2.ZERO, size)
	draw_rect(vak, MenuStijl.KNOP)
	if _beeld != null:      # vullend, het midden van de foto
		var b := _beeld.get_size()
		var s := maxf(size.x / b.x, size.y / b.y)
		var uit := size / s
		draw_texture_rect_region(_beeld, vak, Rect2((b - uit) * 0.5, uit))
	if disabled:
		draw_rect(vak, Color(MenuStijl.ACHTER, 0.55))
	var gekozen: bool = lees.is_valid() and lees.call() == kaart
	var balk := Rect2(0, size.y - BALK, size.x, BALK)
	draw_rect(balk, Color(MenuStijl.ZEILEN, 0.92) if gekozen else Color(0, 0, 0, 0.62))
	var k: Dictionary = Kaart.LIJST[kaart]
	var breed := size.x - (52.0 if gekozen else 20.0)
	var naam: String = titel if titel != "" else k["naam"]
	var maat := 18
	while maat > 12 and MenuStijl.letter(true).get_string_size(naam, HORIZONTAL_ALIGNMENT_LEFT, -1, maat).x > breed:      # een lange naam past erin
		maat -= 1
	draw_string(MenuStijl.letter(true), Vector2(10, balk.position.y + 21), naam, HORIZONTAL_ALIGNMENT_LEFT, breed, maat, MenuStijl.WIT)
	draw_string(MenuStijl.letter(), Vector2(10, balk.position.y + 38), onder if onder != "" else k["plaats"], HORIZONTAL_ALIGNMENT_LEFT, breed, 14, MenuStijl.WIT)
	if gekozen:
		var p := Vector2(size.x - 26, balk.position.y + BALK * 0.5)
		draw_circle(p, 13.0, MenuStijl.WIT)
		draw_polyline(PackedVector2Array([p + Vector2(-6, 0), p + Vector2(-2, 5), p + Vector2(6, -5)]), MenuStijl.ZEILEN.darkened(0.3), 3.0, true)
	if has_focus():
		draw_rect(vak.grow(-1.5), MenuStijl.GEEL, false, 3.0)
