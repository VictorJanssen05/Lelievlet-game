class_name GrondMesh
extends RefCounted
## De grond van de hele kaart als één mesh: een grof raster (WorldBuilder.GROUND_SEG vakjes, ±9 m)
## met langs de waterkant vakjes die FIJN x fijner zijn (±2,3 m), zodat de oever scherp is.
## Grove vakjes naast een fijn vakje krijgen een waaier vanuit hun midden die de extra punten op de
## gedeelde rand meeneemt: geen scheurtjes. Alle punten liggen op één rooster en worden gedeeld,
## dus de normalen lopen ook over de naden glad door.

const FIJN := 4          # onderverdeling van een oevervakje
const BAND := 10.0       # vakjes met een hoek binnen ±BAND m van de waterlijn worden fijn


## Is grof vakje (i, j) een oevervakje? Alleen afhankelijk van de kaart, dus ook bruikbaar voor de loper.
static func is_fijn(lake: LakeData, i: int, j: int) -> bool:
	var seg := WorldBuilder.GROUND_SEG
	if i < 0 or j < 0 or i >= seg or j >= seg:
		return false
	var cel := LakeData.SDF_SIZE / float(seg)
	var x0 := -LakeData.SDF_SIZE * 0.5 + i * cel
	var z0 := -LakeData.SDF_SIZE * 0.5 + j * cel
	var mn := INF
	var mx := -INF
	for c in [Vector2(x0, z0), Vector2(x0 + cel, z0), Vector2(x0, z0 + cel), Vector2(x0 + cel, z0 + cel)]:
		var s := lake.land_sdf(c.x, c.y)
		mn = minf(mn, s)
		mx = maxf(mx, s)
	return mn < BAND and mx > -BAND


## Hoogte van de grond zoals de loper hem voelt (zonder de kade/het haventje: die regelt Walker zelf).
static func loop_h(lake: LakeData, x: float, z: float) -> float:
	if OmgevingData.klaar():
		return OmgevingData.hoogte(x, z)
	var seg := WorldBuilder.GROUND_SEG
	var size := LakeData.SDF_SIZE
	var cel := size / float(seg)
	var ci := clampi(int((x + size * 0.5) / cel), 0, seg - 1)
	var cj := clampi(int((z + size * 0.5) / cel), 0, seg - 1)
	if is_fijn(lake, ci, cj):
		cel /= float(FIJN)
	var n := int(round(size / cel))
	var fx := clampf((x + size * 0.5) / cel, 0.0, n - 1e-4)
	var fz := clampf((z + size * 0.5) / cel, 0.0, n - 1e-4)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var h := func(a: int, b: int) -> float:
		var px := -size * 0.5 + a * cel
		var pz := -size * 0.5 + b * cel
		return lake.ground_h(px, pz, lake.land_sdf(px, pz))
	return lerpf(lerpf(h.call(i, j), h.call(i + 1, j), u), lerpf(h.call(i, j + 1), h.call(i + 1, j + 1), u), v)


static func _hoogte(lake: LakeData, site: MaasgroepSite, x: float, z: float, s: float) -> float:
	var y := lake.ground_h(x, z, s)
	if site.near_inlet(x, z, 7.0) or site.voor_kade(x, z, 1.5):
		y = minf(y, -1.4)   # insteekhaventje en voor de kade: water tot aan de muur (de kadeplaat dekt de rest af)
	elif site.contains(x, z, 3.0):
		y = minf(y, MaasgroepSite.QUAY_H - 0.3)
	return y


static func _kleur(lake: LakeData, site: MaasgroepSite, x: float, z: float, s: float) -> Color:
	var nv := EnvState.fbm2(x / 35.0, z / 35.0)
	var l := lake.lu_at(x, z)
	var c: Color
	if s < 0.0:
		c = Color(0.14, 0.14, 0.10)
	elif lake.is_beach(x, z, s) and s < 25.0:
		c = Color(0.76, 0.60, 0.36)
	elif s < 3.5:
		c = Color(0.24, 0.22, 0.14)
	elif l == 4:
		c = Color(0.46, 0.42, 0.36)
	elif l == 6:
		c = Color(0.66, 0.24, 0.14)
	elif l == 3:
		c = Color(0.32, 0.30, 0.31).lerp(Color(0.22, 0.32, 0.14), nv * 0.5)
	elif l == 2:
		c = Color(0.24, 0.42, 0.12).lerp(Color(0.34, 0.50, 0.16), nv)
	else:
		c = Color(0.11, 0.22, 0.08).lerp(Color(0.18, 0.28, 0.10), nv)
	# bosgrond: blad, mos en schaduw onder het bos (Bos), met een zachte rand
	if s > 0.0 and not site.contains(x, z, 6.0) and l != 4 and l != 3:
		var bos_f := smoothstep(1.0, 6.0, s) * (1.0 - smoothstep(Bos.DIEP - 20.0, Bos.DIEP + 10.0, s))
		if lake.is_beach(x, z, s):
			bos_f *= smoothstep(20.0, 32.0, s)
		c = c.lerp(Color(0.15, 0.13, 0.07).lerp(Color(0.11, 0.17, 0.07), nv), bos_f)
	return c


## -> {"verts", "cols", "indices"} voor één ArrayMesh
static func bouw(lake: LakeData, site: MaasgroepSite) -> Dictionary:
	var seg := WorldBuilder.GROUND_SEG
	var size := LakeData.SDF_SIZE
	var L := seg * FIJN + 1                       # punten per rij van het fijne rooster
	var stap := size / float(seg * FIJN)
	var fijn := PackedByteArray()
	fijn.resize(seg * seg)
	for j in seg:
		for i in seg:
			fijn[j * seg + i] = 1 if is_fijn(lake, i, j) else 0

	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var nr := {}
	var vid := func(fi: int, fj: int) -> int:
		var k := fj * L + fi
		if nr.has(k):
			return nr[k]
		var x := -size * 0.5 + fi * stap
		var z := -size * 0.5 + fj * stap
		var s := lake.land_sdf(x, z)
		verts.append(Vector3(x, _hoogte(lake, site, x, z, s), z))
		cols.append(_kleur(lake, site, x, z, s))
		nr[k] = verts.size() - 1
		return nr[k]
	var f := func(i: int, j: int) -> bool:
		return i >= 0 and j >= 0 and i < seg and j < seg and fijn[j * seg + i] == 1

	var n_fijn := 0
	for j in seg:
		for i in seg:
			var fi := i * FIJN
			var fj := j * FIJN
			if fijn[j * seg + i] == 1:
				n_fijn += 1
				for b in FIJN:
					for a in FIJN:
						var p00: int = vid.call(fi + a, fj + b)
						var p10: int = vid.call(fi + a + 1, fj + b)
						var p01: int = vid.call(fi + a, fj + b + 1)
						var p11: int = vid.call(fi + a + 1, fj + b + 1)
						idx.append_array([p00, p10, p01, p10, p11, p01])
				continue
			var boven: bool = f.call(i, j - 1)
			var rechts: bool = f.call(i + 1, j)
			var onder: bool = f.call(i, j + 1)
			var links: bool = f.call(i - 1, j)
			if not (boven or rechts or onder or links):
				var a00: int = vid.call(fi, fj)
				var a10: int = vid.call(fi + FIJN, fj)
				var a01: int = vid.call(fi, fj + FIJN)
				var a11: int = vid.call(fi + FIJN, fj + FIJN)
				idx.append_array([a00, a10, a01, a10, a11, a01])
				continue
			# rand rondom (boven l->r, rechts b->o, onder r->l, links o->b), met de tussenpunten van fijne buren
			var rand: Array[int] = []
			for t in FIJN:
				if t == 0 or boven:
					rand.append(vid.call(fi + t, fj))
			for t in FIJN:
				if t == 0 or rechts:
					rand.append(vid.call(fi + FIJN, fj + t))
			for t in FIJN:
				if t == 0 or onder:
					rand.append(vid.call(fi + FIJN - t, fj + FIJN))
			for t in FIJN:
				if t == 0 or links:
					rand.append(vid.call(fi, fj + FIJN - t))
			var mid: int = vid.call(fi + FIJN / 2, fj + FIJN / 2)
			for t in rand.size():
				idx.append_array([mid, rand[t], rand[(t + 1) % rand.size()]])
	return {"verts": verts, "cols": cols, "indices": idx, "fijn": n_fijn}
