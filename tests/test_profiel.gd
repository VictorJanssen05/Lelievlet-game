extends SceneTree
## Mijn Vlet: spelersprofiel, bewaren met reservekopie, eigendom en het formulier.
## Run: godot --headless --path . --script res://tests/test_profiel.gd

const PAD := "user://test_profiel.json"
var _fout := 0


func _c(ok: bool, wat: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", wat)
	if not ok:
		_fout += 1


func _initialize() -> void:
	_run.call_deferred()


func _wis() -> void:
	for e in ["", ".tmp", ".bak", ".kapot"]:
		DirAccess.remove_absolute(PAD + e)
	SpelerProfiel.vergeet()


func _run() -> void:
	print("=== Mijn Vlet: profiel ===")
	SpelerProfiel.pad = PAD
	SpelerProfiel.bewaren = true
	_wis()
	_c(not SpelerProfiel.heeft_vlet() and Vloot.gekozen() >= 0 and not Vloot.is_eigen(Vloot.gekozen()), "nieuwe speler heeft nog geen vlet")
	_c(not SpelerProfiel.ontvang("k.a.n.k.e.r", "12", "#1d7a3a", 2), "lelijke naam: geen vlet")
	_c(not SpelerProfiel.ontvang("Zilvermeeuw", "12345", "#1d7a3a", 2) and not SpelerProfiel.ontvang("Zilvermeeuw", "", "#1d7a3a", 2) and not SpelerProfiel.ontvang("Zilvermeeuw", "1a", "#1d7a3a", 2), "zeilnummer: 1 tot 4 cijfers")
	_c(not SpelerProfiel.ontvang("Zilvermeeuw", "007", "#123456", 2), "alleen de vaste beslagkleuren")
	_c(SpelerProfiel.ontvang("  Zilvermeeuw ", "007", "#1d7a3a", 2), "vlet in ontvangst genomen")
	var v := SpelerProfiel.vlet()
	var id: String = v["id"]
	_c(v["naam"] == "Zilvermeeuw" and v["nummer"] == "007" and v["eigenaar"] == SpelerProfiel.d["speler"] and id.length() == 32, "naam netjes, voorloopnullen blijven, eigenaar klopt")
	_c(not SpelerProfiel.ontvang("Tweede", "1", "#1d7a3a", 1) and SpelerProfiel.vlet()["id"] == id, "je krijgt er maar één")
	_c(Vloot.gekozen() == 2 and Vloot.is_eigen(2) and Vloot.naam(2) == "Zilvermeeuw" and Vloot.opties(2)["nummer"] == "007", "de vloot kent hem")

	var n := SpelerProfiel.botsing({"soort": "klap", "mat": "staal", "e": 700.0, "imp": 900.0, "v": 1.6, "vt": 0.2, "x": 1.0, "z": 0.9, "nx": 0.0, "nz": -1.0})
	_c(n >= 3 and v["deuken"].size() == 1 and int(v["botsingen"]) == 1, "harde klap geeft een deuk in het profiel (niveau %d)" % n)
	EigenVlet.gevaren(2.0, 1800.0)
	_c(is_equal_approx(v["uren"], 0.5) and is_equal_approx(v["meters"], 3600.0) and float(v["vuil"]) > 0.0, "vaaruren, afstand en vuil tellen mee")
	SpelerProfiel.les_klaar("M06", 0, true)
	_c(SpelerProfiel.d["diplomas"].is_empty(), "één les is nog geen diploma")
	for l in ["M07", "M11"]:
		SpelerProfiel.les_klaar(l, 0, true)
	_c(SpelerProfiel.d["diplomas"].has("Speldiploma WSA 2"), "alle lessen van WSA 2: speldiploma")
	var schade := JSON.stringify([v["plekken"], v["deuken"]])
	SpelerProfiel.schrijf()
	SpelerProfiel.vergeet()
	v = SpelerProfiel.vlet()
	_c(v["id"] == id and v["naam"] == "Zilvermeeuw" and v["deuken"].size() == 1 and v["plekken"].size() == JSON.parse_string(schade)[0].size(), "na opnieuw starten alles er nog")
	_c(is_equal_approx(float(v["uren"]), 0.5) and SpelerProfiel.d["lessen"]["M06"]["badge"], "ook uren en lessen")

	var versie := int(v["versie"])
	_c(SpelerProfiel.wijzig("Zilvermeeuw", "42", "#1d7a3a") and v["nummer"] == "42" and v["deuken"].size() == 1 and int(v["versie"]) > versie, "nummer veranderen laat de schade zitten")
	_c(not SpelerProfiel.wijzig("h1tl3r", "42", "#1d7a3a") and v["naam"] == "Zilvermeeuw", "wijzigen met een lelijke naam mag niet")
	SpelerProfiel.schrijf()

	# kapot bestand: de reservekopie neemt het over
	var f := FileAccess.open(PAD, FileAccess.WRITE)
	f.store_string("{\"kapot")
	f.close()
	SpelerProfiel.vergeet()
	_c(SpelerProfiel.heeft_vlet() and SpelerProfiel.vlet()["id"] == id, "kapot bestand: vlet uit de reservekopie")
	SpelerProfiel.schrijf()
	SpelerProfiel.vergeet()
	_c(SpelerProfiel.vlet()["id"] == id, "en daarna weer gewoon")
	var t0 := Time.get_ticks_usec()
	for i in 20:
		SpelerProfiel.schrijf()
	print("  bewaren kost %.2f ms" % ((Time.get_ticks_usec() - t0) / 20000.0))
	SpelerProfiel.nieuwe_versie()
	var rev := int(SpelerProfiel.d["rev"])
	for i in 60:
		SpelerProfiel.tik(1.0 / 60.0)
	_c(int(SpelerProfiel.d["rev"]) == rev, "niet elke tel naar de schijf")
	for i in 60:
		SpelerProfiel.tik(1.0 / 60.0)
	_c(int(SpelerProfiel.d["rev"]) == rev + 1, "maar wel na anderhalve seconde")

	SpelerProfiel.keur_naam_af()
	_c(not SpelerProfiel.naam_goed() and SpelerProfiel.toon_naam() == NaamFilter.NEUTRAAL and Vloot.opties(2)["romp_naam"] == NaamFilter.NEUTRAAL, "afgekeurde naam: neutrale naam op de boot")
	_c(SpelerProfiel.wijzig("Fuut", "42", "#1d7a3a") and SpelerProfiel.toon_naam() == "Fuut", "nieuwe naam en klaar")
	var pas := SpelerProfiel.pas()
	_c(not pas.has("uren") and not pas.has("meters") and not pas.has("botsingen"), "privégegevens gaan niet naar andere spelers")

	print("-- schermen --")
	_wis()
	change_scene_to_file("res://scenes/menus/main_menu.tscn")
	for i in 4:
		await process_frame
	var menu: Node = current_scene
	menu.open_mijn_vlet()
	await process_frame
	var m: MijnVlet = menu._mijn
	_c(m.formulier != null, "eerste keer: vlet in ontvangst nemen")
	m.formulier.naam.text = "f u c k"
	m._ontvang()
	_c(not SpelerProfiel.heeft_vlet() and m.formulier._fout_naam.text == VletFormulier.FOUT, "lelijke naam: vriendelijke melding")
	_c(m.formulier.opties()["romp_naam"] == "", "en hij komt niet op de boot")
	m.formulier.naam.text = "Waterhoen"
	m.formulier._nummer_anders("12x")
	_c(m.formulier.nummer.text == "12", "letters vallen uit het zeilnummer")
	m.formulier._kies_kleur(9)
	m._ontvang()
	await process_frame
	_c(SpelerProfiel.vlet().get("naam") == "Waterhoen" and SpelerProfiel.vlet()["beslag"] == SpelerProfiel.KLEUREN[9] and menu._mijn == null, "in ontvangst genomen, terug in het menu")
	menu.open_mijn_vlet()
	await process_frame
	_c(menu._mijn.formulier == null and not menu._mijn.find_children("*", "GridContainer", true, false).is_empty(), "daarna: het bootpaspoort")
	menu._mijn.toon_wijzigen()
	menu._mijn.formulier.nummer.text = "0815"
	menu._mijn._bewaar()
	_c(SpelerProfiel.vlet()["nummer"] == "0815", "wijzigen in Mijn Vlet")
	_wis()
	print("DONE OK" if _fout == 0 else "DONE %d fouten" % _fout)
	quit(_fout)
