extends "res://tests/test_net_voet.gd"
## Samen zeilen in Harderhaven: het echte spelscherm op een echte server, met Bas die meekijkt. Zelfde stappen als op de Kralingse
## Plas, zonder de Thor, de Avontuur en de botenloods, want die zijn er hier niet.
## Run: godot --headless --path . --script res://tests/test_harderhaven_samen.gd     (in echte tijd, ongeveer een minuut)


func _run() -> void:
	print("=== Samen zeilen in Harderhaven ===")
	var pid := await _begin(PP + 7, Kaart.HARDERHAVEN)
	var w: Walker = m.walker
	var ik := c.mijn_id
	_assert(c.kaart == Kaart.HARDERHAVEN and kijker.net.kaart == Kaart.HARDERHAVEN and m.kaart_nu() == Kaart.HARDERHAVEN, "de host koos Harderhaven, iedereen laadt die kaart")
	_assert(m.world_builder.site is HarderhavenSite and m.helling == null, "de haven van de zeilschool, zonder botenloods")
	_assert(m.thor == null and m.wachtschip == null, "de Thor en de Avontuur liggen hier niet")
	_naambordjes()
	await _steiger(w, ik)
	await _varen(w)
	await _zwemmen(w)
	await _andere_boot(w)
	await _rib(w, ik)
	await _baldur(w, ik)
	await _einde(pid)
