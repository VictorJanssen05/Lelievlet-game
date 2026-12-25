class_name Oefenveld
extends RefCounted
## Het stuk open water waar een WSA-les op gevaren wordt. Alle plekken in een les staan in meters ten opzichte van de WIND:
## x = naar rechts en y = de wind in, als je met je gezicht in de wind staat. Daardoor past dezelfde les bij elke windrichting
## en op elke kaart: alleen het midden wordt per kaart gezocht.

var midden := Vector2.ZERO          # wereld-XZ
var wind_van := 0.0                 # kompas (rad)
var straal := 0.0                   # m open water rond het midden
var op := Vector2.UP                # wereldrichting de wind in
var rechts := Vector2.RIGHT


func _init(m := Vector2.ZERO, wind := 0.0, r := 1000.0) -> void:
	midden = m
	wind_van = wind
	straal = r
	op = CourseLoader.compass_to_dir(wind)
	rechts = Vector2(-op.y, op.x)


## Zoekt vanaf het startpunt van de kaart het dichtstbijzijnde stuk water waar een cirkel van r meter vrij is. Past dat nergens,
## dan het ruimste stuk dat er wel is (zie straal).
static func zoek(lake: LakeData, wind: float, r: float) -> Oefenveld:
	var thuis := Vector2(float(lake.start_point.get("x", 0.0)), float(lake.start_point.get("z", 0.0)))
	var beste := thuis
	var ruimte := -INF
	for ring in range(0, 1500, 30):
		for k in maxi(1, ring / 15):
			var p := thuis + Vector2.from_angle(TAU * k / maxi(1, ring / 15)) * ring
			var vrij := -lake.land_sdf(p.x, p.y)
			if vrij > ruimte:
				ruimte = vrij
				beste = p
			if vrij >= r:
				return Oefenveld.new(p, wind, vrij)
	return Oefenveld.new(beste, wind, ruimte)


func naar_wereld(p: Vector2) -> Vector2:
	return midden + rechts * p.x + op * p.y


func van_wereld(w: Vector2) -> Vector2:
	var d := w - midden
	return Vector2(d.dot(rechts), d.dot(op))


## Koers ten opzichte van de wind (graden, met de klok mee, 0 = recht in de wind) naar kompas (rad).
func kompas(rel_graden: float) -> float:
	return fposmod(wind_van + deg_to_rad(rel_graden), TAU)
