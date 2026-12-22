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


func _bouw(l: Dictionary) -> void:
	if l["group"] != null:
		(l["group"] as Node3D).queue_free()
	var opts := {"logo": true, "crew": false, "low_detail": true, "sails": false}
	opts.merge(Vloot.opties(int(l["i"])), true)
	var g: Node3D = builder.build_lelievlet(opts)["group"]
	g.name = "Vloot_" + str(Vloot.BOTEN[int(l["i"])]["naam"])
	add_child(g)
	l["group"] = g
	if in_loods(l):
		kaal(g)
	_plaats(l, 0.0)


func _plaats(l: Dictionary, t: float) -> void:
	var g: Node3D = l["group"]
	var x := float(l["x"]); var z := float(l["z"])
	if in_loods(l):      # op bokken in de botenloods
		g.position = Vector3(x, LoodsMode.BOOT_Y, z)
		g.rotation = Vector3(0.0, PI * 0.5 - float(l["hdg"]), 0.0)
		return
	g.position = Vector3(x, main.env.water_height(x, z, t) + 0.04, z)
	g.rotation = Vector3(0.0, PI * 0.5 - float(l["hdg"]), 0.0)


## Staat deze vlet op een plek in de botenloods (LoodsMode)?
static func in_loods(l: Dictionary) -> bool:
	return int(l.get("loods", -1)) >= 0


## Alleen de romp (met berghout, dolboord en eventuele schrammen): in de loods gaan mast, zeilen, roer en zwaard eraf.
static func kaal(g: Node3D) -> void:
	for c in g.get_children():
		if c is Node3D and not c.name.begins_with("vhull") and c.name != "vfit":
			(c as Node3D).visible = false


## Botsing van de afgemeerde vletten (zelfde capsules als de steigers), voor de fysica van jouw boot.
func obstakels() -> Array:
	var uit: Array = []
	for l: Dictionary in liggers:
		if in_loods(l):
			continue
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
	if in_loods(l) or absf(p.y - 0.3) > 1.8:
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
	l["loods"] = int(moor.get("loods", -1))
	moor.erase("loods")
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


## Elk beeldje: de afgemeerde vletten deinen mee en de riem zwaait als je wrikt.
func update(dt: float, wrik: float) -> void:
	for l: Dictionary in liggers:
		_plaats(l, main.env.sim_time)
	# riem 141 uit het 3D-model in het wrikgat: zeilen gestreken, los van de wal en jij aan boord
	# (wrikstand, zie main.gd); in de sleep van de Thor stuurt hij gewoon
	var actief: bool = bool(main.input_state.get("wrikstand", false)) and main.walker != null and not main.walker.on_foot
	builder.update_wrik(main.player_boat["parts"], actief, wrik, float(main.input_state.get("rudder", 0.0)), dt)
