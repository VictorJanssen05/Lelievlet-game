extends "basis.gd"
# Riet, gras, bloemen, waterlelies, varens en gazon: de planten zelf (groei_*.glb) en groeikaart.bin, die per vierkante meter zegt
# wat er mag groeien. Waar precies elke plant staat, rekent zeilkern/natuur/groei.cpp uit rond de camera.

const N := 2400                    # vakjes van 1 m, van -1200 tot 1200
const LAGEN := 4                   # wat, hoogte, dichtheid, afstand tot het water
const RIJGRAS := 0.35              # m, het ruige strookje achter het riet

var _groen: OeverGroen
var _onder: OnderGroei
var _lagen: Array[PackedByteArray] = []

func groei(pal, modellen := true) -> void:
	for n in v._shore.get_children():
		if n is OeverGroen: _groen = n
		elif n is OnderGroei and n._wat == OnderGroei.Wat.KRUIDEN: _onder = n
	for i in LAGEN:
		_lagen.append(PackedByteArray())
		_lagen[i].resize(N * N)
	var t0 := Time.get_ticks_msec()
	# elke taak vult zijn eigen rijen
	var rijen: Array = []
	rijen.resize(N)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(j: int) -> void: rijen[j] = _rij(j), N))
	var bin := StreamPeerBuffer.new()
	var tel := [0, 0, 0, 0, 0, 0]
	for q in LAGEN:
		var laag := PackedByteArray()
		for j in N: laag.append_array(rijen[j][q])
		if q == 0:
			for w in laag:
				if w & 3: tel[(w & 3) - 1] += 1
				if w & 12: tel[3] += 1
				if w & 48: tel[4] += 1
		_pak(bin, laag)
	var f := FileAccess.open(UIT + "groeikaart.bin", FileAccess.WRITE)
	f.store_buffer(bin.data_array)
	f.close()
	print("groeikaart: ", bin.data_array.size(), " bytes, m2 riet gras lelie kruiden gazon ", tel, " in ", Time.get_ticks_msec() - t0, " ms")
	if modellen: _planten(pal)

## Achter elkaar gelijke waarden als aantal (u16) en waarde (u8).
func _pak(bin: StreamPeerBuffer, laag: PackedByteArray) -> void:
	var i := 0
	while i < laag.size():
		var k := i + 1
		while k < laag.size() and laag[k] == laag[i] and k - i < 65535: k += 1
		bin.put_u16(k - i)
		bin.put_u8(laag[i])
		i = k

func _rij(j: int) -> Array:
	var uit := []
	for q in LAGEN:
		uit.append(PackedByteArray())
		uit[q].resize(N)
	for i in N:
		var c := Vector2(i + 0.5 - 1200.0, j + 0.5 - 1200.0)
		var s := INF
		# de oever: dezelfde regels als OeverGroen.plant
		var w := _groen._kaart.get_pixel(i, j)
		if w.r8 != OeverGroen.NIETS:
			s = v.lake.land_sdf(c.x, c.y)
			var lelie := w.b8 >= 128
			var breed := (w.b8 & 127) * 0.1
			if s <= breed + 2.0 and s >= (-7.0 if lelie else -breed) and _groen._vrij(c, s, _groen._kaal):
				var hoog := w.g8 * 0.1
				var bloei := w.r8 in [OeverGroen.RUIG, OeverGroen.RIET]
				if w.r8 == OeverGroen.RIET and s > -0.6 * breed and s < 0.5 * breed: _zet(uit, i, 1, hoog, 5.0, false)
				elif s > 0.1:
					if w.r8 == OeverGroen.RIET: _zet(uit, i, 2, RIJGRAS, 5.0 * (1.0 - smoothstep(0.5 * breed + 0.6, 0.5 * breed + 1.8, s)), bloei)
					elif s <= breed: _zet(uit, i, 2, hoog, 4.0 if w.r8 == OeverGroen.BOS else 8.0, bloei)
				elif lelie and s < -1.8: _zet(uit, i, 3, 1.0, 1.6, false)
		# het land zelf: dezelfde regels als OnderGroei.plant
		var x := i * 2
		var z := j * 2
		var b: int = _onder._soort(x, z)
		if not b in [OnderGroei.GRAS, OnderGroei.BOSGROND, OnderGroei.PLANTEN, OnderGroei.ERF] or not _onder.vrij(c, _onder._kaal): continue
		var rand := false
		for r: Vector2i in [Vector2i(-2, 0), Vector2i(3, 0), Vector2i(0, -2), Vector2i(0, 3), Vector2i(1, 1)]:
			var o: int = _onder._soort(x + r.x, z + r.y)
			rand = rand or (o != b and not (b <= OnderGroei.PLANTEN and o <= OnderGroei.PLANTEN and o >= 0))
		var kruid := 0
		if b == OnderGroei.GRAS: kruid = 2 if _onder._bij_bos(x, z) else 0
		elif b != OnderGroei.ERF: kruid = 1 if rand else 3
		var gazon := 0
		if b in [OnderGroei.GRAS, OnderGroei.ERF] and not (rand and _onder._soort(x + 1, z + 1) != b): gazon = 1 if b == OnderGroei.GRAS else 2
		uit[0][i] |= kruid << 2 | gazon << 4
		if kruid: uit[3][i] = int(clampf(v.lake.land_sdf(c.x, c.y), 0.0, 6.0) * 10.0)
	return uit

## hoogte per 5 cm; hoeveel per m2 keer 15, en 128 als er bloemen tussen staan
func _zet(uit: Array, i: int, wat: int, hoog: float, n: float, bloei: bool) -> void:
	uit[0][i] = wat
	uit[1][i] = clampi(roundi(hoog * 20.0), 0, 255)
	uit[2][i] = clampi(roundi(n * 15.0), 0, 127) | (128 if bloei else 0)

# ---------------------------------------------------------------- de planten
func _planten(pal) -> void:
	var groen := Color(0.17, 0.285, 0.055)
	_plant("riet", OeverVormen.riet(8, 4, 1.25, 4), pal, Color(0.225, 0.325, 0.095))
	_plant("gras", OeverVormen.gras(22, 0.018), pal, groen)
	_plant("paars", OeverVormen.aar(Color(0.34, 0.075, 0.30)), pal, Color.WHITE)
	_plant("geel", OeverVormen.bloem(Color(0.95, 0.70, 0.03), 0.035), pal, Color.WHITE)
	_plant("wit", OeverVormen.bloem(Color(0.95, 0.95, 0.90), 0.045), pal, Color.WHITE)
	_plant("lelie", OeverVormen.lelie(), pal, Color(0.87, 0.95, 0.8))
	_plant("gazon", OnderGroeiVormen.gazon(420, 0.009), pal, Color(0.125, 0.172, 0.042))
	_plant("madelief", OnderGroeiVormen.gazon(420, 0.009, 9), pal, Color(0.125, 0.172, 0.042))
	for naam: String in OnderGroei.KRUIDEN:
		var t := los(load(BosDichtbij.MODELLEN + naam + ".webp"))
		t.get_image().save_png(UIT + "groei_" + naam + ".png")
		_plant(naam, load(BosDichtbij.MODELLEN + naam + ".res"), beeldmat("plant", t, 0.8), Color.WHITE)

## Eén plant van 1 m hoog. Kleuren van de punten gaan via het palet, de hoogte in de plant (0 tot 1) staat in de tweede uv.
func _plant(naam: String, me: Mesh, stof: StandardMaterial3D, tint: Color) -> void:
	var b := Bak.new()
	for s in me.get_surface_count():
		var a := me.surface_get_arrays(s)
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var K = a[Mesh.ARRAY_COLOR]
		var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var hoog := PackedVector2Array(); hoog.resize(V.size())
		var leeg := PackedFloat32Array(); leeg.resize(V.size() * 2)
		var kleur := PackedVector2Array(); kleur.resize(V.size())
		for i in V.size():
			if K != null and K.size() > 0:
				hoog[i] = Vector2(U[i].y if U.size() > 0 else 0.0, 0.0)
				var e := i - i % 3      # een driehoek heeft een kleur: tussen twee plekken op het palet liggen andere kleuren
				var k: Color = (K[e] + K[e + 1] + K[e + 2]) / 3.0 * tint
				kleur[i] = palet_uv(Color(minf(k.r, 1.0), minf(k.g, 1.0), minf(k.b, 1.0)).linear_to_srgb())
			else:
				kleur[i] = U[i]
				hoog[i] = Vector2(a[Mesh.ARRAY_TEX_UV2][i].x, 0.0)
		if b.deint.has(stof):
			b.deint[stof][0].append_array(hoog)
			b.deint[stof][1].append_array(leeg)
		else: b.deint[stof] = [hoog, leeg]
		erbij(b, stof, a, Transform3D.IDENTITY, kleur)
	bewaar(b, "groei_" + naam)
