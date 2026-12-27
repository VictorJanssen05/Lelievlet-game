extends SceneTree
## Tekent de plaatjes van het startmenu (MenuIconen) als png in Bron/menu.
## xvfb-run godot --path . --script res://unreal/gereedschap/menuplaatjes.gd

const NAMEN: Array[String] = ["anker", "wind", "zon", "camera", "hoorn", "verder", "stoppen",
	"beker", "boten", "bocht", "boei", "fok", "gijp", "kompas", "opschieter", "roer", "route", "schoot", "steiger", "stop", "terug", "voorrang", "zeilboot", "zeiler", "zigzag"]
const MAAT := 128


func _initialize() -> void:
	for naam in NAMEN:
		var vak := SubViewport.new()
		vak.size = Vector2i(MAAT, MAAT)
		vak.transparent_bg = true
		vak.msaa_2d = Viewport.MSAA_8X
		vak.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var v := Node2D.new()
		v.draw.connect(func() -> void: MenuIconen.teken(v, naam, Vector2.ONE * MAAT * 0.5, MAAT * 0.42))
		vak.add_child(v)
		root.add_child(vak)
		await process_frame
		await process_frame
		await process_frame
		var beeld := vak.get_texture().get_image()
		beeld.save_png("res://unreal/LelievletUnreal/Bron/menu/%s.png" % naam)
		vak.queue_free()
	print("klaar")
	quit()
