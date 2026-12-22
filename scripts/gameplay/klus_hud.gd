class_name KlusHud
extends CanvasLayer
## Beeld bij het klussen: een vizier, onderin een riem met de tien spullen (cijfertoets 1-9 en 0) en daarboven wat de plek
## waar je naar kijkt nu nodig heeft, met de stappen en een voortgangsbalk.

const GOUD := Color(1.0, 0.82, 0.36)
const GROEN := Color(0.45, 0.85, 0.50)

var _vizier: Control
var _vakken := {}                 # id -> [PanelContainer, StyleBoxFlat, Label]
var _paneel: PanelContainer
var _titel: Label
var _balk: ProgressBar
var _balk_vak: StyleBoxFlat
var _stappen: Array[Label] = []
var _tip: Label
var _uitleg: Label
var _tip_t := 0.0
var _kleur := Color.WHITE
var _deel := 0.0
var _zwart: ColorRect


func _init() -> void:
	layer = 8
	_zwart = ColorRect.new()
	_zwart.color = Color.BLACK
	_zwart.set_anchors_preset(Control.PRESET_FULL_RECT)
	_zwart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zwart.modulate.a = 0.0
	add_child(_zwart)
	_vizier = Control.new()
	_vizier.set_anchors_preset(Control.PRESET_CENTER)
	_vizier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vizier.draw.connect(_teken_vizier)
	add_child(_vizier)
	var kol := VBoxContainer.new()
	kol.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	kol.grow_horizontal = Control.GROW_DIRECTION_BOTH
	kol.grow_vertical = Control.GROW_DIRECTION_BEGIN
	kol.offset_bottom = -14.0
	kol.add_theme_constant_override("separation", 8)
	kol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(kol)
	_tip = InstelRegels.tekst("", 18, GOUD)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_tip.add_theme_constant_override("outline_size", 6)
	kol.add_child(_tip)
	_paneel = PanelContainer.new()
	_paneel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_paneel.custom_minimum_size = Vector2(470, 0)
	_paneel.add_theme_stylebox_override("panel", InstelRegels.vak(Color(0.05, 0.07, 0.10, 0.80), 10, 12))
	kol.add_child(_paneel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	_paneel.add_child(vb)
	_titel = InstelRegels.tekst("", 18)
	_titel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_titel)
	_balk = ProgressBar.new()
	_balk.show_percentage = false
	_balk.max_value = 1.0
	_balk.step = 0.001
	_balk.custom_minimum_size = Vector2(0, 9)
	_balk_vak = InstelRegels.vak(GOUD, 4, 0)
	_balk.add_theme_stylebox_override("fill", _balk_vak)
	_balk.add_theme_stylebox_override("background", InstelRegels.vak(Color(1, 1, 1, 0.14), 4, 0))
	vb.add_child(_balk)
	var rij := HBoxContainer.new()
	rij.alignment = BoxContainer.ALIGNMENT_CENTER
	rij.add_theme_constant_override("separation", 16)
	vb.add_child(rij)
	for i in KlusPlek.Stap.KLAAR:
		var l := InstelRegels.tekst(KlusPlek.NAMEN[i], 13)
		rij.add_child(l)
		_stappen.append(l)
	var riem := HBoxContainer.new()
	riem.alignment = BoxContainer.ALIGNMENT_CENTER
	riem.add_theme_constant_override("separation", 6)
	kol.add_child(riem)
	for i in KlusSpullen.LIJST.size():
		var id := KlusSpullen.LIJST[i]
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(70, 0)
		var sb := InstelRegels.vak(Color(0.05, 0.07, 0.10, 0.80), 8, 6)
		p.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		p.add_child(v)
		var chip := ColorRect.new()
		chip.color = KlusSpullen.kleur(id)
		chip.custom_minimum_size = Vector2(0, 8)
		v.add_child(chip)
		var l := InstelRegels.tekst("%s  %s" % [OS.get_keycode_string(KlusSpullen.TOETSEN[i]).replace("Minus", "-").replace("Equal", "=").replace("Backspace", "Bksp"), KlusSpullen.kort(id)], 13)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		riem.add_child(p)
		_vakken[id] = [p, sb, l]
	_uitleg = InstelRegels.tekst("", 13, Color(1, 1, 1, 0.75))
	_uitleg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_uitleg.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_uitleg.add_theme_constant_override("outline_size", 4)
	kol.add_child(_uitleg)


func _teken_vizier() -> void:
	_vizier.draw_circle(Vector2.ZERO, 2.2, _kleur)
	_vizier.draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 40, Color(_kleur, 0.35), 1.5, true)
	if _deel > 0.0:
		_vizier.draw_arc(Vector2.ZERO, 13.0, -PI * 0.5, -PI * 0.5 + TAU * _deel, 40, _kleur, 3.0, true)


func tip(t: String, duur := 2.5) -> void:
	_tip.text = t
	_tip_t = duur


## Even een zwart beeld (de vlet wordt omgedraaid).
func donker() -> void:
	_zwart.modulate.a = 1.6


func tip_tekst() -> String:
	return _tip.text if _tip_t > 0.0 else ""


## Wat er nu met een deuk moet gebeuren; die gaat vóór de verf. warm = hoe heet het staal is (0..1), onder 0 = hier zit geen deuk.
var deuk_warm := -1.0


## plek = de KlusPlek onder het vizier (of null); aan = tekst bij iets dat je kunt pakken.
func update(dt: float, heb: Array[String], nu: String, plek: KlusPlek, aan: String, mag: String, over: int, naam := "") -> void:
	_tip_t -= dt
	_zwart.modulate.a = maxf(0.0, _zwart.modulate.a - dt * 2.5)
	_tip.visible = _tip_t > 0.0 or aan != ""
	if aan != "" and _tip_t <= 0.0:
		_tip.text = aan
	var nodig: Array[String] = []
	if plek != null:
		nodig = plek.nodig()
	if deuk_warm >= 0.0:
		nodig.assign(["hamer" if deuk_warm >= BootSchade.HEET else "brander"])
	for id: String in _vakken:
		var v: Array = _vakken[id]
		var sb: StyleBoxFlat = v[1]
		(v[0] as Control).modulate.a = 1.0 if heb.has(id) else 0.38
		sb.set_border_width_all(2)
		sb.border_color = Color.WHITE if id == nu else (GOUD if nodig.has(id) else Color(1, 1, 1, 0.0))
	_paneel.visible = plek != null or deuk_warm >= 0.0
	_kleur = Color.WHITE
	_deel = 0.0
	if deuk_warm >= 0.0:
		var heet := deuk_warm >= BootSchade.HEET
		_titel.text = "Klop de deuk eruit met de hamer, zolang het staal heet is" if heet else "Hier zit een deuk. Stook het staal eerst heet met de gasbrander"
		_balk.value = deuk_warm
		_balk_vak.bg_color = Color(1.0, 0.45, 0.1)
		_kleur = GROEN if nodig.has(nu) else GOUD
		_deel = deuk_warm
		for i in _stappen.size():
			_stappen[i].visible = i < 3
			if i < 3:
				_stappen[i].text = ["Heet stoken", "Uitkloppen", "Daarna schuren en verven"][i]
				_stappen[i].modulate = Color.WHITE if i == int(heet) else Color(1, 1, 1, 0.45)
	elif plek != null:
		_titel.text = plek.opdracht()
		var f := plek.voortgang()
		_balk.value = f
		var klaar := plek.stap == KlusPlek.Stap.KLAAR
		_balk_vak.bg_color = GROEN if klaar else (Color(0.45, 0.75, 1.0) if plek.stap == KlusPlek.Stap.DROGEN else GOUD)
		_kleur = GROEN if nodig.has(nu) or klaar else GOUD
		_deel = f
		for i in _stappen.size():
			var nu_stap: int = KlusPlek.Stap.VERVEN if plek.stap == KlusPlek.Stap.GRONDEN else plek.stap
			var stapnaam := plek.naam(KlusPlek.Stap.GRONDEN if i == KlusPlek.Stap.VERVEN and plek.stap == KlusPlek.Stap.GRONDEN else i)
			_stappen[i].text = ("✓ " if i < nu_stap else "") + stapnaam
			_stappen[i].visible = stapnaam != ""
			_stappen[i].modulate = GROEN if i < nu_stap else (Color.WHITE if i == nu_stap else Color(1, 1, 1, 0.45))
	elif aan != "":
		_kleur = GOUD
	_vizier.queue_redraw()
	if Pad.actief:
		_uitleg.text = "%s = klussen · %s = pakken · %s / %s = ander gereedschap · %s = vlet omdraaien · %s = bukken · %s = stoppen" % [Pad.naam(Pad.TRIGGER_R),
			Pad.naam(JOY_BUTTON_X), Pad.naam(JOY_BUTTON_LEFT_SHOULDER), Pad.naam(JOY_BUTTON_RIGHT_SHOULDER), Pad.naam(JOY_BUTTON_Y), Pad.naam(Pad.TRIGGER_L), Pad.naam(JOY_BUTTON_B)]
	else:
		_uitleg.text = "Linkermuisknop vasthouden = klussen · %s = pakken · scrollen of cijfers = ander gereedschap · %s = bukken · F = vlet omdraaien · %s = stoppen" % [
			Toetsen.naam("gebruiken"), Toetsen.naam("bukken"), Toetsen.naam("instappen")]
	if mag != "":
		_uitleg.text = mag + "\n" + _uitleg.text
	elif over == 0:
		_uitleg.text = "De %s is gaaf. Je kunt wel elk stuk opschuren en opnieuw %s.\n" % [naam, "lakken" if naam in LoodsHout.NAMEN else "verven"] + _uitleg.text
	else:
		_uitleg.text = "%s: nog %d %s te repareren\n" % [naam.left(1).to_upper() + naam.substr(1), over, "plek" if over == 1 else "plekken"] + _uitleg.text
