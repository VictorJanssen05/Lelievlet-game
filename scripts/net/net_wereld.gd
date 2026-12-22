class_name NetWereld
extends RefCounted
## De wereld zoals de server hem uitrekent (WP-8.1): wind, klok en alle boten, zonder beeld of geluid.
## Elke boot is een gewone BoatPhysics; de boten worden over de processorkernen verdeeld.

const WINDKRACHT: Array[float] = [2.5, 4.5, 6.2, 8.6, 11.2]   # zelfde standen als main.gd WIND_LEVELS
const RACE_WINDSTAND := 3   # races: altijd windkracht 5 (8,6 m/s), overal gelijk
const STIL_NA := 180        # stappen zonder bediening: schoten los

var env := EnvState.new()
var lake := LakeData.new()
var model := ModelData.new()
var vast: Array = []        # kade, steigers en afgemeerde boten
var tik := 0
var windstand := 2
## id -> {phys, invoer: {tik: bytes}, laatste: Dictionary, laatste_tik, plek, resets, marge, stil}
var boten := {}
var _wind_straks := {}


func _init() -> void:
	lake.load_from_file("res://data/plas.json")
	model.load_from_file("res://data/lelievlet.json")
	env.amp_scale_cb = Callable(lake, "amp_scale")
	env.shelter_cb = Callable(lake, "shelter_at")
	env.fetch_cb = Callable(lake, "fetch_at")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	vast = MaasgroepSite.new(lake).obstacles()
	zet_wind(env, lake, windstand, env.wind_base_from)


## Wind instellen. Server en spelers doen dit op precies dezelfde stap, dan zijn golven en vlagen gelijk.
static func zet_wind(e: EnvState, l: LakeData, stand: int, van: float) -> void:
	e.wind_speed = WINDKRACHT[clampi(stand, 0, WINDKRACHT.size() - 1)]
	e.wind_base_from = fposmod(van, TAU)
	e.wind_from = e.wind_base_from
	e.rebuild_waves()
	l.rebuild_fetch(e.wind_base_from)


## De klok en de langzame winddraaiing horen bij de stap, niet bij de computer.
static func zet_klok(e: EnvState, t: int) -> void:
	e.sim_time = t * NetProtocol.TIK
	# Vaste wind (races): geen langzame winddraaiing, geen vlagen, geen luwte (gust_enabled uit).
	e.wind_from = e.wind_base_from if not e.gust_enabled else e.wind_base_from + 0.07 * sin(e.sim_time / 47.0) + 0.04 * sin(e.sim_time / 13.7 + 1.0)


## Wind veranderen op een stap in de toekomst, zodat iedereen het op tijd weet.
func plan_wind(stand: int, van: float) -> Dictionary:
	_wind_straks = {"tik": tik + 60, "stand": clampi(stand, 0, WINDKRACHT.size() - 1), "van": fposmod(van, TAU)}
	return _wind_straks


## De wind zoals die nu geldt (of al gepland staat), voor wie er net bij komt.
func wind() -> Dictionary:
	return _wind_straks if not _wind_straks.is_empty() else {"tik": 0, "stand": windstand, "van": env.wind_base_from}


## Een server die dagen aanstaat moet de klok af en toe op nul zetten: golven en vlagen in beeld worden
## schokkerig bij heel grote tijden. Alleen doen als er niemand vaart.
func klok_terug() -> void:
	if not _wind_straks.is_empty():
		windstand = _wind_straks["stand"]
		zet_wind(env, lake, windstand, _wind_straks["van"])
		_wind_straks = {}
	tik = 0


func nieuwe_boot(id: int) -> void:
	var p := BoatPhysics.new()
	p.load_config("res://data/vlet_physics.json")
	p.init_geometry(model)
	p.static_obstacles = vast
	var bezet := boten.values().map(func(b: Dictionary) -> int: return b["plek"])
	var plek := 0
	while plek in bezet:
		plek += 1
	boten[id] = {"phys": p, "invoer": {}, "laatste": NetProtocol.lees_invoer(NetProtocol.pak_invoer({})),
		"laatste_tik": -1, "plek": plek, "resets": 0, "marge": 0, "stil": 0}
	reset(id)


func weg(id: int) -> void:
	boten.erase(id)


## Startplek nummer n: naast elkaar op halve wind, vrij van de wal, en 8 m uit elkaar.
func startplek(n: int) -> Dictionary:
	var st := lake.start_point
	var uit := Vector2(-float(st["gx"]), -float(st["gz"]))
	var hoek := atan2(uit.x, -uit.y)
	var w := env.wind_base_from
	var koers := w + PI * 0.5
	if absf(sin((w - PI * 0.5 - hoek) * 0.5)) < absf(sin((w + PI * 0.5 - hoek) * 0.5)):
		koers = w - PI * 0.5
	var langs := Vector2(-uit.y, uit.x)
	var basis := Vector2(float(st["x"]), float(st["z"]))
	var gezien := 0
	for rij in 12:
		for k in [0, 1, -1, 2, -2]:
			var p: Vector2 = basis + langs * (k * 8.0) + uit * (rij * 8.0)
			if lake.land_sdf(p.x, p.y) > -8.0:
				continue
			if gezien == n:
				return {"x": p.x, "z": p.y, "koers": koers}
			gezien += 1
	return {"x": basis.x, "z": basis.y, "koers": koers}


func reset(id: int) -> void:
	var b: Dictionary = boten[id]
	# een plek waar nu niemand ligt; de eigen plek eerst
	var keus := startplek(b["plek"])
	for n in range(NetProtocol.MAX_SPELERS * 2):
		var s := startplek((int(b["plek"]) + n) % (NetProtocol.MAX_SPELERS * 2))
		var vrij := true
		for ander: int in boten:
			var q: Vector3 = boten[ander]["phys"].pos
			if ander != id and Vector2(q.x - s["x"], q.z - s["z"]).length() < 6.0:
				vrij = false
		if vrij:
			keus = s
			break
	b["phys"].reset_state(keus["x"], keus["z"], keus["koers"])
	b["resets"] = (int(b["resets"]) + 1) & 0xFF


func invoer(id: int, t: int, data: PackedByteArray) -> void:
	var b: Dictionary = boten.get(id, {})
	if b.is_empty() or t <= int(b["laatste_tik"]) or t > tik + 120:
		return
	if t <= tik:   # te laat voor zijn eigen stap, maar nog steeds het nieuwste wat we weten
		b["laatste"] = NetProtocol.lees_invoer(data)
		b["laatste_tik"] = t
		b["stil"] = 0
	else:
		b["invoer"][t] = data


## De andere boten als windverstoorders (vuile wind, lijboeg) voor de zeilen.
static func vloot(standen: Array, behalve: int) -> Array:
	var uit := []
	for s: Array in standen:   # [id, positie, vooruit]
		if s[0] == behalve:
			continue
		uit.append({"x": s[1].x, "z": s[1].z, "yaw": atan2(-float(s[2].z), float(s[2].x))})
	return uit


## De andere boten als bewegende stootranden, zodat je niet door elkaar heen vaart.
static func stootranden(standen: Array, behalve: int) -> Array:
	var uit := []
	for s: Array in standen:   # [id, positie, vooruit, snelheid (wereld)]
		if s[0] == behalve:
			continue
		var m := Vector2(s[1].x, s[1].z)
		var f := Vector2(s[2].x, s[2].z) * BoatPhysics.HULL_HALF_LEN
		# Een boot vaart: contactdemping en wrijving horen bij de snelheid T.O.V. die boot, niet t.o.v. het water.
		var v: Vector3 = s[3] if s.size() > 3 else Vector3.ZERO
		uit.append({"a": m - f, "b": m + f, "r": BoatPhysics.HULL_HALF_BEAM, "v": Vector2(v.x, v.z)})
	return uit


func stap() -> void:
	tik += 1
	if not _wind_straks.is_empty() and tik >= int(_wind_straks["tik"]):
		windstand = _wind_straks["stand"]
		zet_wind(env, lake, windstand, _wind_straks["van"])
		_wind_straks = {}
	zet_klok(env, tik)
	var werk := []
	var standen := []
	for id: int in boten:
		var p: BoatPhysics = boten[id]["phys"]
		standen.append([id, p.pos, p.get_forward_xz(), p.get_forward_xz() * p.u - p.get_right_xz() * p.v])
	for id: int in boten:
		var b: Dictionary = boten[id]
		var wacht: Dictionary = b["invoer"]
		if wacht.has(tik):
			b["laatste"] = NetProtocol.lees_invoer(wacht[tik])
			b["laatste_tik"] = tik
			b["stil"] = 0
			wacht.erase(tik)
		else:
			b["stil"] += 1
			if int(b["stil"]) == STIL_NA:
				b["laatste"]["sheet"] = 1.0
				b["laatste"]["jib_sheet"] = 1.0
				b["laatste"]["rudder"] = 0.0
		# hoeveel stappen vooruit hebben we bediening? de speler stelt daar zijn klok op bij
		var nieuwste := int(b["laatste_tik"])
		for t: int in wacht.keys():
			if t < tik:
				wacht.erase(t)
			else:
				nieuwste = maxi(nieuwste, t)
		b["marge"] = nieuwste - tik
		b["phys"].obstacles = stootranden(standen, id)
		b["phys"].fleet = vloot(standen, id)
		werk.append(b)
	if werk.size() > 1:
		var g := WorkerThreadPool.add_group_task(func(i: int) -> void: _stap_boot(werk[i]), werk.size(), -1, true)
		WorkerThreadPool.wait_for_group_task_completion(g)
	elif werk.size() == 1:
		_stap_boot(werk[0])
	for id: int in boten:
		var p: BoatPhysics = boten[id]["phys"]
		if p.pos.y < -3.0 or not p.pos.is_finite() or not is_finite(p.yaw):
			reset(id)


func _stap_boot(b: Dictionary) -> void:
	(b["phys"] as BoatPhysics).step(b["laatste"], env, lake, NetProtocol.TIK)


func pak_standen() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(6 + boten.size() * NetProtocol.STAND_BYTES)
	b.encode_u8(0, NetProtocol.STAND)
	b.encode_u32(1, tik)
	b.encode_u8(5, boten.size())
	var o := 6
	for id: int in boten:
		var x: Dictionary = boten[id]
		NetProtocol.pak_stand(b, o, id, x["resets"], x["marge"], NetProtocol.stand_van(x["phys"]))
		o += NetProtocol.STAND_BYTES
	return b
