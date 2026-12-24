class_name Overstap
extends RefCounted
## Overstappen in de RIB (F6 of Enter) en weer terug: onthoudt waar je was, en zorgt dat je maar op één plek tegelijk bent.
## Gebruikt door TenderMode, alleen en bij samen zeilen.


## Waar je nu bent, om straks met terug() weer heen te gaan: {on_foot, p, hdg, moor, schip, lok}.
## schip = het schip (ThorMode, WachtschipMode of BaldurMode) dat je stuurt of waar je op loopt, lok = je plek daarop.
static func onthoud(m: Node) -> Dictionary:
	var w: Walker = m.walker
	var ph = m.phys
	var uit := {"on_foot": w.on_foot, "p": w.p if w.on_foot else ph.pos, "hdg": w.hdg if w.on_foot else ph.get_compass_heading(), "moor": w.moor, "schip": null}
	var s: Node = m.schip_nu()
	if s != null:
		uit.merge({"on_foot": true, "schip": s, "p": s.ship.pos, "hdg": PI * 0.5 - s.yaw()}, true)
		if s == m.thor:
			uit["lok"] = ThorBuilder.STUURPLEK
		elif s == m.wachtschip:
			uit["lok"] = AvontuurLopen.STUURPLEK
	elif w.on_foot and m.thor != null and m.thor.aan_boord:
		uit.merge({"schip": m.thor, "lok": m.thor._lok}, true)
	elif w.on_foot and m.wachtschip != null and m.wachtschip.lopen.aan_boord:
		uit.merge({"schip": m.wachtschip, "lok": m.wachtschip.lopen._lok}, true)
	if uit["schip"] != null:
		uit["draai"] = float(uit["hdg"]) + uit["schip"].yaw()      # kijkrichting ten opzichte van het schip
	return uit


## Je gaat ergens anders heen: laat elk stuurwiel los en loop op geen enkel dek meer mee.
static func verlaat(m: Node) -> void:
	for s: Node in [m.thor, m.wachtschip] + m.motorboten:
		if s != null and s.driving:
			s.laat_stuur()
	if m.thor != null:
		m.thor.aan_boord = false
	if m.wachtschip != null:
		m.wachtschip.lopen.aan_boord = false
	if m.walker.vletten != null:
		m.walker.vletten.aan_boord = {}


## Weer te voet waar je was. Op een schip: op dezelfde plek op dat schip, ook als het intussen ergens anders ligt.
static func terug(m: Node, was: Dictionary) -> void:
	var w: Walker = m.walker
	var s: Node = was.get("schip")
	if s == null:
		w._to_foot(was["p"], float(was["hdg"]))
	elif was.has("lok"):
		s.sta_op(was["lok"], float(was["draai"]) - s.yaw())
	else:      # een motorboot: op de kant ernaast
		var plek: Vector2 = s._wal()
		if plek == Vector2.INF:
			w.start_on_jetty()
		else:
			w._to_foot(Vector3(plek.x, 0.0, plek.y), atan2(plek.x - s.ship.pos.x, -(plek.y - s.ship.pos.z)))
