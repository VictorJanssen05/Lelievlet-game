class_name InstelRegels
extends RefCounted
## Bouwstenen voor alle schermen waar je iets instelt: het instellingenscherm, het pauzemenu, het boordpaneel en
## het scherm vóór het uitvaren. Een regel volgt de velden van BeeldLijst en Voorkeuren (soort, opties, min, max, stap).
## Een regel leest zijn waarde met een Callable en zet hem met een Callable; ververs(doos) leest alles opnieuw.

const TEKST := Color(0.95, 0.96, 0.98)
const DIM := Color(0.72, 0.78, 0.86)
const GEEL := Color(1.0, 0.74, 0.40)
const ROOD := Color(0.75, 0.22, 0.17)
const KNOP := Color(0.16, 0.20, 0.31, 0.95)
const VLAK := Color(0.055, 0.080, 0.135, 0.94)


static func vak(kleur: Color, rond := 10, rand := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = kleur
	sb.set_corner_radius_all(rond)
	sb.set_content_margin_all(rand)
	return sb


static func tekst(t: String, maat := 16, kleur := TEKST) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", maat)
	l.add_theme_color_override("font_color", kleur)
	return l


## Tekst die over meer regels mag lopen.
static func alinea(t: String, maat := 14, kleur := DIM) -> Label:
	var l := tekst(t, maat, kleur)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func knop(t: String, hoofd := false, maat := 16) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", maat)
	kleur_knop(b, ROOD if hoofd else KNOP)
	return b


static func kleur_knop(b: Button, kleur: Color) -> void:
	b.add_theme_stylebox_override("normal", vak(kleur, 8, 8))
	b.add_theme_stylebox_override("hover", vak(kleur.lightened(0.14), 8, 8))
	b.add_theme_stylebox_override("pressed", vak(kleur.darkened(0.15), 8, 8))
	b.add_theme_stylebox_override("disabled", vak(Color(0.12, 0.14, 0.20, 0.7), 8, 8))
	var f := vak(Color.TRANSPARENT, 8, 8)
	f.draw_center = false
	f.set_border_width_all(2)
	f.border_color = GEEL
	b.add_theme_stylebox_override("focus", f)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.66))


## Rij knoppen waarvan er één gekozen is (zie kies_tab).
static func tabs(namen: Array, kies: Callable, maat := 15) -> HBoxContainer:
	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 4)
	for i in namen.size():
		var b := knop(str(namen[i]), false, maat)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(kies.bind(i))
		rij.add_child(b)
	return rij


static func kies_tab(rij: HBoxContainer, i: int) -> void:
	for j in rij.get_child_count():
		var b: Button = rij.get_child(j)
		kleur_knop(b, GEEL if i == j else KNOP)
		for st in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(st, Color(0.10, 0.09, 0.10) if i == j else TEKST)


## Eén instelling. d = velden zoals in BeeldLijst; toon = waarde -> tekst (alleen bij een schuif).
## smal: naam boven de knoppen, voor het boordpaneel.
static func regel(d: Dictionary, lees: Callable, zet: Callable, toon := Callable(), smal := false) -> Control:
	var doos: BoxContainer = VBoxContainer.new() if smal and d["soort"] != "aanuit" else HBoxContainer.new()
	doos.add_theme_constant_override("separation", 3 if smal else 18)
	var links := VBoxContainer.new()
	links.add_theme_constant_override("separation", 0)
	links.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	links.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	doos.add_child(links)
	var naam := tekst(str(d["naam"]), 14 if smal else 16)
	links.add_child(naam)
	if str(d.get("uitleg", "")) != "":
		links.add_child(alinea(str(d["uitleg"]), 12 if smal else 13))
	var lezer: Callable
	match d["soort"]:
		"aanuit":
			var c := CheckButton.new()
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			c.add_theme_color_override("button_checked_color", GEEL)
			c.add_theme_color_override("button_unchecked_color", Color(1.9, 2.0, 2.2))      # anders zie je op donker alleen het bolletje
			c.toggled.connect(func(aan: bool) -> void: zet.call(aan))
			doos.add_child(c)
			lezer = func() -> void: c.set_pressed_no_signal(bool(lees.call()))
		"schuif":
			lezer = _schuif(doos, naam, d, lees, zet, toon, smal)
		_:
			lezer = _keuze(doos, d["opties"], lees, zet, smal)
	doos.set_meta("ververs", lezer)
	lezer.call()
	return doos


static func ververs(n: Node) -> void:
	for k in n.get_children():
		if k.has_meta("ververs"):
			(k.get_meta("ververs") as Callable).call()
		else:
			ververs(k)


static func leeg(n: Node) -> void:
	for k in n.get_children():
		n.remove_child(k)
		k.queue_free()


static func _schuif(doos: BoxContainer, naam: Label, d: Dictionary, lees: Callable, zet: Callable, toon: Callable, smal: bool) -> Callable:
	var s := HSlider.new()
	s.min_value = d["min"]
	s.max_value = d["max"]
	s.step = d["stap"]
	s.custom_minimum_size = Vector2(0 if smal else 230, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.scrollable = false      # anders verzet je hem bij het scrollen door de lijst
	var w: Label = naam if smal else tekst("", 14, GEEL)
	var schrijf := func(v: float) -> void:
		var t := str(toon.call(v)) if toon.is_valid() else "%d%%" % roundi(v * 100.0)
		if smal:
			naam.text = "%s: %s" % [d["naam"], t]
		else:
			w.text = t
	var st := {"sleept": false, "zelf": false}
	s.drag_started.connect(func() -> void: st["sleept"] = true)
	s.drag_ended.connect(func(_anders: bool) -> void:
		st["sleept"] = false
		zet.call(s.value))
	s.value_changed.connect(func(v: float) -> void:
		schrijf.call(v)
		# tijdens het varen telt elke stand meteen; in het instellingenscherm pas bij loslaten (sommige zijn zwaar)
		if not st["zelf"] and (smal or not st["sleept"]):
			zet.call(v))
	doos.add_child(s)
	if not smal:
		w.custom_minimum_size = Vector2(84, 0)
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		doos.add_child(w)
	return func() -> void:
		if not st["sleept"]:
			st["zelf"] = true
			s.value = float(lees.call())
			st["zelf"] = false
			schrijf.call(s.value)


static func _keuze(doos: BoxContainer, opties: Array, lees: Callable, zet: Callable, smal: bool) -> Callable:
	var lengte := 0
	for o: Array in opties:
		lengte += str(o[1]).length()
	if opties.size() <= (4 if smal else 5) and lengte <= (26 if smal else 40):
		var kies := func(i: int) -> void:
			zet.call(opties[i][0])
			(doos.get_meta("ververs") as Callable).call()
		var ks := tabs(opties.map(func(o: Array) -> String: return o[1]), kies, 13 if smal else 14)
		if not smal:
			ks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ks.custom_minimum_size = Vector2(332, 0)
		doos.add_child(ks)
		return func() -> void: kies_tab(ks, _plek(opties, lees.call()))
	# veel of lange opties: bladeren met twee knoppen
	var rij := HBoxContainer.new()
	rij.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rij.add_theme_constant_override("separation", 4)
	var t := tekst("", 14 if smal else 15)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.custom_minimum_size = Vector2(0 if smal else 240, 0)
	for stap: int in [-1, 1]:
		var b := knop("<" if stap < 0 else ">", false, 15)
		b.custom_minimum_size = Vector2(40, 0)
		b.pressed.connect(func() -> void:
			zet.call(opties[posmod(_plek(opties, lees.call()) + stap, opties.size())][0])
			(doos.get_meta("ververs") as Callable).call())
		if stap > 0:
			rij.add_child(t)
		rij.add_child(b)
	doos.add_child(rij)
	return func() -> void: t.text = str(opties[_plek(opties, lees.call())][1])


static func _plek(opties: Array, w: Variant) -> int:
	for i in opties.size():
		var o: Variant = opties[i][0]
		if o is String or w is String:
			if str(o) == str(w):
				return i
		elif is_equal_approx(float(o), float(w)):
			return i
	return 0
