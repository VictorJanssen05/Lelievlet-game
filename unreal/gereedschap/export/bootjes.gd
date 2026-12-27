extends "onderdeel.gd"
# De Bootjes van de zeilschool in Harderhaven: witte zeilen, en de namen op de boeg. Verder zijn het dezelfde vletten; de kleuren
# van de romp doet het spel (VletVloot.cpp). Het nummer in het zeil komt uit zeilnummer.py.

func bootjes(pal) -> void:
	var grp: Node3D = v.boat.group
	for i in Vloot.ZEILSCHOOL.size():
		NaamPlaat.zet(grp, Vloot.ZEILSCHOOL[i]["naam"])
		var b := Bak.new()
		erin(b, grp.get_node("vhull_naam"), grp.global_transform.affine_inverse(), pal)
		bewaar(b, "bootje_naam_%d" % i)
	for k in ["main", "jib"]:
		for kant in ["front", "back"]:
			var t := los(v.boat.parts[k][kant].material_override.get_shader_parameter("u_albedo"))
			t.get_image().save_png(UIT + "bootje_zeil_%s_%s.png" % [{"main": "groot", "jib": "fok"}[k], {"front": "bb", "back": "sb"}[kant]])
