extends "res://tests/test_net_voet.gd"
## Samen zeilen: van boot wisselen met F6 en Enter. Er is steeds precies één poppetje van jou, en een schip dat je met F6
## verlaat ligt daarna weer in zijn box.
## Run: godot --headless --path . --script res://tests/test_net_bootwissel.gd     (in echte tijd, ongeveer een minuut)


func _run() -> void:
	print("=== Samen zeilen: van boot wisselen ===")
	var pid := await _begin(PP + 9, Kaart.PLAS)
	var ik := c.mijn_id
	await _van_de_wal()
	await _van_het_dek()
	for schip: Node in [m.thor, m.wachtschip, m.baldur]:
		await _van_het_stuur(schip, ik)
	await _met_bas_aan_boord(ik)
	await _einde(pid)


## Al jouw poppetjes die je nu kunt zien.
func _ikken() -> Array:
	var uit := []
	for p: Array in [["te voet", m.walker.sailor], ["RIB", m.tender.driver], ["Thor", m.thor.driver], ["Avontuur", m.wachtschip.driver],
			["Baldur", m.baldur.driver], ["vlet", m.player_boat["parts"]["crew"][0]["node"]]]:
		if (p[1] as Node3D).is_visible_in_tree():
			uit.append(p[0])
	return uit


func _een(waar: String, wat: String) -> void:
	_assert(_ikken() == [waar], "%s: alleen het poppetje %s (%s)" % [wat, waar, ", ".join(_ikken())])


func _thuis(schip: Node) -> bool:
	var s: Dictionary = kijker.net.kijk_thor() if schip == m.thor else kijker.net.kijk_avontuur() if schip == m.wachtschip else kijker.net.kijk_motorboot()
	return schip.in_box() and Vector2(s["x"] - schip.ship.pos.x, s["z"] - schip.ship.pos.z).length() < 0.5


func _f6(erin: bool) -> void:
	await _toets(KEY_F6)
	await _wacht(3.0, func() -> bool: return m.tender.driving == erin)
	await _wacht(0.8)


## Vanaf de kant in de Baldur en in de RIB: op de kant blijft niemand staan.
func _van_de_wal() -> void:
	_een("te voet", "op de steiger")
	var b: BaldurMode = m.baldur
	var plek := b._wal()
	await _sta(Vector3(plek.x, m.walker.surface_at(plek.x, plek.y)["h"], plek.y))
	await _toets(KEY_ENTER)
	await _wacht(3.0, func() -> bool: return b.driving)
	await _wacht(0.5)
	_een("Baldur", "in de Baldur gestapt")
	await _toets(KEY_ENTER)
	await _wacht(3.0, func() -> bool: return not b.driving)
	await _wacht(0.5)
	_een("te voet", "weer uitgestapt")
	await _f6(true)
	_een("RIB", "F6 vanaf de kant")
	await _f6(false)
	_een("te voet", "nog een keer F6")
	_assert(m.walker.p.distance_to(Vector3(plek.x, m.walker.p.y, plek.y)) < 1.0, "je staat weer waar je stond")


## Het stuurwiel van de Thor losgelaten en naar het achterdek gelopen (de schermafbeelding van Victor).
func _van_het_dek() -> void:
	var th: ThorMode = m.thor
	await _sta(th.node.transform * ThorBuilder.STUURPLEK)
	await _toets(KEY_ENTER)
	await _wacht(3.0, func() -> bool: return th.driving)
	await _wacht(0.5)
	_een("Thor", "aan het stuurwiel")
	await _toets(KEY_ENTER)
	await _wacht(3.0, func() -> bool: return not th.driving)
	await _wacht(0.3)
	await _sta(th.node.transform * Vector3(-3.0, 0.3, -0.68))
	_een("te voet", "op het achterdek")
	_assert(th.aan_boord, "je staat op de Thor")
	await _f6(true)
	_een("RIB", "F6 vanaf het dek")
	_assert(not th.aan_boord and not m.walker.on_foot, "je bent niet meer op de Thor")
	await _toets(KEY_ENTER)
	await _wacht(1.0)
	_assert(not th.driving, "Enter in de RIB pakt niet het stuurwiel van de Thor")
	if m.tender.driving:
		await _f6(false)
		_assert(th.aan_boord and m.walker.on_foot and not m.walker.swim, "F6: je staat weer op de Thor")
		_een("te voet", "terug op de Thor")


func _pak(schip: Node) -> void:
	if schip == m.baldur:
		var plek: Vector2 = schip._wal()
		await _sta(Vector3(plek.x, m.walker.surface_at(plek.x, plek.y)["h"], plek.y))
	else:
		await _sta(schip.node.transform * (ThorBuilder.STUURPLEK if schip == m.thor else AvontuurLopen.STUURPLEK))
	await _toets(KEY_ENTER)
	await _wacht(3.0, func() -> bool: return schip.driving)
	await _wacht(0.4)


func _vaar_weg(schip: Node) -> void:
	var p0: Vector3 = schip.ship.pos
	if schip == m.wachtschip:
		schip._trossen()
	schip.ship.start_engine()
	schip.ship.lever = 0.8
	await _wacht(15.0, func() -> bool: return schip.ship.pos.distance_to(p0) > 5.0)
	schip.ship.lever = 0.0
	await _wacht(1.0)


func _van_het_stuur(schip: Node, ik: int) -> void:
	var naam := "Thor" if schip == m.thor else "Avontuur" if schip == m.wachtschip else "Baldur"
	await _pak(schip)
	_een(naam, "aan het stuur")
	await _vaar_weg(schip)
	var was: Vector3 = schip.ship.pos
	_assert(schip.driving and not schip.in_box(), "%s is weggevaren" % naam)
	await _f6(true)
	_assert(m.tender.driving and not m.op_schip() and not m.walker.on_foot, "F6: van de %s in de RIB" % naam)
	_een("RIB", "van de %s in de RIB" % naam)
	_assert(m.tender.rib.pos.distance_to(was) < 45.0, "de RIB ligt bij waar je was (%.0f m)" % m.tender.rib.pos.distance_to(was))
	_assert(_thuis(schip) and schip.moored, "de %s ligt weer in zijn box, ook voor Bas" % naam)
	await _f6(false)
	_assert(m.walker.on_foot and not m.walker.swim and not m.op_schip(), "nog een keer F6: je staat bij de %s, niet in je vlet" % naam)
	_assert(schip == m.baldur or m.walker.aan_boord_schip() != null, "op het dek of op de kant ernaast")
	_assert(_ikken().size() <= 1 and not _ikken().any(func(s: String) -> bool: return s != "te voet"), "geen poppetjes over (%s)" % ", ".join(_ikken()))
	m.walker.start_on_jetty()
	await _wacht(3.0)


## Loopt er nog iemand op de Thor, dan springt hij niet weg onder diens voeten.
func _met_bas_aan_boord(_ik: int) -> void:
	await _pak(m.thor)
	await _vaar_weg(m.thor)
	kijker.net.stuur_loper({"te_voet": true, "vast": false, "droog": false, "neuslijn": false, "schip": NetProtocol.SCHIP_THOR, "x": -3.0, "y": 0.3, "z": 0.0,
		"yaw": 0.0, "speed": 0.0, "houding": "stand"})
	await _wacht(0.8)
	await _f6(true)
	_een("RIB", "Bas is nog op de Thor")
	_assert(not m.thor.in_box() and not m.thor.driving, "de Thor blijft dan liggen waar hij is")
	await _f6(false)
	_assert(m.thor.aan_boord, "en F6 zet je er weer op")
