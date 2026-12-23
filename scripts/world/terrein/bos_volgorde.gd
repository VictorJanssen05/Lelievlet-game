class_name BosVolgorde
extends Node
## Tekent het bos van dichtbij naar ver. Dan ziet de videokaart meteen welke stukken boom achter een andere boom zitten
## en slaat die over. Zonder dit werden vanaf het water tientallen rijen bomen over elkaar heen getekend.
## Godot sorteert ondoorzichtige dingen zelf nauwelijks op afstand, daarom:
## - tussen de vakken: een materiaal per ring (Bos.RINGEN) met een oplopende render_priority;
## - binnen een vak: de bomen zelf op volgorde, opnieuw zodra de camera daarvoor ver genoeg verplaatst is.

const PER_BOOM := 20         # getallen per boom in een MultiMesh met kleur en custom data
const STAP := 4.0            # m, pas na zoveel verplaatsing opnieuw kijken
const PER_BEELD := 1500      # bomen die per beeld hooguit opnieuw gesorteerd worden, zodat niets hapert

var _mats: Array[ShaderMaterial]
var _vakken: Array = []      # [MultiMeshInstance3D, hoek van het vak, getallen, plek van de camera bij het sorteren]
var _rij: Array = []         # vakken die nog aan de beurt komen
var _laatst := Vector2.INF


func _init(mats: Array[ShaderMaterial]) -> void:
	_mats = mats
	name = "BosVolgorde"


func erbij(mi: MultiMeshInstance3D, hoek: Vector2, getallen: PackedFloat32Array) -> void:
	_vakken.append([mi, hoek, getallen, Vector2.INF])
	if _laatst.is_finite():
		_laatst = Vector2(1e9, 1e9)      # volgend beeld meteen in de goede ring


## Een vak dat weer weggaat (RouteLader).
func eraf(mi: MultiMeshInstance3D) -> void:
	_vakken = _vakken.filter(func(v: Array) -> bool: return v[0] != mi)
	_rij = _rij.filter(func(v: Array) -> bool: return v[0] != mi)


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var oog := Vector2(cam.global_position.x, cam.global_position.z)
	var eerste := not _laatst.is_finite()
	if eerste or oog.distance_to(_laatst) >= STAP:
		_laatst = oog
		_kijk(oog)
	var n := 0
	while not _rij.is_empty() and (eerste or n < PER_BEELD):
		var v: Array = _rij.pop_front()
		_sorteer(v, oog)
		n += (v[0] as MultiMeshInstance3D).multimesh.instance_count


## Zet elk vak in de goede ring en kies welke vakken opnieuw gesorteerd moeten worden, dichtbij eerst.
func _kijk(oog: Vector2) -> void:
	_rij.clear()
	for v: Array in _vakken:
		var af := afstand(v[1], oog)
		var ring := 0
		while af > Bos.RINGEN[ring]:
			ring += 1
		var mi: MultiMeshInstance3D = v[0]
		if mi.material_override != _mats[ring]:
			mi.material_override = _mats[ring]
		# verder weg verandert de volgorde pas na een grotere verplaatsing
		var oud: Vector2 = v[3]
		if not oud.is_finite() or oog.distance_to(oud) > maxf(6.0, af * 0.25):
			_rij.append(v)
	_rij.sort_custom(func(a: Array, b: Array) -> bool: return afstand(a[1], oog) < afstand(b[1], oog))


## Van de camera tot de rand van een vak; 0 als de camera erin staat.
static func afstand(hoek: Vector2, oog: Vector2) -> float:
	return oog.distance_to(oog.clamp(hoek, hoek + Vector2(Bos.VAK, Bos.VAK)))


static func _sorteer(v: Array, oog: Vector2) -> void:
	v[3] = oog
	(v[0] as MultiMeshInstance3D).multimesh.buffer = gesorteerd(v[2], oog)


static func gesorteerd(getallen: PackedFloat32Array, oog: Vector2) -> PackedFloat32Array:
	var n := getallen.size() / PER_BOOM
	var sleutels := PackedInt64Array()
	sleutels.resize(n)
	for i in n:
		var d := Vector2(getallen[i * PER_BOOM + 3], getallen[i * PER_BOOM + 11]).distance_to(oog)
		sleutels[i] = (int(d * 64.0) << 20) | i
	sleutels.sort()
	var uit := PackedFloat32Array()
	for s in sleutels:
		var i := (s & 0xFFFFF) * PER_BOOM
		uit.append_array(getallen.slice(i, i + PER_BOOM))
	return uit
