class_name RouteSluizen
extends Node3D
## De sluisdeuren (Vaarroute.deur_open) met een lampje bij elke opening: groen is varen, rood is wachten. En de drijflijnen
## waar het bevaarbare stuk van een zijwater ophoudt.

const DEUR_ONDER := -1.8
const DEUR_BOVEN := 0.95
const ZIET := 500.0           # m, verder weg hoeven de deuren niet te draaien

var _env: EnvState
var _deuren: Array = []       # [sluis, kant, [Node3D, Node3D], lamp-materiaal]


func bouw(env: EnvState) -> void:
	name = "RouteSluizen"
	_env = env
	var hout := _mat(Color(0.20, 0.15, 0.10), 0.8)
	var wit := _mat(Color(0.88, 0.88, 0.84), 0.6)
	var beton := _mat(Color(0.56, 0.55, 0.52), 0.9)
	var paal := _mat(Color(0.25, 0.27, 0.28), 0.5)
	for s: Dictionary in Vaarroute.sluizen:
		var half: float = s["half"]
		if int(s["nr"]) > 0:      # het Kralingseverlaat heeft zijn muren al (Sluis)
			var lang := (s["a"] as Vector2).distance_to(s["b"]) + 8.0
			for zij: float in [-1.0, 1.0]:
				var m: Vector2 = ((s["a"] as Vector2) + s["b"]) * 0.5 + s["q"] * zij * (half + 0.3)
				_blok(self, Vector3(m.x, -0.6, m.y), -(s["r"] as Vector2).angle(), Vector3(lang, 3.4, 0.6), beton)
		for kant in 2:
			var bladen := []
			for blad: Array in Vaarroute.deurbladen(s, kant, 0.0):
				var l: float = (blad[0] as Vector2).distance_to(blad[1])
				var n := Node3D.new()
				n.position = Vector3(blad[0].x, 0.0, blad[0].y)
				add_child(n)
				_blok(n, Vector3(l * 0.5, (DEUR_BOVEN + DEUR_ONDER) * 0.5, 0.0), 0.0, Vector3(l, DEUR_BOVEN - DEUR_ONDER, 0.24), hout)
				_blok(n, Vector3(l * 0.5, DEUR_BOVEN + 0.95, 0.0), 0.0, Vector3(l, 0.07, 0.07), wit)
				for x: float in [0.1, l * 0.5, l - 0.1]:
					_blok(n, Vector3(x, DEUR_BOVEN + 0.47, 0.0), 0.0, Vector3(0.06, 0.95, 0.06), wit)
				bladen.append(n)
			var lamp := StandardMaterial3D.new()
			lamp.emission_enabled = true
			lamp.emission_energy_multiplier = 3.0
			var uit: Vector2 = -s["r"] if kant == 0 else s["r"]
			for zij: float in [-1.0, 1.0]:      # van buiten en van binnen de kolk te zien
				var p: Vector2 = (s["a"] if kant == 0 else s["b"]) + uit * 1.2 + s["q"] * zij * (half + 0.55)
				_blok(self, Vector3(p.x, 2.0, p.y), 0.0, Vector3(0.1, 2.4, 0.1), paal)
				var bol := MeshInstance3D.new()
				var bm := SphereMesh.new()
				bm.radius = 0.16
				bm.height = 0.32
				bm.radial_segments = 12
				bm.rings = 6
				bol.mesh = bm
				bol.material_override = lamp
				bol.position = Vector3(p.x, 3.3, p.y)
				add_child(bol)
			_deuren.append([s, kant, bladen, lamp])
	var geel := _mat(Color(0.95, 0.72, 0.10), 0.5)
	for l: Array in Vaarroute.route["balken"]:
		var a := Vaarroute._v(l[0])
		var b := Vaarroute._v(l[1])
		_blok(self, Vector3((a.x + b.x) * 0.5, 0.05, (a.y + b.y) * 0.5), -(b - a).angle(), Vector3(a.distance_to(b), 0.3, 0.3), geel)
	_zet(0.0)


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.global_position.x < -300.0:
		_zet(_env.sim_time, Vector2(cam.global_position.x, cam.global_position.z))


func _zet(t: float, oog := Vector2.INF) -> void:
	for d: Array in _deuren:
		var s: Dictionary = d[0]
		if oog != Vector2.INF and (s["a"] as Vector2).distance_to(oog) > ZIET:
			continue
		var open := Vaarroute.deur_open(s, d[1], t)
		var bladen := Vaarroute.deurbladen(s, d[1], open)
		for i in 2:
			(d[2][i] as Node3D).rotation.y = -((bladen[i][1] as Vector2) - bladen[i][0]).angle()
		var kleur := Color(0.05, 0.9, 0.25) if open >= 1.0 else Color(0.95, 0.06, 0.03)
		(d[3] as StandardMaterial3D).albedo_color = kleur
		(d[3] as StandardMaterial3D).emission = kleur


static func _mat(c: Color, ruw: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = ruw
	return m


static func _blok(ouder: Node3D, plek: Vector3, draai: float, maat: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = maat
	mi.mesh = bm
	mi.material_override = m
	mi.position = plek
	mi.rotation.y = draai
	ouder.add_child(mi)
