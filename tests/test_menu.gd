extends SceneTree
## Headless test voor het hoofdmenu + GameState (WP-1.1): menu laadt, knoppen bestaan, modus kiezen start
## scenes/main.tscn in de juiste modus, Esc gaat terug naar het menu.
## Run: godot --headless --path . --script res://tests/test_menu.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _buttons(n: Node, out: Array) -> Array:
	if n is Button:
		out.append(n)
	for c in n.get_children():
		_buttons(c, out)
	return out


func _find(text: String) -> Button:
	for b in _buttons(current_scene, []):
		if (b as Button).text.begins_with(text) and (b as Button).is_visible_in_tree():
			return b
	return null


## Na Esc: het menu staat open, het spel staat stil en "Naar het hoofdmenu" werkt.
func _menu_naar_hoofdmenu(waar: String) -> void:
	var m := PauzeMenu.huidig(self)
	_assert(m != null and m.is_open() and paused, "Esc in %s opent het menu en zet alles stil" % waar)
	for b: Button in _buttons(m, []):
		if b.text == "Naar het hoofdmenu" and b.is_visible_in_tree():
			b.pressed.emit()
			break
	await _wait(5)
	_assert(current_scene != null and current_scene.name == "MainMenu" and not paused, "via het menu terug naar het hoofdmenu")


func _run() -> void:
	print("=== Hoofdmenu & GameState (WP-1.1) ===")
	var gs: Node = root.get_node_or_null("GameState")
	_assert(gs != null, "autoload GameState bestaat")
	var launcher: GDScript = load("res://scripts/launcher/launcher.gd")
	_assert(launcher.get_script_constant_map()["GAME_SCENE"] == "res://scenes/menus/main_menu.tscn", "opstarter gaat naar het hoofdmenu")
	# Versienummers: met nummer (10.1), van vóór de nummers, en de download met zijn sha256 op plek 4
	var hash64 := "a".repeat(64)
	_assert(Launcher._parse("1766400000 dad8bec 4.8 10.1").naam == "10.1", "versie heet naar zijn nummer")
	_assert(Launcher._parse("1766400000 dad8bec 4.8").naam == "dad8bec", "zonder nummer heet hij naar de commit")
	var dl := Launcher._parse("1766400000 dad8bec 4.8 %s 10.12\n" % hash64)
	_assert(dl.naam == "10.12" and dl.sha == "dad8bec" and str(dl.text).split(" ")[3] == hash64, "download heeft nummer, commit en sha256")
	_assert(Launcher._parse("1766400000 dad8bec 4.8 " + hash64).naam == "dad8bec", "oude download zonder nummer blijft leesbaar")

	change_scene_to_file("res://scenes/menus/main_menu.tscn")
	await _wait(3)
	_assert(current_scene != null and current_scene.name == "MainMenu", "hoofdmenu laadt")
	# Een lange updatemelding (met bestandspad) mag het menu niet breder maken dan het scherm
	var oud := FileAccess.get_file_as_string(Launcher.STATUS) if FileAccess.file_exists(Launcher.STATUS) else ""
	var fs := FileAccess.open(Launcher.STATUS, FileAccess.WRITE)
	fs.store_string("2026-12-20 13:42:33 bijgewerkt naar 0e20a70 - gestart vanuit " + "C:/een/heel/lang/pad/".repeat(12))
	fs.close()
	var rij: Control = current_scene._build_footer()
	current_scene.add_child(rij)
	_assert(rij.get_combined_minimum_size().x <= 1280.0 * 0.32 - 44.0, "onderbalk past in de kolom (%d px)" % int(rij.get_combined_minimum_size().x))
	rij.free()
	if oud == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Launcher.STATUS))
	else:
		fs = FileAccess.open(Launcher.STATUS, FileAccess.WRITE)
		fs.store_string(oud)
		fs.close()
	for t in ["Vrij zeilen", "Leren", "Parkoersen", "Wedstrijd", "Samen zeilen", "Jouw zeiler", "Instellingen"]:
		_assert(_find(t) != null, "knop '%s' zichtbaar" % t)

	var venster: Control = current_scene._frame
	var view: SubViewport = current_scene._view
	_assert(view.world_3d != root.find_world_3d() and view.get_texture() == venster.texture, "eigen 3D-wereld in het menu")
	_assert(absf(venster.size.x - current_scene.size.x * (1.0 - current_scene.KOLOM)) < 1 and venster.size.y > 0, "livebeeld vult alles naast de kolom")
	var kaarten: Control = current_scene._home.get_child(0)
	_assert(kaarten.get_combined_minimum_size().x <= 1280.0 * 0.32 - 44.0, "spelvormen passen in de kolom (%d px)" % int(kaarten.get_combined_minimum_size().x))
	_find("Samen zeilen").pressed.emit()
	await _wait(2)
	_assert(_find("Spel openzetten") == null and _find("Meedoen") == null, "Samen zeilen: geen technische knoppen voor kinderen")
	var lobby: Node = current_scene._sub_list.get_child(0)
	var spel := {"naam": "Race van Sam", "adres": "x", "poort": 1, "spelers": 3, "max": 12, "versie": NetProtocol.spelversie(), "gezien": 0, "soort": "race", "kamer": false, "kan_maken": true}
	lobby._zoeker.spellen = {"a": spel}
	lobby._toon_lijst()
	_assert(_find("Race van Sam") != null and _find("Nieuwe race") != null, "Samen zeilen: een spel om mee te doen en een knop voor een nieuwe race")
	_assert(lobby._servers[Kaart.PLAS].disabled and lobby._servers[Kaart.HARDERHAVEN].disabled, "zonder server kun je de Plas en de Zeilschool niet kiezen")
	var clubhuis: Dictionary = spel.merged({"naam": "Clubhuis", "soort": "vrij", "kaart": Kaart.PLAS, "vast": true}, true)
	lobby._zoeker.spellen = {"a": clubhuis, "a:2": clubhuis.merged({"naam": "Scouting Zeils", "kaart": Kaart.HARDERHAVEN, "poort": 2, "kamer": true, "kan_maken": false}, true)}
	lobby._toon_lijst()
	_assert(not lobby._servers[Kaart.PLAS].disabled and lobby.vaste_server(Kaart.HARDERHAVEN)["poort"] == 2 and lobby.vaste_server(Kaart.PLAS)["poort"] == 1, "kiezen tussen server Kralingse Plas en server Scouting Zeilschool")
	_assert(_find("Clubhuis") == null and _find("Nieuwe race") != null, "de twee servers staan niet nog een keer in de lijst")
	current_scene.open_leiding()
	await _wait(2)
	_assert(_find("Spel openzetten") != null and _find("Meedoen") != null, "Voor begeleiders: openzetten en meedoen op een adres")
	_find("Terug").pressed.emit()
	await _wait(2)

	# Gecombineerde module WSA-oefenen & Parkoersen -> 3D Bootonderdelen + 5 manoeuvres + parkoersen
	_find("Leren").pressed.emit()
	await _wait(2)
	var parts_entry := _find("De boot van dichtbij")
	_assert(parts_entry != null and not parts_entry.disabled, "Leren toont de onderdelen van de boot")
	parts_entry.pressed.emit()
	await _wait(5)
	_assert(current_scene != null and current_scene.scene_file_path == "res://scenes/academy/boat_parts_lab.tscn", "3D Bootonderdelen opent boat_parts_lab.tscn")
	gs.back_to_menu()
	await _wait(5)
	_find("Leren").pressed.emit()
	await _wait(2)
	SpelerProfiel.vergeet()
	current_scene._open_leren()
	await _wait(2)
	_assert(_find("WSA 1") != null and not _find("WSA 1").disabled and _find("WSA 2").disabled and _find("WSA 4").disabled, "je begint bij WSA 1, de rest zit nog op slot")
	_find("WSA 1").pressed.emit()
	await _wait(2)
	_assert(_find("Overstag") != null and not _find("Overstag").disabled and _find("Examen WSA 1").disabled, "WSA 1: lessen open, examen pas na alle lessen")
	_find("De boot").pressed.emit()      # alleen uitleg en vragen: gaat in het menu
	await _wait(2)
	var kaarten_les: LesKaarten = current_scene._kaarten
	_assert(kaarten_les.is_open() and kaarten_les.wat == "uitleg", "les met vragen opent in het menu")
	kaarten_les._begin_vragen()
	kaarten_les.antwoord((int(kaarten_les._rij[0]["juist"]) + 1) % 2)
	_assert(kaarten_les._rij.size() == 5, "een fout antwoord komt terug")
	while not kaarten_les._rij.is_empty():
		kaarten_les.antwoord(int(kaarten_les._rij[0]["juist"]))
	kaarten_les._vragen_klaar()
	_assert(kaarten_les.wat == "uitslag", "alle vragen goed: uitslag")
	kaarten_les.terug.emit()
	await _wait(2)
	_assert(not kaarten_les.is_open() and _find("Overstag") != null, "daarna terug bij de lessen")
	var all_ids := DemoAutopilot.list_manoeuvre_ids()
	_assert(all_ids.size() == 21, "alle 21 manoeuvre-JSON's gevonden (%d/21)" % all_ids.size())
	_find("Terug").pressed.emit()
	await _wait(2)
	_find("Terug").pressed.emit()
	await _wait(2)
	_assert(_find("Vrij zeilen") != null, "terug naar het startscherm")

	# Parkoersen in hetzelfde gecombineerde scherm: echte parkoersen speelbaar, campagne nog 'binnenkort'
	_find("Parkoersen").pressed.emit()
	await _wait(2)
	var mk := _find("Zelf een baan maken")
	_assert(mk != null and not mk.disabled, "parkoerslijst heeft knop 'Zelf een baan maken'")
	_assert(_find("Smal water") == null, "niveaus zonder banen staan er niet bij")
	_find("Uitproberen").pressed.emit()
	await _wait(2)
	var t01 := _find("3 Poortjes")
	_assert(t01 != null and not t01.disabled, "parkoerslijst toont testparkoers T0-01 (speelbaar)")
	t01.pressed.emit()
	await _wait(6)
	_assert(current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn" and gs.mode == gs.Mode.PARKOERS and gs.selection == "T0-01", "parkoers start de spelscène in modus Parkoers varen")
	_assert(current_scene.course_mode.is_active() and str(current_scene.course_mode.current["id"]) == "T0-01", "parkoers T0-01 staat klaar (boeien + klok)")
	gs.back_to_menu()
	await _wait(5)
	_find("Parkoersen").pressed.emit()
	await _wait(2)
	_find("Zelf een baan maken").pressed.emit()
	await _wait(6)
	_assert(current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn" and current_scene.course_mode.editor.active, "'Zelf een parkoers maken' opent het spel met de parkoers-editor")
	gs.back_to_menu()
	await _wait(5)

	# Wedstrijdzeilen: banen speelbaar, tegenstanders nog niet
	_find("Wedstrijd").pressed.emit()
	await _wait(2)
	var updown := _find("Up-and-down")
	_assert(updown != null and not updown.disabled, "wedstrijdlijst toont 'Up-and-down' (speelbaar)")
	var vrienden := _find("Tegen vrienden")
	_assert(vrienden != null and not vrienden.disabled, "race tegen vrienden brengt je naar Samen zeilen")
	updown.pressed.emit()
	await _wait(2)
	_assert(_find("Uitvaren") != null, "eerst het scherm met wind en scouts")
	_find("Uitvaren").pressed.emit()
	await _wait(5)
	_assert(gs.mode == gs.Mode.RACE and gs.selection == "R-UPDOWN", "GameState: modus Racen, Up-and-down")
	var banner: ModeBanner = current_scene.mode_banner
	_assert(banner != null and banner.clock != null, "wedstrijdklok in beeld")
	banner.clock.t = 25.0
	current_scene._reset_boat()
	_assert(banner.clock.t == 0.0, "R zet het aftellen opnieuw op 30 s")
	var esc0 := InputEventKey.new()
	esc0.keycode = KEY_ESCAPE
	esc0.pressed = true
	current_scene._unhandled_input(esc0)
	await _wait(2)
	await _menu_naar_hoofdmenu("een wedstrijd")

	# RaceClock los: 30 s aftellen, signalen 10-3-2-1-toeter, daarna racetijd
	var rc := RaceClock.new(30.0)
	var sigs: Array[String] = []
	for i in 40 * 60:
		rc.tick(1.0 / 60.0)
		sigs.append_array(rc.pop_signals())
	_assert(sigs == ["10", "3", "2", "1", "TOETER"], "startsignalen 10-3-2-1-toeter (kreeg %s)" % [sigs])
	_assert(rc.phase == RaceClock.Phase.GESTART and absf(rc.race_time() - 10.0) < 0.05, "racetijd loopt na de toeter (%.2f s)" % rc.race_time())
	_assert(rc.text().begins_with("Racetijd 0:10"), "klok-tekst '%s'" % rc.text())

	# Manoeuvre met Manoeuvre-Lab (M06) -> start scenes/academy/manoeuvre_lab.tscn
	gs.wind_level = 3
	gs.start(gs.Mode.MANOEUVRE_LAB, "M06")      # staat niet meer in het menu, maar moet blijven werken
	await _wait(5)
	_assert(current_scene != null and current_scene.scene_file_path == "res://scenes/academy/manoeuvre_lab.tscn", "M06 start het Manoeuvre-Lab")
	_assert(gs.mode == gs.Mode.MANOEUVRE_LAB and gs.selection == "M06", "GameState: modus WSA-oefenen, M06")
	var esc_lab := InputEventKey.new()
	esc_lab.keycode = KEY_ESCAPE
	esc_lab.pressed = true
	current_scene._unhandled_input(esc_lab)
	await _wait(2)
	await _menu_naar_hoofdmenu("het Manoeuvre-Lab")

	# Een zeilles van de diplomalijn: eerst uitleg, dan varen, en het Esc-menu brengt je terug bij de lessen
	gs.start(gs.Mode.WSA, "W1-05", {"naam": "Overstag"})
	await _wait(6)
	var wsa: WsaMode = current_scene.wsa
	_assert(wsa != null and wsa.stil() and wsa.kaarten.wat == "uitleg", "zeilles begint met uitleg, de boot ligt stil")
	_assert(current_scene.world_builder.ai_boats.is_empty() and current_scene.eigen == null and current_scene.mode_banner == null, "geen andere boten, geen schade en geen opdrachtkaartje tijdens een les")
	var plek: Vector3 = current_scene.phys.pos
	await _wait(20)
	_assert(current_scene.phys.pos.distance_to(plek) < 0.01, "tijdens de uitleg vaart de boot niet weg")
	wsa.kaarten.begin.emit()
	await _wait(60)
	_assert(not wsa.stil() and wsa.loop.opdracht().t > 0.0 and current_scene.phys.pos.distance_to(plek) > 0.1, "daarna vaar je en telt de opdracht")
	_assert(current_scene.wind_op_slot() != "", "de wind hoort bij de les")
	wsa.begin(true)
	await _wait(30)
	_assert(wsa.voordoen and not bool(current_scene.input_state["free_helm"]) and wsa.loop.opdracht().t > 0.0, "Doe het voor: de computer stuurt")
	wsa.naar_lessen()
	await _wait(8)
	_assert(current_scene.name == "MainMenu" and _find("Overstag") != null, "Andere les: terug bij de lessen van WSA 1")
	current_scene._show_home()
	await _wait(2)

	# Andere manoeuvre (M11 Hogerwal: Sliplanding) -> start ook het Manoeuvre-Lab
	gs.start(gs.Mode.MANOEUVRE_LAB, "M11")
	await _wait(5)
	_assert(current_scene != null and current_scene.scene_file_path == "res://scenes/academy/manoeuvre_lab.tscn", "M11 opent het Manoeuvre-Lab")
	_assert(gs.mode == gs.Mode.MANOEUVRE_LAB and gs.selection == "M11", "GameState: modus WSA-oefenen, M11")
	_assert(current_scene.autopilot.definition.get("id", "") == "M11", "Manoeuvre-Lab laadt M11 JSON")

	# Esc -> terug naar menu
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	current_scene._unhandled_input(esc)
	await _wait(2)
	await _menu_naar_hoofdmenu("M11")

	# Samen zeilen: met een vieze bijnaam of spelnaam begint er niets, en er staat waarom
	current_scene.open_samen()
	await _wait(2)
	var samen: Node = current_scene._sub_list.get_children().filter(func(n: Node) -> bool: return n.has_method("openzetten"))[0]
	samen._naam.text = "N1ga"
	samen._verbind("127.0.0.1", 1)
	_assert(not samen._bezig and samen._meld.visible and (samen._meld.text as String).contains("niet toegestaan"), "samen zeilen: vieze bijnaam komt er niet in, met uitleg")
	samen._naam.text = ""
	_assert(samen._naam_goed(), "geen bijnaam mag, dan heet je Zeiler")
	_find("Terug").pressed.emit()
	await _wait(2)

	# Vrij rondzeilen: geen banner
	_assert(current_scene._keuzes().is_empty(), "startscherm: het vaste menubeeld")
	_find("Vrij zeilen").pressed.emit()
	await _wait(2)
	gs.scouts = 3
	var beeld: Dictionary = current_scene._keuzes()
	gs.wind_van = PI * 0.5
	_assert(beeld["scouts"] == 3 and beeld["wind"] == NetWereld.WINDKRACHT[gs.wind_level] and beeld.has("tijd"), "vóór het uitvaren laat het menubeeld windkracht, scouts en tijd zien")
	_assert(current_scene._keuzes() == beeld, "de windrichting verandert het menubeeld niet")
	_find("Uitvaren").pressed.emit()
	await _wait(5)
	_assert(int(current_scene.input_state["crew_count"]) == 3 and is_equal_approx(current_scene.env.wind_base_from, PI * 0.5), "scouts en windrichting van het scherm vóór het uitvaren gelden in het spel")
	_assert(gs.mode == gs.Mode.VRIJ_VAREN and current_scene.mode_banner == null, "vrij rondzeilen zonder opdrachtkaartje")
	await _wait(30)
	_assert(current_scene.sim_t > 0.0, "boot vaart (simulatie loopt)")

	# Echte toetsdruk (door de hele boom): Esc opent, en pas de volgende druk sluit
	for open: bool in [true, false]:
		for neer: bool in [true, false]:
			var k := InputEventKey.new()
			k.keycode = KEY_ESCAPE
			k.pressed = neer
			Input.parse_input_event(k)
			await _wait(2)
		_assert(PauzeMenu.huidig(self).is_open() == open, "Esc %s het menu" % ("opent" if open else "sluit"))

	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
