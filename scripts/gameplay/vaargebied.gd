class_name Vaargebied
extends Node
## De rand van een kaart zonder oevers rondom (LakeData.grens) en ondiep water. Er staan geen onzichtbare muren: buiten de
## grens krijg je een melding, en wie toch doorvaart wordt een eind verderop rustig teruggezet, met de boeg naar binnen.
## Op de Kralingse Plas is er niets te doen en bestaat deze node niet.

const TERUG_NA := 170.0      # m buiten de grens
const TERUG_IN := 30.0       # m binnen de grens leggen we je neer
const HERHAAL := 9.0         # s tussen twee keer dezelfde melding

var main: Node
var lake: LakeData
var _wacht := 0.0
var _grond_t := 0.0
var _grond_wacht := 0.0


static func nodig(l: LakeData) -> bool:
	return l.grens.size() >= 3


func setup(m: Node) -> void:
	main = m
	lake = m.lake


## Hoe ver buiten de grens (m); 0 = binnen.
static func buiten(l: LakeData, p: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(p, l.grens):
		return 0.0
	return p.distance_to(_dichtst(l, p))


static func _dichtst(l: LakeData, p: Vector2) -> Vector2:
	var best := l.grens[0]
	for i in l.grens.size():
		var q := Geometry2D.get_closest_point_to_segment(p, l.grens[i], l.grens[(i + 1) % l.grens.size()])
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return best


## Waar je terugkomt: {"p", "hdg"} net binnen de grens, op water, met de koers naar het midden.
static func terug(l: LakeData, p: Vector2) -> Dictionary:
	var rand := _dichtst(l, p)
	var naar := (-rand).normalized()
	var q := rand + naar * TERUG_IN
	for i in 60:
		if l.land_sdf(q.x, q.y) < -12.0 and Geometry2D.is_point_in_polygon(q, l.grens):
			break
		q += naar * 8.0
	return {"p": q, "hdg": atan2(naar.x, -naar.y)}


func _physics_process(dt: float) -> void:
	_wacht -= dt
	_grond_wacht -= dt
	var rib: Object = main.tender.rib if main.tender != null and main.tender.driving else null
	var schip: Object = main.schip_nu()
	if rib == null and schip == null and not main.in_vlet():
		return
	var pos: Vector3 = rib.pos if rib != null else (schip.ship.pos if schip != null else main.phys.pos)
	var p := Vector2(pos.x, pos.z)
	var af := buiten(lake, p)
	if af > TERUG_NA:
		_zet_terug(p, rib, schip)
	elif af > 0.0 and _wacht <= 0.0:
		_wacht = HERHAAL
		main.hud.flash_tip("Hier houdt het oefengebied op. Draai om, anders zet het spel je terug.", 5.0)
	elif rib == null and schip == null:
		_aan_de_grond(dt)


func _zet_terug(p: Vector2, rib: Object, schip: Object) -> void:
	if main.net != null:
		main.net.vraag_reset()      # samen zeilen: de server bepaalt waar je boot ligt
	else:
		var t := terug(lake, p)
		var q: Vector2 = t["p"]
		var boot: Object = rib if rib != null else (schip.ship if schip != null else main.phys)
		boot.reset_state(q.x, q.y, float(t["hdg"]))
	_wacht = HERHAAL
	main.hud.flash_tip("Je was het oefengebied uit. Je ligt nu weer binnen de grens.", 6.0)


## Pas melden als je echt vastloopt, niet bij elke hobbel.
func _aan_de_grond(dt: float) -> void:
	var ph: BoatPhysics = main.phys
	if ph.grond_zwaard < 0.05 and ph.grond_romp <= 0.0 or main.walker.moor != null:
		_grond_t = 0.0
		return
	_grond_t += dt
	if _grond_t > 0.6 and _grond_wacht <= 0.0:
		_grond_wacht = 20.0
		main.hud.flash_tip("Je zit aan de grond. Strijk de zeilen en duw je boot af naar dieper water." if ph.grond_romp > 0.0
			else Toetsen.tekst("Het is hier ondiep: je zwaard raakt de bodem. Haal het zwaard op (Z) of vaar terug."), 6.0)
