class_name Takjes
extends RefCounted
## Bladeren van de bosbomen als takjes: kaartjes met een heel takje vol blad (assets/bos/takjes.png). Dat zijn veel minder
## driehoeken dan losse bladeren en de kronen zijn voller. Voor BosDichtbij en voor de foto's van de verre bomen (tools/foto_bomen.gd).

const PLAAT := "res://assets/bos/takjes.png"
## per soort van Bos.SOORTEN: [welk takje op de plaat, grootte in m, aantal takjes, hoe ver ze omlaag hangen]
const SOORT := {"eik": [0, 1.15, 2600, 0.0], "beuk": [0, 1.10, 2800, 0.0], "linde": [3, 1.10, 2700, 0.0], "els": [1, 1.05, 2300, 0.0],
	"berk": [1, 0.95, 1900, 0.35], "wilg": [2, 1.35, 2600, 1.1], "hazelaar": [3, 0.62, 1000, 0.0], "vlier": [1, 0.62, 1000, 0.0]}


## Getallen voor een MultiMesh met custom data (16 per takje). bladeren = TerreinGroen.boom_vorm()["bladeren"], al geschud.
## Alleen rekenen, dus mag in een achtergrondtaak. Geeft [getallen, hoogte van het hart van de kroon].
static func getallen(bladeren: Array, naam: String, deel: float, groot: float) -> Array:
	var t: Array = SOORT[naam]
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var doos := AABB(bladeren[0].origin, Vector3.ZERO)
	for x: Transform3D in bladeren:
		doos = doos.expand(x.origin)
	var breed := maxf(doos.size.x, doos.size.z) * 0.5
	var hart := Vector3(0, doos.position.y + doos.size.y * 0.5, 0)
	var half := Vector3(breed, doos.size.y * 0.5, breed)
	var n := mini(int(t[2] * deel), bladeren.size())
	var b := PackedFloat32Array()
	b.resize(n * 16)
	for i in n:
		var p: Vector3 = bladeren[i].origin
		var uit := (p - hart) / half
		# naar buiten en een beetje omhoog groeien; wilg en berk hangen
		var r: Vector3 = (bladeren[i] as Transform3D).basis.z.normalized() + Vector3(uit.x, uit.y * 0.6, uit.z) * 0.8
		r = (r + Vector3.DOWN * float(t[3]) * rng.randf_range(0.7, 1.6)).normalized()
		var zij := r.cross(Vector3.UP if absf(r.y) < 0.95 else Vector3.RIGHT).normalized().rotated(r, rng.randf_range(-0.9, 0.9))
		var m: float = float(t[1]) * rng.randf_range(0.7, 1.2) * groot
		var y := r.cross(zij) * m
		var o := p - r * m * 0.35
		zij *= m
		r *= m
		var j := i * 16
		b[j] = zij.x; b[j + 1] = y.x; b[j + 2] = r.x; b[j + 3] = o.x
		b[j + 4] = zij.y; b[j + 5] = y.y; b[j + 6] = r.y; b[j + 7] = o.y
		b[j + 8] = zij.z; b[j + 9] = y.z; b[j + 10] = r.z; b[j + 11] = o.z
		b[j + 12] = rng.randf(); b[j + 13] = clampf(uit.length(), 0.0, 1.0); b[j + 14] = clampf(p.y / doos.end.y, 0.0, 1.0)
	return [b, hart.y * 0.92]


static func veel(b: PackedFloat32Array, kaart: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = kaart
	mm.instance_count = b.size() / 16
	mm.buffer = b
	return mm


## Kaartje van 1 x 1 m, voet in het nulpunt, langs +Z, in de lengte licht gebogen.
static func kaart() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 2:
		for q in [[0, j], [1, j], [1, j + 1], [0, j], [1, j + 1], [0, j + 1]]:
			var t: float = q[1] / 2.0
			st.set_uv(Vector2(q[0], 1.0 - t))
			st.set_normal(Vector3(0, 1, 0.5 * (t - 0.3)).normalized())
			st.add_vertex(Vector3(q[0] - 0.5, -0.22 * t * t, t))
	return st.commit()
