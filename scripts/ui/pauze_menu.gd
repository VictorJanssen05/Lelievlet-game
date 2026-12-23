class_name PauzeMenu
extends CanvasLayer
## Het menu onder Esc (en de Menu-knop van de controller), overal hetzelfde: spel, Manoeuvre-Lab en bootonderdelen.
## Het spel staat dan stil; alleen bij samen zeilen loopt het door.
## Een scène vult aan met menu_regels() -> [[tekst, Callable], ...] en eventueel menu_opdracht() -> String.
## PadController maakt er één; openen: PauzeMenu.open_voor(scene).

## Plaatje bij een regel, naar het begin van de tekst.
const ICONEN: Array[Array] = [["Verder", "verder"], ["Instellingen", "tandwiel"], ["Naar het hoofdmenu", "huis"], ["Spel verlaten", "huis"],
	["Parkoers opnieuw", "opnieuw"], ["Ander parkoers", "route"], ["Parkoers kiezen", "route"], ["Parkoers stoppen", "zeilboot"], ["Wedstrijd stoppen", "zeilboot"],
	["Race", "beker"], ["Bootnamen", "potlood"], ["Boordpaneel", "wind"], ["Nu jij", "zeilboot"], ["Uitleg", "boek"], ["Andere les", "boek"], ["Terug naar de uitleg", "boek"], ["", "opnieuw"]]

var instellingen: InstellingenUi
var _bg: ColorRect
var _titel: Label
var _sub: Label
var _knoppen: VBoxContainer
var _kaart: Control
var _open := false
var _rechtstreeks := false       # alleen instellingen getoond (H): daarna meteen terug naar het spel


static func huidig(boom: SceneTree) -> PauzeMenu:
	var pc := boom.root.get_node_or_null("PadController") as PadController
	return pc.menu if pc != null else null


static func open_voor(scene: Node, titel := "") -> void:
	var m := huidig(scene.get_tree())
	if m != null and not m.is_open():
		m.open(scene, titel)


static func open_instellingen(scene: Node, tab: int) -> void:
	open_voor(scene)
	var m := huidig(scene.get_tree())
	if m != null and not m.instellingen.is_open():
		m._naar_instellingen(tab)
		m._rechtstreeks = true


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0.03, 0.05, 0.09, 0.55)
	_bg.theme = MenuStijl.thema()
	add_child(_bg)
	_kaart = CenterContainer.new()
	_kaart.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.add_child(_kaart)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(420, 0)
	p.add_theme_stylebox_override("panel", InstelRegels.vak(InstelRegels.VLAK, 14, 22))
	_kaart.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)
	_titel = MenuStijl.tekst("", 30, MenuStijl.WIT, true)
	vb.add_child(_titel)
	_sub = InstelRegels.alinea("", 16)
	vb.add_child(_sub)
	_knoppen = VBoxContainer.new()
	_knoppen.add_theme_constant_override("separation", 8)
	vb.add_child(_knoppen)
	_bg.visible = false
	PadController.meld_menu(_bg, sluit)
	instellingen = InstellingenUi.maak(self)
	instellingen.gesloten.connect(_terug_van_instellingen)


func is_open() -> bool:
	return _open


func open(scene: Node, titel := "") -> void:
	get_viewport().set_input_as_handled()      # anders sluit dezelfde druk op Esc het meteen weer
	_open = true
	_rechtstreeks = false
	_kaart.visible = true
	var samen: bool = scene.get("net_spel") != null
	_titel.text = titel if titel != "" else ("Menu" if samen else "Pauze")
	_sub.text = "Het spel loopt door." if samen else (str(scene.menu_opdracht()) if scene.has_method("menu_opdracht") else "")
	_sub.visible = _sub.text != ""
	InstelRegels.leeg(_knoppen)
	_regel("Verder", func() -> void: pass, true, true)
	if scene.has_method("menu_regels"):
		for r: Array in scene.menu_regels():
			_regel(r[0], r[1])
	_regel("Instellingen", _naar_instellingen.bind(-1), false)
	_regel("Spel verlaten" if samen else "Naar het hoofdmenu", _hoofdmenu)
	_bg.visible = true
	Toetsen.blok = true
	get_tree().paused = not samen
	(_knoppen.get_child(0) as Button).grab_focus()


func sluit() -> void:
	if not _open:
		return
	_open = false
	instellingen.sluit()
	_bg.visible = false
	Toetsen.blok = false
	get_tree().paused = false


func _regel(t: String, doe: Callable, dicht := true, hoofd := false) -> void:
	var icoon := "stip"
	for r: Array in ICONEN:
		if t.begins_with(r[0]):
			icoon = r[1]
			break
	var b := MenuKnop.maak(t, icoon, MenuStijl.ZEILEN if hoofd else MenuStijl.RUSTIG, Callable(), 56.0, 19)
	b.pressed.connect(func() -> void:
		if dicht:
			sluit()
		doe.call())
	_knoppen.add_child(b)


func _naar_instellingen(tab: int) -> void:
	_kaart.visible = false
	instellingen.open(tab)


func _terug_van_instellingen() -> void:
	_kaart.visible = true
	if _rechtstreeks:
		sluit()
	elif _open:
		for b: Button in _knoppen.get_children():
			if b.text == "Instellingen":
				b.grab_focus()


func _hoofdmenu() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.back_to_menu()


func _unhandled_input(ev: InputEvent) -> void:
	if _open and not instellingen.is_open() and ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		sluit()
