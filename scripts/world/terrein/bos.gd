class_name Bos
extends RefCounted
## Het bos rond de plas: duizenden kaartjes met foto's van onze eigen terreinbomen (assets/bos, gemaakt met
## tools/foto_bomen.gd). Een kaartje draait met de camera mee en kiest de foto die bij de kijkrichting hoort.
## Het bos is alleen uiterlijk: de luwte komt uit LakeData.shelter_at.

const MAP := "res://assets/bos/"
const VAK := 200.0           # wat buiten beeld is wordt per vak overgeslagen
const HOEKEN := 8            # foto's rondom per soort
const DIEP := 170.0          # zo ver vanaf de oever loopt het bos door

## Gewone boom; elke soort wijkt daarvan af. Velden: zie TerreinGroen.boom().
const BASIS := {"zaad": 21, "stammen": 1, "schuin": 0.03, "voet": 0.0, "niv_blad": false, "hoog": 8.5, "dik": 0.24, "niv": 3,
	"kids": [0, 8, 10, 18], "vanaf": 0.22, "spreid": 1.0, "kort": 0.42, "krom": 0.10, "licht": 0.20, "stap": 0.4,
	"blad": 7, "blad_m": 0.21, "blad_op": 0.2, "kleur": Vector3(0.62, 0.72, 0.36)}
const SOORTEN := {
	"eik": {"kort": 0.45, "kleur": Vector3(0.58, 0.69, 0.34)},
	"beuk": {"zaad": 23, "hoog": 9.5, "kort": 0.36, "kleur": Vector3(0.64, 0.73, 0.36)},
	"linde": {"zaad": 64, "hoog": 9.0, "spreid": 0.85, "kort": 0.38, "kleur": Vector3(0.60, 0.74, 0.38)},
	"els": {"zaad": 22, "hoog": 7.5, "spreid": 0.85, "kleur": Vector3(0.52, 0.66, 0.36)},
	"berk": {"zaad": 31, "hoog": 11.0, "spreid": 0.45, "kort": 0.30, "licht": 0.5, "kids": [0, 5, 7, 18], "kleur": Vector3(0.70, 0.76, 0.38), "schors": Vector3(3.0, 3.0, 2.8)},
	"wilg": {"zaad": 41, "hoog": 5.5, "stammen": 2, "schuin": 0.35, "voet": 0.2, "licht": -0.55, "kort": 0.62, "kleur": Vector3(0.72, 0.82, 0.54)},
	"hazelaar": {"zaad": 51, "hoog": 2.6, "stammen": 5, "schuin": 0.7, "voet": 0.3, "dik": 0.06, "vanaf": 0.05, "kort": 0.55, "kids": [0, 5, 6, 8], "blad": 8, "kleur": Vector3(0.62, 0.74, 0.38)},
	"vlier": {"zaad": 57, "hoog": 3.0, "stammen": 6, "schuin": 0.45, "voet": 0.35, "dik": 0.06, "vanaf": 0.05, "kort": 0.48, "kids": [0, 5, 6, 8], "blad": 8, "kleur": Vector3(0.54, 0.68, 0.36)},
}

## Van de oever naar binnen: meter vanaf de waterlijn, planten per 100 m2, hoogte en welke soorten.
const ZONES := [
	{"van": 1.5, "tot": 7.0, "dicht": 9.0, "laag": 2.2, "hoog": 4.6, "soorten": ["hazelaar", "vlier"]},
	{"van": 4.0, "tot": 13.0, "dicht": 1.6, "laag": 8.0, "hoog": 14.0, "soorten": ["els", "wilg", "els", "wilg", "berk"]},
	{"van": 11.0, "tot": 45.0, "dicht": 2.7, "laag": 14.0, "hoog": 23.0, "soorten": ["eik", "beuk", "linde", "eik", "els", "berk"]},
	{"van": 45.0, "tot": DIEP, "dicht": 1.2, "laag": 17.0, "hoog": 26.0, "soorten": ["eik", "beuk", "linde", "berk"]},
]

## Een vak hoort bij de eerste ring waar het binnen valt (m tot de camera), zie BosVolgorde.
const RINGEN: Array[float] = [150.0, 300.0, 500.0, 800.0, INF]

var mats: Array[ShaderMaterial] = []     # per ring een, verder gelijk
var volgorde: BosVolgorde = null
var _achthoek: ArrayMesh = _kaart()
var _maten := {}
## Voor BosDichtbij: per vak [plek, soort, schaal, breedte, draaiing (0..1), kleur]
var bomen := {}


static func opties(soort: String) -> Dictionary:
	var o := BASIS.duplicate()
	o.merge(SOORTEN[soort], true)
	return o


## Zet het hele bos neer.
## vrij = [[Vector2 van, Vector2 tot, straal], ...]: hier geen bomen, zoals tussen een molen en het water.
func zet(ouder: Node3D, lake: LakeData, site: MaasgroepSite, vrij: Array, materiaal: ShaderMaterial) -> void:
	var maten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP + "maten.json"))
	var rand := PackedVector2Array()
	for soort: String in SOORTEN:
		var r: Array = maten[soort]["rand"]
		for h in 8:
			rand.append(Vector2(r[h * 2], r[h * 2 + 1]))
	materiaal.set_shader_parameter("t_kleur", load(MAP + "kleur.webp"))
	materiaal.set_shader_parameter("t_vorm", load(MAP + "vorm.webp"))
	materiaal.set_shader_parameter("u_hoeken", HOEKEN)
	materiaal.set_shader_parameter("u_rand", rand)
	for i in RINGEN.size():
		var m: ShaderMaterial = materiaal if i == 0 else materiaal.duplicate()
		m.render_priority = 1 + i      # dichtbij eerst; alles wat geen bos is (0) gaat daar nog voor
		mats.append(m)
	var vakken := _echte_plekken(lake, site) if OmgevingData.klaar() else _plekken(lake, site, vrij)
	volgorde = BosVolgorde.new(mats)
	for k: Vector2i in vakken:
		bomen[k] = vakken[k].map(func(b: Array) -> Array: return b[3])
		var b := _beeld(vakken[k], Vector2(k) * VAK, VAK)
		ouder.add_child(b[0], true)
		volgorde.erbij(b[0], Vector2(k) * VAK, b[1])
	ouder.add_child(volgorde)


## Eén vak met kaartjes, hoek en maat in m: [MultiMeshInstance3D, getallen voor BosVolgorde]
func _beeld(lijst: Array, hoek: Vector2, maat: float) -> Array:
	var getallen := PackedFloat32Array()
	getallen.resize(lijst.size() * BosVolgorde.PER_BOOM)
	for i in lijst.size():
		var x: Transform3D = lijst[i][0]
		var kl: Color = lijst[i][1]
		var e: Color = lijst[i][2]
		var j := i * BosVolgorde.PER_BOOM
		getallen[j] = x.basis.x.x; getallen[j + 3] = x.origin.x
		getallen[j + 5] = x.basis.y.y; getallen[j + 7] = x.origin.y
		getallen[j + 10] = x.basis.z.z; getallen[j + 11] = x.origin.z
		getallen[j + 12] = kl.r; getallen[j + 13] = kl.g; getallen[j + 14] = kl.b; getallen[j + 15] = kl.a
		getallen[j + 16] = e.r; getallen[j + 17] = e.g; getallen[j + 18] = e.b; getallen[j + 19] = e.a
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _achthoek
	mm.instance_count = lijst.size()
	mm.buffer = getallen
	var mi := MultiMeshInstance3D.new()
	mi.name = "Bos"
	mi.multimesh = mm
	mi.material_override = null if mats.is_empty() else mats[-1]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# de kaartjes draaien pas in de shader, dus Godot kan de grootte niet zelf weten
	mi.custom_aabb = AABB(Vector3(hoek.x - 20.0, -3.0, hoek.y - 20.0), Vector3(maat + 40.0, 45.0, maat + 40.0))
	return [mi, getallen]


## Bomen van een vak van de vaarroute (RouteLader), zelfde gegevens als groen.bin. Kan op een andere kern:
## {"beeld": [MultiMeshInstance3D, getallen] of leeg, "bomen": {vak: [regel voor BosDichtbij, ...]}}
func extra(pos: PackedFloat32Array, k8: PackedByteArray, hoek: Vector2, maat: float) -> Dictionary:
	if _maten.is_empty():
		_maten = JSON.parse_string(FileAccess.get_file_as_string(MAP + "maten.json"))
	var namen: Array = SOORTEN.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(hoek)
	var lijst := []
	var dichtbij := {}
	for i in pos.size() / 5:
		var x := pos[i * 5]
		var z := pos[i * 5 + 2]
		if x > -OmgevingData.GROF_HALF:
			continue      # die staan al in groen.bin
		var r := _regel(_maten, namen[k8[i * 4]], k8[i * 4], pos[i * 5 + 3], pos[i * 5 + 4], Vector3(x, pos[i * 5 + 1] - 0.1, z), _kleur(rng), k8[i * 4 + 2] / 255.0, k8[i * 4 + 1])
		lijst.append(r)
		var k := Vector2i((Vector2(x, z) / VAK).floor())
		if not dichtbij.has(k):
			dichtbij[k] = []
		dichtbij[k].append(r[3])
	return {"beeld": _beeld(lijst, hoek, maat) if not lijst.is_empty() else [], "bomen": dichtbij}


static func _regel(maten: Dictionary, soort: String, nr: int, hoog: float, kroon: float, voet: Vector3, kleur: Color, draai: float, af: float) -> Array:
	var maat: float = hoog / maten[soort]["hoog"] * maten[soort]["maat"]
	var breed := maat * clampf(1.3 * kroon / (float(maten[soort]["breed"]) * hoog / float(maten[soort]["hoog"])), 0.72, 1.4)
	return [Transform3D(Basis.from_scale(Vector3(breed, maat, 1.0)), voet), kleur, Color(nr, draai, smoothstep(8.0, 30.0, af), 0.0),
		[voet, nr, maat / maten[soort]["maat"], breed / maat, draai, kleur]]


## Achthoek; de shader zet de hoekpunten strak om de boom (u_rand). De punten hier tellen alleen als nummer.
static func _kaart() -> ArrayMesh:
	var punten := PackedVector3Array()
	for h in 8:
		var p := Vector2.from_angle(TAU * h / 8.0) * 0.5
		punten.append(Vector3(p.x, 0.5 - p.y, 0.0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = punten
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 3, 4, 4, 5, 6, 4, 6, 7, 4, 7, 0])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func aantal() -> int:
	var n := 0
	for k in bomen:
		n += bomen[k].size()
	return n


## De echte bomen (AHN en gemeente): plek, hoogte en kroonbreedte uit data/omgeving/groen.bin.
func _echte_plekken(lake: LakeData, site: MaasgroepSite) -> Dictionary:
	var maten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP + "maten.json"))
	var d: Dictionary = OmgevingData.lees("groen.bin")
	var namen: Array = SOORTEN.keys()
	var volgorde: Array = d["kop"]["soorten"]
	var pos: PackedFloat32Array = d["delen"][0]["pos"]
	var k8: PackedByteArray = d["delen"][0]["k"]
	var kaal: Array = site.havens.kaal()
	for mp in lake.poi.get("mills", []):
		var m := Vector2(float(mp[0]), float(mp[1]))
		kaal.append([m, m + Vector2(0.1, 0.0), 13.0])
	var sl: Dictionary = lake.poi.get("sluis", {})
	if not sl.is_empty():
		kaal.append([Vector2(sl["as"][0][0], sl["as"][0][1]), Vector2(sl["as"][1][0], sl["as"][1][1]), 6.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ruis := FastNoiseLite.new()
	ruis.seed = 3
	ruis.frequency = 0.012
	var vakken := {}
	for i in pos.size() / 5:
		var x := pos[i * 5]
		var z := pos[i * 5 + 2]
		if site.contains(x, z, 8.0):
			continue
		var p := Vector2(x, z)
		var af := k8[i * 4 + 1]
		if af < 60 and kaal.any(func(v: Array) -> bool: return Geometry2D.get_closest_point_to_segment(p, v[0], v[1]).distance_to(p) < v[2]):
			continue
		var soort: String = volgorde[k8[i * 4]]
		var k := Vector2i((p / VAK).floor())
		if not vakken.has(k):
			vakken[k] = []
		var voet := Vector3(x, pos[i * 5 + 1] if maxf(absf(x), absf(z)) > OmgevingData.FIJN_HALF else OmgevingData.hoogte(x, z), z) - Vector3(0, 0.1, 0)
		var kleur := _kleur(rng)
		var streek := smoothstep(-0.55, 0.55, ruis.get_noise_2d(x + 271.0, z - 83.0))
		kleur *= Color(0.74, 0.87, 1.08).lerp(Color(1.09, 1.04, 0.89), streek)
		vakken[k].append(_regel(maten, soort, namen.find(soort), pos[i * 5 + 3], pos[i * 5 + 4], voet, kleur, k8[i * 4 + 2] / 255.0, af))
	return vakken


func _plekken(lake: LakeData, site: MaasgroepSite, vrij: Array) -> Dictionary:
	var maten: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP + "maten.json"))
	var namen: Array = SOORTEN.keys()
	var rng := RandomNumberGenerator.new()      # niet env.rnd(): die reeks bepaalt ook waar huizen en boten staan
	rng.seed = 5
	var ruis := FastNoiseLite.new()
	ruis.seed = 3
	ruis.frequency = 0.012
	var vakken := {}
	var cel := lake.sdf_cell
	for j in lake.sdf_n:
		for i in lake.sdf_n:
			var grof: float = lake.sdf_grid[j * lake.sdf_n + i]
			if grof < -cel or grof > DIEP + cel:
				continue
			for zone: Dictionary in ZONES:
				if grof < zone["van"] - cel or grof > zone["tot"] + cel:
					continue
				for q in int(zone["dicht"] * cel * cel / 100.0 + rng.randf()):
					var x := lake.sdf_min + (i + rng.randf() - 0.5) * cel
					var z := lake.sdf_min + (j + rng.randf() - 0.5) * cel
					var s := lake.land_sdf(x, z)
					if s < zone["van"] or s > zone["tot"] or not _mag(lake, site, vrij, x, z, s):
						continue
					var soort: String = zone["soorten"][rng.randi() % zone["soorten"].size()]
					# de ruis maakt groepen hoge en lage bomen: een golvende bovenrand in plaats van een heg
					var groei := clampf(0.5 + ruis.get_noise_2d(x, z) * 0.9 + rng.randf_range(-0.3, 0.3), 0.0, 1.0)
					var hoog := lerpf(zone["laag"], zone["hoog"], groei)
					var maat: float = hoog / maten[soort]["hoog"] * maten[soort]["maat"]
					var breed := maat * rng.randf_range(0.95, 1.22)
					var k := Vector2i((Vector2(x, z) / VAK).floor())
					if not vakken.has(k):
						vakken[k] = []
					var voet := Vector3(x, lake.ground_h(x, z, s) - 0.1, z)
					var kleur := _kleur(rng)
					# Cooler, deeper green stands, interspersed with sunlit young growth.
					# Use the same tint in the near mesh and distant photograph.
					var streek := smoothstep(-0.55, 0.55, ruis.get_noise_2d(x + 271.0, z - 83.0))
					kleur *= Color(0.74, 0.87, 1.08).lerp(Color(1.09, 1.04, 0.89), streek)
					var draai := rng.randf()
					vakken[k].append([Transform3D(Basis.from_scale(Vector3(breed, maat, 1.0)), voet), kleur,
						Color(namen.find(soort), draai, smoothstep(8.0, 30.0, s), 0.0),
						[voet, namen.find(soort), maat / maten[soort]["maat"], breed / maat, draai, kleur]])
	return vakken


static func _mag(lake: LakeData, site: MaasgroepSite, vrij: Array, x: float, z: float, s: float) -> bool:
	if site.contains(x, z, 8.0) or (s < 25.0 and lake.is_beach(x, z, s)):
		return false
	# landgebruik uit OpenStreetMap: geen bomen op straten, paden, sportvelden en in de stad;
	# op grasland en in parken alleen de strook langs het water
	var l := lake.lu_at(x, z)
	if l == 3 or l == 4 or l == 6 or (l == 2 and s > 13.0):
		return false
	var p := Vector2(x, z)
	for v: Array in vrij:
		if Geometry2D.get_closest_point_to_segment(p, v[0], v[1]).distance_to(p) < v[2]:
			return false
	return true


## Ongeveer 80% groen, de rest goud en bruin. Geen felrood.
static func _kleur(rng: RandomNumberGenerator) -> Color:
	var c := Color(0.82, 0.94, 0.80).lerp(Color(1.12, 1.04, 0.78), rng.randf())
	var g := rng.randf()
	if g > 0.95:
		c = Color(1.75, 1.0, 0.45)
	elif g > 0.82:
		c = Color(1.65, 1.22, 0.52)
	var t := rng.randf_range(0.80, 1.14)
	return Color(c.r * t, c.g * t, c.b * t)
