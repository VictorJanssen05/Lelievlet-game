extends "res://tests/test_opstarten.gd"
## Dezelfde laadroute, maar dan met Harderhaven gekozen in het menu: ook dan mag het laadscherm niet stilvallen.
## godot --headless -s tests/test_harderhaven_opstarten.gd


func _initialize() -> void:
	kaart = Kaart.HARDERHAVEN
	# een speler met een eigen vlet vol schade: niets daarvan hoort op het Bootje, en er komt ook niets bij
	SpelerProfiel.ontvang("Zeehond", "1234", SpelerProfiel.KLEUREN[0], 3, [{"id": 0, "zone": "rood", "soort": "schram", "p": [1.1, 0.27, -0.88],
		"n": [0.1, 0.12, -0.98], "r": 0.22, "ernst": 0.5, "hoek": 0.0, "stap": 0, "gaaf": false, "tijd": 0, "zaad": 7}])
	super()


## Ook wie een eigen vlet heeft, vaart hier een van de negen Bootjes. Die krijgen geen schade.
func _na_laden(m: Node) -> void:
	var namen := {Vloot.naam(m.haven.mijn): true}
	for l: Dictionary in m.haven.liggers:
		if Vloot.soort(int(l["i"])) == BootType.VLET:
			namen[Vloot.naam(int(l["i"]))] = true
	_check(namen.size() == 9 and namen.keys().all(func(n: String) -> bool: return n.begins_with("Bootje ")), "Negen Bootjes: %s" % ", ".join(namen.keys()))
	_check(SpelerProfiel.heeft_vlet() and Vloot.naam(m.haven.mijn) == "Bootje Rood", "Met een eigen vlet begin je in een Bootje: %s" % Vloot.naam(m.haven.mijn))
	var voor := JSON.stringify([SpelerProfiel.vlet()["plekken"], SpelerProfiel.vlet()["deuken"], SpelerProfiel.vlet()["vuil"]])
	_check(m.klus == null and m.eigen != null and m.phys.meter == null and Vloot.eigen_plek() == -1, "Het Bootje houdt geen schade bij")
	m.phys.u = 2.0
	for i in 5:
		m.eigen.update(60.0, true)
	_check(m.player_boat["group"].get_node_or_null("vhull_vel") == null, "Geen schade te zien op het Bootje")
	_check(JSON.stringify([SpelerProfiel.vlet()["plekken"], SpelerProfiel.vlet()["deuken"], SpelerProfiel.vlet()["vuil"]]) == voor, "Je eigen vlet krijgt geen schade of vuil")
