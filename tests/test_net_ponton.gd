extends "res://tests/test_net_baldur.gd"
## Samen oefenen bij de pontons van de zeilschool: Anna in het echte spelscherm, Bas in zijn vlet erbij. Ieder kiest zijn eigen
## oefening, aan dezelfde kant gaat het om de beurt, het anker houdt ook op de server, en de pontons liggen bij iedereen gelijk.
## Run: godot --headless --path . --script res://tests/test_net_ponton.gd     (in echte tijd, ongeveer een minuut)


func _bij_ponton(id: int, veld: Oefenveld, plek: Vector2, rel: float) -> void:
	var q := veld.naar_wereld(plek)
	w.boten[id]["phys"].reset_state(q.x, q.y, veld.kompas(rel))
	w.boten[id]["resets"] = (int(w.boten[id]["resets"]) + 1) & 0xFF
	w.boten[id]["moor"] = {}


func _run() -> void:
	print("=== Samen oefenen bij de pontons ===")
	Engine.max_fps = 60
	var poort := PP + 5
	var srv := NetServer.new()
	root.add_child(srv)
	srv.start({"naam": "Proef", "poort": poort, "vindbaar": false, "wind": 1, "kaart": Kaart.HARDERHAVEN})
	w = srv.wereld
	var gs: Node = root.get_node("GameState")
	var c := NetClient.maak(self)
	c.verbind("127.0.0.1", poort, "Anna", {})
	await _wacht(10.0, func() -> bool: return c.staat == NetClient.Staat.BINNEN)
	gs.start(gs.Mode.SAMEN)
	await _wacht(90.0, func() -> bool: return c.gestart and current_scene != null and current_scene.get("net_spel") != null and current_scene.is_processing())
	m = current_scene
	var bas := Bas.new()
	bas.lake.load_from_file(Kaart.bestand(Kaart.HARDERHAVEN))
	bas.phys.havens = Kaart.site(bas.lake).havens
	root.add_child(bas)
	bas.net.verbind("127.0.0.1", poort, "Bas", {})
	await _wacht(10.0, func() -> bool: return bas.net.gestart)
	await _wacht(1.5)
	ik = c.mijn_id
	var hij := bas.net.mijn_id
	var p: PontonOefening = m.ponton
	_assert(p != null and not p.kan_kiezen(), "in de haven kun je nog niets kiezen")

	await _toets(KEY_ENTER)
	await _wacht(0.5)
	m.walker.losgooien()
	var veld := Oefenveld.new(Pontons.plek(0), w.env.wind_base_from)
	_bij_ponton(ik, veld, Vector2(30, -40), -60.0)
	_bij_ponton(hij, veld, Vector2(-30, -40), 60.0)
	await _wacht(3.0, func() -> bool: return p.kan_kiezen())
	_assert(p.bij == 0 and p.kan_kiezen(), "bij het grote ponton wel")
	await _toets(KEY_SPACE)
	_assert(is_instance_valid(p.keuze), "spatie opent de keuze")
	if is_instance_valid(p.keuze):
		p.keuze.sluit()

	p.kies(0, "hogerwal")
	await _wacht(0.6)
	bas.net.vraag("oefen", {"p": 0, "wat": "hogerwal"})
	await _wacht(0.6)
	_assert(p.rij() == [ik, hij] and p.eerst() == "", "Anna koos eerst en is aan de beurt")
	_assert(str(bas.net.spelers[ik]["oefen"]["wat"]) == "hogerwal", "Bas ziet wat Anna oefent")
	p.opnieuw()
	await _wacht(0.6)
	_assert(p.rij() == [hij, ik] and p.eerst() == "Bas", "na haar ronde sluit ze achteraan")
	bas.net.vraag("oefen", {"p": 0, "wat": "anker"})
	await _wacht(0.6)
	_assert(p.eerst() == "" and p.wie(0, "anker") == ["Bas"] and p.bezig(), "Bas gaat ankeren: Anna is weer aan de beurt, met haar eigen opdracht")
	bas.net.vraag("oefen", {"p": 9, "wat": "hogerwal"})
	await _wacht(0.6)
	_assert(p.wie(0, "anker").is_empty() and bas.net.spelers[hij]["oefen"].is_empty(), "een ponton dat er niet is, telt niet")

	print("-- de wind draait")
	var was := w.havens.pontons.wind
	srv.zet_wind(1, was + 1.2)
	await _wacht(4.0, func() -> bool: return w.havens.pontons.wind != was)
	await _wacht(1.0)
	var a: float = m.phys.havens.pontons.wind
	_assert(w.havens.pontons.wind != was and is_equal_approx(a, w.havens.pontons.wind) and is_equal_approx(bas.phys.havens.pontons.wind, a), "de pontons draaien mee, bij iedereen gelijk")
	_assert(is_equal_approx(p.veld.wind_van, a) and p.bezig(), "de oefening draait mee")

	print("-- ankeren")
	p.kies(0, "anker")
	veld = p.veld
	_bij_ponton(ik, veld, Vector2(-44, -22), 0.0)
	await _wacht(1.0)
	while p.loop.opdracht().soort != "anker":
		p.loop.nu += 1
	_assert(p.anker_uit(), "het anker zakt")
	await _wacht(12.0)
	var s := bas.net.kijk(ik)
	_assert(not (w.boten[ik]["neus"] as Dictionary).is_empty() and bool(s["neuslijn"]), "de server houdt de lijn vast en Bas ziet hem")
	var weg := Vector2(m.phys.pos.x, m.phys.pos.z).distance_to(veld.naar_wereld(Vector2(-44, -22)))
	_assert(weg < NeusLijn.ANKER + 4.0, "ze blijft achter het anker liggen (%.1f m)" % weg)
	await _toets(KEY_9)
	await _wacht(1.0)
	_assert((w.boten[ik]["neus"] as Dictionary).is_empty(), "anker op")

	p.stop()
	await _wacht(0.6)
	_assert(not p.bezig() and bas.net.spelers[ik]["oefen"].is_empty(), "gestopt, ook bij Bas")
	_assert(c.staat == NetClient.Staat.BINNEN, "nog steeds verbonden")
	bas.free()
	print("DONE: %d failures" % _fouten)
	quit(1 if _fouten > 0 else 0)
