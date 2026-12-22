class_name ActieWiel
extends CanvasLayer
## Keuzewiel voor de controller: L3 vasthouden, met de rechterstick aanwijzen, L3 loslaten = doen. Je vaart gewoon door.
## Dit tekent het wiel en onthoudt de keuze; PadController regelt de knoppen, WielBladen bepaalt wat erin staat.

const RAND := 0.45                # zo ver moet de stick uit het midden om iets aan te wijzen
const VAK := Color(0.055, 0.080, 0.135, 0.86)
const VAK_KIES := Color(0.75, 0.22, 0.17, 0.95)

var bladen: Array = []
var blad := 0
var keuze := -1
var _scene: Node
var _vlak: Control


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vlak = Control.new()
	_vlak.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vlak.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vlak.draw.connect(_teken)
	add_child(_vlak)
	visible = false


func is_open() -> bool:
	return visible


func open(scene: Node) -> void:
	_scene = scene
	blad = 0
	keuze = -1
	visible = true
	ververs()


func sluit() -> void:
	visible = false
	keuze = -1
	bladen = []
	_scene = null


func ververs() -> void:
	bladen = WielBladen.voor(_scene)
	blad = clampi(blad, 0, bladen.size() - 1)
	if keuze >= knoppen().size():
		keuze = -1
	_vlak.queue_redraw()


func knoppen() -> Array:
	return bladen[blad]["knoppen"] if not bladen.is_empty() else []


## De aangewezen knop ({} = niets).
func gekozen() -> Dictionary:
	return knoppen()[keuze] if keuze >= 0 and keuze < knoppen().size() else {}


func blader(d: int) -> void:
	blad = posmod(blad + d, bladen.size())
	keuze = -1
	_vlak.queue_redraw()


## Rechterstick (x rechts, y omlaag). Terug in het midden blijft je laatste keuze staan.
func wijs(r: Vector2) -> void:
	var n := knoppen().size()
	if r.length() < RAND or n == 0:
		return
	keuze = posmod(roundi((r.angle() + PI * 0.5) / (TAU / n)), n)


## Triggers op een trimknop: -1..1.
func schuif(hoeveel: float) -> void:
	var k := gekozen()
	if hoeveel == 0.0 or not k.has("schuif"):
		return
	var s: Dictionary = k["schuif"]
	var bereik: float = s["max"] - s["min"]
	s["zet"].call(clampf(float(s["lees"].call()) + hoeveel * bereik * 0.5, s["min"], s["max"]))


# ---------------------------------------------------------------- tekenen

func _teken() -> void:
	if bladen.is_empty():
		return
	var s := _vlak.size.y / 720.0
	var mid := _vlak.size * 0.5
	var buiten := 262.0 * s
	var binnen := 122.0 * s
	var lijst := knoppen()
	var n := lijst.size()
	for i in n:
		var k: Dictionary = lijst[i]
		var a := -PI * 0.5 + TAU * i / n
		var h := PI / n
		var kies := i == keuze
		var r1 := buiten + (10.0 * s if kies else 0.0)
		_vlak.draw_colored_polygon(_boog(mid, binnen, r1, a - h, a + h, 2.5 * s), VAK_KIES if kies else VAK)
		if bool(k.get("aan", false)):
			_vlak.draw_arc(mid, r1 - 4.0 * s, a - h + 0.03, a + h - 0.03, 24, InstelRegels.GEEL, 4.0 * s, true)
		var stand := str(k.get("stand", ""))
		if k.has("schuif"):
			var sch: Dictionary = k["schuif"]
			var w := float(sch["lees"].call())
			stand = str(sch["toon"].call(w))
			var van := a - h + 0.08
			var tot := a + h - 0.08
			var deel := inverse_lerp(sch["min"], sch["max"], w)
			_vlak.draw_arc(mid, binnen + 10.0 * s, van, tot, 24, Color(1, 1, 1, 0.2), 6.0 * s, true)
			if deel > 0.01:
				_vlak.draw_arc(mid, binnen + 10.0 * s, van, lerpf(van, tot, deel), 24, InstelRegels.GEEL, 6.0 * s, true)
		var plek := mid + Vector2.from_angle(a) * (binnen + buiten) * 0.5
		var breed := minf(132.0, TAU * 192.0 / n - 22.0) * s
		var hoog := _hoogte(k["naam"], 16.0 * s, breed)
		var sub := _hoogte(stand, 13.0 * s, breed) if stand != "" else 0.0
		var y := plek.y - (hoog + sub) * 0.5
		_tekst(k["naam"], plek.x, y, 16.0 * s, breed, Color.WHITE)
		if stand != "":
			_tekst(stand, plek.x, y + hoog, 13.0 * s, breed, Color.WHITE if kies else InstelRegels.DIM)
	_vlak.draw_circle(mid, binnen - 8.0 * s, Color(VAK, 0.92))
	var breed_m := 186.0 * s
	var k := gekozen()
	_tekst(bladen[blad]["titel"], mid.x, mid.y - 66.0 * s, 17.0 * s, breed_m, InstelRegels.GEEL)
	var uitleg := "rechterstick = kiezen"
	if k.has("schuif"):
		uitleg = "%s minder  ·  %s meer" % [Pad.naam(Pad.TRIGGER_L), Pad.naam(Pad.TRIGGER_R)]
	elif not k.is_empty():
		uitleg = "%s loslaten = doen\n%s = doen en open houden" % [Pad.naam(JOY_BUTTON_LEFT_STICK), Pad.naam(JOY_BUTTON_A)]
	_tekst(uitleg, mid.x, mid.y - 14.0 * s, 13.0 * s, breed_m, InstelRegels.TEKST)
	for i in bladen.size():
		var x := mid.x + (i - (bladen.size() - 1) * 0.5) * 16.0 * s
		_vlak.draw_circle(Vector2(x, mid.y + 48.0 * s), (5.0 if i == blad else 3.5) * s, InstelRegels.GEEL if i == blad else Color(1, 1, 1, 0.4))
	_tekst("%s = sluiten" % Pad.naam(JOY_BUTTON_B), mid.x, mid.y + 62.0 * s, 13.0 * s, breed_m, InstelRegels.DIM)
	# welk blad er links en rechts naast zit
	for d: int in [-1, 1]:
		var naast: String = bladen[posmod(blad + d, bladen.size())]["titel"]
		var t := "%s  %s" % ([Pad.naam(JOY_BUTTON_LEFT_SHOULDER), naast] if d < 0 else [naast, Pad.naam(JOY_BUTTON_RIGHT_SHOULDER)])
		var x := mid.x + d * 370.0 * s
		var maat := 15.0 * s
		var vak := Rect2(x - 88.0 * s, mid.y - 24.0 * s, 176.0 * s, 48.0 * s)
		_vlak.draw_style_box(InstelRegels.vak(VAK, int(10.0 * s)), vak)
		_tekst(t, x, mid.y - _hoogte(t, maat, 164.0 * s) * 0.5, maat, 164.0 * s, InstelRegels.TEKST)


## Stuk van een ring, met overal evenveel ruimte tot de buren.
static func _boog(mid: Vector2, r0: float, r1: float, van: float, tot: float, ruimte: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 21:
		p.append(mid + Vector2.from_angle(lerpf(van + ruimte / r1, tot - ruimte / r1, i / 20.0)) * r1)
	for i in 21:
		p.append(mid + Vector2.from_angle(lerpf(tot - ruimte / r0, van + ruimte / r0, i / 20.0)) * r0)
	return p


func _hoogte(t: String, maat: float, breed: float) -> float:
	return _vlak.get_theme_default_font().get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, breed, int(maat)).y


func _tekst(t: String, x: float, boven: float, maat: float, breed: float, kleur: Color) -> void:
	var f := _vlak.get_theme_default_font()
	_vlak.draw_multiline_string(f, Vector2(x - breed * 0.5, boven + f.get_ascent(int(maat))), t, HORIZONTAL_ALIGNMENT_CENTER, breed, int(maat), -1, kleur)
