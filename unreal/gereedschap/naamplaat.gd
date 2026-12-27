extends SceneTree
## Haalt uit Godot wat er nodig is om elke naam op de boeg van een lelievlet te zetten: de boeiplaat en de letters. Gelezen door
## zeilkern/eigen/naam_plaat.cpp. Met proef=<map> komen daar ook een paar namen zoals Godot ze maakt, en wat hij van namen vindt, voor spel/test_eigen.cpp.
## Run: godot --headless --path . --script res://unreal/gereedschap/naamplaat.gd -- [proef=/tmp/zeilkern]

const Test := preload("res://tests/test_naamfilter.gd")
const UIT := "res://unreal/LelievletUnreal/Bron/naamplaat.bin"
const PROEF := ["Zilvermeeuw", "Ab", "De Vliegende Hollander", "Jörn-Åke 't Veld"]
const ACHTER := 0.8      # m voor het midden van de boot
const LOS := " '-."

var _uit := StreamPeerBuffer.new()

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var boot: Dictionary = BootType.bouwer(BootType.VLET, Vector3(0, -1, 0)).build_lelievlet({"fsi": true, "crew": false})
	var grp: Node3D = boot["group"]
	root.add_child(grp)
	await process_frame
	var hull: MeshInstance3D = grp.get_node("vhull")
	var pl := NaamPlaat._lees_plaat(grp, hull.get_meta("gaaf", hull.mesh))
	for rij: Array in pl["x"]:
		for i in 3: _uit.put_float(rij[i])
	var voor := []      # verder naar achteren komt geen naam
	for i in range(0, pl["punten"].size(), 3):
		if maxf(pl["punten"][i].x, maxf(pl["punten"][i + 1].x, pl["punten"][i + 2].x)) > ACHTER: voor.append_array([i, i + 1, i + 2])
	_uit.put_32(voor.size())
	for i: int in voor:
		for w: Vector3 in [pl["punten"][i], pl["normalen"][i]]:
			for k in 3: _uit.put_float(w[k])
	_letters()
	var f := FileAccess.open(UIT, FileAccess.WRITE)
	f.store_buffer(_uit.data_array)
	f.close()
	print("naamplaat: %d driehoeken, %d bytes" % [voor.size() / 3, _uit.data_array.size()])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("proef="): _proef(grp, a.trim_prefix("proef="))
	quit()

func _lettertype() -> FontVariation:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.55
	return f

## Hoe ver de pen doorschuift na de eerste letter van t. Godot rondt af op hele beeldpunten en schuift de rest door; honderd keer zo
## groot blijft er genoeg over om dat na te doen.
func _verder(t: String, f: FontVariation) -> float:
	var ts := TextServerManager.get_primary_interface()
	var kap := ts.create_shaped_text()
	ts.shaped_text_add_string(kap, t, f.get_rids(), NaamPlaat.PX * 10 / 7 * 100)
	ts.shaped_text_shape(kap)
	var uit: float = ts.shaped_text_get_glyphs(kap)[0]["advance"]
	ts.free_rid(kap)
	return uit / 100.0

## Zoals NaamPlaat._plaatje een letter neerzet: hoe ver hij van de pen af staat, en hoe ver de pen daarna doorschuift.
func _letters() -> void:
	var codes := []
	for u in range(48, 58) + range(65, 91) + range(97, 123) + range(0xC0, 0x180): if u != 0xD7 and u != 0xF7: codes.append(u)
	for c in LOS: codes.append(c.unicode_at(0))
	var ts := TextServerManager.get_primary_interface()
	var f := _lettertype()
	var maat := NaamPlaat.PX * 10 / 7
	var los := {}
	_uit.put_32(codes.size())
	for u: int in codes:
		var kap := ts.create_shaped_text()
		ts.shaped_text_add_string(kap, String.chr(u), f.get_rids(), maat)
		ts.shaped_text_shape(kap)
		var g: Dictionary = ts.shaped_text_get_glyphs(kap)[0]
		var fr: RID = g["font_rid"]
		var sz := Vector2i(maat, 0)
		var beeld := Image.create_empty(1, 1, false, Image.FORMAT_L8)
		var r := Rect2i()
		if fr.is_valid():
			ts.font_render_glyph(fr, sz, g["index"])
			var tx := ts.font_get_glyph_texture_idx(fr, sz, g["index"])
			if tx >= 0:
				beeld = ts.font_get_texture_image(fr, sz, tx)
				r = Rect2i(ts.font_get_glyph_uv_rect(fr, sz, g["index"]))
		var op: Vector2 = (ts.font_get_glyph_offset(fr, sz, g["index"]) if fr.is_valid() else Vector2.ZERO) + (g["offset"] as Vector2)
		los[u] = _verder(String.chr(u), f)
		_uit.put_32(u)
		_uit.put_16(r.size.x)
		_uit.put_16(r.size.y)
		for w: float in [op.x, op.y, los[u]]: _uit.put_float(w)
		for y in r.size.y:
			for x in r.size.x: _uit.put_u8(roundi(beeld.get_pixel(r.position.x + x, r.position.y + y).a * 255.0))
		ts.free_rid(kap)
	# paren die dichter op elkaar staan, zoals Av; alleen gewone letters
	var paren := []
	var gewoon := codes.filter(func(u: int) -> bool: return u < 128)
	for a: int in gewoon:
		for b: int in gewoon:
			var scheelt: float = _verder(String.chr(a) + String.chr(b), f) - float(los[a])
			if absf(scheelt) > 0.02: paren.append([a, b, scheelt])
	_uit.put_32(paren.size())
	for p: Array in paren:
		_uit.put_16(p[0])
		_uit.put_16(p[1])
		_uit.put_float(p[2])

func _proef(grp: Node3D, map: String) -> void:
	var uit := StreamPeerBuffer.new()
	uit.put_32(PROEF.size())
	for t: String in PROEF:
		NaamPlaat.zet(grp, t)
		var b := NaamPlaat.letters(t).get_image()
		b.clear_mipmaps()
		b.convert(Image.FORMAT_L8)
		uit.put_32(b.get_width())
		uit.put_32(b.get_height())
		uit.put_data(b.get_data())
		var a: Array = (grp.get_node("vhull_naam") as MeshInstance3D).mesh.surface_get_arrays(0)
		uit.put_32(a[Mesh.ARRAY_VERTEX].size())
		for i in a[Mesh.ARRAY_VERTEX].size():
			for w in [a[Mesh.ARRAY_VERTEX][i], a[Mesh.ARRAY_NORMAL][i]]:
				for k in 3: uit.put_float(w[k])
			for k in 2: uit.put_float(a[Mesh.ARRAY_TEX_UV][i][k])
	var f := FileAccess.open(map + "/naamplaat_godot.bin", FileAccess.WRITE)
	f.store_buffer(uit.data_array)
	# wat Godot van bootnamen en zeilnummers vindt
	var namen: Array = Test.GEWOON + Test.SPELERS + Test.LEK + Test.GETIK
	for n: String in namen.slice(0, 400): namen.append_array([" %s  2 " % n, n + ".", n + "_x", n.repeat(3), n + "!", n.replace("e", "’")])
	f = FileAccess.open(map + "/bootnamen_godot.txt", FileAccess.WRITE)
	for n: String in namen + ["", " ", "7", "007", "1234", "12345", "1a", "-1", "."]:
		f.store_line("%s\t%s\t%s\t%d" % [n, NaamFilter.net(n), NaamFilter.oordeel(n), int(NaamFilter.nummer_mag(n))])
	# hoe Joe geverfd wordt met drie keer andere kleuren
	f = FileAccess.open(map + "/zeiler_godot.txt", FileAccess.WRITE)
	for k: Array in [[1, 1, 0, 6], [4, 3, 7, 2], [0, 5, 9, 3]]:
		var s := Sailor.new({"skin": k[0], "hairCol": k[1], "jacket": k[2], "pants": k[3]})
		root.add_child(s)
		var regel := "%d %d %d %d" % k
		for mi: MeshInstance3D in s.mens._delen:
			if String(mi.name).begins_with("Laag"): continue
			for i in mi.mesh.get_surface_count():
				var c: Color = mi.get_active_material(i).albedo_color.srgb_to_linear()
				regel += " %f %f %f" % [c.r, c.g, c.b]
		f.store_line(regel)
