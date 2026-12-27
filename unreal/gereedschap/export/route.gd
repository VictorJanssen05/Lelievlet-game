extends "haven.gd"
# De oevers van de vaarroute naar de Coolhaven: grond, kades, bruggen, huizen en bomen (scripts/world/route/route_lader.gd). De sluizen staan in route_sluis.gd.
# De vakken van 250 m gaan per blok van 1 km in een bestand: route_0, route_1, ... Ramen zitten hier in de plaatjes van de gevels.
const Stad = preload("stad.gd")
const BLOK := 4                # vakken
const PLAT := 0.06             # m: zoveel mag de grond schelen als we hem met minder driehoeken maken
const BOOM_TOT := 60.0         # m van het water; verder zie je de bomen er niet
const VER := Rect2(-9200.0, -3500.0, 8000.0, 9000.0)      # m: tot hier vlak land om de vakken heen

func route(klein) -> void:
	var groot := palet_img.duplicate() as Image      # jpg-plaatjes: grotere vakjes, zie haven.gd
	groot.resize(1024, 1024, Image.INTERPOLATE_NEAREST)
	var pal := beeldmat("palet", ImageTexture.create_from_image(groot), klein.roughness)
	var lader := RouteLader.new()
	lader.setup(v._shore.omgeving, v._shore.bos)
	var gevels := Stad.new()
	var blokken := {}
	var bomen := []
	var rand := {}
	for k: Vector2i in lader._alle:
		var uit := {}
		lader._bouw(k, uit)
		var blok := Vector2i((Vector2(k) / BLOK).floor())
		if not blokken.has(blok): blokken[blok] = Bak.new()
		var b: Bak = blokken[blok]
		for deel: Dictionary in OmgevingData.lees(lader._alle[k])["delen"]:
			if deel["deel"] == "grond": rand[k] = _grond(b, lader._hoek(k), lader._maat, deel, "luchtfoto_%d_%d" % [k.x + 100, k.y + 100])
		var ouders: Array = [uit["vak"]] + uit["later"]
		for o: Node in ouders:
			var lijst: Array = o.find_children("*", "MeshInstance3D", true, false)
			for n: MeshInstance3D in lijst:
				if n.mesh == null or n.material_override != Omgeving.gevel_mat: continue
				var plek := n.transform
				for s in n.mesh.get_surface_count(): gevels.gevel(b, n.mesh.surface_get_arrays(s), plek, pal)
		for vak in uit["bomen"]:
			for t: Array in uit["bomen"][vak]:
				var p: Vector3 = t[0]
				if v.lake.land_sdf(p.x, p.z) < BOOM_TOT:
					bomen.append([t[1], snappedf(p.x, .01), snappedf(p.y, .01), snappedf(p.z, .01), snappedf(t[2], .001), snappedf(t[2] * t[3], .001), snappedf(t[4] * 360.0, .1)])
		for o: Node in ouders: o.free()
	var nr := 0
	for blok in blokken:
		bewaar(blokken[blok], "route_%d" % nr)
		nr += 1
	_ver(lader, rand)
	data["route_bomen"] = bomen
	print("route: ", blokken.size(), " blokken, ", bomen.size(), " bomen")
	lader.free()

## De grond van een vak met zijn luchtfoto. Geeft de gemiddelde hoogte langs de rand.
func _grond(b: Bak, hoek: Vector2, maat: float, deel: Dictionary, naam: String) -> float:
	var h: PackedFloat32Array = deel["hoogte"]
	var n := roundi(sqrt(h.size()))
	var im := Image.new()
	im.load_webp_from_buffer(deel["kleur"])
	im.convert(Image.FORMAT_RGB8)
	var V := PackedVector3Array(); var U := PackedVector2Array(); var N := PackedVector3Array(); var I := PackedInt32Array()
	var stap := maat / (n - 1)
	var som := 0.0
	for j in n:
		for i in n:
			V.append(Vector3(hoek.x + i * stap, h[j * n + i], hoek.y + j * stap))
			U.append(Vector2(clampf(float(i) / (n - 1), 0.001, 0.999), clampf(float(j) / (n - 1), 0.001, 0.999)))
			N.append(Vector3(h[j * n + maxi(i - 1, 0)] - h[j * n + mini(i + 1, n - 1)], 2.0 * stap, h[maxi(j - 1, 0) * n + i] - h[mini(j + 1, n - 1) * n + i]).normalized())
	for i in n: som += h[i] + h[(n - 1) * n + i] + h[i * n] + h[i * n + n - 1]
	for j in n - 1:
		for i in n - 1:
			var k := j * n + i
			I.append_array([k, k + 1, k + n, k + 1, k + n + 1, k + n])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_INDEX] = I
	erbij(b, beeldmat(naam, ImageTexture.create_from_image(im), 0.95), _minder(a), Transform3D.IDENTITY, PackedVector2Array())
	return som / (4.0 * n)

## Dezelfde grond met minder driehoeken waar hij vlak is.
func _minder(a: Array) -> Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(180.0, 180.0, [])
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		if im.get_surface_lod_size(0, l) <= PLAT: I = im.get_surface_lod_indices(0, l)
	var nieuw := {}
	var uit := []
	uit.resize(Mesh.ARRAY_MAX)
	var V := PackedVector3Array(); var U := PackedVector2Array(); var N := PackedVector3Array(); var J := PackedInt32Array()
	for i in I:
		if not nieuw.has(i):
			nieuw[i] = V.size()
			V.append(a[Mesh.ARRAY_VERTEX][i]); N.append(a[Mesh.ARRAY_NORMAL][i]); U.append(a[Mesh.ARRAY_TEX_UV][i])
		J.append(nieuw[i])
	uit[Mesh.ARRAY_VERTEX] = V; uit[Mesh.ARRAY_NORMAL] = N; uit[Mesh.ARRAY_TEX_UV] = U; uit[Mesh.ARRAY_INDEX] = J
	return uit

## Vlak land om de vakken heen, net onder hun rand, zodat er geen gat naar de lucht is.
func _ver(lader: RouteLader, rand: Dictionary) -> void:
	var b := Bak.new()
	var m := vlak("verre_grond", Color(0.0331, 0.0509, 0.0222).linear_to_srgb(), 0.95)
	var maat := lader._maat
	for i in range(floori((VER.position.x - lader._ox) / maat), ceili((VER.end.x - lader._ox) / maat)):
		for j in range(floori(VER.position.y / maat), ceili(VER.end.y / maat)):
			var k := Vector2i(i, j)
			if rand.has(k) or lader._hoek(k).x >= Vaarroute.RAND_X: continue
			var laag := INF
			for di in range(-1, 2):
				for dj in range(-1, 2): laag = minf(laag, rand.get(k + Vector2i(di, dj), INF))
			var y := minf(laag, 1.0) - 0.4
			var o := lader._hoek(k)
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(o.x, y, o.y), Vector3(o.x + maat, y, o.y), Vector3(o.x + maat, y, o.y + maat), Vector3(o.x, y, o.y + maat)])
			a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
			erbij(b, m, a, Transform3D.IDENTITY, PackedVector2Array())
	bewaar(b, "route_ver")
