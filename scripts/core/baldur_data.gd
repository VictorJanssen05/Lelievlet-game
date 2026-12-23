class_name BaldurData
extends RefCounted
## Leest data/baldur.bin (gemaakt door tools/build_baldur.py uit het 3D-model van motorboot Baldur). Zelfde formaat als de Thor.

const PAD := "res://data/baldur.bin"
static var _kop := {}


static func kop() -> Dictionary:
	if _kop.is_empty():
		_kop = ThorData.lees_kop(PAD)
	return _kop


## Eén oppervlak per materiaal; de naam van het oppervlak = materiaal.
static func mesh() -> ArrayMesh:
	return ThorData.lees_mesh(PAD, kop(), "vast")


## Van het 3D-model (mm: stuurboord, voor, omhoog) naar de boot in het spel.
static func plek(x: float, y: float, z: float) -> Vector3:
	return Vector3(y * 0.001 - float(kop()["y0"]), z * 0.001 - float(kop()["wl"]), x * 0.001)
