class_name NetVoet
extends Node3D
## Te voet bij samen zeilen. Het lopen, instappen en slepen aan de botenkar zijn dezelfde code als in je eentje (Walker,
## HellingMode, ...); dit stuurt 20 keer per seconde door waar je bent en hoe je vlet ligt, en laat de anderen lopen.

const STUUR_ELKE := 0.05           # s

var main: Node
var net: NetClient
var lopers := {}                   # id -> {"zeiler": Sailor, "fase": float}
var _stuur_t := 0.0
var _t := 0.0


func setup(spel: NetSpel) -> void:
	main = spel.main
	net = spel.net
	net.ligplaats.connect(_ligplaats)
	if not net.laatste_ligplaats.is_empty():      # het antwoord kwam al tijdens het laden
		_ligplaats(net.laatste_ligplaats)


## De server heeft onze boot ergens neergelegd: bij de start, terug naar de steiger, of een wissel die niet doorging.
func _ligplaats(d: Dictionary) -> void:
	if main.rekendraad != null:
		main.rekendraad.wacht()
	var w: Walker = main.walker
	if not w.enabled:
		return
	main.haven.zet_mijn(int(d["boot"]))
	var m: Dictionary = d["moor"]
	w.moor = null if m.is_empty() else m.duplicate()
	w.neuslijn = null
	if not m.is_empty():
		main.phys.reset_state(m["x"], m["z"], m["hdg"])
		main.phys.strijk_meteen()
	if d.has("wal"):
		w.op_steiger(d["wal"])


## Elk beeldje vóór de rekenstappen.
func voor_stappen(dt: float) -> void:
	var w: Walker = main.walker
	if not w.enabled or net.soort == "race":
		return
	if net.in_sleep(net.mijn_id) >= 0 or net.in_sleep_baldur(net.mijn_id) >= 0:      # in een sleep zitten er geen lijnen aan de wal
		w.moor = null
		w.neuslijn = null
	net.neuslijn = {} if w.neuslijn == null or w.moor != null else w.neuslijn
	net.moor = {} if w.moor == null else (w.moor as Dictionary).duplicate()
	net.droog = main.helling != null and main.helling.droog
	_stuur_t += dt
	if _stuur_t < STUUR_ELKE or not net.gestart:
		return
	_stuur_t = 0.0
	net.stuur_loper(_melding())
	if main.wachtschip != null and main.wachtschip.driving:
		net.stuur_avontuur(NetProtocol.avontuur_stand_van(main.wachtschip.ship, main.wachtschip.moored, main.wachtschip.lijnen.bits()))
	if main.baldur != null and main.baldur.driving:
		net.stuur_baldur(NetProtocol.baldur_stand_van(main.baldur.ship, main.baldur.moored))


func _melding() -> Dictionary:
	var w: Walker = main.walker
	var ph: BoatPhysics = main.phys
	var d := {"te_voet": w.on_foot, "vast": w.moor != null, "droog": net.droog, "neuslijn": not net.neuslijn.is_empty()}
	if w.on_foot:
		var xf := Transform3D(Basis(Vector3.UP, PI * 0.5 - w.hdg), w.p)
		if main.thor != null and main.thor.aan_boord:      # op een schip: de plek op dat schip, dan loop je bij de anderen ook mee
			d["schip"] = NetProtocol.SCHIP_THOR
			xf = main.thor.ship.get_transform().affine_inverse() * xf
		elif main.wachtschip != null and main.wachtschip.lopen.aan_boord:
			d["schip"] = NetProtocol.SCHIP_AVONTUUR
			xf = main.wachtschip.ship.get_transform().affine_inverse() * xf
		d.merge({"x": xf.origin.x, "y": xf.origin.y, "z": xf.origin.z, "yaw": xf.basis.get_euler().y, "speed": w.speed, "houding": w.houding})
	if w.moor != null:
		d.merge({"mx": w.moor["x"], "mz": w.moor["z"], "mh": w.moor["hdg"]})
	elif not net.neuslijn.is_empty():
		d.merge({"mx": net.neuslijn["x"], "mz": net.neuslijn["z"], "mh": net.neuslijn["lang"]})
	if net.droog:
		d.merge({"px": ph.pos.x, "py": ph.pos.y, "pz": ph.pos.z, "pyaw": wrapf(ph.yaw, -PI, PI), "ppitch": ph.pitch, "pphi": ph.phi})
	var h: HellingMode = main.helling
	if h != null:
		var l := h.loods
		if h.bezig():
			d["houding"] = "trek" if h.trekt else "duw"
			d["speed"] = absf(h.kar_v if h.trekt else l.v)
		d.merge({"kaal": l.vrij or l.mijn_plek >= 0, "loods": l.mijn_plek, "kar": h.in_gebruik(), "kar_vrij": l.vrij,
			"ka": l.a if l.vrij else MaasgroepSite.SLIP_A, "kd": l.d if l.vrij else h.kar_d, "kh": l.hoek if l.vrij else 0.0})
	return d


## De lopers van de anderen, met hun naam erboven.
func toon(dt: float, cam: Vector3) -> void:
	_t += dt
	var spel: NetSpel = main.net_spel
	for id: int in lopers.keys():
		if not net.loper_standen.has(id) or not net.spelers.has(id):
			(lopers[id]["zeiler"] as Node3D).queue_free()
			lopers.erase(id)
	for id: int in net.loper_standen:
		if id == net.mijn_id or not net.spelers.has(id):
			continue
		var s := net.kijk_loper(id)
		if not lopers.has(id):
			var z := Sailor.new(Sailor.clean_look(net.spelers[id].get("look", {})))
			add_child(z)
			lopers[id] = {"zeiler": z, "fase": 0.0}
		var l: Dictionary = lopers[id]
		var xf := Transform3D(Basis(Vector3.UP, s["yaw"]), Vector3(s["x"], s["y"], s["z"]))
		if int(s["schip"]) == NetProtocol.SCHIP_THOR and main.thor != null:
			xf = main.thor.node.transform * xf
		elif int(s["schip"]) == NetProtocol.SCHIP_AVONTUUR and main.wachtschip != null:
			xf = main.wachtschip.node.transform * xf
		var zeiler: Sailor = l["zeiler"]
		zeiler.global_position = xf.origin
		zeiler.rotation = Vector3(0.0, xf.basis.get_euler().y, 0.0)
		var v := float(s["speed"])
		l["fase"] += dt * (2.6 if s["houding"] == "swim" else TAU * (0.9 + v * 0.42) / 2.0 * minf(1.0, v / 0.3 + 0.2))
		zeiler.pose({"mode": s["houding"], "phase": l["fase"], "speed": v, "t": _t, "kracht": 0.6})
		if spel.vloot.has(id):
			var naam: Label3D = spel.vloot[id]["label"]
			naam.visible = xf.origin.distance_to(cam) < NetSpel.NAMEN_TOT
			naam.position = xf.origin + Vector3(0.0, 2.3, 0.0)
