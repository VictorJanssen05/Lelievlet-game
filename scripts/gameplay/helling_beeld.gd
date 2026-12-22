class_name HellingBeeld
extends SleepBeeld
## Het trektouw van de botenkar (van het sleepoog door de handen van de trekkers, of los op de grond) en het bordje.

const EIND := 1.6                 # m touw achter de laatste trekker

var _pts: Array[Vector3] = []     # wereldpunten, van de kar landinwaarts
var _oog_d := 0.0
var _eerste := -1.0
var _ds := PackedFloat32Array()   # d van elk punt


func setup() -> void:
	super.setup()
	hoogte(0.62)


## Hoe hoog het bordje staat (0 = boven, 1 = onder): boven het kompas aan boord, lager als je trekt.
func hoogte(h: float) -> void:
	_bord.anchor_top = h
	_bord.anchor_bottom = h


## Punt op het touw bij afstand d langs de helling.
func punt(d: float) -> Vector3:
	for i in range(1, _ds.size()):
		if d >= _ds[i]:
			return _pts[i].lerp(_pts[i - 1], clampf(inverse_lerp(_ds[i], _ds[i - 1], d), 0.0, 1.0))
	return _pts[-1] if not _pts.is_empty() else Vector3.ZERO


func lijn(h: HellingMode, bezet: bool, hand: float) -> void:
	var oog: Vector3 = h.kar.transform * HellingKar.OOG
	var eerste := h.plek(0).y + 0.62
	var laatste := h.plek(0).y
	for q: Dictionary in h.hulp.helpers:
		if q["fase"] == "touw":
			laatste = minf(laatste, h.plek(q["i"]).y)
	_pts.clear()
	_ds.clear()
	_oog_d = oog.x
	_eerste = eerste
	# strak van het oog naar de eerste handen, dan op handhoogte langs iedereen, en het eind op de grond
	for i in 13:
		var t := i / 12.0
		var d := lerpf(oog.x, eerste, t)
		_punt(h, d, lerpf(oog.y, hand, t) if bezet else -INF)
	_punt(h, laatste + 0.3, hand if bezet else -INF)
	for i in 4:
		_punt(h, laatste - EIND * (i + 1) / 4.0, lerpf(hand, 0.0, (i + 1) / 3.0) if bezet else -INF)
	_mesh.clear_surfaces()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_buis(_pts)
	_st.generate_tangents()
	_st.commit(_mesh)


func _punt(h: HellingMode, d: float, y: float) -> void:
	var w := h.site.to_world(MaasgroepSite.SLIP_A + _opzij(d), d)
	_pts.append(Vector3(w.x, maxf(y, MaasgroepSite.slip_h(d) + STRAAL + 0.015), w.y))
	_ds.append(d)


## Hoever het touw naast het hart van de rails ligt: van het sleepoog naar de trekkers, met een slag langs de vlaggenmast.
func _opzij(d: float) -> float:
	var a := HellingMode.NAAST * clampf(inverse_lerp(_oog_d, _eerste, d), 0.0, 1.0)
	var mast := MaasgroepSite.VLAGGENMAST_D
	if mast >= _oog_d or mast <= _eerste:
		return a
	var bij := maxf(0.17, HellingMode.NAAST * inverse_lerp(_oog_d, _eerste, mast))
	return bij * clampf(inverse_lerp(_oog_d, mast, d), 0.0, 1.0) if d > mast \
		else lerpf(bij, HellingMode.NAAST, clampf(inverse_lerp(mast, _eerste, d), 0.0, 1.0))


func leeg() -> void:
	_mesh.clear_surfaces()
