extends SceneTree
## De maten van de Thor en de open motorboten naar Bron/motorboten.json, en met elk een proefvaart in Godot
## naar unreal/zeilkern/boten/motorboten_meting.json, voor boten/test_motorboten.cpp.
##   godot --headless --path . --script res://unreal/gereedschap/meet_motorboten.gd

const MATEN := "res://unreal/LelievletUnreal/Bron/motorboten.json"
const METING := "res://unreal/zeilkern/boten/motorboten_meting.json"
const VELDEN := ["massa_kg", "lang", "breed", "statisch", "vermogen", "schroef_eta", "kantel_vrij", "staart", "lucht", "c_zuig", "c_wrijf", "c_schuin", "c_grip",
	"c_zij", "poot", "rem_los", "uitloop", "lang_demp", "klap", "golf_lang", "golf_deel", "stil", "vinnen"]
const Avontuur := preload("meet_avontuur.gd")


## Rechte oever bij x = -90.
class Wal extends LakeData:
	func land_sdf(x: float, _z: float) -> float:
		return -x - 90.0
	func land_grad(_x: float, _z: float) -> Vector2:
		return Vector2(-1.0, 0.0)


func _initialize() -> void:
	var maten := {"thor": {"spanten": ThorData.kop()["spanten"], "sleep": _sleep(Sleep.new()),
		"dek": ThorData.kop()["loop"].merged({"wand_x": ThorBuilder.WAND_X, "kajuit_voor": ThorMode.KAJUIT_VOOR, "deur_z": ThorBuilder.DEUR_Z, "stuurplek": _drie(ThorBuilder.STUURPLEK)})}}
	maten["thor"]["romp"] = _romp("thor", ThorData.kop()["masker"])
	var meting := {"thor": _vaar(ThorPhysics.new()), "sleep_thor": _sleep_vaart(ThorPhysics.new(), Sleep.new()),
		"sleep_baldur": _sleep_vaart(Bijboot.fysica(Bijboot.BALDUR), Bijboot.sleep(Bijboot.BALDUR, false))}
	for soort: String in Bijboot.SOORTEN:
		var b := Bijboot.fysica(soort)
		var m := {"x0": b._x0, "schroef": _drie(b.schroef_plek), "traagheid": _drie(b.inertia_body), "vin": b._vin.map(_drie), "sleep": _sleep(Bijboot.sleep(soort, false)), "panelen": []}
		for v: String in VELDEN: m[v] = b.get(v)
		for i in b._pts.size(): m["panelen"].append(_drie(b._pts[i]) + _drie(b._paneel_v[i]))
		m["romp"] = _romp(soort, Bijboot.kop(soort)["masker"])
		maten[soort] = m
		meting[soort] = _vaar(b)
	maten["avontuur"] = Avontuur.maten()
	meting.merge(Avontuur.proeven(_lucht, Wal.new()))
	_bewaar(MATEN, maten)
	_bewaar(METING, meting)
	quit()


## Wind uit het zuidwesten zonder vlagen, m/s.
func _lucht(wind: float) -> EnvState:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = wind
	env.gust_enabled = false
	env.rebuild_waves()
	return env


func _drie(v: Vector3) -> Array: return [v.x, v.y, v.z]


## De vorm van het gat in het water: de halve breedte van de romp per plek in de lengte en hoogte, als grijs plaatje (plas/water.py).
func _romp(soort: String, m: Dictionary) -> Dictionary:
	const BREED := 1.5      # m bij wit
	var b: Array = m["b"]
	var im := Image.create(b.size(), b[0].size(), false, Image.FORMAT_L8)
	for x in b.size():
		for y in b[x].size(): im.set_pixel(x, y, Color.from_hsv(0.0, 0.0, clampf(b[x][y] / BREED, 0.0, 1.0)))
	im.save_png(MATEN.get_base_dir() + "/" + soort + "_rompbreedte.png")
	return {"x0": m["x0"] - m["dx"] * 0.5, "y0": m["y0"] - m["dy"] * 0.5, "w": m["dx"] * b.size(), "h": m["dy"] * b[0].size(), "breedte": BREED}


func _bewaar(pad: String, d: Dictionary) -> void:
	var f := FileAccess.open(pad, FileAccess.WRITE)
	f.store_string("{" + ",\n".join(d.keys().map(func(k): return "\"%s\": %s" % [k, JSON.stringify(d[k], "", true, true)])) + "}\n")
	f.close()


func _sleep(s: Sleep) -> Dictionary:
	return {"beting": _drie(s.beting), "hek_x": s.hek_x, "ea": s.ea, "slip": s.slip if is_finite(s.slip) else 0.0, "hoogstens": s.hoogstens}


## 40 s met een onbemande vlet erachter: wegtrekken, een bocht, gas los.
func _sleep_vaart(b, sleep: Sleep) -> Array:
	var env := _lucht(4.0)
	b.reset_state(0.0, 0.0, PI / 2 if b is ThorPhysics else 0.0)      # allebei naar het noorden
	b.start_engine()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var v := BoatPhysics.new()
	v.load_config()
	v.init_geometry(model)
	v.reset_state(0.0, 11.0, 0.0)
	v.main_hoist = 0.0
	v.jib_hoist = 0.0
	sleep.haak(0, 6.0)
	var thor := b is ThorPhysics
	var inp := {"rudder": 0.0, "free_helm": true, "sheet": 1.0, "jib_sheet": 1.0, "board": 1.0, "main_hoist": 0.0, "jib_hoist": 0.0, "crew_count": 3, "auto_hike": true}
	var rijen := []
	for i in 40 * 60:
		var t := i / 60.0
		var xf: Transform3D = b.get_transform()
		var f := sleep.stap(xf, {0: v.get_boat_transform()}, 1.0 / 60.0)
		v.trek = [[Sleep.BOEG, f[0][0]]]
		b.trek = [[sleep.beting, f["thor"]]]
		if not thor: b.sleept = true
		b.lever = minf(t / 10.0, 0.5) if t < 30.0 else 0.0
		b.rudder_cmd = 0.5 if t > 15.0 and t < 22.0 else 0.0
		v.step(inp, env, null, 1.0 / 60.0)
		b.step(env, null, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
		if i % 30 == 29: rijen.append([b.pos.x, b.pos.z, v.pos.x, v.pos.z, v.yaw, sleep.links[0]["f"], sleep.links[0]["lang"]])
	return rijen


## 60 s: gas, bochten, een ruk aan de sleeplijn, achteruit naar de paal, weer vooruit.
func _vaar(b) -> Array:
	var env := _lucht(6.0)
	b.reset_state(0.0, 0.0, 0.0)
	b.start_engine()
	b.obstacles = [{"a": Vector2(-7.0, -30.0), "b": Vector2(-5.0, -30.0), "r": 0.3}]
	var thor := b is ThorPhysics
	if not thor: b.klap = 0.0      # doorklappen vergroot elke afronding: dat toetst klapt_door in test_motorboten.cpp apart
	var lake := Wal.new()
	var rijen := []
	for i in 60 * 60:
		var t := i / 60.0
		b.lever = 0.0 if t < 1.0 else 1.0 if t < 32.0 else -1.0 if t < 42.0 else 0.5
		b.rudder_cmd = 1.0 if t > 11.0 and t < 14.0 else -0.6 if t > 17.0 and t < 21.0 else -1.0 if t > 44.0 and t < 50.0 else 0.0
		b.trek = [[Vector3(-1.0, 0.5, 0.0), Vector3(150.0, 40.0, 300.0)]] if t > 24.0 and t < 28.0 else []
		if not thor: b.sleept = t > 24.0 and t < 28.0
		b.step(env, lake, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
		if i % 30 != 29: continue
		if thor: rijen.append([b.pos.x, b.pos.z, b.yaw, b.u, b.v, b.r, b.roll, b.pitch, b.heave, b.rpm, b.thrust, b.impact_count])
		else: rijen.append(_drie(b.pos) + _drie(b.vel) + _drie(b.basis.x) + [b.basis.z.y, b.rpm, b.hang, b.impact_count])
	return rijen
