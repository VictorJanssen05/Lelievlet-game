class_name NaamPlaat
extends RefCounted
## De naam op de rode boeiplaat, aan bakboord en stuurboord bij de voorkikkers. Geen bordje dat ervoor zweeft: de driehoeken
## van de plaat zelf krijgen de letters, dus de naam volgt de ronding en buigt mee met een deuk. Lettertype en kleur (het geel
## van de bies) staan vast. Schrammen (BootSchade) liggen erbovenop.

const MIDDEN := 1.92               # m voor het midden van de boot; de kikkers zitten op 2,1
const VOOR := 2.42                 # verder naar voren wordt de plaat te smal
const HOOG := 0.072                # m, hoofdletter
const LAAG := 0.046                # m, kleiner is van de steiger af niet te lezen
const LANG := 1.45                 # m, hoogstens
const SMAL := 0.74                 # zo ver mogen letters in elkaar gedrukt worden voordat ze kleiner worden
const TIL := 0.0015
const PX := 96                     # hoogte van een letter in het plaatje
const STAPPEN := 60

static var _plaatjes := {}         # tekst -> [ImageTexture, breedte / hoogte]
static var _plaat := {}            # mesh-id -> {punten, normalen, x: [onder, boven, lengte tot hier]}
static var _mat := {}


static func maat(tekst: String) -> Vector2:      # breedte en hoogte in m
	var v: float = _plaatje(tekst)[1]
	var h := HOOG
	if v * h > LANG:
		h = maxf(LAAG, LANG / (v * SMAL))
		h = minf(h, HOOG)
	return Vector2(minf(v * h, LANG), h)


## Het plaatje met de letters van deze tekst.
static func letters(tekst: String) -> Texture2D:
	return _plaatje(tekst)[0]


## Zet de naam op deze boot (of haal hem weg bij ""). kuil = de deuken van deze boot (RompVorm.kuilen).
static func zet(groep: Node3D, tekst: String, kuil: Array = []) -> void:
	var oud := groep.get_node_or_null("vhull_naam") as MeshInstance3D
	if tekst == "":
		if oud != null:
			oud.mesh = null
			oud.set_meta("tekst", "")
		return
	var hull := groep.get_node_or_null("vhull") as MeshInstance3D
	if hull == null:
		hull = groep.get_node_or_null("vhull_lo") as MeshInstance3D
	if hull == null:
		return
	if oud == null:
		oud = MeshInstance3D.new()
		oud.name = "vhull_naam"
		oud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		oud.visibility_range_end = 120.0
		groep.add_child(oud)
	oud.layers = hull.layers
	oud.set_meta("tekst", tekst)
	oud.mesh = _mesh(groep, hull.get_meta("gaaf", hull.mesh), tekst, kuil)
	var kleur := Color.html(Vloot.ZEILSCHOOL_LETTER) if Vloot.bij_zeilschool() else ModelData.COL_STRIPE
	var key := tekst + kleur.to_html()
	if not _mat.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/romp_naam.gdshader")
		m.render_priority = 1
		m.set_shader_parameter("u_letters", _plaatje(tekst)[0])
		m.set_shader_parameter("u_kleur", kleur)
		_mat[key] = m
	oud.material_override = _mat[key]


## Na een nieuwe deuk of een reparatie: dezelfde naam op de nieuwe vorm.
static func ververs(groep: Node3D, kuil: Array) -> void:
	var n := groep.get_node_or_null("vhull_naam")
	if n != null and str(n.get_meta("tekst", "")) != "":
		zet(groep, str(n.get_meta("tekst")), kuil)


static func _mesh(groep: Node3D, gaaf: Mesh, tekst: String, kuil: Array) -> ArrayMesh:
	var pl := _lees_plaat(groep, gaaf)
	var m := maat(tekst)
	var tab: Array = pl["x"]
	var s_mid: float = _tab(tab, MIDDEN)[2]
	s_mid = minf(s_mid, float(_tab(tab, VOOR)[2]) - m.x * 0.5)      # lange namen groeien naar achteren
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var pp: PackedVector3Array = pl["punten"]
	var pn: PackedVector3Array = pl["normalen"]
	for i in range(0, pp.size(), 3):
		var x0 := minf(pp[i].x, minf(pp[i + 1].x, pp[i + 2].x))
		var x1 := maxf(pp[i].x, maxf(pp[i + 1].x, pp[i + 2].x))
		if _tab(tab, x1)[2] < s_mid - m.x * 0.5 or _tab(tab, x0)[2] > s_mid + m.x * 0.5:
			continue
		for j in 3:
			p.append(pp[i + j])
			n.append(pn[i + j])
	var h := RompVorm.op_huid(p, n, kuil, TIL, 0.06)
	var vlak: PackedVector3Array = h[2]
	var uv := PackedVector2Array()
	for q in vlak:
		var t := _tab(tab, q.x)
		var u: float = (t[2] - s_mid) / m.x
		var midden: float = (t[0] + t[1]) * 0.5
		uv.append(Vector2(0.5 + u * (1.0 if q.z > 0.0 else -1.0), 0.5 - (q.y - midden) / m.y * KADER))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = h[0]
	a[Mesh.ARRAY_NORMAL] = h[1]
	a[Mesh.ARRAY_TEX_UV] = uv
	var uit := ArrayMesh.new()
	if not vlak.is_empty():
		uit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return uit


const KADER := 0.60                # deel van het plaatje dat een hoofdletter hoog is (staarten van g en j passen er dan ook op)


## De boeiplaat van dit model: rode driehoeken aan de buitenkant tussen berghout en dolboord, en per x hoe hoog die zit.
static func _lees_plaat(groep: Node3D, gaaf: Mesh) -> Dictionary:
	var k := gaaf.get_instance_id()
	if _plaat.has(k):
		return _plaat[k]
	var tab := []
	var onder := _rand(groep, "Berghout", true)
	var boven := _rand(groep, "Dolboord", false)
	var bron := RompVorm.lees(gaaf, 0)
	var v: PackedVector3Array = bron[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = bron[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = bron[Mesh.ARRAY_INDEX]
	var breed := PackedFloat32Array()
	breed.resize(STAPPEN)
	for q in v:
		var i := _stap(q.x)
		if i >= 0 and i < STAPPEN and q.y > onder[i] and q.y < boven[i]:
			breed[i] = maxf(breed[i], q.z)
	var s := 0.0
	var vorig := -1.0
	for i in STAPPEN:
		if vorig > 0.0 and breed[i] > 0.0:
			s += Vector2(STAP, breed[i] - vorig).length()
		elif i > 0:
			s += STAP
		if breed[i] > 0.0:
			vorig = breed[i]
		tab.append([onder[i], boven[i], s])
	var p := PackedVector3Array()
	var pn := PackedVector3Array()
	for i in range(0, ix.size(), 3):
		var m := (v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]]) / 3.0
		var nn := n[ix[i]] + n[ix[i + 1]] + n[ix[i + 2]]
		if m.x < 0.2 or nn.z * m.z <= 0.0 or absf(nn.z) < 0.6:
			continue
		var t := _tab(tab, m.x)
		var y1 := maxf(v[ix[i]].y, maxf(v[ix[i + 1]].y, v[ix[i + 2]].y))
		var y0 := minf(v[ix[i]].y, minf(v[ix[i + 1]].y, v[ix[i + 2]].y))
		if y1 < t[0] - 0.03 or y0 > t[1] + 0.03:
			continue
		for j in 3:
			p.append(v[ix[i + j]])
			pn.append(n[ix[i + j]])
	_plaat[k] = {"punten": p, "normalen": pn, "x": tab}
	return _plaat[k]


const X0 := 0.0
const STAP := 0.05


static func _stap(x: float) -> int:
	return floori((x - X0) / STAP)


## Boven- of onderrand van een lijst langs de romp, per stap van 5 cm.
static func _rand(groep: Node3D, naam: String, boven: bool) -> PackedFloat32Array:
	var uit := PackedFloat32Array()
	uit.resize(STAPPEN)
	uit.fill(-9.0 if boven else 9.0)
	var mi := groep.find_child(naam, true, false) as MeshInstance3D
	if mi != null:
		for q: Vector3 in RompVorm.lees(mi.get_meta("gaaf", mi.mesh), 0)[Mesh.ARRAY_VERTEX]:
			var i := _stap(q.x)
			if i >= 0 and i < STAPPEN:
				uit[i] = maxf(uit[i], q.y) if boven else minf(uit[i], q.y)
	for i in range(1, STAPPEN):      # geen punt in dit stukje: van de buurman
		if absf(uit[i]) > 8.0:
			uit[i] = uit[i - 1]
	return uit


static func _tab(tab: Array, x: float) -> Array:
	var f := clampf((x - X0) / STAP - 0.5, 0.0, STAPPEN - 1.001)
	var i := floori(f)
	var a: Array = tab[i]
	var b: Array = tab[i + 1]
	return [lerpf(a[0], b[0], f - i), lerpf(a[1], b[1], f - i), lerpf(a[2], b[2], f - i)]


# ------------------------------------------------------------------ letters
## Teken de naam in een plaatje, met de letters uit het lettertype van het spel. Eén keer per naam.
## -> [textuur, breedte gedeeld door de hoogte van een hoofdletter]
static func _plaatje(tekst: String) -> Array:
	if _plaatjes.has(tekst):
		return _plaatjes[tekst]
	var ts := TextServerManager.get_primary_interface()
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.55
	var kap := ts.create_shaped_text()
	var maat_px := PX * 10 / 7      # hoofdletters zijn 0,7 van de lettergrootte
	ts.shaped_text_add_string(kap, tekst, f.get_rids(), maat_px)
	ts.shaped_text_shape(kap)
	var lucht := PX / 8
	var breed := ceili(ts.shaped_text_get_size(kap).x) + lucht * 2
	var hoog := roundi(PX / KADER)
	var basis := roundi(hoog * 0.5 + PX * 0.5)
	var img := Image.create_empty(breed, hoog, false, Image.FORMAT_L8)
	var x := float(lucht)
	for g: Dictionary in ts.shaped_text_get_glyphs(kap):
		var fr: RID = g["font_rid"]
		if fr.is_valid():
			var sz := Vector2i(maat_px, 0)
			ts.font_render_glyph(fr, sz, g["index"])
			var tx := ts.font_get_glyph_texture_idx(fr, sz, g["index"])
			if tx >= 0:
				var bron := ts.font_get_texture_image(fr, sz, tx)
				var uv := Rect2i(ts.font_get_glyph_uv_rect(fr, sz, g["index"]))
				var op := Vector2(x, basis) + ts.font_get_glyph_offset(fr, sz, g["index"]) + (g["offset"] as Vector2)
				_stempel(img, bron, uv, Vector2i(op.round()))
		x += float(g["advance"]) * int(g.get("repeat", 1))
	ts.free_rid(kap)
	img.generate_mipmaps()
	_plaatjes[tekst] = [ImageTexture.create_from_image(img), float(breed) / PX]
	return _plaatjes[tekst]


static func _stempel(op: Image, van: Image, r: Rect2i, waar: Vector2i) -> void:
	for y in r.size.y:
		for x in r.size.x:
			var q := waar + Vector2i(x, y)
			if q.x < 0 or q.y < 0 or q.x >= op.get_width() or q.y >= op.get_height():
				continue
			var a := van.get_pixel(r.position.x + x, r.position.y + y).a
			if a > 0.0:
				op.set_pixel(q.x, q.y, Color(maxf(a, op.get_pixel(q.x, q.y).r), 0, 0))
