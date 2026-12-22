class_name QuizPaneel
extends CanvasLayer
## Vragen beantwoorden in het Manoeuvre-Lab, voor lessen die je niet kunt voorvaren: de onderdelen van de vlet (M01),
## de voorrangsregels (M16) en afmeren en peilen (M21). Een fout antwoord krijgt uitleg en komt later terug; je bent
## klaar als je alle vragen een keer goed hebt.

signal klaar(fouten: int)
signal terug

const SOORTEN := ["quiz_onderdelen", "bpr_quiz"]
const GOED := Color("#7dffb0")
const FOUT := Color("#ffb0a5")

var vragen: Array = []          # [{titel, vraag, opties, juist, uitleg}]
var nu := {}                    # de vraag in beeld
var fouten := 0
var _rij: Array = []            # wat nog goed beantwoord moet worden
var _kop: Label
var _vraag: Label
var _knoppen: VBoxContainer
var _uitleg: Label
var _verder: Button
var _beantwoord := false


static func past_bij(les: Dictionary) -> bool:
	return str(les.get("oefen_criteria", {}).get("type", "")) in SOORTEN and not vragen_uit(les).is_empty()


## De vragen van een les. M01 heeft alleen onderdelen met uitleg: daar raad je bij de uitleg het goede onderdeel.
static func vragen_uit(les: Dictionary, toeval: RandomNumberGenerator = null) -> Array:
	var uit := []
	for v: Dictionary in les.get("bpr_situaties", les.get("quiz_vragen", [])):
		uit.append({"titel": str(v["titel"]), "vraag": str(v["vraag"]), "opties": v["opties"], "juist": int(v["juist_index"]),
			"uitleg": str(v["uitleg"]) + (" (BPR %s)" % v["artikel"] if v.has("artikel") else "")})
	if not uit.is_empty():
		return uit
	var rng := toeval if toeval != null else RandomNumberGenerator.new()
	var delen: Array = (les.get("tour_onderdelen", []) as Array).duplicate()
	if delen.size() < 3:
		return []
	_schud(delen, rng)
	var aantal := mini(delen.size(), maxi(1, int(les.get("oefen_criteria", {}).get("aantal_onderdelen", 5))))
	for i in aantal:
		var opties := [delen[i]["naam"], delen[(i + 1) % delen.size()]["naam"], delen[(i + 2) % delen.size()]["naam"]]
		var goed: String = opties[0]
		_schud(opties, rng)
		uit.append({"titel": "Vraag %d van %d" % [i + 1, aantal], "vraag": "Welk onderdeel is dit?\n\n" + str(delen[i]["uitleg"]),
			"opties": opties, "juist": opties.find(goed), "uitleg": "Dit is: %s." % goed})
	return uit


static func _schud(lijst: Array, rng: RandomNumberGenerator) -> void:
	for i in range(lijst.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = lijst[i]
		lijst[i] = lijst[j]
		lijst[j] = t


func _ready() -> void:
	layer = 15
	var m := CourseUiStyle.modal(620.0)
	add_child(m[0])
	PadController.meld_menu(m[0], func() -> void: terug.emit())
	var vb: VBoxContainer = m[1]
	_kop = CourseUiStyle.label("", 18, CourseUiStyle.GOLD)
	_vraag = CourseUiStyle.label("", 17)
	_uitleg = CourseUiStyle.label("", 15)
	for l: Label in [_kop, _vraag, _uitleg]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 590.0
	_knoppen = VBoxContainer.new()
	_knoppen.add_theme_constant_override("separation", 8)
	vb.add_child(_kop)
	vb.add_child(_vraag)
	vb.add_child(_knoppen)
	vb.add_child(_uitleg)
	var rij := HBoxContainer.new()
	rij.add_theme_constant_override("separation", 8)
	vb.add_child(rij)
	_verder = _knop("Verder", true)
	_verder.pressed.connect(verder)
	rij.add_child(_verder)
	var weg := _knop("Terug naar de uitleg")
	weg.pressed.connect(func() -> void: terug.emit())
	rij.add_child(weg)


func begin(les: Dictionary) -> void:
	vragen = vragen_uit(les)
	_rij = vragen.duplicate()
	fouten = 0
	_toon()


func antwoord(i: int) -> void:
	if _beantwoord or nu.is_empty():
		return
	_beantwoord = true
	var goed: bool = i == int(nu["juist"])
	_rij.pop_front()
	if not goed:
		fouten += 1
		_rij.append(nu)
	for k in _knoppen.get_child_count():
		var b: Button = _knoppen.get_child(k)
		b.disabled = true
		if k == int(nu["juist"]) or k == i:
			b.add_theme_color_override("font_disabled_color", GOED if k == int(nu["juist"]) else FOUT)
	_uitleg.text = ("Goed! " if goed else "Dat is niet goed. ") + str(nu["uitleg"]) + ("" if goed else " Deze vraag komt straks terug.")
	_uitleg.add_theme_color_override("font_color", GOED if goed else FOUT)
	_verder.visible = true
	_verder.text = "Klaar" if _rij.is_empty() else "Volgende vraag"
	_verder.grab_focus.call_deferred()


func verder() -> void:
	if not _beantwoord:
		return
	if _rij.is_empty():
		klaar.emit(fouten)
	else:
		_toon()


func _toon() -> void:
	nu = _rij[0]
	_beantwoord = false
	_kop.text = "%s   (nog %d)" % [nu["titel"], _rij.size()]
	_vraag.text = str(nu["vraag"])
	_uitleg.text = ""
	_verder.visible = false
	for b in _knoppen.get_children():
		_knoppen.remove_child(b)
		b.queue_free()
	for i in (nu["opties"] as Array).size():
		var b := _knop(str(nu["opties"][i]))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = 590.0
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(antwoord.bind(i))
		_knoppen.add_child(b)
	(_knoppen.get_child(0) as Button).grab_focus.call_deferred()


func _knop(t: String, accent := false) -> Button:
	var b := CourseUiStyle.button(t, 15, accent)
	b.focus_mode = Control.FOCUS_ALL
	return b
