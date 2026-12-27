extends "onderdeel.gd"
# De stuurman bij 19 standen van het roer, aan bakboord en aan stuurboord. Het spel mengt ze: zeilkern/spel/stuurman.cpp.
# vlet_stuurman.glb is er voor de materialen, stuurman.bin voor de vormen, "stuurman" in vlet.json zegt hoe hij in elkaar zit.

const STANDEN := 17                # gelijk verdeeld van roer -1 tot 1; er komen er twee bij waar hij van hand wisselt
const PER_METER := 8000.0          # plekken als heel getal van 16 bits

var naam := "vlet_stuurman"      # van het model
var bestand := "stuurman.bin"
var _bin := StreamPeerBuffer.new()
var _kop := {"delen": [], "kanten": []}
var _bak: Bak

## zet(roer) zet de hele bemanning in de houding bij die stand van het roer.
func kant(zit: MensZit, node: Node3D, grp: Node3D, zet: Callable, pal) -> void:
	var rij := []                    # [roer, hand aan de helmstok]
	zit._hand = -1
	for n in STANDEN:
		var r := 2.0 * n / (STANDEN - 1) - 1.0
		zet.call(r)
		if not rij.is_empty() and zit._hand != rij[-1][1]:
			var a: float = rij[-1][0]
			var b := r
			var was: int = rij[-1][1]
			var wordt := zit._hand
			for i in 12:
				zit._hand = was
				zet.call((a + b) * 0.5)
				if zit._hand == was: a = (a + b) * 0.5
				else: b = (a + b) * 0.5
			rij.append([a, was])
			rij.append([b, wordt])
			zit._hand = wordt
		rij.append([r, zit._hand])
	var k := {"roer": [], "hand": []}
	for q in rij:
		zit._hand = q[1]
		zet.call(q[0])
		await Engine.get_main_loop().process_frame
		await Engine.get_main_loop().process_frame
		if zit._hand != q[1]: print("MIS: stuurman wisselt toch van hand bij ", q)
		_bak = Bak.new()
		for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false): erin(_bak, m, grp.global_transform.affine_inverse(), pal)
		k["roer"].append(q[0])
		k["hand"].append(q[1])
		_schrijf(node.transform * node.mens.palm_plek(1 - q[1]))
	_kop["kanten"].append(k)

func _schrijf(vrije_hand: Vector3) -> void:
	for m in _bak.delen:
		for p: Vector3 in _bak.delen[m][0]:
			for i in 3: _bin.put_16(roundi(p[i] * PER_METER))
	for i in 3: _bin.put_16(roundi(vrije_hand[i] * PER_METER))      # als laatste punt: waar de vrije hand de schoot vasthoudt
	for m in _bak.delen:
		for p: Vector3 in _bak.delen[m][1]:
			for i in 3: _bin.put_8(roundi(p[i] * 127.0))

func klaar() -> Dictionary:
	var nv := 0
	var ni := 0
	for m in _bak.delen:
		var d: Array = _bak.delen[m]
		_kop["delen"].append({"materiaal": m.resource_name, "punten": d[0].size(), "hoeken": d[3].size()})
		nv += d[0].size()
		ni += d[3].size()
	for m in _bak.delen:
		for w: Vector2 in _bak.delen[m][2]:
			_bin.put_float(w.x)
			_bin.put_float(w.y)
	for m in _bak.delen:
		for q: int in _bak.delen[m][3]: _bin.put_32(q)      # geteld binnen het deel
	_kop["per_meter"] = PER_METER
	var f := FileAccess.open(UIT + bestand, FileAccess.WRITE)
	f.store_buffer(_bin.data_array)
	f.close()
	print("stuurman: ", nv, " punten, ", ni / 3, " driehoeken, ", _kop["kanten"].map(func(q): return q["roer"].size()), " standen, ", _bin.data_array.size(), " bytes")
	bewaar(_bak, naam)
	return _kop
