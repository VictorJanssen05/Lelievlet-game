extends "res://tests/test_opstarten.gd"
## Dezelfde laadroute, maar dan met Harderhaven gekozen in het menu: ook dan mag het laadscherm niet stilvallen.
## godot --headless -s tests/test_harderhaven_opstarten.gd


func _initialize() -> void:
	kaart = Kaart.HARDERHAVEN
	super()


## Ook wie een eigen vlet heeft, vaart hier een van de negen Bootjes. Die krijgen geen schade.
func _na_laden(m: Node) -> void:
	var namen := {Vloot.naam(m.haven.mijn): true}
	for l: Dictionary in m.haven.liggers:
		if Vloot.soort(int(l["i"])) == BootType.VLET:
			namen[Vloot.naam(int(l["i"]))] = true
	_check(namen.size() == 9 and namen.keys().all(func(n: String) -> bool: return n.begins_with("Bootje ")), "Negen Bootjes: %s" % ", ".join(namen.keys()))
	var schade: BootSchade = m.klus.schade if m.klus != null else null
	if schade != null:
		schade._klap(3.0, "steiger", Vector2(m.phys.pos.x + 2.0, m.phys.pos.z))
		_check(schade.maak_schade(1.0, 1.0, 3.0) == null and schade.plekken.is_empty(), "Een klap geeft geen schade")
	else:
		_check(true, "Er wordt hier geen schade bijgehouden")
	_check((SpelerProfiel.vlet()["plekken"] as Array).is_empty(), "Je eigen vlet blijft heel")
