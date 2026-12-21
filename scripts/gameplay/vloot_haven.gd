class_name VlootHaven
extends Node3D
## De zes vletten van de vloot (scripts/core/vloot.gd) in box 4 t/m 9 van de onderste steiger. Eén ervan is jouw boot
## (de fysica, main.player_boat); de andere vijf liggen afgemeerd, met botsing, klaar om in te stappen. Stap je in een
## andere vlet, dan wisselen ze: jouw boot neemt de kleur en het nummer van die vlet over en ligt op zijn plek, en de
## vlet die je verlaat blijft liggen waar jouw boot lag.
## Ook de wrikriem: met gestreken zeilen en losgegooid wrik je met één riem over de spiegel (W).

const BOARD_R := 3.0

var main: Node
var site: MaasgroepSite
var builder: BoatBuilder
var mijn := 0                 # index in Vloot.BOTEN van de boot die jij nu hebt
var liggers: Array = []       # [{i, group, x, z, hdg}] de vijf afgemeerde vletten
var riem: Node3D = null       # wrikriem op de spiegel van jouw boot
var _riem_fase := 0.0


func setup(m: Node, s: MaasgroepSite, b: BoatBuilder) -> void:
	main = m
	site = s
	builder = b
	mijn = Vloot.gekozen()
	for berth: Dictionary in site.berths:
		if not berth.has("boot") or int(berth["boot"]) == mijn:
			continue
		var w := site.to_world(float(berth["a"]), float(berth["d"]))
		var wd := site.v * (berth["dir"] as Vector2).x + site.u * (berth["dir"] as Vector2).y
		liggers.append({"i": int(berth["boot"]), "group": null, "x": w.x, "z": w.y, "hdg": atan2(wd.x, -wd.y)})
	for l: Dictionary in liggers:
		_bouw(l)
	_bouw_riem()


func _bouw(l: Dictionary) -> void:
	if l["group"] != null:
		(l["group"] as Node3D).queue_free()
	var opts := {"logo": true, "crew": false, "low_detail": true, "sails": false}
	opts.merge(Vloot.opties(int(l["i"])), true)
	var g: Node3D = builder.build_lelievlet(opts)["group"]
	g.name = "Vloot_" + str(Vloot.BOTEN[int(l["i"])]["naam"])
	add_child(g)
	l["group"] = g
	_plaats(l, 0.0)


func _plaats(l: Dictionary, t: float) -> void:
	var g: Node3D = l["group"]
	var x := float(l["x"]); var z := float(l["z"])
	g.position = Vector3(x, main.env.water_height(x, z, t) + 0.04, z)
	g.rotation = Vector3(0.0, PI * 0.5 - float(l["hdg"]), 0.0)


## Botsing van de afgemeerde vletten (zelfde capsules als de steigers), voor de fysica van jouw boot.
func obstakels() -> Array:
	var uit: Array = []
	for l: Dictionary in liggers:
		uit.append(MaasgroepSite.vlet_cap(float(l["x"]), float(l["z"]), float(l["hdg"])))
	return uit


## Index in liggers van de vlet waar je naast staat (binnen BOARD_R van de kiellijn), of -1.
func naast(p: Vector3) -> int:
	var best := -1
	var bd := BOARD_R
	for k in liggers.size():
		var d := afstand(k, p)
		if d < bd:
			bd = d
			best = k
	return best


## Afstand van p tot de kiellijn van vlet k (INF als je te hoog of te laag staat).
func afstand(k: int, p: Vector3) -> float:
	var l: Dictionary = liggers[k]
	if absf(p.y - 0.3) > 1.8:
		return INF
	var f := Vector2(sin(float(l["hdg"])), -cos(float(l["hdg"])))
	var rel := Vector2(p.x - float(l["x"]), p.z - float(l["z"]))
	return rel.distance_to(f * clampf(rel.dot(f), -2.3, 2.3))


## Stap over naar vlet k: jouw boot neemt zijn plek, kleur en nummer over; hij blijft liggen waar jouw boot lag.
func wissel(k: int, moor: Dictionary) -> void:
	var l: Dictionary = liggers[k]
	var nieuw := int(l["i"])
	var plek := {"x": float(l["x"]), "z": float(l["z"]), "hdg": float(l["hdg"])}
	l["i"] = mijn
	l["x"] = float(moor["x"]); l["z"] = float(moor["z"]); l["hdg"] = float(moor["hdg"])
	_bouw(l)
	mijn = nieuw
	builder.restyle(main.player_boat, Vloot.opties(mijn))
	main.phys.reset_state(plek["x"], plek["z"], plek["hdg"])
	moor["x"] = plek["x"]; moor["z"] = plek["z"]; moor["hdg"] = plek["hdg"]
	main.input_state["main_hoist"] = 0.0
	main.input_state["jib_hoist"] = 0.0
	zet_obstakels()


func zet_obstakels() -> void:
	main.phys.static_obstacles = site.obstacles() + obstakels()


# ---------------------------------------------------------------- de wrikriem
func _bouw_riem() -> void:
	riem = Node3D.new()
	riem.name = "Wrikriem"
	var hout := StandardMaterial3D.new()
	hout.albedo_color = Color(0.72, 0.55, 0.32)
	hout.roughness = 0.45
	var steel := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022; cm.bottom_radius = 0.022; cm.height = 3.0; cm.radial_segments = 8
	steel.mesh = cm
	steel.material_override = hout
	steel.rotation.z = PI * 0.5
	steel.position = Vector3(-0.6, 0.0, 0.0)   # 1,2 m binnenboord, 1,8 m buitenboord
	riem.add_child(steel)
	var blad := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.75, 0.012, 0.15)
	blad.mesh = bm
	blad.material_override = hout
	blad.position = Vector3(-1.75, 0.0, 0.0)
	riem.add_child(blad)
	riem.visible = false
	(main.player_boat["group"] as Node3D).add_child(riem)


## Elk beeldje: de afgemeerde vletten deinen mee en de riem zwaait als je wrikt.
func update(dt: float, wrik: float) -> void:
	for l: Dictionary in liggers:
		_plaats(l, main.env.sim_time)
	if riem == null:
		return
	var zichtbaar: bool = float(main.input_state.get("main_hoist", 1.0)) < 0.5 and float(main.input_state.get("jib_hoist", 1.0)) < 0.5 \
		and main.walker != null and not main.walker.on_foot
	riem.visible = zichtbaar
	if not zichtbaar:
		return
	# in de wrikgat in de spiegel, blad schuin het water in; zwaait heen en weer zolang je wrikt
	_riem_fase += dt * TAU * 0.9 * wrik
	riem.position = Vector3(-2.38, 0.62, 0.0)
	riem.rotation = Vector3(sin(_riem_fase) * 0.9 * wrik, sin(_riem_fase) * 0.35 * wrik, 0.42)
