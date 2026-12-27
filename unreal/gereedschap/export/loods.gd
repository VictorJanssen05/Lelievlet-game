extends "haven.gd"
# Wat er bij de helling en in de botenloods beweegt: de botenkar met zijn wielen, de schuifdeuren, de bokken en de nummers op de vloer.
# Elk model staat in zijn eigen assen; waar het staat rekent zeilkern/spel/helling_beeld.cpp uit.

func loods(pal) -> void:
	var bouw = v._shore.site_builder
	if bouw == null or bouw.get("kar") == null:      # de haven is in deze ronde niet gemaakt
		await v._shore._build_marina()
		bouw = v._shore.site_builder
	var kar: Node3D = bouw.kar
	var wielen: Array = kar._wielen
	_los(kar, "loods_kar", pal, wielen)
	_los(wielen[0], "loods_wiel", pal)
	var l = bouw.loods
	_los(l._deuren[0], "loods_deur_l", pal)
	_los(l._deuren[1], "loods_deur_r", pal)
	l._bokken[0].visible = true
	_los(l._bokken[0], "loods_bok", pal)
	for i in l._merken.size():
		for geel in [false, true]: _nummer(l._merken[i], "loods_plek_%d%s" % [i + 1, "_doel" if geel else ""], geel)

func _los(g: Node3D, naam: String, pal, niet := []) -> void:
	var b := Bak.new()
	var blad := Bak.new()
	var lijst: Array = g.find_children("*", "GeometryInstance3D", true, false)
	for n: GeometryInstance3D in lijst:
		if niet.any(func(q): return q.is_ancestor_of(n)): continue
		var mm: MultiMesh = n.multimesh if n is MultiMeshInstance3D else null
		haven_deel(b, blad, n, mm, g.global_transform.affine_inverse(), pal)
	bewaar(b, naam)

## Label3D bestaat niet in een glb: dezelfde letters als vlakke vormen, 1 mm dik, plat op de vloer.
func _nummer(merk: Label3D, naam: String, geel: bool) -> void:
	var t := TextMesh.new()
	t.text = merk.text
	t.font_size = merk.font_size
	t.pixel_size = merk.pixel_size
	t.depth = 0.0
	var a := t.surface_get_arrays(0)
	var b := Bak.new()
	erbij(b, vlak("vloerverf", Color(1.0, 0.8, 0.1) if geel else Color(0.75, 0.74, 0.70), 0.9), a, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), a[Mesh.ARRAY_TEX_UV])
	bewaar(b, naam)
