class_name VlootHaven
extends Node3D
## Alle vletten en schouwen van Maasgroep 18 (scripts/core/vloot.gd) aan de onderste steiger. Eén ervan is jouw boot
## (de fysica, main.player_boat); de andere liggen afgemeerd, met botsing, klaar om in te stappen. Stap je in een
## andere vlet, dan wisselen ze: jouw boot neemt de kleur en het nummer van die vlet over en ligt op zijn plek, en de
## boot die je verlaat blijft liggen waar jouw boot lag. Van vlet naar schouw (of terug) wisselt ook de fysica: BootWissel.
## Bij samen zeilen lopen we niet: dan liggen ze er allemaal, op de plek waar de server ze ook verwacht.
## Ook de wrikriem: met gestreken zeilen en losgegooid wrik je met één riem over de spiegel (W).

const BOARD_R := 3.0

const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
var main: Node
var site: MaasgroepSite
var bouwers := {}             # BootType -> BoatBuilder
var mijn := 0                 # index in Vloot.BOTEN van de boot die jij nu hebt
var liggers: Array = []       # [{i, boot, group, x, z, hdg}] de afgemeerde vletten


func setup(m: Node, s: MaasgroepSite, b: BoatBuilder) -> void:
	main = m
	site = s
	bouwers = {BootType.VLET: b, BootType.SCHOUW: BootType.bouwer(BootType.SCHOUW, m.sun_dir)}
	mijn = Vloot.gekozen() if main.net == null else -1
	for berth: Dictionary in site.berths:
		if not berth.has("boot") or int(berth["boot"]) == mijn:
			continue
		var w := site.to_world(float(berth["a"]), float(berth["d"]))
		var wd := site.v * (berth["dir"] as Vector2).x + site.u * (berth["dir"] as Vector2).y
		if int(berth["boot"]) == Vloot.IN_LOODS and main.net == null:      # reservevlet: staat binnen op plek 1
			liggers.append(_binnen(Vloot.IN_LOODS, 0))
			continue
		liggers.append({"i": int(berth["boot"]), "boot": {}, "group": null, "x": w.x, "z": w.y, "hdg": atan2(wd.x, -wd.y)})
	for l: Dictionary in liggers:
		_bouw(l)
		await Laadscherm.adem("Vletten in de haven leggen")


## Een ligger die op plek n in de botenloods staat, met de boeg naar achteren.
func _binnen(i: int, n: int) -> Dictionary:
	var s: Dictionary = MaasgroepSite.LOODS_PLEKKEN[n]
	var w := site.to_world(s["a"], s["d"])
	var f := HellingKar.voorkant(s["hoek"])
	var r := site.v * f.x + site.u * f.y
	return {"i": i, "boot": {}, "group": null, "x": w.x, "z": w.y, "hdg": atan2(r.x, -r.y), "loods": n}


func _bouw(l: Dictionary) -> void:
	var stijl := Vloot.opties(int(l["i"]))
	var soort := Vloot.soort(int(l["i"]))
	var builder: BoatBuilder = bouwers[soort]
	if l["group"] != null and str(l["soort"]) == soort and not bool(l.get("kaal", false)):      # zelfde vlet, andere kleur en nummer
		builder.restyle(l["boot"], stijl)
	else:
		if l["group"] != null:
			(l["group"] as Node3D).queue_free()
		var opts := {"logo": true, "crew": false, "opgedoekt": true}
		opts.merge(stijl, true)
		l["boot"] = builder.build_lelievlet(opts)
		l["group"] = l["boot"]["group"]
		l["soort"] = soort
		add_child(l["group"])
	var g: Node3D = l["group"]
	g.name = "Vloot_" + str(Vloot.BOTEN[int(l["i"])]["naam"])
	l["kaal"] = in_loods(l)
	if l["kaal"]:
		kaal(g)
	_plaats(l, 0.0)


func _plaats(l: Dictionary, t: float) -> void:
	var g: Node3D = l["group"]
	var x := float(l["x"]); var z := float(l["z"])
	if in_loods(l):      # op bokken in de botenloods
		g.position = Vector3(x, LoodsMode.boot_y(l["soort"]), z)
		g.rotation = Vector3(0.0, PI * 0.5 - float(l["hdg"]), 0.0)
		return
	g.position = Vector3(x, main.env.water_height(x, z, t) + float(BootType.van(l["soort"])["hart"]), z)
	g.rotation = Vector3(0.0, PI * 0.5 - float(l["hdg"]), 0.0)


## Het 3D-model van boot i, of null als hij er niet is.
func groep(i: int) -> Node3D:
	if i == mijn:
		return main.player_boat["group"]
	for l: Dictionary in liggers:
		if int(l["i"]) == i:
			return l["group"]
	return null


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
		uit.append(MaasgroepSite.vlet_cap(float(l["x"]), float(l["z"]), float(l["hdg"]), l["soort"]))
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


## De box waar je vlet in hoort. Ligt daar een andere, dan de eerste vrije box.
func vrije_box() -> Dictionary:
	var eigen := site.vloot_berth(mijn)
	var zelfde := func(b: Dictionary) -> bool: return b.has("boot") and Vloot.soort(int(b["boot"])) == Vloot.soort(mijn)
	for b: Dictionary in [eigen] + site.berths.filter(zelfde) + site.berths:
		var w := site.to_world(float(b["a"]), float(b["d"]))
		if b.has("boot") and liggers.all(func(l: Dictionary) -> bool: return in_loods(l) or Vector2(float(l["x"]), float(l["z"])).distance_to(w) > 2.0):
			return b
	return eigen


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
	BootWissel.zet(main, Vloot.soort(mijn), bouwers)
	main.boat_builder.restyle(main.player_boat, Vloot.opties(mijn))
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
	main.boat_builder.update_wrik(main.player_boat["parts"], actief, wrik, float(main.input_state.get("rudder", 0.0)), dt)
