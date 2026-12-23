extends SceneTree
## Headless test voor de beeldinstellingen: klopt de lijst (BeeldLijst), en werken opvragen, wijzigen, bewaren,
## herstellen en toepassen (Grafisch)? Gebruikt een eigen bestand, dus niet dat van de speler.
## Run: godot --headless --path . --script res://tests/test_beeld.gd

const PROEF := "user://grafisch_test.cfg"
var _failures := 0
var _keren := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _tel() -> void:
	_keren += 1


## Hardware: welk niveau hoort bij welke meting, en onthouden per computer.
func _meten() -> void:
	print("== computer meten")
	var hd := Vector2i(1920, 1080)
	var N := Grafisch.Niveau
	_assert(Hardware.kies(1.0, 3.0, hd, 16, 32, true) == N.ULTRA, "zeer snelle videokaart: Ultra")
	_assert(Hardware.kies(1.6, 3.0, hd, 16, 32, true) == N.HOOG and Hardware.kies(1.45, 3.0, Vector2i(3840, 2160), 16, 32, true) == N.HOOG, "sterke videokaart: Hoog, ook op een 4K-scherm")
	_assert(Hardware.kies(4.0, 6.0, hd, 8, 16, true) == N.LAAG and Hardware.kies(25.0, 6.0, hd, 8, 8, true) == N.ZEER_LAAG, "laptop met ingebouwde videokaart: Laag of Zeer laag")
	_assert(Hardware.kies(1.0, 10.0, hd, 4, 16, true) == N.NORMAAL and Hardware.kies(1.0, 3.0, hd, 2, 4, true) == N.LAAG, "trage processor of weinig geheugen houdt het niveau laag")
	_assert(Hardware.kies(0.0, 3.0, hd, 8, 16, true) == N.LAAG and Hardware.kies(1.0, 3.0, hd, 8, 16, false) == N.ZEER_LAAG, "meten mislukt of geen Vulkan: veilig niveau")
	Grafisch.zet_automatisch()
	Grafisch.vergeet_meting()
	_assert(Grafisch.meten_nodig(), "nog niet gemeten: meten bij de start")
	Grafisch.zet_gemeten(N.NORMAAL, Hardware.vingerafdruk(), 3.0, 4.0)
	_opnieuw()
	_assert(not Grafisch.meten_nodig() and Grafisch.niveau() == N.NORMAAL and not Grafisch.zelf_gekozen, "gemeten niveau staat aan en blijft na herstart")
	Grafisch.zet_gemeten(N.NORMAAL, "een andere computer", 3.0, 4.0)
	_assert(Grafisch.meten_nodig(), "andere videokaart of processor: opnieuw meten")
	Grafisch.zet(N.ULTRA)
	_assert(not Grafisch.meten_nodig(), "zelf gekozen: niet meten")
	Grafisch.zet_automatisch()
	_assert(Grafisch.niveau() == N.NORMAAL and not Grafisch.zelf_gekozen, "terug naar Automatisch: het gemeten niveau")
	var cfg := ConfigFile.new()
	cfg.set_value("beeld", "niveau", 2)
	cfg.save(PROEF)
	_opnieuw()
	_assert(Grafisch.niveau() == N.HOOG and Grafisch.zelf_gekozen, "oud bestand met Hoog blijft Hoog")
	_opnieuw()
	_assert(Grafisch.niveau() == N.HOOG, "en schuift maar een keer op")
	Grafisch.zet_automatisch()


func _opnieuw() -> void:      # alsof het spel opnieuw start
	Grafisch._niveau = -1


func _initialize() -> void:
	print("== lijst")
	var fout: Array[String] = []
	for s in BeeldLijst.LIJST:
		var d: Dictionary = BeeldLijst.LIJST[s]
		for veld in ["groep", "naam", "uitleg", "soort", "direct", "kosten"]:
			if not d.has(veld):
				fout.append("%s mist %s" % [s, veld])
		if not BeeldLijst.GROEPEN.has(d["groep"]) or d.has("vast") == d.has("niveaus"):
			fout.append(s + ": groep, of vast/niveaus")
		for w in ([d["vast"]] if d.has("vast") else d["niveaus"]):
			var past: bool = w is bool if d["soort"] == "aanuit" else (w >= d["min"] and w <= d["max"] if d["soort"] == "schuif" else d["opties"].any(func(o: Array) -> bool: return o[0] == w))
			if not past:
				fout.append("%s: %s past niet" % [s, w])
		if d.has("niveaus") and d["niveaus"].size() != 5:
			fout.append(s + ": geen vijf niveaus")
	_assert(fout.is_empty(), "elke instelling is compleet en de waarden passen %s" % [fout])
	var n := 0
	for g in BeeldLijst.GROEPEN:
		n += Grafisch.in_groep(g).size()
		_assert(Grafisch.in_groep(g).size() > 0, "groep %s heeft instellingen" % g)
	_assert(n == BeeldLijst.LIJST.values().filter(func(d: Dictionary) -> bool: return not d.has("gepland")).size(), "alle %d werkende instellingen zitten in een groep" % n)

	print("== opvragen en wijzigen")
	_assert(Grafisch.niveau() == Grafisch.Niveau.LAAG, "headless draait op Laag")
	Grafisch.bestand = PROEF
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROEF))
	_opnieuw()
	print("== vlot houden")
	_assert(AutoSchaal.kies(0, 25.0, 2.0) == 1 and AutoSchaal.kies(0, 25.0, 0.2) == 0, "te trage videokaart: na een seconde een stap minder scherp")
	_assert(AutoSchaal.kies(4, 40.0, 9.0) == 4, "niet verder dan de laatste stap")
	_assert(AutoSchaal.kies(2, 5.0, 9.0) == 1 and AutoSchaal.kies(2, 11.0, 9.0) == 2, "alleen terug omhoog als er echt ruimte is")
	Grafisch._niveau = 3
	Grafisch.zelf_gekozen = false
	_assert(Grafisch.lager() and Grafisch.niveau() == 2, "niet zelf gekozen: het spel mag een niveau lager")
	_opnieuw()
	_assert(Grafisch.niveau() == 2, "en onthoudt dat voor de volgende keer")
	_assert(Grafisch.hoger() and Grafisch.niveau() == 3 and not Grafisch.hoger(), "veel ruimte: een niveau hoger, maar nooit vanzelf naar Ultra")
	_assert(AutoSchaal.mag_hoger(1, 2.0, 99) and not AutoSchaal.mag_hoger(1, 9.0, 99) and not AutoSchaal.mag_hoger(1, 2.0, 2), "omhoog alleen met ruimte, en niet naar wat al te zwaar bleek")
	_meten()
	Grafisch.zet(4)
	_assert(not Grafisch.lager() and Grafisch.niveau() == 4, "zelf gekozen blijft staan")
	print("== grond in tegels")
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0), Vector3(0, 0, 10), Vector3(500, 0, 0), Vector3(510, 0, 0), Vector3(500, 0, 10)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arr[Mesh.ARRAY_COLOR] = PackedColorArray([Color.RED, Color.RED, Color.RED, Color.BLUE, Color.BLUE, Color.BLUE])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 3, 4, 5])
	var tegels := WorldBuilder.grond_tegels(arr)
	_assert(tegels.size() == 2 and tegels[0].surface_get_array_index_len(0) == 3 and tegels[1].surface_get_array_index_len(0) == 3, "alle driehoeken komen in een tegel terecht")
	Grafisch.zet(3)
	_assert(Grafisch.wil("msaa") == 1 and not Grafisch.is_aangepast(), "niveau Hoog zet alles op de waarden van Hoog")
	Grafisch.zet_los("msaa", 3.0)
	_assert(Grafisch.wil("msaa") is int and Grafisch.wil("msaa") == 3 and Grafisch.is_aangepast("msaa") and Grafisch.is_aangepast(), "een losse waarde wint van het niveau")
	Grafisch.zet_los("schaal", 99)
	_assert(is_equal_approx(Grafisch.wil("schaal"), 1.5), "te grote waarde wordt begrensd")
	Grafisch.zet_los("msaa", 77)
	_assert(Grafisch.wil("msaa") == 1, "onbekende keuze valt terug op het niveau")
	Grafisch.zet_los("bladeren", 0.75)
	_assert(not Grafisch.is_aangepast("bladeren"), "zelfde waarde als het niveau telt niet als afwijking")
	_assert(Grafisch.tekst("tijdstip") == "Golden hour", "standaard staat de zon laag")
	Grafisch.zet_los("tijdstip", 3)
	Grafisch.zet_los("kijkhoek", 70)
	Grafisch.zet_los("gi", true)
	_opnieuw()
	_assert(Grafisch.niveau() == 3 and Grafisch.wil("gi") and is_equal_approx(Grafisch.wil("schaal"), 1.5) and is_equal_approx(Grafisch.wil("kijkhoek"), 70.0), "bewaard en terug na opnieuw starten")
	Grafisch.zet(1)
	_assert(Grafisch.tekst("tijdstip") == "Donker", "tijdstip blijft na herstart en wisselen van kwaliteit")
	_assert(not Grafisch.is_aangepast() and not Grafisch.wil("gi") and is_equal_approx(Grafisch.wil("kijkhoek"), 70.0), "ander niveau wist afwijkingen, niet de persoonlijke keuzes")
	_assert(Grafisch.tekst("schaal") == "75%" and Grafisch.tekst("schaduw_ver") == "60 m" and Grafisch.tekst("msaa", 2) == "4x" and Grafisch.tekst("gi") == "Uit", "waarden als tekst")

	print("== toepassen")
	var e := Environment.new()
	e.ssao_enabled = true
	e.fog_density = 0.001
	var zon := DirectionalLight3D.new()
	root.add_child(zon)
	Grafisch.pas_toe(e, zon, root)
	_assert(not e.ssao_enabled and zon.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "Laag: geen SSAO, 2 schaduwstappen")
	for niv in Grafisch.NAMEN.size():
		_assert(is_zero_approx(Grafisch.standaard("nevel", niv)) and not Grafisch.standaard("mist", niv), "%s: standaard geen nevel of mist" % Grafisch.NAMEN[niv])
	Grafisch.zet_los("ssao", true)
	Grafisch.zet_los("ssil", true)
	Grafisch.zet_los("nevel", 2.0)
	Grafisch.zet_los("nevel", 3.0)
	_assert(e.ssao_enabled and not e.ssil_enabled, "meteen aan te zetten, behalve wat de scene zelf niet gebruikt")
	_assert(is_equal_approx(e.fog_density, 0.003), "nevel rekent steeds vanaf de basis")
	_assert(not Grafisch.herladen_nodig(), "directe instellingen vragen geen herladen")
	Grafisch.zet_los("detail", true)
	_assert(Grafisch.herladen_nodig(), "detail vraagt om herladen")
	Grafisch.zet_los("detail", false)
	_assert(not Grafisch.herladen_nodig(), "terugzetten: herladen niet meer nodig")
	var luister := Node.new()
	luister.set_script(load("res://tests/test_beeld_luisteraar.gd"))
	Grafisch.luister(luister.tel)
	Grafisch.luister(_tel)
	Grafisch.zet_los("gloed", false)
	_assert(_keren == 2 and luister.keren == 2, "luisteraars krijgen een seintje")
	luister.free()
	Grafisch.zet_los("gloed", true)
	_assert(_keren == 3, "een verdwenen luisteraar geeft geen fout")
	Grafisch.herstel()
	_assert(not Grafisch.is_aangepast("kijkhoek") and not e.ssao_enabled and is_zero_approx(e.fog_density), "herstel zet alles terug, ook geen nevel")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROEF))
	print("\n%s (%d fout)" % ["ALLES GROEN" if _failures == 0 else "FOUTEN", _failures])
	quit(1 if _failures > 0 else 0)
