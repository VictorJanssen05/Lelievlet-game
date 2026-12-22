class_name VletFormulier
extends VBoxContainer
## Naam, zeilnummer en beslagkleur van je vlet: bij het in ontvangst nemen, in Mijn Vlet en in de loods. Dezelfde controle
## overal. Tijdens het typen wordt de naam pas nagekeken als je even stopt; bij bevestigen altijd.

signal anders(opties: Dictionary)      # voor het 3D-model: {bak_kleur, nummer, romp_naam}
signal kijk(wat: String)               # "naam", "nummer" of "beslag"

const FOUT := "Deze bootnaam is niet toegestaan. Kies een andere naam voor je vlet."
const WACHT := 0.35                    # s na de laatste toets

var naam: LineEdit
var nummer: LineEdit
var beslag := ""
var _fout_naam: Label
var _fout_nummer: Label
var _kleurnaam: Label
var _kleuren: GridContainer
var _t := -1.0
var _goede_naam := ""


func _init(start: Dictionary) -> void:
	add_theme_constant_override("separation", 7)
	beslag = str(start["beslag"])
	add_child(InstelRegels.tekst("Naam", 15, InstelRegels.GEEL))
	naam = _veld(str(start["naam"]), NaamFilter.MAX, "Bijvoorbeeld Zilvermeeuw")
	naam.text_changed.connect(func(_n: String) -> void: _t = WACHT; _fout_naam.text = "")
	naam.focus_entered.connect(func() -> void: kijk.emit("naam"))
	_fout_naam = InstelRegels.alinea("", 14, Color("#ff9d86"))
	add_child(_fout_naam)
	add_child(InstelRegels.tekst("Zeilnummer", 15, InstelRegels.GEEL))
	nummer = _veld(str(start["nummer"]), 4, "1 tot 4 cijfers")
	nummer.text_changed.connect(_nummer_anders)
	nummer.focus_entered.connect(func() -> void: kijk.emit("nummer"))
	_fout_nummer = InstelRegels.alinea("", 14, Color("#ff9d86"))
	add_child(_fout_nummer)
	var rij := HBoxContainer.new()
	add_child(rij)
	rij.add_child(InstelRegels.tekst("Kleur van het beslag", 15, InstelRegels.GEEL))
	_kleurnaam = InstelRegels.tekst("", 14, InstelRegels.DIM)
	_kleurnaam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kleurnaam.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rij.add_child(_kleurnaam)
	_kleuren = GridContainer.new()
	_kleuren.columns = 6
	_kleuren.add_theme_constant_override("h_separation", 6)
	_kleuren.add_theme_constant_override("v_separation", 6)
	add_child(_kleuren)
	for i in SpelerProfiel.KLEUREN.size():
		var b := Button.new()
		b.name = "kleur_%d" % i
		b.tooltip_text = SpelerProfiel.KLEUR_NAMEN[i]
		b.custom_minimum_size = Vector2(36, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_kies_kleur.bind(i))
		_kleuren.add_child(b)
	_teken_kleuren()
	_goede_naam = naam.text if NaamFilter.mag(naam.text) else ""


func _veld(t: String, lang: int, hulp: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.max_length = lang
	e.placeholder_text = hulp
	e.add_theme_font_size_override("font_size", 19)
	e.add_theme_stylebox_override("normal", InstelRegels.vak(Color("#0c1c29"), 7, 9))
	add_child(e)
	return e


func _process(dt: float) -> void:
	if _t < 0.0:
		return
	_t -= dt
	if _t < 0.0:
		_keur_naam()


func _keur_naam() -> bool:
	_t = -1.0
	var mag := NaamFilter.mag(naam.text)
	var kort := naam.text.strip_edges().length() < NaamFilter.MIN
	_fout_naam.text = "" if mag else ("Een naam heeft minstens %d tekens." % NaamFilter.MIN if kort else FOUT)
	_goede_naam = NaamFilter.net(naam.text) if mag else ""
	anders.emit(opties())
	return mag


func _nummer_anders(t: String) -> void:
	var cijfers := ""
	for c in t:
		if c >= "0" and c <= "9":
			cijfers += c
	if cijfers != t:
		var plek := nummer.caret_column
		nummer.text = cijfers
		nummer.caret_column = mini(plek, cijfers.length())
	_fout_nummer.text = "Alleen cijfers, hoogstens vier." if cijfers != t else ""
	anders.emit(opties())


func _kies_kleur(i: int) -> void:
	beslag = SpelerProfiel.KLEUREN[i]
	_teken_kleuren()
	kijk.emit("beslag")
	anders.emit(opties())


func _teken_kleuren() -> void:
	for i in _kleuren.get_child_count():
		var gekozen: bool = SpelerProfiel.KLEUREN[i] == beslag
		if gekozen:
			_kleurnaam.text = SpelerProfiel.KLEUR_NAMEN[i]
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := InstelRegels.vak(Color.html(SpelerProfiel.KLEUREN[i]), 9, 0)
			sb.set_border_width_all(4 if gekozen else (3 if st in ["hover", "focus"] else 1))
			sb.border_color = Color.WHITE if gekozen else (InstelRegels.GEEL if st in ["hover", "focus"] else Color(1, 1, 1, 0.35))
			(_kleuren.get_child(i) as Button).add_theme_stylebox_override(st, sb)


## Zo komt hij op het model: een afgekeurde of halve naam staat nooit op de boot.
func opties() -> Dictionary:
	return {"bak_kleur": beslag, "nummer": nummer.text, "romp_naam": _goede_naam}


## Alles goed? Zo niet, dan staat erbij wat er mist.
func klopt() -> bool:
	var a := _keur_naam()
	var b := NaamFilter.nummer_mag(nummer.text)
	if not b:
		_fout_nummer.text = "Kies een zeilnummer van 1 tot 4 cijfers."
	if not a:
		naam.grab_focus()
	elif not b:
		nummer.grab_focus()
	return a and b
