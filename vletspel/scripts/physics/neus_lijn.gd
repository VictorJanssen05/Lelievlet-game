class_name NeusLijn
extends RefCounted
## Eén lijn van de neus van de vlet naar een paal. Puur natuurkunde: de lijn trekt alleen als hij strak staat, rekt een beetje
## en dempt. Dat de boot met de neus in de wind draait en heen en weer zwaait, volgt daaruit; er is geen stuurhulp.
## Onthoudt niets, zodat de server en de speler bij samen zeilen op hetzelfde uitkomen.
##
## Is de lijn langer dan LANG, dan is het een ankerlijn: het andere eind ligt op de bodem in plaats van om een paal.
##
## Een lijn is {"x", "z": de paal (wereld), "lang": m}.

const HOOG := 1.5            # m boven het water: hier zit de lijn om de paal
const EA := 6.0e4            # N, rekstijfheid van een landvast van ~12 mm nylon
const C := 1500.0            # N per m/s, nooit meer dan de veerkracht zelf
const KORT := 1.5            # m
const LANG := 4.0            # m
const ANKER := 8.0           # m ankerlijn: ongeveer vijf keer de waterdiepte van het Veluwemeer
const DIEP := -1.6           # m: het anker op de bodem
const LOS := 2.0             # m verder dan de lijn lang is: dan is de boot ergens anders neergezet


static func is_anker(lijn: Variant) -> bool:
	return lijn is Dictionary and float(lijn.get("lang", 0.0)) > LANG


static func paal(lijn: Dictionary) -> Vector3:
	return Vector3(lijn["x"], DIEP if is_anker(lijn) else HOOG, lijn["z"])


## Kracht op de neus, in de vorm van BoatPhysics.trek.
static func trek(p: BoatPhysics, lijn: Dictionary) -> Array:
	var b := p.get_boat_transform() * Sleep.BOEG
	var r := paal(lijn) - b
	var d := r.length()
	var lang := float(lijn["lang"])
	if d <= lang or d > lang + LOS:
		return []
	var v := p.get_world_velocity()
	var arm := b - p.pos
	var v_neus := Vector3(v.x + p.r * arm.z, 0.0, v.z - p.r * arm.x)
	var veer := EA / lang * (d - lang)
	var f := veer + clampf(-C * v_neus.dot(r / d), -veer, veer)
	return [[Sleep.BOEG, r / d * f]]
