class_name PaalLijn
extends Node3D
## Afmeren aan een paal met één lijn vanaf de neus. Bij Maasgroep 18 aan de drie palen bij het eilandje, op de zeilschool aan de boxpaal: losgooien, de boot achteruit de box uit duwen en
## de neus aan de paal leggen. Hij draait dan met de neus in de wind en je kunt je zeilen hijsen. Toets 9 (Walker.losgooien)
## maakt vast en los. De kracht in de lijn: NeusLijn. Walker.neuslijn is de lijn van je eigen boot, of null.

const BEREIK := 3.0          # m van de neus tot de paal: zover leg je de lijn eromheen
const HAAK_V := 1.2          # m/s: sneller lukt het niet
const HAAL_V := 0.4          # m/s waarmee je een slappe lijn inhaalt

var main: Node
var palen := PackedVector2Array()
var _beeld := SleepBeeld.new()


func setup(m: Node, site: MaasgroepSite) -> void:
	main = m
	palen = site.palen()
	add_child(_beeld)
	_beeld.setup()


## De dichtstbijzijnde paal bij de neus van een boot, of Vector2.INF.
func paal_bij(boot: Transform3D, bereik := BEREIK) -> Vector2:
	var b := boot * Sleep.BOEG
	var best := Vector2.INF
	for p in palen:
		var d := p.distance_to(Vector2(b.x, b.z))
		if d < bereik:
			bereik = d
			best = p
	return best


## De paal waar je nu je lijn omheen kunt leggen, of Vector2.INF.
func keus() -> Vector2:
	var w: Walker = main.walker
	if not w.enabled or w.moor != null or w.neuslijn != null or not main.in_vlet() or main.in_sleep():
		return Vector2.INF
	var p := paal_bij(main.phys.get_boat_transform())
	return Vector2.INF if p == Vector2.INF or w.naast_wal() else p      # in de box gaat vastmaken aan de steiger voor


## Leg de lijn om de paal. false = er staat hier geen paal.
func vast() -> bool:
	var p := keus()
	if p == Vector2.INF:
		return main.ponton != null and main.ponton.anker_uit()
	var ph: BoatPhysics = main.phys
	if Vector2(ph.u, ph.v).length() > HAAK_V:
		main.hud.flash_tip("Je gaat te hard om de lijn om de paal te leggen.", 3.0)
		return true
	var d := NeusLijn.paal({"x": p.x, "z": p.y}).distance_to(ph.get_boat_transform() * Sleep.BOEG)
	main.walker.neuslijn = {"x": p.x, "z": p.y, "lang": clampf(d, NeusLijn.KORT, NeusLijn.LANG)}
	if vrij(p):
		main.hud.flash_tip("Vast aan de paal! De neus draait vanzelf in de wind. Zwaard omhoog (%s), schoten los en dan de zeilen hijsen (%s)." % [knop("zwaard"), knop("hijs_groot")], 9.0)
	else:
		main.hud.flash_tip("Vast aan de paal, maar de wind duwt je hier tegen de wal, een boot of een andere paal. Hier kun je je zeilen beter niet hijsen.", 9.0)
	return true


func los() -> void:
	var anker := NeusLijn.is_anker(main.walker.neuslijn)
	main.walker.neuslijn = null
	if anker:
		main.hud.flash_tip("Anker op! Je vaart weer vrij.", 4.0)
		return
	main.hud.flash_tip("Los van de paal! Je vaart vrij.", 4.0)


## Kan de boot achter deze paal vrij in de wind liggen, zonder een steiger of een andere boot te raken?
func vrij(p: Vector2) -> bool:
	var ph: BoatPhysics = main.phys
	var van := main.env.wind_from as float
	var af := Vector2(-sin(van), cos(van))
	for i in 12:
		var q := p + af * (NeusLijn.KORT + 0.5 * i)
		for o: Dictionary in ph.static_obstacles:
			var a: Vector2 = o["a"]
			if a.distance_to(p) > 0.05 and Geometry2D.get_closest_point_to_segment(q, a, o["b"]).distance_to(q) < float(o["r"]) + 1.0:
				return false
		if main.lake.land_sdf(q.x, q.y) > -1.0:
			return false
	return true


static func knop(actie: String) -> String:
	return Pad.naam(JOY_BUTTON_LEFT_STICK) + " vasthouden" if Pad.actief else Toetsen.naam(actie)


func update(dt: float) -> void:
	var w: Walker = main.walker
	if w.neuslijn != null:
		var l: Dictionary = (w.neuslijn as Dictionary).duplicate()
		var d := NeusLijn.paal(l).distance_to(main.phys.get_boat_transform() * Sleep.BOEG)
		if w.moor != null or main.in_sleep() or d > float(l["lang"]) + NeusLijn.LOS:      # ergens anders vastgemaakt of neergezet
			w.neuslijn = null
		elif d < float(l["lang"]) and not w.on_foot and not NeusLijn.is_anker(l):
			l["lang"] = maxf(NeusLijn.KORT, float(l["lang"]) - HAAL_V * dt)
			w.neuslijn = l
	_beeld.teken(_lijnen(), main.env, main.lake.peil(main.phys.pos.x, main.phys.pos.z, main.env.sim_time))


## De lijn van je eigen boot en die van de anderen (samen zeilen: hun stand zegt dat hij er is, de paal staat het dichtst bij hun neus).
func _lijnen() -> Array:
	var uit := []
	var eigen = main.walker.neuslijn
	if eigen != null:
		uit.append(_lijn(NeusLijn.paal(eigen), main.phys.get_boat_transform(), float(eigen["lang"])))
	if main.net != null:
		for id: int in main.net.standen:
			var rij: Array = main.net.standen[id]
			if id == main.net.mijn_id or rij.is_empty() or not bool(rij[-1][1].get("neuslijn", false)) or not main.net_spel.vloot.has(id):
				continue
			var g: Transform3D = (main.net_spel.vloot[id]["group"] as Node3D).transform
			var p := paal_bij(g, NeusLijn.LANG + 1.0)
			if p != Vector2.INF:
				uit.append(_lijn(NeusLijn.paal({"x": p.x, "z": p.y}), g, NeusLijn.KORT))
			else:      # geen paal in de buurt: hij ligt voor anker, met de lijn recht vooruit
				var neus := g * Sleep.BOEG + Vector3(g.basis.x.x, 0.0, g.basis.x.z).normalized() * (NeusLijn.ANKER - 0.8)
				uit.append(_lijn(Vector3(neus.x, NeusLijn.DIEP, neus.z), g, NeusLijn.ANKER))
	return uit


static func _lijn(paal: Vector3, boot: Transform3D, lang: float) -> Dictionary:
	return {"van": Transform3D(Basis.IDENTITY, paal), "thor": true, "beting": Vector3.ZERO, "naar": boot, "lang": lang, "f": 60.0, "anker": paal.y < 0.0}
