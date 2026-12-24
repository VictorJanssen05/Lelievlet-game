class_name VlootHaven
extends Node3D
## Alle vletten en schouwen van Maasgroep 18 (scripts/core/vloot.gd) aan de onderste steiger. Eén ervan is jouw boot
## (de fysica, main.player_boat); de andere liggen afgemeerd, met botsing, klaar om in te stappen. Stap je in een
## andere vlet, dan wisselen ze: jouw boot neemt de kleur en het nummer van die vlet over en ligt op zijn plek, en de
## boot die je verlaat blijft liggen waar jouw boot lag. Van vlet naar schouw (of terug) wisselt ook de fysica: BootWissel.
## Bij samen zeilen houdt de server bij wie welke boot heeft en waar de rest ligt (NetVloot): zie net_zet.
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
	mijn = Vloot.gekozen()
	if main.net != null:
		main.net.vloot_anders.connect(net_zet)
		net_zet()
		return
	for berth: Dictionary in site.berths:
		if not berth.has("boot") or int(berth["boot"]) == mijn:
			continue
		var i := int(berth["boot"])      # de reservevlet staat binnen op plek 1
		liggers.append((plek_binnen(site, 0) if i == Vloot.IN_LOODS and site.heeft_loods else plek_box(site, berth)).merged({"i": i, "boot": {}, "group": null}))
	for l: Dictionary in liggers:
		_bouw(l)
		await Laadscherm.adem("Vletten in de haven leggen")


## Afgemeerd in deze box: {x, z, hdg, loods}.
static func plek_box(site: MaasgroepSite, berth: Dictionary) -> Dictionary:
	var w := site.to_world(float(berth["a"]), float(berth["d"]))
	var wd := site.v * (berth["dir"] as Vector2).x + site.u * (berth["dir"] as Vector2).y
	return {"x": w.x, "z": w.y, "hdg": atan2(wd.x, -wd.y), "loods": -1}


## Op plek n in de botenloods, met de boeg naar achteren.
static func plek_binnen(site: MaasgroepSite, n: int) -> Dictionary:
	var s: Dictionary = MaasgroepSite.LOODS_PLEKKEN[n]
	var w := site.to_world(s["a"], s["d"])
	var f := HellingKar.voorkant(s["hoek"])
	var r := site.v * f.x + site.u * f.y
	return {"x": w.x, "z": w.y, "hdg": atan2(r.x, -r.y), "loods": n}


## Waar je op de steiger staat bij deze box (wereld).
static func wal_bij(site: MaasgroepSite, berth: Dictionary) -> Vector2:
	var wal: Vector2 = berth.get("wal", Vector2(site.player_spawn.x, float(berth["d"])))
	return site.to_world(wal.x, wal.y)


## Samen zeilen: de boten neerleggen zoals de server ze heeft. Alleen wat daar veranderde, dan blijft hier staan wat je
## zelf net deed (overstappen, een vlet op de bokken draaien).
func net_zet() -> void:
	var v: Dictionary = main.net.vloot
	if v.is_empty() or main.net.wacht_op_wissel():
		return
	var lijst: Dictionary = v["liggers"]
	zet_mijn(int(v["eigen"].get(main.net.mijn_id, [mijn])[0]))
	for l: Dictionary in liggers.filter(func(q: Dictionary) -> bool: return not lijst.has(q["i"])):
		(l["group"] as Node3D).queue_free()
		liggers.erase(l)
	for i: int in lijst:
		var s: Array = lijst[i]
		var k := liggers.find_custom(func(q: Dictionary) -> bool: return int(q["i"]) == i)
		if k >= 0 and liggers[k].get("server", []) == s:
			continue
		var l: Dictionary = liggers[k] if k >= 0 else {"i": i, "boot": {}, "group": null}
		l.merge({"x": s[0], "z": s[1], "hdg": s[2], "loods": s[3], "server": s}, true)
		if k < 0:
			liggers.append(l)
		_bouw(l)
	if main.walker != null:
		zet_obstakels()


## Vanaf nu is boot i de jouwe.
func zet_mijn(i: int) -> void:
	if i == mijn:
		return
	mijn = i
	BootWissel.zet(main, Vloot.soort(mijn), bouwers)
	main.boat_builder.restyle(main.player_boat, Vloot.opties(mijn))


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
	g.name = "Vloot_" + Vloot.naam(int(l["i"]))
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


## De afgemeerde vletten en schouwen schommelen mee met langsvarende boten.
func meld_deining(d: BootDeining) -> void:
	for l: Dictionary in liggers:
		if l["group"] == null or in_loods(l):
			continue
		var g: Node3D = l["group"]
		d.meld("ligt%d" % int(l["i"]), g.transform, Vector2.ZERO, 5.7, 2.0, BootDeining.op_node(g, g.transform))


## Lijnen van een box alleen als er een boot ligt: de afgemeerde vloot, en je eigen boot als hij vastligt.
func _box_touwen() -> void:
	var wb = main.get("world_builder")
	var sb = wb.site_builder if wb != null else null
	if sb == null or sb.details == null:
		return
	var bezet: Array = []
	for l: Dictionary in liggers:
		if not in_loods(l):
			bezet.append(Vector2(float(l["x"]), float(l["z"])))
	var w = main.walker
	if w != null and w.moor != null:
		bezet.append(Vector2(main.phys.pos.x, main.phys.pos.z))
	sb.details.zet_box_touwen(bezet)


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
	var plekken: Array[Vector2] = []
	for l: Dictionary in liggers:
		if not in_loods(l):
			plekken.append(Vector2(float(l["x"]), float(l["z"])))
	return box_vrij(site, mijn, plekken)


## De eigen box van boot i, of anders de eerste waar op plekken niets ligt (liefst van dezelfde soort).
static func box_vrij(site: MaasgroepSite, i: int, plekken: Array[Vector2]) -> Dictionary:
	var eigen := site.vloot_berth(i)
	var zelfde := func(b: Dictionary) -> bool: return b.has("boot") and Vloot.soort(int(b["boot"])) == Vloot.soort(i)
	for b: Dictionary in [eigen] + site.berths.filter(zelfde) + site.berths:
		var w := site.to_world(float(b["a"]), float(b["d"]))
		if b.has("boot") and plekken.all(func(q: Vector2) -> bool: return q.distance_to(w) > 2.0):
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
	if main.net != null:
		main.net.vraag_wissel(nieuw)
	zet_mijn(nieuw)
	main.phys.reset_state(plek["x"], plek["z"], plek["hdg"])
	moor["x"] = plek["x"]; moor["z"] = plek["z"]; moor["hdg"] = plek["hdg"]
	main.input_state["main_hoist"] = 0.0
	main.input_state["jib_hoist"] = 0.0
	zet_obstakels()


func zet_obstakels() -> void:
	main.phys.static_obstacles = site.obstacles() + obstakels()
	if main.net != null and main.thor != null:
		main.thor.verberg_rand()


## Elk beeldje: de afgemeerde vletten deinen mee en de riem zwaait als je wrikt.
func update(dt: float, wrik: float) -> void:
	for l: Dictionary in liggers:
		_plaats(l, main.env.sim_time)
	_box_touwen()
	# riem 141 uit het 3D-model in het wrikgat: zeilen gestreken, los van de wal en jij aan boord
	# (wrikstand, zie main.gd); in de sleep van de Thor stuurt hij gewoon
	var actief: bool = bool(main.input_state.get("wrikstand", false)) and main.walker != null and not main.walker.on_foot
	main.boat_builder.update_wrik(main.player_boat["parts"], actief, wrik, float(main.input_state.get("rudder", 0.0)), dt)
