extends SceneTree
## Ook zonder GPU de normale laadroute doorlopen.
## godot --headless -s tests/test_opstarten.gd
const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
var fouten := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, wat: String) -> void:
	if not ok:
		fouten += 1
	print("[PASS] " if ok else "[FAIL] ", wat)


func _wacht(doel: String, stappen: int) -> bool:
	var gezien: Array[int] = []
	var afgeschermd := true
	for i in 90:
		await process_frame
		if current_scene == null:
			continue
		var bezig := false
		for kind in current_scene.get_children():
			if kind is Laadscherm and kind.visible:
				bezig = true
				var n := int(kind._balk.value)
				if gezien.is_empty() or gezien.back() != n:
					gezien.append(n)
				if current_scene.name == doel:
					afgeschermd = afgeschermd and not current_scene.is_processing()
					if doel == "MainMenu":
						afgeschermd = afgeschermd and root.gui_get_focus_owner() == null
		if current_scene.name == doel and not bezig:
			_check(gezien == range(stappen + 1), "%s laadstappen %s" % [doel, gezien])
			_check(afgeschermd and current_scene.is_processing(), "Bediening pas na laden van " + doel)
			return true
	_check(false, "Laadtijd overschreden voor " + doel)
	return false


func _run() -> void:
	SpelerProfiel.ontvang("Zeemeeuw", "95", SpelerProfiel.KLEUREN[0], 0)      # anders opent het menu eerst Mijn Vlet
	Laadscherm.actief = true
	change_scene_to_file("res://scenes/launcher.tscn")
	if not await _wacht("MainMenu", 10):
		quit(1)
		return
	var knop := root.gui_get_focus_owner() as Button
	_check(knop != null and knop.text == "Vrij zeilen", "Vrij zeilen heeft direct focus")
	if knop == null:
		quit(1)
		return
	for i in 4:
		current_scene._process(0.11)
	_check(current_scene._stil, "Trage achtergrond stopt")
	for ingedrukt in [true, false]:
		var klik := InputEventMouseButton.new()
		klik.button_index = MOUSE_BUTTON_LEFT
		klik.pressed = ingedrukt
		klik.position = knop.get_global_rect().get_center()
		root.push_input(klik, true)
	await process_frame
	knop = root.gui_get_focus_owner() as Button
	_check(knop != null and knop.text == "Uitvaren", "Eerste druk opent de vertrekkeuze")
	if knop == null:
		quit(1)
		return
	knop.pressed.emit()
	if await _wacht("Main", 7):
		await process_frame
		_check(current_scene.player_boat.has("group"), "Vlet staat klaar")
	quit(1 if fouten else 0)
