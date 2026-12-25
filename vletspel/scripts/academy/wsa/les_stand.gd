class_name LesStand
extends RefCounted
## Wat de boot nu doet, gezien vanuit het oefenveld. De opdrachten, de hulp, de coach en de voorvaarder lezen allemaal dit.

var p := Vector2.ZERO          # plek in het veld (x rechts, y de wind in)
var boeg := Vector2.UP         # waar de punt heen wijst, in het veld
var rel := 0.0                 # koers ten opzichte van de wind, graden, met de klok mee (-180..180)
var hoek := 0.0                # |rel|: 0 = in de wind, 90 = halve wind, 180 = voor de wind
var u := 0.0                   # m/s vooruit (negatief = achteruit)
var v := 0.0                   # m/s, totale vaart
var helling := 0.0             # graden, altijd positief
var schoot := 0.5
var fok := 0.5
var bak := false
var giek := 0.0               # graden uit het midden, teken = kant
var groot_op := 1.0            # 1 = gehesen, 0 = gestreken
var fok_op := 1.0
var vlaag := 1.0
var anker := false             # ligt voor anker (NeusLijn)
var lijn_strak := false        # en de ankerlijn staat (bijna) strak
var t := 0.0                   # s sinds het begin van de les


func lees(phys: BoatPhysics, env: EnvState, veld: Oefenveld, inp: Dictionary) -> LesStand:
	p = veld.van_wereld(Vector2(phys.pos.x, phys.pos.z))
	rel = rad_to_deg(wrapf(phys.get_compass_heading() - env.wind_from, -PI, PI))
	hoek = absf(rel)
	boeg = Vector2(sin(deg_to_rad(rel)), cos(deg_to_rad(rel)))
	u = phys.u
	v = Vector2(phys.u, phys.v).length()
	helling = absf(rad_to_deg(phys.phi))
	schoot = float(inp.get("sheet", 0.5))
	fok = float(inp.get("jib_sheet", 0.5))
	bak = phys.fok_staat_bak(str(inp.get("jib_mode", "normal")))
	giek = rad_to_deg(phys.boom)
	groot_op = phys.main_hoist
	fok_op = phys.jib_hoist
	var lijn: Variant = inp.get("neuslijn")
	anker = NeusLijn.is_anker(lijn)
	lijn_strak = anker and NeusLijn.paal(lijn).distance_to(phys.get_boat_transform() * Sleep.BOEG) > float(lijn["lang"]) - 1.0
	return self


## Koers (graden ten opzichte van de wind) van hier naar een punt in het veld.
func peiling(naar: Vector2) -> float:
	var d := naar - p
	return rad_to_deg(atan2(d.x, d.y))


## Hoe ver de schoot hoort te staan bij deze windhoek (0 = strak, 1 = helemaal los).
static func goede_schoot(windhoek: float) -> float:
	return CourseAutopilot.sheet_for(windhoek)
