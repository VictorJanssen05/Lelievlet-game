class_name MenuStijl
extends RefCounted
## Hoe de menu's eruitzien: ronde letter, grote knoppen, één kleur per onderdeel. Regels: een plaatje bij elke knop,
## hooguit een paar woorden, en altijd duidelijk welke knop gekozen is.

const ACHTER := Color("#0c1c29")
const KNOP := Color("#17364a")
const KNOP_LICHT := Color("#20485f")
const WIT := Color("#fff8ec")
const DIM := Color("#a9c0cf")
const GEEL := Color("#ffc24d")

const ZEILEN := Color("#c93d2e")
const LEREN := Color("#c2661a")
const PARKOERS := Color("#26804f")
const WEDSTRIJD := Color("#2a6cb5")
const SAMEN := Color("#7b4fb8")
const RUSTIG := Color("#3a6078")

static var _thema: Theme


static func letter(dik := false) -> Font:
	return load("res://assets/fonts/fredoka-%d.woff2" % (600 if dik else 500))


## Zet dit op de bovenste Control van een menu; alles eronder krijgt dan de ronde letter en een brede schuifbalk.
static func thema() -> Theme:
	if _thema == null:
		_thema = Theme.new()
		_thema.default_font = letter()
		_thema.set_stylebox("scroll", "VScrollBar", _balk(Color(1, 1, 1, 0.08)))
		_thema.set_stylebox("grabber", "VScrollBar", _balk(Color(GEEL, 0.75)))
		_thema.set_stylebox("grabber_highlight", "VScrollBar", _balk(GEEL))
		_thema.set_stylebox("grabber_pressed", "VScrollBar", _balk(GEEL))
		for st in ["normal", "focus"]:
			var v := vak(Color("#0a1721"), 10, 10)
			if st == "focus":
				v.draw_center = false
			v.border_color = GEEL if st == "focus" else RUSTIG
			v.set_border_width_all(2)
			_thema.set_stylebox(st, "LineEdit", v)
	return _thema


static func _balk(kleur: Color) -> StyleBoxFlat:
	var b := vak(kleur, 5, 0)
	b.content_margin_left = 5
	b.content_margin_right = 5
	return b


static func vak(kleur: Color, rond := 14, rand := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = kleur
	sb.set_corner_radius_all(rond)
	sb.set_content_margin_all(rand)
	return sb


static func tekst(t: String, maat := 18, kleur := WIT, dik := false) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", maat)
	l.add_theme_color_override("font_color", kleur)
	if dik:
		l.add_theme_font_override("font", letter(true))
	return l
