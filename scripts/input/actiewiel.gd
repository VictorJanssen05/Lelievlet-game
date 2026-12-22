class_name ActieWiel
extends CanvasLayer
## Keuzewiel voor de controller: L3 vasthouden, met de rechterstick aanwijzen, L3 loslaten = doen. Je vaart gewoon door.
## Het is een doorzichtige ring om je boot heen: het midden blijft leeg, zodat je de boot blijft zien. Uitleg staat ernaast.
## Dit tekent het wiel en onthoudt de keuze; PadController regelt de knoppen, WielBladen bepaalt wat erin staat.

const RAND := 0.45                # zo ver moet de stick uit het midden om iets aan te wijzen
const VAK := Color(0.055, 0.080, 0.135, 0.38)
const VAK_KIES := Color(0.75, 0.22, 0.17, 0.62)
const BINNEN := 205.0             # px bij een beeld van 720 hoog
const BUITEN := 325.0

var bladen: Array = []
var blad := 0
var keuze := -1
var _scene: Node
var _vlak: Control
var _mid := Vector2.ZERO        # midden van de ring: waar je boot in beeld is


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
	_mid = _boot_plek()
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
	_mid = _mid.lerp(_boot_plek(), 0.15)      # rustig volgen, niet meedeinen met elke golf
	_vlak.queue_redraw()


## Waar je boot in beeld is, zo dat de ring er helemaal op past. Aan boord (camera) gewoon het midden.
func _boot_plek() -> Vector2:
	var midden := _vlak.size * 0.5
	var cam := _scene.get("camera") as Camera3D
	if cam == null or int(_scene.get("cam_mode")) == 2:
		return midden
	var p: Vector3 = _scene.phys.pos + Vector3(0.0, 1.8, 0.0)
	if _scene.op_schip():
		p = _scene.schip_nu().cam_target()
	elif _scene.tender != null and _scene.tender.driving:
		p = _scene.tender.rib.pos + Vector3(0.0, 0.6, 0.0)
	if cam.is_position_behind(p):
		return midden
	var rand := Vector2.ONE * minf(BUITEN + 12.0, 350.0) * _vlak.size.y / 720.0
	return cam.unproject_position(p).clamp(rand.min(midden), (_vlak.size - rand).max(midden))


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
	var mid := _mid
	var buiten := BUITEN * s
	var binnen := BINNEN * s
	var lijst := knoppen()
	var n := lijst.size()
	for i in n:
		var k: Dictionary = lijst[i]
		var a := -PI * 0.5 + TAU * i / n
		var h := PI / n
		var kies := i == keuze
		var r1 := buiten + (10.0 * s if kies else 0.0)
		var vorm := _boog(mid, binnen, r1, a - h, a + h, 2.5 * s)
		_vlak.draw_colored_polygon(vorm, VAK_KIES if kies else VAK)
		vorm.append(vorm[0])
		_vlak.draw_polyline(vorm, Color(1, 1, 1, 0.28), 1.5 * s, true)
		if bool(k.get("aan", false)):
			_vlak.draw_arc(mid, r1 - 4.0 * s, a - h + 0.03, a + h - 0.03, 24, InstelRegels.GEEL, 4.0 * s, true)
		var stand := str(k.get("stand", "")) if kies else ""      # het icoon zegt genoeg; de rest pas als je hem aanwijst
		if k.has("schuif"):
			var sch: Dictionary = k["schuif"]
			var w := float(sch["lees"].call())
			stand = str(sch["toon"].call(w))
			var van := a - h + 0.08
			var tot := a + h - 0.08
			var deel := inverse_lerp(sch["min"], sch["max"], w)
			_vlak.draw_arc(mid, binnen + 10.0 * s, van, tot, 24, Color(1, 1, 1, 0.3), 6.0 * s, true)
			if deel > 0.01:
				_vlak.draw_arc(mid, binnen + 10.0 * s, van, lerpf(van, tot, deel), 24, InstelRegels.GEEL, 6.0 * s, true)
		var plek := mid + Vector2.from_angle(a) * (binnen + buiten) * 0.5
		var breed := minf(118.0, TAU * 265.0 / n - 24.0) * s
		var hoog := _hoogte(k["naam"], 13.0 * s, breed)
		var sub := _hoogte(stand, 12.0 * s, breed) if stand != "" else 0.0
		var icoon := (29.0 if kies else 26.0) * s
		var y := plek.y - (hoog + sub + icoon * 2.0 + 4.0 * s) * 0.5
		WielIconen.teken(_vlak, k["icoon"], Vector2(plek.x, y + icoon), icoon)
		y += icoon * 2.0 + 4.0 * s
		_tekst(k["naam"], plek.x, y, 13.0 * s, breed, Color.WHITE)
		if stand != "":
			_tekst(stand, plek.x, y + hoog, 12.0 * s, breed, InstelRegels.GEEL)
	_naast(mid, buiten, s)


## Klein bord naast de ring: welk blad, wat de knoppen doen en wat er links en rechts naast zit.
func _naast(mid: Vector2, buiten: float, s: float) -> void:
	var k := gekozen()
	var uitleg := "rechterstick = kiezen"
	if k.has("schuif"):
		uitleg = "%s minder · %s meer" % [Pad.naam(Pad.TRIGGER_L), Pad.naam(Pad.TRIGGER_R)]
	elif not k.is_empty():
		uitleg = "%s loslaten = doen\n%s = doen en open houden" % [Pad.naam(JOY_BUTTON_LEFT_STICK), Pad.naam(JOY_BUTTON_A)]
	var n := bladen.size()
	var b := 176.0 * s
	# links van de ring, of rechts als daar geen ruimte is; altijd in beeld
	var x := mid.x - buiten - 16.0 * s - b * 0.5
	if x - b * 0.5 < 6.0 * s:
		x = mid.x + buiten + 16.0 * s + b * 0.5
	x = clampf(x, b * 0.5 + 6.0 * s, _vlak.size.x - b * 0.5 - 6.0 * s)
	var y := mid.y - 78.0 * s
	_vlak.draw_style_box(InstelRegels.vak(Color(VAK, 0.5), int(10.0 * s)), Rect2(x - b * 0.5, y, b, 156.0 * s))
	_tekst(bladen[blad]["titel"], x, y + 8.0 * s, 17.0 * s, b, InstelRegels.GEEL)
	for i in n:
		_vlak.draw_circle(Vector2(x + (i - (n - 1) * 0.5) * 16.0 * s, y + 42.0 * s), (5.0 if i == blad else 3.5) * s, InstelRegels.GEEL if i == blad else Color(1, 1, 1, 0.5))
	_tekst(uitleg, x, y + 54.0 * s, 13.0 * s, b, InstelRegels.TEKST)
	_tekst("%s  %s\n%s  %s\n%s  sluiten" % [Pad.naam(JOY_BUTTON_RIGHT_SHOULDER), bladen[posmod(blad + 1, n)]["titel"],
		Pad.naam(JOY_BUTTON_LEFT_SHOULDER), bladen[posmod(blad - 1, n)]["titel"], Pad.naam(JOY_BUTTON_B)], x, y + 96.0 * s, 13.0 * s, b, InstelRegels.TEKST)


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
	# donker randje: leesbaar op het doorzichtige vak, ook boven licht water
	_vlak.draw_multiline_string_outline(f, Vector2(x - breed * 0.5, boven + f.get_ascent(int(maat))), t, HORIZONTAL_ALIGNMENT_CENTER, breed, int(maat), -1, maxi(int(maat * 0.3), 3), Color(0, 0, 0, 0.8))
	_vlak.draw_multiline_string(f, Vector2(x - breed * 0.5, boven + f.get_ascent(int(maat))), t, HORIZONTAL_ALIGNMENT_CENTER, breed, int(maat), -1, kleur)
