class_name EigenVlet
extends Node
## Je eigen vlet in elke spelvorm: houdt vaaruren, afstand en vuil bij, en laat in lessen en parkoersen (waar BootSchade niet
## draait) de schade zien en meegroeien. Alles staat in SpelerProfiel; er is maar één vlet.

const VUIL_UREN := 9.0             # zoveel uur varen tot de romp echt toe is aan een sopje
const KLEINSTE := 0.25             # m/s: langzamer is dobberen, geen varen

var phys: BoatPhysics
var groep: Node3D
var meld := Callable()             # tekst voor de speler na een botsing
var _versie := -1


## Bouwopties en schade voor een les of demo: dezelfde boot als overal.
static func opties(o: Dictionary) -> Dictionary:
	if SpelerProfiel.heeft_vlet():
		o.merge(Vloot.eigen_opties(), true)
	return o


func setup(p: BoatPhysics, g: Node3D, m: Callable) -> void:
	phys = p
	groep = g
	meld = m
	if SpelerProfiel.heeft_vlet() and not Vloot.bij_zeilschool():
		phys.meter = SchadeMeter.new()


## Elk beeldje dat jij zelf aan het roer zit.
static func gevaren(v: float, dt: float) -> void:
	if v < KLEINSTE or not SpelerProfiel.heeft_vlet():
		return
	SpelerProfiel.tel("uren", dt / 3600.0)
	SpelerProfiel.tel("meters", v * dt)
	if Vloot.bij_zeilschool():      # een Bootje: je uren tellen mee, je eigen vlet wordt er niet vuil van
		return
	SpelerProfiel.vlet()["vuil"] = minf(1.0, float(SpelerProfiel.vlet()["vuil"]) + dt / (VUIL_UREN * 3600.0))


## Zelf varen = jij stuurt (telt mee); een demo telt niet en laat geen schade na.
func update(dt: float, zelf: bool) -> void:
	if Vloot.bij_zeilschool():      # de Bootjes krijgen geen schade en laten die van je eigen vlet niet zien
		if zelf:
			gevaren(Vector2(phys.u, phys.v).length(), dt)
		return
	if not SpelerProfiel.heeft_vlet() or phys.meter == null:
		return
	var v := SpelerProfiel.vlet()
	if int(v["versie"]) != _versie:
		_versie = int(v["versie"])
		SchadeVel.zet(groep, v)
		SchadeVel.vuil(groep, v["vuil"])
	if not zelf:
		phys.meter.wis()
		return
	gevaren(Vector2(phys.u, phys.v).length(), dt)
	for k in phys.meter.haal():
		var n := SpelerProfiel.botsing(k)
		if n > 0 and k["soort"] == "klap" and meld.is_valid():
			meld.call(BootSchade.uitleg(k, n))
