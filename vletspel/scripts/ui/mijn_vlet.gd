class_name MijnVlet
extends Control
## Mijn Vlet: links een kwart van het scherm met knoppen, rechts je echte vlet aan de steiger (MenuVaart). De eerste keer
## neem je hem hier in ontvangst; daarna zie je het bootpaspoort en kun je naam, nummer en beslag veranderen.

signal klaar

var vaart                               # MenuVaart, of null (tests zonder beeld)
var beeld: Control                      # hier sleep en scrol je om rond de boot te kijken
var formulier: VletFormulier
var eerste: Control
var _doos: VBoxContainer
var _sleep := false


func setup(v, kader: Control) -> void:
	vaart = v
	beeld = Control.new()
	beeld.mouse_filter = Control.MOUSE_FILTER_STOP
	beeld.gui_input.connect(_beeld_invoer)
	add_child(beeld)
	beeld.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	beeld.anchor_left = kader.anchor_left
	var rail := MarginContainer.new()
	add_child(rail)
	rail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rail.anchor_right = kader.anchor_left
	for side in ["left", "right", "top", "bottom"]:
		rail.add_theme_constant_override("margin_" + side, 20)
	var rol := ScrollContainer.new()
	rol.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rol.follow_focus = true
	rol.set_meta("pad_niet", true)      # de rechterstick draait hier om de boot
	rail.add_child(rol)
	_doos = VBoxContainer.new()
	_doos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_doos.add_theme_constant_override("separation", 9)
	rol.add_child(_doos)
	if not SpelerProfiel.heeft_vlet():
		toon_ontvangst()
	elif not SpelerProfiel.naam_goed():
		toon_wijzigen()
	else:
		toon_paspoort()


func toon_ontvangst() -> void:
	InstelRegels.leeg(_doos)
	_doos.add_child(InstelRegels.tekst("Jouw eigen vlet", 27, Color("#fff4e0")))
	_doos.add_child(InstelRegels.alinea("Deze lelievlet van Maasgroep 18 is van jou. Je vaart er elke les, tocht en wedstrijd mee. Zorg er goed voor.", 14))
	_maak_formulier(SpelerProfiel.beginner())
	_knop("Neem je vlet in ontvangst", _ontvang, true)


func toon_paspoort() -> void:
	InstelRegels.leeg(_doos)
	formulier = null
	VletPaspoort.bouw(_doos)
	eerste = _knop("Naam, nummer en beslag", toon_wijzigen)
	_knop("Terug", func() -> void: klaar.emit())
	_kijk("")
	eerste.grab_focus.call_deferred()


func toon_wijzigen() -> void:
	InstelRegels.leeg(_doos)
	_doos.add_child(InstelRegels.tekst("Mijn Vlet", 27, Color("#fff4e0")))
	if not SpelerProfiel.naam_goed():
		_doos.add_child(InstelRegels.alinea(VletFormulier.FOUT, 15, Color("#ff9d86")))
	var v := SpelerProfiel.vlet()
	_maak_formulier({"naam": v["naam"] if SpelerProfiel.naam_goed() else "", "nummer": v["nummer"], "beslag": v["beslag"]})
	_knop("Bewaren", _bewaar, true)
	if SpelerProfiel.naam_goed():
		_knop("Annuleren", _annuleer)
	_doos.add_child(InstelRegels.alinea("Krassen en deuken blijven zitten. Repareren doe je in de loods.", 13))


func _maak_formulier(start: Dictionary) -> void:
	formulier = VletFormulier.new(start)
	formulier.anders.connect(_restyle)
	formulier.kijk.connect(_kijk)
	_doos.add_child(formulier)
	eerste = formulier.naam
	formulier.naam.grab_focus.call_deferred()
	_restyle(formulier.opties())


func _knop(t: String, doe: Callable, hoofd := false) -> Button:
	var b := InstelRegels.knop(t, hoofd, 18 if hoofd else 16)
	b.pressed.connect(doe)
	_doos.add_child(b)
	return b


func _ontvang() -> void:
	if not formulier.klopt():
		return
	var plek := Vloot.gekozen()
	if SpelerProfiel.ontvang(formulier.naam.text, formulier.nummer.text, formulier.beslag, plek, BootSchade.oude_schade(plek)):
		_restyle(Vloot.eigen_opties())
		klaar.emit()


func _bewaar() -> void:
	if formulier.klopt() and SpelerProfiel.wijzig(formulier.naam.text, formulier.nummer.text, formulier.beslag):
		SpelerProfiel.schrijf()
		_restyle(Vloot.eigen_opties())
		toon_paspoort()


func _annuleer() -> void:
	_restyle(Vloot.eigen_opties())
	toon_paspoort()


func _restyle(o: Dictionary) -> void:
	if vaart != null:
		vaart.restyle(o)


func _kijk(wat: String) -> void:
	if vaart != null:
		vaart.kijk_naar(wat)


func _beeld_invoer(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_sleep = e.pressed
		elif e.pressed and vaart != null and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			vaart.zoom(0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11)
	elif e is InputEventMouseMotion and _sleep and vaart != null:
		vaart.draai(e.relative * 0.006)


func _process(dt: float) -> void:
	if vaart != null and Pad.actief:
		var r := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if r.length() > 0.2:
			vaart.draai(r * dt * 1.8)
	vlet_escape()


func vlet_escape() -> void:
	if is_visible_in_tree() and Input.is_action_just_pressed("ui_cancel") and SpelerProfiel.heeft_vlet() and SpelerProfiel.naam_goed():
		if formulier != null:
			_annuleer()
		else:
			klaar.emit()
