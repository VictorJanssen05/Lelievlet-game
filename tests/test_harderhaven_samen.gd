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
	await _paal(w)
	await _zwemmen(w)
	await _andere_boot(w)
	await _rib(w, ik)
	_assert(m.motorboten.size() == 3 and kijker.net.motorboot_standen.size() == 3, "de Baldur, de Whaly en de Animal liggen er, ook bij Bas")
	for b: BaldurMode in m.motorboten:
		await _motorboot(w, ik, b)
	await _einde(pid)


## Met één lijn vanaf de neus aan een boxpaal: de server rekent de lijn mee en Bas ziet hem.
func _paal(w: Walker) -> void:
	await _toets(KEY_ENTER)
	await _wacht(0.3)
	await _toets(KEY_9)
	_assert(w.moor == null and w.paal_lijn.keus() == Vector2.INF, "losgegooid, de paal is nog te ver")
	for i in 20:      # S tot de neus bij de paal is
		if w.paal_lijn.keus() == Vector2.INF:
			await _toets(KEY_S, 1.0)
	_assert(w.paal_lijn.keus() != Vector2.INF, "achteruit de box uit tot de neus bij de paal is")
	await _toets(KEY_9)
	await _wacht(1.5)
	_assert(w.neuslijn != null and bool(_boot_bij_ander().get("neuslijn", false)), "de lijn zit om de paal, en Bas ziet dat")
	await _wacht(12.0)
	var s := _boot_bij_ander()
	var l: Dictionary = w.neuslijn if w.neuslijn != null else {"x": INF, "z": INF, "lang": 0.0}
	_assert(NeusLijn.paal(l).distance_to(m.phys.get_boat_transform() * Sleep.BOEG) < float(l["lang"]) + 0.4 and Vector2(s["x"] - m.phys.pos.x, s["z"] - m.phys.pos.z).length() < 1.0,
		"hij blijft eraan hangen, bij Bas op dezelfde plek")
	await _toets(KEY_9)
	await _wacht(1.0)
	_assert(w.neuslijn == null and not bool(_boot_bij_ander().get("neuslijn", false)), "los van de paal, ook bij Bas")
	w.start_on_jetty()
	await _wacht(4.0, func() -> bool: return w.on_foot and w.moor != null)
	await _wacht(1.5)
