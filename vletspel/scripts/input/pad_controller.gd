class_name PadController
extends Node
## Maakt het hele spel speelbaar met een controller. Kijkt in welke situatie je zit en vertaalt knoppen naar de
## toetsen die het spel al kent, zodat alle bestaande afhandeling (boot, RIB, lopen, parkoers) blijft werken:
##   zeilen / lopen / rib   knoppen = toetsen uit KNOPPEN, sticks en triggers analoog via Pad
##   actiewiel              L3 vasthouden aan boord: keuzewiel met alle knoppen die niet op de controller passen (ActieWiel)
##   menu                   stick of pijltjes = keuze verplaatsen, A = kiezen, B = terug
##   aanwijzer / demo       linkerstick beweegt de muis, A = klikken (parkoers-editor, bootonderdelen, Manoeuvre-Lab)
## Een scène met eigen besturing geeft zijn situatie door met `pad_situatie() -> String`; anders is het een menu.
## Schermen die over het spel heen komen, melden zich met meld_menu(). Aanmaken: PadController.start(get_tree()).

const APPARAAT := 99                # kenmerk van onze eigen nagemaakte toetsen en muis
const GROEP := "pad_menu"
const KNOPPEN := {
	"zeilen": {JOY_BUTTON_A: KEY_F, JOY_BUTTON_B: KEY_Z, JOY_BUTTON_X: KEY_ENTER, JOY_BUTTON_Y: KEY_C,
		JOY_BUTTON_LEFT_SHOULDER: KEY_E, JOY_BUTTON_RIGHT_SHOULDER: KEY_S,
		JOY_BUTTON_DPAD_LEFT: KEY_N, JOY_BUTTON_DPAD_RIGHT: KEY_M, JOY_BUTTON_DPAD_UP: KEY_I, JOY_BUTTON_DPAD_DOWN: KEY_J},
	"lopen": {JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_B: KEY_SHIFT, JOY_BUTTON_Y: KEY_C},
	"klussen": {JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_B: KEY_ENTER, JOY_BUTTON_X: KEY_E, JOY_BUTTON_Y: KEY_F,
		JOY_BUTTON_LEFT_SHOULDER: KEY_Q, JOY_BUTTON_RIGHT_SHOULDER: KEY_TAB},
	"rib": {JOY_BUTTON_X: KEY_ENTER, JOY_BUTTON_Y: KEY_C, JOY_BUTTON_LEFT_SHOULDER: KEY_Q, JOY_BUTTON_RIGHT_SHOULDER: KEY_E},
	"lab": {JOY_BUTTON_A: KEY_F, JOY_BUTTON_B: KEY_Z, JOY_BUTTON_X: KEY_R, JOY_BUTTON_Y: KEY_C,
		JOY_BUTTON_LEFT_SHOULDER: KEY_E, JOY_BUTTON_RIGHT_SHOULDER: KEY_S},
	"demo": {JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_X: KEY_SPACE, JOY_BUTTON_Y: KEY_C,
		JOY_BUTTON_LEFT_SHOULDER: KEY_LEFT, JOY_BUTTON_RIGHT_SHOULDER: KEY_RIGHT},
	"aanwijzer": {JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_X: KEY_DELETE},
}
const RICHTING := {JOY_BUTTON_DPAD_UP: "ui_up", JOY_BUTTON_DPAD_DOWN: "ui_down", JOY_BUTTON_DPAD_LEFT: "ui_left", JOY_BUTTON_DPAD_RIGHT: "ui_right"}
const SPELEN := ["zeilen", "lopen", "klussen", "rib", "lab"]
const WIEL_NA := 0.2                # s: L3 korter indrukken = tik (vanzelf uitzitten), langer = actiewiel
const ZOOM := [7.0, 12.0, 20.0, 32.0]

var menu: PauzeMenu
var lagen: PadLagen
var wiel: ActieWiel
var _l3_t := 0.0                    # hoe lang L3 al ingedrukt is (0 = niet)
var _kort := {}                     # toets -> s: door het actiewiel nog even vastgehouden (hoorn)
var _echo := 0                      # frames tot we een melding herhalen die het spel nu niet toont
var _vast := {}                     # knop -> toets die nu ingedrukt is
var _lab_muis := false              # aanwijzer aan tijdens "Nu jij!" in het Manoeuvre-Lab
var _klik := false
var _laatst := 0                    # ms: laatste keer dat de controller iets deed
var _muisweg := 0.0
var _muis := Vector2.ZERO
var _muis_klaar := false
var _wiel := 0.0
var _nav := ""
var _nav_t := 0.0
var _rest := 0.0                    # halve pixels bij het schuiven met de rechterstick
var _vorige := ""
var _scene: Node = null
var _focus: Control = null
var _focus_plek := Vector2.ZERO


## Eén keer per spel; elke scène mag dit roepen.
static func start(tree: SceneTree) -> void:
	if tree.root.get_node_or_null("PadController") != null or tree.root.has_meta("pad_controller"):
		return
	var c := PadController.new()
	c.name = "PadController"
	tree.root.set_meta("pad_controller", true)
	tree.root.add_child.call_deferred(c)


## Scherm aanmelden dat je met de controller bedient zolang het zichtbaar is. `terug` = wat B doet (leeg = Esc/annuleren).
static func meld_menu(c: Control, terug := Callable()) -> void:
	c.add_to_group(GROEP)
	if terug.is_valid():
		c.set_meta("pad_terug", terug)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	if "ignore_joypad_on_unfocused_application" in Input:
		Input.set("ignore_joypad_on_unfocused_application", true)
	menu = PauzeMenu.new()
	add_child(menu)
	lagen = PadLagen.new()
	add_child(lagen)
	wiel = ActieWiel.new()
	add_child(wiel)
	Input.joy_connection_changed.connect(_verbinding)
	Voorkeuren.luister(_voorkeuren)


func _voorkeuren() -> void:
	Voorkeuren.pas_toe(get_window())


func _exit_tree() -> void:
	Pad.actief = false
	_alles_los()
	get_tree().root.remove_meta("pad_controller")


# ---------------------------------------------------------------- welke situatie
func _menu_boven() -> Control:
	var beste: Control = null
	var laag := -999
	for n in get_tree().get_nodes_in_group(GROEP):
		var c := n as Control
		if c != null and c.is_visible_in_tree():
			var cl := c.get_canvas_layer_node()
			var l := cl.layer if cl != null else 0
			if l >= laag:
				laag = l
				beste = c
	return beste


func situatie() -> String:
	if _menu_boven() != null:
		return "menu"
	var s := get_tree().current_scene
	if s == null or not s.has_method("pad_situatie"):
		return "menu"
	var wat: String = s.pad_situatie()
	return "demo" if wat == "lab" and _lab_muis else wat


func _zet_actief(apparaat: int) -> void:
	_laatst = Time.get_ticks_msec()
	_muisweg = 0.0
	Pad.apparaat = apparaat
	Pad.stijl = Pad.stijl_van(Input.get_joy_name(apparaat))
	if not Pad.actief:
		Pad.actief = true
		var s := get_tree().current_scene
		if s != null and s.has_method("pad_situatie"):
			lagen.tip("Controller aan  ·  %s = menu  ·  %s = alle knoppen" % [Pad.naam(JOY_BUTTON_START), Pad.naam(JOY_BUTTON_BACK)])


func _zet_uit() -> void:
	if Pad.actief:
		Pad.actief = false
		_alles_los()


func _verbinding(apparaat: int, aan: bool) -> void:
	if aan or not Pad.actief or apparaat != Pad.apparaat:
		return
	var spelen := situatie() in SPELEN
	_zet_uit()
	if spelen and get_tree().current_scene.has_method("in_vlet"):
		menu.open(get_tree().current_scene, "Controller losgekoppeld")


# ---------------------------------------------------------------- knoppen
func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton:
		if ev.pressed:
			_zet_actief(ev.device)
		if ev.device == Pad.apparaat:
			_knop(ev.button_index, ev.pressed)
		get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadMotion:
		if absf(ev.axis_value) > 0.5:
			_zet_actief(ev.device)
		get_viewport().set_input_as_handled()
	elif ev.device == APPARAAT:
		return
	elif ev is InputEventKey or ev is InputEventMouseButton:
		if ev.pressed:
			_zet_uit()
	elif ev is InputEventMouseMotion and Pad.actief and not _aanwijzen():
		# een stootje tegen de muis telt niet: pas als de controller stil ligt en de muis echt verschuift
		if Time.get_ticks_msec() - _laatst < 1000:
			_muisweg = 0.0
			return
		_muisweg += ev.relative.length()
		if _muisweg > 60.0:
			_zet_uit()


func _aanwijzen() -> bool:
	return situatie() in ["aanwijzer", "demo"]


func _toets(code: int, neer: bool) -> void:
	if neer:
		Pad.toetsen[code] = true
	else:
		Pad.toetsen.erase(code)
	var k := InputEventKey.new()
	k.device = APPARAAT
	k.keycode = code as Key
	k.physical_keycode = code as Key
	k.pressed = neer
	Input.parse_input_event(k)


func _actie(wat: String) -> void:
	for neer: bool in [true, false]:
		var a := InputEventAction.new()
		a.device = APPARAAT
		a.action = wat
		a.pressed = neer
		Input.parse_input_event(a)


func _alles_los() -> void:
	for k: int in _vast:
		_toets(_vast[k], false)
	_vast.clear()
	for k: int in _kort:
		_toets(k, false)
	_kort.clear()
	_l3_t = 0.0
	wiel.sluit()
	if _klik:
		_muisknop(false)
	_nav = ""
	Pad.links = Vector2.ZERO
	Pad.stuur = 0.0
	Pad.gas = 0.0
	Pad.rem = 0.0
	Pad.rennen = false


func _knop(knop: int, neer: bool) -> void:
	if not neer:
		if _vast.has(knop):
			_toets(_vast[knop], false)
			_vast.erase(knop)
		if knop == JOY_BUTTON_A and _klik:
			_muisknop(false)
		if knop == JOY_BUTTON_LEFT_STICK:
			_l3_los()
		return
	if wiel.is_open() and _wielknop(knop):
		return
	var sit := situatie()
	var s := get_tree().current_scene
	if knop == JOY_BUTTON_START:
		if menu.is_open():
			menu.sluit()
		elif lagen.uitleg_open():
			lagen.sluit_uitleg()
		elif sit in ["lab", "demo"] and s.pad_situatie() == "lab":
			_lab_muis = not _lab_muis
			lagen.tip("Aanwijzer aan: linkerstick = muis, %s = klikken" % Pad.naam(JOY_BUTTON_A) if _lab_muis else "Weer zeilen")
		elif sit in SPELEN and s.has_method("in_vlet"):
			_alles_los()
			menu.open(s)
		return
	if knop == JOY_BUTTON_BACK:
		if lagen.uitleg_open():
			lagen.sluit_uitleg()
		elif sit != "menu":
			_alles_los()
			lagen.toon_uitleg("schip" if sit == "rib" and s.op_schip() else sit)
		return
	if sit == "menu":
		_menuknop(knop)
		return
	if knop == JOY_BUTTON_A and sit in ["aanwijzer", "demo"]:
		_muisknop(true)
		return
	if sit in SPELEN and knop == JOY_BUTTON_RIGHT_STICK:
		_zoom(s)
		return
	if sit == "lopen" and knop == JOY_BUTTON_LEFT_STICK:
		Pad.rennen = not Pad.rennen
		return
	if sit in ["zeilen", "rib"] and knop == JOY_BUTTON_LEFT_STICK:
		_l3_t = 0.0001      # tik of vasthouden: zie _wiel_frame en _l3_los
		return
	var code := int(KNOPPEN[sit].get(knop, 0))
	if sit == "lopen" and knop == JOY_BUTTON_X:      # gebruiken wat er in beeld staat, anders instappen
		code = s.pad_gebruik()
	if code != 0:
		_vast[knop] = code
		_toets(code, true)


func _zoom(s: Node) -> void:
	var nu := float(s.get("cam_dist"))
	for z: float in ZOOM:
		if z > nu + 0.5:
			s.set("cam_dist", z)
			return
	s.set("cam_dist", ZOOM[0])


# ---------------------------------------------------------------- actiewiel (L3 vasthouden)
## Knop terwijl het wiel open is. true = afgehandeld.
func _wielknop(knop: int) -> bool:
	match knop:
		JOY_BUTTON_START, JOY_BUTTON_BACK:
			_l3_t = 0.0
			wiel.sluit()
			return false
		JOY_BUTTON_B:
			_l3_t = 0.0
			wiel.sluit()
		JOY_BUTTON_A:
			var k := wiel.gekozen()
			if not k.has("schuif"):
				wiel.keuze = -1      # anders doet loslaten het nog een keer
				_wiel_doe(k)
		JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
			wiel.blader(1)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
			wiel.blader(-1)
	return true


func _l3_los() -> void:
	var t := _l3_t
	_l3_t = 0.0
	if wiel.is_open():
		var k := wiel.gekozen()
		wiel.sluit()
		_wiel_doe(k)
	elif t > 0.0 and situatie() == "zeilen":
		_tik_toets(KEY_U)


func _wiel_doe(k: Dictionary) -> void:
	if k.has("toets"):
		_tik_toets(k["toets"], float(k.get("lang", 0.0)))
	elif k.has("doe"):
		(k["doe"] as Callable).call()
	else:
		return
	_echo = 3


func _tik_toets(code: int, lang := 0.0) -> void:
	_toets(code, true)
	if lang > 0.0:
		_kort[code] = lang
	else:
		_toets(code, false)


func _wiel_frame(dt: float, s: Node, r: Vector2) -> void:
	for code: int in _kort.keys():
		_kort[code] -= dt
		if _kort[code] <= 0.0:
			_kort.erase(code)
			_toets(code, false)
	if _echo > 0:      # aan het stuur van een motorboot is de gewone HUD weg, en daarmee ook de meldingen
		_echo -= 1
		if _echo == 0 and not s.hud.visible and s.hud._flash_until > Time.get_ticks_msec() / 1000.0:
			lagen.tip(Pad.tekst(s.hud._flash_text))
	if _l3_t > 0.0:
		_l3_t += dt
		if _l3_t > WIEL_NA and not wiel.is_open():
			wiel.open(s)
	if wiel.is_open():
		wiel.ververs()
		wiel.wijs(r)
		wiel.schuif((_as(JOY_AXIS_TRIGGER_RIGHT) - _as(JOY_AXIS_TRIGGER_LEFT)) * dt)


# ---------------------------------------------------------------- menu's
func _menuknop(knop: int) -> void:
	if RICHTING.has(knop):
		_nav = RICHTING[knop]
		_nav_t = 0.4
		_stap(_nav)
	elif knop == JOY_BUTTON_A:
		if _zorg_focus():
			_actie("ui_accept")
	elif knop == JOY_BUTTON_B:
		var c := _menu_boven()
		if c != null and c.has_meta("pad_terug"):
			(c.get_meta("pad_terug") as Callable).call()
		else:
			_actie("ui_cancel")


## Rechterstick: door de lijst schuiven, ook langs tekst waar geen knop bij staat.
func _schuif(pixels: float) -> void:
	var wortel: Node = _menu_boven()
	if wortel == null:
		wortel = get_tree().current_scene
	if wortel == null:
		return
	for n: ScrollContainer in wortel.find_children("*", "ScrollContainer", true, false):
		if n.is_visible_in_tree() and not n.has_meta("pad_niet") and n.get_v_scroll_bar().visible:
			_rest += pixels
			n.scroll_vertical += int(_rest)
			_rest -= int(_rest)
			return


func _stap(wat: String) -> void:
	if _zorg_focus():
		_actie(wat)


func _knoppen(n: Node, uit: Array) -> Array:
	if n is Control and not (n as Control).visible or n is CanvasLayer and not (n as CanvasLayer).visible:
		return uit
	if n is ScrollContainer:
		(n as ScrollContainer).follow_focus = true      # zonder dit slaat Godot knoppen onder de rand over
	if n is BaseButton or n is Slider or n is LineEdit:
		var c := n as Control
		if not (c is BaseButton and (c as BaseButton).disabled) and not c.has_meta("pad_niet"):
			c.focus_mode = Control.FOCUS_ALL
			uit.append(c)
	for k in n.get_children():
		_knoppen(k, uit)
	return uit


## true = er was al een keuze gemarkeerd. Anders markeren we de eerste knop (of de knop waar je net was).
func _zorg_focus() -> bool:
	var wortel: Node = _menu_boven()
	if wortel == null:
		wortel = get_tree().current_scene
	if wortel == null:
		return false
	var nu := get_viewport().gui_get_focus_owner()
	var alle := _knoppen(wortel, [])
	if nu != null and nu in alle:
		return true
	if alle.is_empty():
		return false
	var kies: Control = alle[0]
	if _focus_plek != Vector2.ZERO:      # lijst is opnieuw opgebouwd: zelfde plek
		for c: Control in alle:
			if c.get_global_rect().get_center().distance_to(_focus_plek) < kies.get_global_rect().get_center().distance_to(_focus_plek):
				kies = c
	kies.grab_focus()
	return false


# ---------------------------------------------------------------- aanwijzer (muis)
func _muisknop(neer: bool) -> void:
	_klik = neer
	var e := InputEventMouseButton.new()
	e.device = APPARAAT
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if neer else 0 as MouseButtonMask
	e.pressed = neer
	e.position = _muis
	e.global_position = _muis
	Input.parse_input_event(e)


func _muis_beweeg(d: Vector2) -> void:
	var w := Vector2(get_window().size)
	var nieuw := (_muis + d).clamp(Vector2.ZERO, w - Vector2.ONE)
	var e := InputEventMouseMotion.new()
	e.device = APPARAAT
	e.position = nieuw
	e.global_position = nieuw
	e.relative = nieuw - _muis
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if _klik else 0 as MouseButtonMask
	_muis = nieuw
	Input.parse_input_event(e)
	if get_window().has_focus():
		Input.warp_mouse(get_viewport().get_screen_transform().affine_inverse() * nieuw)


func _aanwijzer(dt: float, s: Node, l: Vector2, r: Vector2) -> void:
	var w := Vector2(get_window().size)
	if not _muis_klaar:
		_muis_klaar = true
		_muis = w * 0.5
		_muis_beweeg(Vector2.ZERO)
	if l != Vector2.ZERO:
		_muis_beweeg(l * w.y * 0.95 * dt)
	_wiel += (_as(JOY_AXIS_TRIGGER_RIGHT) - _as(JOY_AXIS_TRIGGER_LEFT)) * dt * 9.0
	while absf(_wiel) >= 1.0:
		var e := InputEventMouseButton.new()
		e.device = APPARAAT
		e.button_index = MOUSE_BUTTON_WHEEL_UP if _wiel > 0.0 else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = true
		e.position = _muis
		e.global_position = _muis
		Input.parse_input_event(e)
		_wiel -= signf(_wiel)
	if s.has_method("pad_kaart") and s.pad_kaart() != null:
		if r != Vector2.ZERO:
			s.pad_kaart().schuif(r * 620.0 * dt)
	else:
		_camera(dt, s, r)


# ---------------------------------------------------------------- elk frame
func _as(welke: JoyAxis) -> float:
	var v := Input.get_joy_axis(Pad.apparaat, welke)
	return 0.0 if v < 0.06 else minf((v - 0.06) / 0.90, 1.0)


func _camera(dt: float, s: Node, r: Vector2) -> void:
	if r == Vector2.ZERO or not "cam_yaw" in s:
		return
	if s.has_method("set_camera_mode") and int(s.get("cam_mode")) == 0:
		s.set_camera_mode(2)      # vanuit het tactiekbord naar de vrije camera, net als slepen met de muis
	if "_lerping_cam" in s:
		s.set("_lerping_cam", false)
	var aan_boord: bool = s.has_method("in_vlet") and int(s.get("cam_mode")) == 2 and s.in_vlet()
	r = Voorkeuren.kijk(r)
	s.set("cam_yaw", float(s.get("cam_yaw")) - r.x * 2.6 * dt)
	s.set("cam_pitch", clampf(float(s.get("cam_pitch")) + r.y * (-1.5 if aan_boord else 1.5) * dt, -0.25, 1.3))
	if "cam_idle" in s:
		s.set("cam_idle", 0.0)


func _process(dt: float) -> void:
	var s := get_tree().current_scene
	if s != _scene:      # nieuwe scène: schone lei
		_scene = s
		_lab_muis = false
		_muis_klaar = false
		_focus_plek = Vector2.ZERO
		_alles_los()
		if menu.is_open():
			menu.sluit()
		lagen.sluit_uitleg()
	if s == null:
		return
	var sit := situatie()
	if sit != _vorige:
		if _vorige in SPELEN or _vorige in ["aanwijzer", "demo"]:
			_alles_los()
		if _vorige == "menu" and Pad.actief:
			get_viewport().gui_release_focus()
			_focus_plek = Vector2.ZERO
		_nav = ""
		_muis_klaar = false
		_vorige = sit
	var muis_weg := Pad.actief and not sit in ["aanwijzer", "demo"]
	var stand := Input.MOUSE_MODE_HIDDEN if muis_weg else Input.MOUSE_MODE_VISIBLE
	if Pad.muis_vast and sit == "klussen":
		stand = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != stand:
		Input.mouse_mode = stand
	if not Pad.actief:
		lagen.ring(null)
		return
	var l := Pad.stick(Vector2(Input.get_joy_axis(Pad.apparaat, JOY_AXIS_LEFT_X), Input.get_joy_axis(Pad.apparaat, JOY_AXIS_LEFT_Y)))
	var r := Pad.stick(Vector2(Input.get_joy_axis(Pad.apparaat, JOY_AXIS_RIGHT_X), Input.get_joy_axis(Pad.apparaat, JOY_AXIS_RIGHT_Y)))
	if l != Vector2.ZERO or r != Vector2.ZERO:
		_laatst = Time.get_ticks_msec()
	var spelen := sit in SPELEN
	Pad.links = l if spelen else Vector2.ZERO
	Pad.stuur = Pad.stuurkromme(Input.get_joy_axis(Pad.apparaat, JOY_AXIS_LEFT_X)) if spelen else 0.0
	Pad.gas = _as(JOY_AXIS_TRIGGER_RIGHT) if spelen else 0.0
	Pad.rem = _as(JOY_AXIS_TRIGGER_LEFT) if spelen else 0.0
	if l.length() < 0.1:
		Pad.rennen = false
	if sit in ["zeilen", "rib"]:
		_wiel_frame(dt, s, r)
		if wiel.is_open() and wiel.gekozen().has("schuif"):      # trimknop aangewezen: triggers zijn voor het wiel; anders blijven ze voor de schoten of het gas
			Pad.gas = 0.0
			Pad.rem = 0.0
	if spelen:
		_camera(dt, s, Vector2.ZERO if wiel.is_open() else r)
	elif sit == "menu":
		_menu_frame(dt, s, l, r)
	else:
		_aanwijzer(dt, s, l, r)
	if sit != "menu":
		lagen.ring(null)


func _menu_frame(dt: float, s: Node, l: Vector2, r: Vector2) -> void:
	# richting vasthouden = doorlopen
	var wil := ""
	for k: int in RICHTING:
		if Input.is_joy_button_pressed(Pad.apparaat, k as JoyButton):
			wil = RICHTING[k]
	if wil == "" and l.length() > 0.45:
		wil = ("ui_right" if l.x > 0.0 else "ui_left") if absf(l.x) > absf(l.y) else ("ui_down" if l.y > 0.0 else "ui_up")
	if wil != _nav:
		_nav = wil
		_nav_t = 0.4
		if wil != "":
			_stap(wil)
	elif wil != "":
		_nav_t -= dt
		if _nav_t <= 0.0:
			_nav_t = 0.11
			_stap(wil)
	if "turn" in s and r.x != 0.0:      # Jouw zeiler ronddraaien
		s.set("turn", float(s.get("turn")) + r.x * 3.0 * dt)
	elif r.y != 0.0:
		_schuif(r.y * 900.0 * dt)
	_zorg_focus()
	var nu := get_viewport().gui_get_focus_owner()
	if nu != null:
		_focus_plek = nu.get_global_rect().get_center()
		if nu != _focus:
			var p := nu.get_parent()
			while p != null:
				if p is ScrollContainer:
					(p as ScrollContainer).ensure_control_visible(nu)
				p = p.get_parent()
	_focus = nu
	lagen.ring(nu)
