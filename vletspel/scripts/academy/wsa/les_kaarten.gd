class_name LesKaarten
extends CanvasLayer
## Alles van een WSA-les wat je leest in plaats van vaart: de uitleg met bewegende plaatjes, vragen, de uitslag en het
## diploma. Werkt over het spel heen en ook los in het hoofdmenu (lessen met alleen vragen).

signal begin               # uitleg gelezen (en vragen goed): varen
signal kijk                # laat het voorvaren
signal opnieuw
signal volgende(les: Dictionary)
signal terug               # naar de lessen

var les: Dictionary
var wat := ""              # "uitleg", "vraag", "uitslag", "diploma" of "" (dicht)
var _bg: ColorRect
var _vak: PanelContainer
var _boven: Label
var _titel: Label
var _tekening: LesTekening
var _tekst: Label
var _midden: VBoxContainer
var _sterren: Control
var _aantal := 0
var _knoppen: HBoxContainer
var _i := 0
var _rij: Array = []
var _fout := 0
var _sterren_t := 0.0


func _ready() -> void:
	layer = 18
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0.03, 0.08, 0.13, 0.62)
	_bg.theme = MenuStijl.thema()
	add_child(_bg)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.add_child(mid)
	_vak = PanelContainer.new()
	var sb := MenuStijl.vak(MenuStijl.ACHTER, 22, 24)
	sb.set_border_width_all(3)
	sb.border_color = MenuStijl.RUSTIG
	_vak.add_theme_stylebox_override("panel", sb)
	_vak.custom_minimum_size = Vector2(880, 0)
	mid.add_child(_vak)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	_vak.add_child(vb)
	var kop := HBoxContainer.new()
	vb.add_child(kop)
	_titel = MenuStijl.tekst("", 30, MenuStijl.WIT, true)
	kop.add_child(_titel)
	_boven = MenuStijl.tekst("", 18, MenuStijl.GEEL, true)
	_boven.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_boven.size_flags_horizontal = Control.SIZE_SHRINK_END
	_boven.autowrap_mode = TextServer.AUTOWRAP_OFF
	kop.add_child(_boven)
	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 24)
	vb.add_child(rij)
	_tekening = LesTekening.new()
	rij.add_child(_tekening)
	_midden = VBoxContainer.new()
	_midden.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_midden.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_midden.add_theme_constant_override("separation", 10)
	rij.add_child(_midden)
	_sterren = Control.new()
	_sterren.custom_minimum_size = Vector2(0, 90)
	_sterren.draw.connect(_teken_sterren)
	vb.add_child(_sterren)
	vb.move_child(_sterren, 1)
	_tekst = MenuStijl.tekst("", 24)
	_midden.add_child(_tekst)
	_knoppen = HBoxContainer.new()
	_knoppen.add_theme_constant_override("separation", 12)
	vb.add_child(_knoppen)
	_bg.visible = false
	PadController.meld_menu(_bg, _terug)


func is_open() -> bool:
	return wat != ""


func dicht() -> void:
	wat = ""
	_bg.visible = false


func _open(soort: String, titel: String, boven := "") -> void:
	wat = soort
	_bg.visible = true
	_titel.text = titel
	_boven.text = boven
	_sterren.visible = soort in ["uitslag", "diploma"]
	_tekening.visible = soort in ["uitleg", "vraag"]
	_tekst.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _tekening.visible else HORIZONTAL_ALIGNMENT_CENTER
	_titel.horizontal_alignment = _tekst.horizontal_alignment
	for k: Node in _midden.get_children() + _knoppen.get_children():
		if k != _tekst:
			k.get_parent().remove_child(k)
			k.queue_free()


func _knop(t: String, icoon: String, doe: Callable, hoofd := false) -> MenuKnop:
	var b := MenuKnop.maak(t, icoon, MenuStijl.LEREN if hoofd else MenuStijl.RUSTIG, doe, 62.0, 21)
	_knoppen.add_child(b)
	if hoofd:
		_kies.call_deferred(b)
	return b


## Een kaart kan al vervangen zijn voordat de knop gekozen wordt.
func _kies(b: Variant) -> void:
	if is_instance_valid(b) and (b as Control).is_visible_in_tree():
		(b as Control).grab_focus()


# ---------------------------------------------------------------- uitleg

func uitleg(l: Dictionary) -> void:
	les = l
	_i = 0
	_kaart()


func _kaart() -> void:
	var alle: Array = les["uitleg"]
	var u: Dictionary = alle[_i]
	_open("uitleg", str(les["titel"]), "%d van %d" % [_i + 1, alle.size()])
	_tekening.toon(u["tekening"])
	_tekst.text = LesToets.tekst(u["tekst"])
	if _i > 0:
		_knop("Vorige", "terug", func() -> void: _blader(-1))
	else:
		_knop("Terug", "terug", func() -> void: terug.emit())
	if _i < alle.size() - 1:
		_knop("Volgende", "verder", func() -> void: _blader(1), true)
	elif les.has("vragen"):
		_knop("Vragen", "verder", _begin_vragen, true)
	else:
		_vaar_knoppen()


func _vaar_knoppen() -> void:
	if not les.get("examen", false):
		_knop("Doe het voor", "zeiler", func() -> void: kijk.emit())
	_knop("Examen varen" if les.get("examen", false) else "Zelf varen", "zeilboot", func() -> void: begin.emit(), true)


func _blader(stap: int) -> void:
	_i += stap
	_kaart()


func _terug() -> void:
	if wat == "uitleg" and _i > 0:
		_blader(-1)
	else:
		terug.emit()


# ---------------------------------------------------------------- vragen

## Een fout antwoord krijgt uitleg en komt later terug. Je bent klaar als alles een keer goed is.
func _begin_vragen() -> void:
	_rij = (les["vragen"] as Array).duplicate()
	_fout = 0
	_vraag()


func _vraag() -> void:
	var v: Dictionary = _rij[0]
	_open("vraag", str(les["titel"]), "nog %d" % _rij.size())
	_tekening.toon(v.get("tekening", les["uitleg"][0]["tekening"]))
	_tekst.text = v["vraag"]
	var volgorde := range((v["opties"] as Array).size())
	volgorde.shuffle()      # anders staat het goede antwoord steeds op dezelfde plek
	for i: int in volgorde:
		var b := MenuKnop.maak(v["opties"][i], "", MenuStijl.LEREN, func() -> void: antwoord(i), 56.0, 18)
		var letter := MenuStijl.tekst("ABCD"[volgorde.find(i)], 24, MenuStijl.WIT, true)
		letter.position = Vector2(6, 6)
		letter.size = Vector2(44, 44)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(letter)
		_midden.add_child(b)
		if i == volgorde[0]:
			_kies.call_deferred(b)


func antwoord(i: int) -> void:
	var v: Dictionary = _rij.pop_front()
	var goed := i == int(v["juist"])
	if not goed:
		_fout += 1
		_rij.append(v)
	var boven := "nog %d" % _rij.size() if not _rij.is_empty() else "klaar"
	_open("vraag", "Goed!" if goed else "Nog niet goed", boven)
	_tekst.text = str(v["uitleg"]) + ("" if goed else "\n\nDeze vraag komt straks terug.")
	if not _rij.is_empty():
		_knop("Volgende vraag", "verder", _vraag, true)
	elif les.has("opdrachten"):
		_vaar_knoppen()
	else:
		_knop("Klaar", "vink", _vragen_klaar, true)


func _vragen_klaar() -> void:
	var n := 3 if _fout == 0 else 2 if _fout <= 2 else 1
	Leerlijn.bewaar(les, n, true)
	uitslag(les, n, true, [])


# ---------------------------------------------------------------- uitslag en diploma

func uitslag(l: Dictionary, aantal: int, gehaald: bool, tips: Array, oorzaak := {}) -> void:
	les = l
	var ex: bool = l.get("examen", false)
	_open("uitslag", ("Geslaagd!" if gehaald else "Bijna gehaald") if ex else ["", "Gelukt!", "Goed gedaan!", "Netjes gevaren!"][clampi(aantal, 1, 3)])
	_aantal = aantal
	_sterren_t = 0.0
	if not oorzaak.is_empty():      # één punt: wat er misging en hoe het beter kan
		_tekst.text = "%s\n\nVolgende keer: %s" % [LesToets.tekst(oorzaak["wat"]), LesToets.tekst(oorzaak["beter"])]
	elif not tips.is_empty():
		_tekst.text = "Volgende keer nog beter:\n" + "\n".join(tips.map(func(t: String) -> String: return LesToets.tekst(t)))
	else:
		_tekst.text = "Alles ging goed. Klaar voor de volgende les?" if not ex else "Alles netjes achter elkaar gevaren."
	_knop("Andere les", "boek", func() -> void: terug.emit())
	var straks := _straks()
	_knop("Nog een keer", "opnieuw", func() -> void: opnieuw.emit(), not gehaald or straks.is_empty())
	if gehaald and not straks.is_empty():
		_knop("Examen" if straks.get("examen", false) else "Volgende les", "verder", func() -> void: volgende.emit(straks), true)


## De les hierna in de rij, als die open is.
func _straks() -> Dictionary:
	var rij: Array = Leerlijn.niveau(int(les["niveau"]))["lessen"]
	var i := rij.find_custom(func(x: Dictionary) -> bool: return x["id"] == les["id"])
	if i + 1 < rij.size() and Leerlijn.les_open(rij[i + 1]):
		return rij[i + 1]
	return {}


func diploma(l: Dictionary, aantal: int) -> void:
	les = l
	var n := int(l["niveau"])
	_open("diploma", "Speldiploma WSA %d" % n)
	_aantal = aantal
	_sterren_t = 0.0
	var dag := Time.get_date_dict_from_system()
	var naam := SailorStore.load_name().strip_edges()
	_tekst.text = "%s het examen gehaald\nmet %s.\n\n%d-%d-%d" % [naam + " heeft" if naam != "" else "Je hebt", SpelerProfiel.toon_naam(), dag["day"], dag["month"], dag["year"]]
	if n < Leerlijn.NIVEAUS:
		_tekst.text += "\n\nWSA %d is nu open: %s" % [n + 1, str(Leerlijn.niveau(n + 1)["kort"])]
	_knop("Naar de lessen", "boek", func() -> void: terug.emit(), n == Leerlijn.NIVEAUS)
	if n < Leerlijn.NIVEAUS:
		_knop("Verder met WSA %d" % (n + 1), "verder", func() -> void: volgende.emit(Leerlijn.niveau(n + 1)["lessen"][0]), true)


func _process(dt: float) -> void:
	if _sterren.is_visible_in_tree() and _sterren_t < 3.0:
		_sterren_t += dt
		_sterren.queue_redraw()


## Drie sterren die één voor één verschijnen.
func _teken_sterren() -> void:
	for i in 3:
		var p := Vector2(_sterren.size.x * 0.5 + (i - 1) * 96.0, 46.0 - (8.0 if i == 1 else 0.0))
		var pts := PackedVector2Array()
		var f := clampf((_sterren_t - 0.25 - i * 0.35) * 4.0, 0.0, 1.0) if i < _aantal else 0.0
		var r := 38.0 * (1.0 + 0.35 * sin(PI * f)) if f > 0.0 else 38.0
		for k in 10:
			pts.append(p + Vector2.from_angle(-PI * 0.5 + k * PI * 0.2) * r * (1.0 if k % 2 == 0 else 0.45))
		_sterren.draw_colored_polygon(pts, MenuStijl.GEEL if f > 0.0 else MenuStijl.KNOP)
