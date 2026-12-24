extends SceneTree
## Alleen varen: van boot wisselen met F6 en Enter. Er is steeds precies één poppetje van jou, en een schip dat je met F6
## verlaat ligt daarna weer in zijn box. Bij samen zeilen: tests/test_net_bootwissel.gd.
## Run: godot --headless --path . --script res://tests/test_bootwissel.gd

var fouten := 0
var m: Node


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	if not goed:
		fouten += 1


func _wacht(n: int) -> void:
	for i in n:
		await process_frame


func _toets(code: Key) -> void:
	for neer: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = neer
		Input.parse_input_event(e)
		await _wacht(3)


func _ikken() -> Array:
	var uit := []
	for p: Array in [["te voet", m.walker.sailor], ["RIB", m.tender.driver], ["Thor", m.thor.driver], ["Avontuur", m.wachtschip.driver],
			["Baldur", m.baldur.driver], ["vlet", m.player_boat["parts"]["crew"][0]["node"]]]:
		if (p[1] as Node3D).is_visible_in_tree():
			uit.append(p[0])
	return uit


func _een(waar: String, wat: String) -> void:
	_assert(_ikken() == [waar], "%s: alleen het poppetje %s (%s)" % [wat, waar, ", ".join(_ikken())])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("=== Van boot wisselen ===")
	var gs: Node = root.get_node("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wacht(10)
	m = current_scene
	var w: Walker = m.walker
	_een("te voet", "op de steiger")
	await _toets(KEY_ENTER)
	_een("vlet", "in de vlet gestapt")
	_assert(w.moor != null, "de vlet ligt vast")
	await _toets(KEY_F6)
	_een("RIB", "F6 vanuit de vlet")
	await _toets(KEY_F6)
	_een("vlet", "nog een keer F6")
	_assert(w.moor != null and m.in_vlet(), "terug in je vlet, die ligt nog vast")
	await _toets(KEY_ENTER)
	_een("te voet", "uit de vlet")

	for s: Node in [m.thor, m.wachtschip, m.baldur]:
		var naam := "Thor" if s == m.thor else "Avontuur" if s == m.wachtschip else "Baldur"
		# aan het stuur, midden op de plas
		if s == m.baldur:
			s._stap_in()
		else:
			s._neem_wiel()
		_weg(s)
		await _wacht(4)
		_een(naam, "aan het stuur, midden op de plas")
		await _toets(KEY_F6)
		_een("RIB", "F6 vanaf het stuur van de %s" % naam)
		_assert(m.tender.driving and not m.op_schip() and not w.on_foot, "je zit alleen in de RIB")
		_assert(m.tender.rib.pos.length() < 30.0, "op de plek waar je was (%.0f m)" % m.tender.rib.pos.length())
		_assert(s.in_box() and s.moored, "de %s ligt weer in zijn box" % naam)
		await _toets(KEY_ENTER)
		_assert(m.tender.driving and not s.driving, "Enter pakt niet op afstand het stuur van de %s" % naam)
		await _toets(KEY_F6)
		_assert(w.on_foot and not w.swim and not m.in_vlet() and not m.tender.driving, "nog een keer F6: te voet bij de %s, niet in je vlet" % naam)
		_assert(_ikken().all(func(q: String) -> bool: return q == "te voet"), "geen poppetjes over (%s)" % ", ".join(_ikken()))
		# stuur losgelaten, op het dek
		if s != m.baldur:
			_assert(w.aan_boord_schip() != null, "je staat op het dek")
			s._neem_wiel()
			_weg(s)
			await _wacht(2)
			await _toets(KEY_ENTER)
			_assert(w.on_foot and not s.driving, "stuurwiel los")
			await _toets(KEY_F6)
			_een("RIB", "F6 na het loslaten van het stuurwiel")
			_assert(s.in_box() and w.aan_boord_schip() == null, "de %s ligt in zijn box en jij bent eraf" % naam)
			await _toets(KEY_F6)
			_assert(w.on_foot and not w.swim and w.aan_boord_schip() != null, "F6: je staat weer op de %s" % naam)
		w.start_on_jetty()
		await _wacht(4)
		await _toets(KEY_ENTER)
		_een("vlet", "daarna in de vlet: niemand blijft op de steiger staan")
		await _toets(KEY_ENTER)
	print("DONE: %d failures" % fouten)
	quit(1 if fouten > 0 else 0)


func _weg(s: Node) -> void:
	if s == m.wachtschip:
		s._trossen()
	s.moored = false
	s.ship.reset_state(0.0, 0.0, 0.7)
