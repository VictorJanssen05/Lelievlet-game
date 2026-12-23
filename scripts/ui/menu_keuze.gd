class_name MenuKeuze
extends MenuKnop
## Eén keuze in het menu als grote knop: naam, wat er nu staat en twee pijlen. Links/rechts bladert, kiezen = volgende.
## opties = [[waarde, tekst], ...]; lees en zet zoals bij InstelRegels.

var naam := ""
var opties: Array = []
var lees: Callable
var zet: Callable
var _links := false


static func nieuw(titel: String, plaatje: String, tint: Color, keuzes: Array, haal: Callable, bewaar: Callable) -> MenuKeuze:
	var b := MenuKeuze.new()
	b.naam = titel
	b.icoon = plaatje
	b.kleur = tint
	b.opties = keuzes
	b.lees = haal
	b.zet = bewaar
	b._stel_in(62.0, 20)
	b.pressed.connect(func() -> void: b.blader(-1 if b._links else 1))
	return b


func plek() -> int:
	var w: Variant = lees.call()
	for i in opties.size():
		if opties[i][0] == w:
			return i
	return 0


func blader(stap: int) -> void:
	_links = false
	zet.call(opties[posmod(plek() + stap, opties.size())][0])
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		_links = e.position.x > size.x - 92.0 and e.position.x < size.x - 48.0
	elif e.is_action_pressed("ui_left", true) or e.is_action_pressed("ui_right", true):
		blader(-1 if e.is_action("ui_left") else 1)
		accept_event()


func _draw() -> void:
	super()
	var x := custom_minimum_size.y + 8.0
	var breed := size.x - x - 96.0
	draw_string(MenuStijl.letter(), Vector2(x, 24), naam, HORIZONTAL_ALIGNMENT_LEFT, breed, 14, MenuStijl.WIT if _aan else MenuStijl.DIM)
	draw_string(MenuStijl.letter(true), Vector2(x, 47), str(opties[plek()][1]), HORIZONTAL_ALIGNMENT_LEFT, breed, 20, MenuStijl.WIT)
	for r: Array in [[-1.0, 70.0], [1.0, 28.0]]:
		var p := Vector2(size.x - float(r[1]), size.y * 0.5)
		draw_circle(p, 17.0, Color(0, 0, 0, 0.22))
		var s: float = r[0]
		draw_colored_polygon(PackedVector2Array([p + Vector2(7 * s, 0), p + Vector2(-5 * s, -8), p + Vector2(-5 * s, 8)]), MenuStijl.GEEL if _aan else MenuStijl.WIT)
