class_name HullInterior
extends RefCounted
## Rendering of the hull's inside, from the physics' own hull volume (scripts/physics/hull_volume.gd):
## - width_tex: half-width of the hull skin per boat-local (x, y). The lake shader discards every water
##   fragment inside the hull, so the lake never shows inside the boat.
## - bilge sheet: shipped water drawn at the free-surface level that the physics solved
##   (vol.level_local_h), world-horizontal, cut to the hull's inside by its shader.

var vol: HullVolume = null
var width_tex: ImageTexture = null
# texture box for the shaders: texel centres sit on the grid points X0 + i*dx, Y0 + j*dy
var box: Vector4 = Vector4(HullVolume.X0 - 0.5 * HullVolume.DXG, HullVolume.Y0 - 0.5 * HullVolume.DYG,
		float(HullVolume.NX) * HullVolume.DXG, float(HullVolume.NY) * HullVolume.DYG)

var bilge_mi: MeshInstance3D = null
var bilge_mat: ShaderMaterial = null


func build(hull_volume: HullVolume) -> bool:
	vol = hull_volume
	if vol == null or not vol.built:
		return false
	var img := Image.create(HullVolume.NX, HullVolume.NY, false, Image.FORMAT_RF)
	for iy in range(HullVolume.NY):
		for ix in range(HullVolume.NX):
			img.set_pixel(ix, iy, Color(vol.width[iy * HullVolume.NX + ix], 0.0, 0.0))
	width_tex = ImageTexture.create_from_image(img)
	return true


## Bilge water mesh: a horizontal sheet that the shader cuts to the hull's inside.
func make_bilge_node() -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(HullVolume.X1 - HullVolume.X0 + 0.4, 2.2)
	bilge_mat = ShaderMaterial.new()
	bilge_mat.shader = load("res://shaders/bilge.gdshader")
	bilge_mat.set_shader_parameter("u_hull_w", width_tex)
	bilge_mat.set_shader_parameter("u_hull_box", box)
	bilge_mi = MeshInstance3D.new()
	bilge_mi.name = "BilgeWater"
	bilge_mi.mesh = pm
	bilge_mi.material_override = bilge_mat
	bilge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bilge_mi.visible = false
	bilge_mi.top_level = true
	return bilge_mi


## Place the bilge sheet for this frame (xf = boat local -> world).
func update_bilge(xf: Transform3D, kg: float) -> void:
	if bilge_mi == null:
		return
	if kg < 0.5 or vol.level_local_h == -INF:
		bilge_mi.visible = false
		return
	var fwd := Vector3(xf.basis.x.x, 0.0, xf.basis.x.z).normalized()
	var side := Vector3(-fwd.z, 0.0, fwd.x)
	var c := xf.origin
	bilge_mi.global_transform = Transform3D(Basis(fwd, Vector3.UP, side), Vector3(c.x, c.y + vol.level_local_h, c.z))
	bilge_mat.set_shader_parameter("u_boat_inv", Projection(xf.affine_inverse()))
	bilge_mi.visible = true
