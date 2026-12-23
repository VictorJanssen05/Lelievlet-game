class_name NetPassen
extends Node
## Persoonlijke vletten bij samen zeilen, aan de kant van de speler: naam, kleur, nummer en schade van iedereen in beeld, en
## onze eigen vlet gelijk houden met wat de server ervan weet.

const STUUR_NA := 0.8              # s rust na een reparatie of nieuwe naam voordat we hem opsturen

var main: Node
var net: NetClient
var spel: NetSpel
var _verstuurd := -1               # versie van onze vlet die de server kent
var _t := 0.0
var _versie := -1


func setup(s: NetSpel) -> void:
	spel = s
	main = s.main
	net = s.net
	net.pas_anders.connect(_anders)
	_verstuurd = int(SpelerProfiel.vlet().get("versie", 0))
	for plek: int in net.passen:
		_anders(plek, net.passen[plek])


## De vlet van een ander, zoals hij nu in beeld is.
func zet(id: int) -> void:
	var b: Dictionary = spel.vloot[id]
	var g: Node3D = b["groep"]
	var p: Dictionary = net.passen.get(int(b["boot"]), {})
	if p.is_empty() and not g.has_node("vhull_vel"):
		return
	SchadeVel.zet(g, {"plekken": p.get("plekken", []), "deuken": p.get("deuken", [])})
	SchadeVel.vuil(g, float(p.get("vuil", 0.0)))
	if bool(g.get_meta("stoot", false)) != bool(p.get("stoot", false)):
		g.set_meta("stoot", bool(p.get("stoot", false)))
		Stootwillen.zet(g, bool(p.get("stoot", false)))


func _anders(plek: int, d: Dictionary) -> void:
	var p: Dictionary = net.passen.get(plek, {})
	if int(p.get("speler", 0)) == net.mijn_id:
		_mijn(p, d)
	var alleen_schade := d.has("bij")
	for id: int in spel.vloot:
		if int(spel.vloot[id]["boot"]) == plek:
			if not alleen_schade:
				spel._bouwer(id).restyle(spel.vloot[id], spel._opties_van(id))
			zet(id)
	if not alleen_schade and main.haven != null:
		if main.haven.mijn == plek:
			main.boat_builder.restyle(main.player_boat, Vloot.opties(plek))
		for l: Dictionary in main.haven.liggers:
			if int(l["i"]) == plek:
				main.haven._bouw(l)


## Wat de server over onze eigen vlet zegt, geldt: dat bewaren we in het profiel.
func _mijn(p: Dictionary, d: Dictionary) -> void:
	if d.get("afgekeurd", false) and SpelerProfiel.naam_goed():
		SpelerProfiel.keur_naam_af()
		main.hud.flash_tip(VletFormulier.FOUT + " Dat kan in de loods of in het hoofdmenu bij Mijn Vlet.", 9.0)
	if d.get("nieuwe_naam", false) and SpelerProfiel.neem_naam(str(d["naam"])):
		main.hud.flash_tip("De beheerder heeft je vlet een andere naam gegeven: %s." % d["naam"], 9.0)
	var v := SpelerProfiel.vlet()
	if int(p["versie"]) >= int(v["versie"]) and p["id"] == v["id"]:
		v["plekken"] = (p["plekken"] as Array).duplicate(true)
		v["deuken"] = (p["deuken"] as Array).duplicate(true)
		v["versie"] = int(p["versie"])
		SpelerProfiel.bewaar_straks()
	_verstuurd = int(v["versie"])
	if main.klus != null:
		main.klus.schade.neem_over()
	if d.has("klap") and (d["klap"] as Dictionary).get("soort", "") == "klap" and int(d["niveau"]) > 0:
		main.hud.flash_tip(BootSchade.uitleg(d["klap"], int(d["niveau"])), 7.0)


func update(dt: float) -> void:
	if Vloot.eigen_plek() < 0:
		return
	var v := int(SpelerProfiel.vlet()["versie"])
	if v != _versie:
		_versie = v
		_t = 0.0
	elif v > _verstuurd:
		_t += dt
		if _t > STUUR_NA:
			_verstuurd = v
			net.stuur_pas()
