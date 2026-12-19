class_name SailCentroid
extends RefCounted
## Zeilpunt (centre of effort, CE) zoals in de zeilleer: het oppervlakte-zwaartepunt van grootzeil + fok
## (Larsson & Eliasson, "Principles of Yacht Design"; CWO-zeilleer). Berekend uit de echte vorm van het
## zeildoek (SailCloth.pos, boot-lokaal: +x boeg, +y omhoog, +z stuurboord), dus het ligt op het zeil:
## achter de mast, en bij een uitgevierde giek ook opzij.


## Area-weighted centroid of one cloth grid. Returns Vector4(x, y, z, area).
static func of_cloth(cloth: SailCloth) -> Vector4:
	var stride := cloth.nu + 1
	var p := cloth.pos
	var acc := Vector3.ZERO
	var area := 0.0
	for j in range(cloth.nv):
		for i in range(cloth.nu):
			var k := j * stride + i
			var p00 := p[k]
			var p10 := p[k + 1]
			var p01 := p[k + stride]
			var p11 := p[k + stride + 1]
			for tri in [[p00, p10, p11], [p00, p11, p01]]:
				var a: float = 0.5 * (tri[1] - tri[0]).cross(tri[2] - tri[0]).length()
				acc += a * (tri[0] + tri[1] + tri[2]) / 3.0
				area += a
	if area <= 1e-6:
		return Vector4(0, 0, 0, 0)
	var c := acc / area
	return Vector4(c.x, c.y, c.z, area)


## Combined CE of main + jib (jib left out when it is not set). Boat-local Vector3.
static func of_rig(main: SailCloth, jib: SailCloth, with_jib: bool = true) -> Vector3:
	var m := of_cloth(main)
	var j := of_cloth(jib) if with_jib else Vector4(0, 0, 0, 0)
	var a := m.w + j.w
	if a <= 1e-6:
		return Vector3.ZERO
	return Vector3(m.x * m.w + j.x * j.w, m.y * m.w + j.y * j.w, m.z * m.w + j.z * j.w) / a
