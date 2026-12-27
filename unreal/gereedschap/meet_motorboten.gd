extends SceneTree
## De maten van de Thor en de open motorboten naar Bron/motorboten.json, en met elk een proefvaart in Godot
## naar unreal/zeilkern/boten/motorboten_meting.json, voor boten/test_motorboten.cpp.
##   godot --headless --path . --script res://unreal/gereedschap/meet_motorboten.gd

const MATEN := "res://unreal/LelievletUnreal/Bron/motorboten.json"
const METING := "res://unreal/zeilkern/boten/motorboten_meting.json"
const VELDEN := ["massa_kg", "lang", "breed", "statisch", "vermogen", "schroef_eta", "kantel_vrij", "staart", "lucht", "c_zuig", "c_wrijf", "c_schuin", "c_grip",
	"c_zij", "poot", "golf_lang", "golf_deel", "stil", "vinnen"]


## Rechte oever bij x = -90.
class Wal extends LakeData:
	func land_sdf(x: float, _z: float) -> float:
		return -x - 90.0
	func land_grad(_x: float, _z: float) -> Vector2:
		return Vector2(-1.0, 0.0)


func _initialize() -> void:
	var maten := {"thor": {"spanten": ThorData.kop()["spanten"]}}
	var meting := {"thor": _vaar(ThorPhysics.new())}
	for soort: String in Bijboot.SOORTEN:
		var b := Bijboot.fysica(soort)
		var m := {"x0": b._x0, "schroef": _drie(b.schroef_plek), "traagheid": _drie(b.inertia_body), "vin": b._vin.map(_drie), "panelen": []}
		for v: String in VELDEN: m[v] = b.get(v)
		for i in b._pts.size(): m["panelen"].append(_drie(b._pts[i]) + _drie(b._paneel_v[i]))
		maten[soort] = m
		meting[soort] = _vaar(b)
	_bewaar(MATEN, maten)
	_bewaar(METING, meting)
	quit()


func _drie(v: Vector3) -> Array: return [v.x, v.y, v.z]


func _bewaar(pad: String, d: Dictionary) -> void:
	var f := FileAccess.open(pad, FileAccess.WRITE)
	f.store_string("{" + ",\n".join(d.keys().map(func(k): return "\"%s\": %s" % [k, JSON.stringify(d[k], "", true, true)])) + "}\n")
	f.close()


## 60 s: gas, bochten, een ruk aan de sleeplijn, achteruit naar de paal, weer vooruit.
func _vaar(b) -> Array:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = 6.0
	env.gust_enabled = false
	env.rebuild_waves()
	b.reset_state(0.0, 0.0, 0.0)
	b.start_engine()
	b.obstacles = [{"a": Vector2(-7.0, -30.0), "b": Vector2(-5.0, -30.0), "r": 0.3}]
	var thor := b is ThorPhysics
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
