extends LakeData
## Alleen water: overal 600 m van de wal, overal dezelfde golven.

func leeg() -> void:
	sdf_xf = Vector4(-1200.0, -1200.0, 2400.0, 0.0)
	var i := Image.create(4, 4, false, Image.FORMAT_RF)
	i.fill(Color(-600.0, 0, 0))
	sdf_tex = ImageTexture.create_from_image(i)
	zet_golven(Vector2.ZERO)


func zet_golven(g: Vector2) -> void:
	var i := Image.create(4, 4, false, Image.FORMAT_RGBAF)
	i.fill(Color(1.0, 1.0, g.x, g.y))
	if amp_tex == null:
		amp_tex = ImageTexture.create_from_image(i)
	else:
		amp_tex.update(i)


func land_sdf(_x: float, _z: float) -> float:
	return -600.0
