class_name Sluis
extends Node3D
## Sluis Kralingseverlaat (Langepad, westkant van de plas): de verbinding tussen de Kralingse Plas en de Boezem
## richting de Rotte. Maten uit OpenStreetMap (way 451455537: kolk max. 25 m lang en 4 m breed; de deuren
## zijn ways 617002885 buiten en 617002866 binnen; de Langepadbrug ligt vlak voor de binnendeur).
## De deuren draaien (RouteSluizen) en daarachter begint de vaarroute naar de Coolhaven (Vaarroute). Zonder die gegevens
## staan de binnendeuren open en zijn de buitendeuren dicht (in plas.json is daar een dam van 2 m).

const KOP := 1.05          # bovenkant van de kolkmuren boven het water
const DEUR_ONDER := -1.6
const DEUR_BOVEN := 0.95
const BRUG_H := 1.7        # onderkant van het brugdek boven het water

var as_buiten := Vector2.ZERO
var as_binnen := Vector2.ZERO


func bouw(lake: LakeData) -> void:
	name = "SluisKralingseverlaat"
	var sl: Dictionary = lake.poi.get("sluis", {})
	if sl.is_empty():
		return
	as_buiten = _v(sl["as"][0])
	as_binnen = _v(sl["as"][1])
	var r := (as_binnen - as_buiten).normalized()      # langs de kolk, naar de plas
	var q := Vector2(-r.y, r.x)                         # dwars
	var db: Array = sl["deur_buiten"]
	var di: Array = sl["deur_binnen"]
	# kolkbreedte uit de scharnieren van de binnendeur
	var half := absf((_v(di[0]) - _v(di[-1])).dot(q)) * 0.5
	var midden := (as_buiten + as_binnen) * 0.5
	var lang := as_buiten.distance_to(as_binnen)

	var beton := _mat(Color(0.56, 0.55, 0.52), 0.9)
	var baksteen := _mat(Color(0.45, 0.26, 0.20), 0.9)
	var hout := _mat(Color(0.20, 0.15, 0.10), 0.8)
	var wit := _mat(Color(0.88, 0.88, 0.84), 0.6)
	var rood := _mat(Color(0.70, 0.10, 0.08), 0.6)

	# kolkmuren met een rand van baksteen, iets langer dan de kolk (vleugelmuren)
	for kant: float in [-1.0, 1.0]:
		var c := midden + q * kant * (half + 0.45)
		_blok(c, r, Vector3(lang + 8.0, KOP + 2.5, 0.9), (KOP - 2.5) * 0.5, beton)
		_blok(c, r, Vector3(lang + 8.0, 0.25, 1.1), KOP + 0.12, baksteen)

	# buitendeuren: dicht, twee puntdeuren in een V (punt naar de hoge kant, de Boezem)
	var punt := _v(db[1]) if db.size() >= 3 else (_v(db[0]) + _v(db[-1])) * 0.5
	for h: Vector2 in ([_v(db[0]), _v(db[-1])] if lake.route == null else []):
		_deur(h, punt, hout)
		_balans(h, punt, -r, wit, rood)
	# binnendeuren: open, plat tegen de kolkmuur gedraaid
	var di_punt := _v(di[1]) if di.size() >= 3 else (_v(di[0]) + _v(di[-1])) * 0.5
	for h: Vector2 in ([_v(di[0]), _v(di[-1])] if lake.route == null else []):
		var lengte := h.distance_to(di_punt)
		var zij := signf((h - as_binnen).dot(q))
		var hh := h + q * (-zij) * 0.25
		_deur(hh, hh - r * lengte, hout)
		_balans(hh, hh - r * lengte, r, wit, rood)

	# Langepadbrug: laag vast brugdek met leuningen over de vaargeul voor de binnendeur
	var br: Array = sl.get("brug", [])
	if br.size() >= 2:
		var a := _v(br[0])
		var b := _v(br[-1])
		var lb := a.distance_to(b) + 6.0
		var rb := (b - a).normalized()
		var cb := (a + b) * 0.5
		_blok(cb, rb, Vector3(lb, 0.45, 5.0), BRUG_H + 0.22, beton)
		for kant: float in [-1.0, 1.0]:
			var qb := Vector2(-rb.y, rb.x)
			_blok(cb + qb * kant * 2.4, rb, Vector3(lb, 0.9, 0.12), BRUG_H + 0.9, wit)


static func _v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _mat(c: Color, ruw: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = ruw
	return m


## Blok gecentreerd op c (xz) en hoogte y, lengte langs richting r.
func _blok(c: Vector2, r: Vector2, maat: Vector3, y: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = maat
	mi.mesh = bm
	mi.material_override = m
	mi.position = Vector3(c.x, y, c.y)
	mi.rotation.y = -atan2(r.y, r.x)
	add_child(mi)
	return mi


## Een deurblad van scharnier h naar het andere eind e.
func _deur(h: Vector2, e: Vector2, m: Material) -> void:
	var r := (e - h)
	_blok((h + e) * 0.5, r.normalized(), Vector3(r.length(), DEUR_BOVEN - DEUR_ONDER, 0.32), (DEUR_BOVEN + DEUR_ONDER) * 0.5, m)


## Balansarm: vanaf het scharnier naar achteren over de wal, rood-wit.
func _balans(h: Vector2, e: Vector2, achter: Vector2, wit: Material, rood: Material) -> void:
	var a := h + (e - h) * 0.85
	var b := h + achter.normalized() * 4.5
	var r := b - a
	_blok((a + b) * 0.5, r.normalized(), Vector3(r.length(), 0.28, 0.28), DEUR_BOVEN + 0.45, wit)
	_blok(b - r.normalized() * 0.6, r.normalized(), Vector3(1.2, 0.3, 0.3), DEUR_BOVEN + 0.45, rood)
