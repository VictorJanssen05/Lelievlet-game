extends SceneTree
## Beelden zonder speler. godot --path . --script tools/golfproef/proefvaart.gd -- uit=/map [foto=naam,...] [film=seconden]
## Losse foto's: elk [naam, windkracht, water, nieuwe golven, zog, km/u, stuur, camera, seconden varen, zijwaarts kijken (graden)]

const FOTOS := [
	["nieuw-20", 4, 0, true, 0, 20.0, 0.0, 0, 9.0, 25.0],
	["spel-20", 4, 0, false, 1, 20.0, 0.0, 0, 9.0, 25.0],
	["nieuw-10", 3, 0, true, 0, 10.0, 0.0, 0, 14.0, 25.0],
	["spel-10", 3, 0, false, 1, 10.0, 0.0, 0, 14.0, 25.0],
	["boven-nieuw", 2, 0, true, 0, 14.0, 0.0, 1, 12.0, 0.0],
	["boven-spel", 2, 0, false, 1, 14.0, 0.0, 1, 12.0, 0.0],
	["bocht-nieuw", 2, 0, true, 0, 18.0, 0.28, 1, 13.0, 0.0],
	["wind-nieuw", 6, 0, true, 0, 15.0, 0.0, 0, 9.0, 60.0],
	["wind-spel", 6, 0, false, 1, 15.0, 0.0, 0, 9.0, 60.0],
	["ijsselmeer", 6, 1, true, 0, 18.0, 0.0, 0, 9.0, 60.0],
]
var w: Node
var arg := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			arg[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	_ga.call_deferred()


func _ga() -> void:
	w = load("res://tools/golfproef/golfproef.tscn").instantiate()
	w.bediening = func() -> Array: return [0.0, 0.0, 0.4]
	root.add_child(w)
	w.hulp.visible = false
	if arg.has("film"):
		await _film(float(arg["film"]))
	else:
		var welke: PackedStringArray = str(arg.get("foto", "")).split(",", false)
		for f: Array in FOTOS:
			if welke.is_empty() or f[0] in welke:
				await _foto(f)
	quit()


func _koers(km: float, stuur: float) -> void:
	w.bediening = func() -> Array:
		var doel := km / 3.6
		return [clampf(0.35 + (doel - w.rib.speed) * 0.35, 0.0, 1.0), stuur - clampf(w.rib.omega.y * -0.4, -0.3, 0.3) * float(stuur == 0.0), 0.3]


func _foto(f: Array) -> void:
	w.bft = f[1]; w.waar = f[2]; w.env.nieuw = f[3]; w.zog = f[4]; w.cam_mode = f[7]
	w.env.sim_time = 40.0
	w.zet_golven()
	w.rib.reset_state(0.0, 0.0, deg_to_rad(20.0), 0.05)
	w._cam = w.rib.pos + Vector3.UP * 0.9
	w.cam_dist = 7.0
	_koers(f[5], f[6] * 0.0)
	Engine.max_fps = 0
	# varen zonder te tekenen; het spoor heeft wel elke stap nodig
	RenderingServer.render_loop_enabled = false
	for i in int(f[8] * 30.0):
		if i == int(f[8] * 10.0):
			_koers(f[5], f[6])
		w.vooruit(1.0 / 30.0)
	RenderingServer.render_loop_enabled = true
	w.cam_yaw = w._yaw() + PI + deg_to_rad(f[9])
	w._stil = -100.0
	for i in 5:
		w.vooruit(1.0 / 30.0)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [arg["uit"], f[0]])
	print("%s: %.0f km/u" % [f[0], w.rib.speed * 3.6])


const FILM := {      # windkracht, water, nieuwe golven, zog, km/u, camera, kijkhoek van opzij (graden), afstand
	"1": [4, 0, true, 0, 20.0, 0, 28.0, 7.5],
	"2": [2, 0, true, 0, 15.0, 1, 0.0, 6.0],
	"3": [6, 1, true, 0, 18.0, 0, 55.0, 8.0],
	"bocht": [3, 0, true, 0, 20.0, 0, 28.0, 8.5],
	"1spel": [4, 0, false, 1, 20.0, 0, 28.0, 7.5],
}


## deel= welk stuk film, 30 beelden per seconde in uit=
func _film(duur: float) -> void:
	var f: Array = FILM[arg["deel"]]
	await _foto(["los", f[0], f[1], f[2], f[3], f[4], 0.0, f[5], 9.0, f[6]])
	w.cam_dist = f[7]
	for i in int(duur * 30.0):
		var t := i / 30.0
		_koers(f[4], 0.0 if t < 2.5 else 0.30 if t < 5.0 else -0.22 if t < 6.0 else 0.0)
		w._stil = -100.0
		w.cam_yaw = lerp_angle(w.cam_yaw, w._yaw() + PI + deg_to_rad(f[6]), 0.05)
		w.vooruit(1.0 / 30.0)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [arg["uit"], i], 0.93)
