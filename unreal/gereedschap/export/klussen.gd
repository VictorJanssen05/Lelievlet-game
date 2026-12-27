extends "haven.gd"
# Klussen in de botenloods: de verfhoek, de spullen die er liggen, je handen in first person, en de giek en de riem waar je aan klust.
# Elk model staat in zijn eigen assen; waar het staat rekent zeilkern/spel/klus_*.cpp uit.

func klussen(pal) -> void:
	var tm = v._shore.site_builder.tm
	var bak := Node3D.new()
	v.add_child(bak)
	var hoek := Verfhoek.new()
	bak.add_child(hoek)
	hoek.bouw(tm)
	_bewaar_los(hoek, "loods_verfhoek", pal, hoek.spullen.values())
	for id: String in KlusSpullen.LIJST: _bewaar_los(hoek.spullen[id], "loods_spul_" + id, pal)
	var hout := LoodsHout.new()
	bak.add_child(hout)
	hout.bouw(tm)
	for i in hout.stukken.size(): _bewaar_los(hout.stukken[i], "loods_" + LoodsHout.NAMEN[i], pal)

	var handen := KlusHanden.new()
	bak.add_child(handen)
	_bewaar_los(handen.rechts, "loods_hand_r", pal, [handen._in_r])
	_bewaar_los(handen.links, "loods_hand_l", pal, [handen._in_l])
	_bewaar_los(handen._arm_r, "loods_hand_arm", pal)
	# wat je rechts vasthebt; de sop en het water zijn allebei een spons
	for id: String in KlusSpullen.LIJST:
		if id == "ammonia": continue
		_leeg(handen)
		handen.neem(id)
		if handen._vlam != null:      # de vlam apart, die is er alleen als je werkt
			handen._vlam.visible = true
			_vlam(handen._vlam)
			handen._vlam.visible = false
		_bewaar_los(handen._in_r, "loods_hand_" + ("spons" if id == "water" else id), pal, [handen._vlam] if handen._vlam != null else [])
	_leeg(handen)
	handen.neem("ammonia")
	var emmer: Node3D = handen._in_l.get_child(0)
	for c in emmer.get_children():      # alleen het schuim: de emmer zelf is loods_spul_water
		if not (c is MeshInstance3D and c.mesh is SphereMesh): c.visible = false
	_bewaar_los(emmer, "loods_hand_schuim", pal)
	_werkers(bak, pal)
	bak.queue_free()

## Schuurblokken en kwasten in de hand van scouts en andere spelers (LoodsKlussers._geef); de rest is loods_hand_*.
func _werkers(bak: Node3D, pal) -> void:
	var k := LoodsKlussers.new()
	for id: String in ["p80", "p120", "p150", "p240", "rood", "geel", "beige", "lak", "grond"]:
		var hand := Node3D.new()
		bak.add_child(hand)
		k._geef({"id": "", "hand": hand}, id)
		_bewaar_los(hand, "loods_werk_" + id, pal)
	k.free()

func _leeg(handen: KlusHanden) -> void:
	handen.neem("")
	for g: Node3D in [handen._in_r, handen._in_l]:
		for c in g.get_children():      # neem() ruimt pas aan het eind van het beeld op
			g.remove_child(c)
			c.free()

func _bewaar_los(g: Node3D, naam: String, pal, niet := []) -> void:
	var b := Bak.new()
	var naar := g.global_transform.affine_inverse()
	var lijst: Array = g.find_children("*", "GeometryInstance3D", true, false)
	if g is GeometryInstance3D: lijst.append(g)
	for n: GeometryInstance3D in lijst:
		if not n.is_visible_in_tree() or niet.any(func(q): return q == n or q.is_ancestor_of(n)): continue
		if n is Label3D: _letters(b, n, naar)
		elif n is MeshInstance3D: haven_deel(b, b, n, null, naar, pal)
	bewaar(b, naam)

## Label3D bestaat niet in een glb: dezelfde letters als vlakke vormen.
func _letters(b: Bak, l: Label3D, naar: Transform3D) -> void:
	var t := TextMesh.new()
	t.text = l.text
	t.font_size = l.font_size
	t.pixel_size = l.pixel_size
	t.depth = 0.0
	var a := t.surface_get_arrays(0)
	erbij(b, vlak("letters", l.modulate, 0.8), a, naar * l.global_transform, a[Mesh.ARRAY_TEX_UV])

## Doorschijnend en zelf lichtgevend: in Unreal hoort hier een eigen materiaal op (slots vlam_buiten en vlam_kern).
func _vlam(g: Node3D) -> void:
	var b := Bak.new()
	var naar := g.global_transform.affine_inverse()
	for i in g.get_child_count():
		var mi: MeshInstance3D = g.get_child(i)
		var kl: Color = mi.material_override.albedo_color
		var m := StandardMaterial3D.new()
		m.resource_name = ["vlam_buiten", "vlam_kern"][i]
		m.albedo_color = kl
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.emission_enabled = true
		m.emission = Color(kl.r, kl.g, kl.b)
		var a: Array = mi.mesh.surface_get_arrays(0)
		erbij(b, m, a, naar * mi.global_transform, a[Mesh.ARRAY_TEX_UV])
	bewaar(b, "loods_hand_vlam")
