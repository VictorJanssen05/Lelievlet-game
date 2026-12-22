class_name NetWereld
extends RefCounted
## De wereld zoals de server hem uitrekent (WP-8.1): wind, klok en alle boten, zonder beeld of geluid.
## Elke boot is een gewone BoatPhysics; de boten worden over de processorkernen verdeeld.

const WINDKRACHT: Array[float] = [2.5, 4.5, 6.2, 8.6, 11.2]   # zelfde standen als main.gd WIND_LEVELS
const RACE_WINDSTAND := 3   # races: windkracht 5 (8,6 m/s) als de host niets kiest
const STIL_NA := 180        # stappen zonder bediening: schoten los

var env := EnvState.new()
var lake := LakeData.new()
var model := ModelData.new()
var vast: Array = []        # kade, steigers en afgemeerde boten
var havens: Havens          # de jachthavens ernaast
var tik := 0
var windstand := 2
## id -> {phys, invoer: {tik: bytes}, laatste: Dictionary, laatste_tik, plek, resets, marge, stil}
var boten := {}
var _wind_straks := {}
## RIB's: id -> {phys: RibPhysics, om: s op zijn kop}. Wie in een RIB zit, heeft zolang geen vlet op het water.
var ribs := {}
var _inham := Callable()    # het haventje: smal water dat de kaart als land ziet
## Sleepboot Thor en de sleep erachter (scripts/physics/sleep.gd). Wie hem stuurt, heeft zolang geen vlet op het water.
var met_thor := true        # bij een race ligt hij gewoon afgemeerd
var thor := ThorPhysics.new()
var golven := GolfSporen.new()   # de golven die boten bij elkaar voelen
var sleep := Sleep.new()
var stuurman := 0           # id van wie aan het stuurwiel staat, 0 = niemand
var thor_vast := true       # afgemeerd op zijn ligplaats
var thor_resets := 0
var _thor_thuis := Vector3.ZERO     # x, z, yaw
var _anker := Vector2.ZERO
var _krachten: Array = []   # per sleeplijn: gemiddelde kracht op de voorste boot over de laatste stand


func _init() -> void:
	lake.load_from_file("res://data/plas.json")
	model.load_from_file("res://data/lelievlet.json")
	env.amp_scale_cb = Callable(lake, "amp_scale")
	env.shelter_cb = Callable(lake, "shelter_at")
	env.fetch_cb = Callable(lake, "fetch_at")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	var site := MaasgroepSite.new(lake)
	vast = site.obstacles(true)
	havens = site.havens
	_inham = func(x: float, z: float) -> bool: return site.near_inlet(x, z, 0.4)
	for l: Dictionary in site.berths:
		if l["kind"] == "thor":
			var w := site.to_world(float(l["a"]), float(l["d"]))
			var wd := site.v * (l["dir"] as Vector2).x + site.u * (l["dir"] as Vector2).y
			_thor_thuis = Vector3(w.x, w.y, atan2(-wd.y, wd.x))
	zet_thor_thuis()
	zet_wind(env, lake, windstand, env.wind_base_from)
	GolfSporen.laad()
	thor.golf = GolfSporen.voeler_thor()
	golven.voelers["thor"] = thor.golf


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
	golven.leeg()


func nieuwe_boot(id: int) -> void:
	var p := BoatPhysics.new()
	p.load_config("res://data/vlet_physics.json")
	p.init_geometry(model)
	p.static_obstacles = vast
	p.havens = havens
	var bezet := boten.values().map(func(b: Dictionary) -> int: return b["plek"])
	var plek := 0
	while plek in bezet:
		plek += 1
	boten[id] = {"phys": p, "invoer": {}, "laatste": NetProtocol.lees_invoer(NetProtocol.pak_invoer({})),
		"laatste_tik": -1, "plek": plek, "resets": 0, "marge": 0, "stil": 0}
	golven.voelers["vlet%d" % id] = GolfSporen.voeler_vlet()
	reset(id)


func weg(id: int) -> void:
	if id == stuurman:
		laat_thor(id)
	sleep.los(id)
	ribs.erase(id)
	boten.erase(id)
	for g: String in ["vlet%d" % id, "rib%d" % id]:
		golven.vergeet(g)
		golven.voelers.erase(g)


# ---------------------------------------------------------------- de Thor en de sleep

## De vaste randen zonder de afgemeerde Thor: die rekent zelf mee, waar hij ook ligt.
static func zonder_thor(randen: Array, plek: Vector2) -> Array:
	return randen.filter(func(o: Dictionary) -> bool: return ((o["a"] + o["b"]) * 0.5 as Vector2).distance_to(plek) > 0.5)


func zet_thor_thuis() -> void:
	vast = zonder_thor(vast, Vector2(_thor_thuis.x, _thor_thuis.y))
	sleep.links.clear()
	thor.stop_engine()
	thor.lever = 0.0
	thor.rudder_cmd = 0.0
	thor.rpm = 0.0
	thor.reset_state(_thor_thuis.x, _thor_thuis.y, _thor_thuis.z)
	thor_vast = true
	thor_resets = (thor_resets + 1) & 0xFF


## De Thor zonder schipper, vast in de haven (races).
func thor_uit() -> void:
	met_thor = false
	zet_thor_thuis()
	vast.append(thor.capsule())


func neem_thor(id: int) -> bool:
	if not met_thor or stuurman != 0 or not boten.has(id):
		return false
	sleep.los(id)
	ribs.erase(id)
	stuurman = id
	thor_vast = false
	boten[id]["laatste"]["lever"] = 0.0
	boten[id]["laatste"]["motor"] = false
	thor_resets = (thor_resets + 1) & 0xFF
	return true


## Stuurwiel loslaten: hij gaat voor anker waar hij is (of vast, als hij in zijn box ligt). De sleep blijft hangen.
func laat_thor(id: int) -> void:
	if id != stuurman:
		return
	stuurman = 0
	thor.stop_engine()
	thor.lever = 0.0
	thor.rudder_cmd = 0.0
	var b := thor.get_transform() * Vector3(3.5, 0.5, 0.0)
	_anker = Vector2(b.x, b.z)
	if sleep.links.is_empty() and Vector2(thor.pos.x - _thor_thuis.x, thor.pos.z - _thor_thuis.y).length() < 1.5 and thor.speed < 0.5 \
			and absf(angle_difference(thor.yaw, _thor_thuis.z)) < 0.3:
		zet_thor_thuis()
	reset(id)


## Overstappen in de RIB: hij ligt op de plek van je vlet, met de boeg dezelfde kant op.
func neem_rib(id: int) -> void:
	if ribs.has(id) or not boten.has(id):
		return
	if id == stuurman:
		laat_thor(id)
	sleep.los(id)
	var b: Dictionary = boten[id]
	var p: BoatPhysics = b["phys"]
	var r := RibPhysics.new()
	r.water_override = _inham
	r.reset_state(p.pos.x, p.pos.z, p.get_compass_heading(), 0.02)
	r.trim = 0.4
	ribs[id] = {"phys": r, "om": 0.0}
	r.golf = GolfSporen.voeler_rib()
	golven.voelers["rib%d" % id] = r.golf
	b["laatste"]["lever"] = 0.0
	b["resets"] = (int(b["resets"]) + 1) & 0xFF


## Terug in de vlet, waar de RIB ligt; te dicht bij de wal of een andere boot: naar de startplek.
func laat_rib(id: int) -> void:
	if not ribs.has(id):
		return
	var r: RibPhysics = ribs[id]["phys"]
	ribs.erase(id)
	var b: Dictionary = boten[id]
	var ruim := lake.land_sdf(r.pos.x, r.pos.z) < -4.0
	var hier := Vector2(r.pos.x, r.pos.z)
	for o: Dictionary in vast + havens.bij(hier.x, hier.y) + ([thor.capsule()] if met_thor else []):
		ruim = ruim and Geometry2D.get_closest_point_to_segment(hier, o["a"], o["b"]).distance_to(hier) > float(o["r"]) + 3.5
	for ander: int in boten:
		if ander != id and not ribs.has(ander) and ander != stuurman:
			var q: Vector3 = boten[ander]["phys"].pos
			ruim = ruim and Vector2(q.x, q.z).distance_to(hier) > 6.0
	if ruim:
		b["phys"].reset_state(r.pos.x, r.pos.z, r.get_compass_heading())
		b["resets"] = (int(b["resets"]) + 1) & 0xFF
	else:
		reset(id)


## Bediening van de RIB; server en speler doen hetzelfde. De trim van de motor reist mee in "outhaul".
static func stuur_rib(r: RibPhysics, inv: Dictionary) -> void:
	r.throttle = inv["lever"]
	r.steer = inv["rudder"]
	r.trim = inv["outhaul"]


static func rib_rand(p: Vector3, voor: Vector3, snel: Vector3) -> Dictionary:
	var m := Vector2(p.x, p.z)
	var f := Vector2(voor.x, voor.z) * 0.75
	return {"a": m - f, "b": m + f, "r": RibPhysics.BEAM * 0.5, "v": Vector2(snel.x, snel.z), "mat": "rubber"}


func _stap_rib(id: int, randen: Array) -> void:
	var x: Dictionary = ribs[id]
	var r: RibPhysics = x["phys"]
	stuur_rib(r, boten[id]["laatste"])
	r.obstacles = randen + havens.bij(r.pos.x, r.pos.z)
	r.step(env, lake, NetProtocol.TIK)
	x["om"] = float(x["om"]) + NetProtocol.TIK if r.is_capsized() or r.pos.y < -2.0 else 0.0
	if float(x["om"]) > 2.0 or not r.pos.is_finite():     # omgeslagen: na even weer rechtop
		x["om"] = 0.0
		if r.pos.is_finite():
			r.reset_state(r.pos.x, r.pos.z, r.get_compass_heading(), 0.05)
		else:
			var s := startplek(boten[id]["plek"])
			r.reset_state(s["x"], s["z"], s["koers"], 0.05)
		boten[id]["resets"] = (int(boten[id]["resets"]) + 1) & 0xFF


func _vletten() -> Dictionary:
	var uit := {}
	for id: int in sleep.ids():
		uit[id] = (boten[id]["phys"] as BoatPhysics).get_boat_transform()
	return uit


func haak_aan(id: int) -> bool:
	if not met_thor or thor_vast or id == stuurman or ribs.has(id) or not boten.has(id) or sleep.plek(id) >= 0:
		return false
	var p: BoatPhysics = boten[id]["phys"]
	var punt := sleep.eind(thor.get_transform(), _vletten())
	var boeg := p.get_boat_transform() * Sleep.BOEG
	var v_punt := thor.forward() * thor.u + thor.starboard() * thor.v if sleep.links.is_empty() \
		else (boten[sleep.links[-1]["id"]]["phys"] as BoatPhysics).get_world_velocity()
	if not Sleep.kan(punt, boeg, Vector3(v_punt.x, 0, v_punt.z), Vector3(p.get_world_velocity().x, 0, p.get_world_velocity().z)):
		return false
	sleep.haak(id, punt.distance_to(boeg))
	return sleep.plek(id) >= 0


## Een vlet gooit zichzelf los; de schipper van de Thor gooit de hele sleep los.
func gooi_los(id: int) -> void:
	if id == stuurman:
		if not sleep.links.is_empty():
			sleep.los(sleep.links[0]["id"])
	else:
		sleep.los(id)


## Vóór de boten: de kracht in elke sleeplijn, op beide boten.
func _trek_sleep() -> void:
	for id: int in boten:
		boten[id]["phys"].trek = []
	thor.trek = []
	if sleep.links.is_empty():
		_krachten = []
	else:
		var f := sleep.stap(thor.get_transform(), _vletten(), NetProtocol.TIK)
		thor.trek = [[Sleep.BETING, f["thor"]]]
		_krachten.resize(sleep.links.size())
		var i := 0
		for id: int in sleep.ids():
			boten[id]["phys"].trek = [[Sleep.BOEG, f[id][0]], [Sleep.HEK, f[id][1]]]
			var oud: Vector3 = _krachten[i] if _krachten[i] != null else Vector3.ZERO
			_krachten[i] = oud.lerp(-(f[id][0] as Vector3), 1.0 / NetProtocol.STAND_ELKE)
			i += 1
	if stuurman == 0 and not thor_vast:
		var b := thor.get_transform() * Vector3(3.5, 0.5, 0.0)
		thor.trek.append([Vector3(3.5, 0.5, 0.0), Sleep.anker(b, _anker)])


func _stap_thor(randen: Array) -> void:
	if thor_vast:
		return
	if stuurman != 0:
		stuur_thor(thor, boten[stuurman]["laatste"])
	thor.obstacles = vast + randen + havens.bij(thor.pos.x, thor.pos.z)
	thor.step(env, lake, NetProtocol.TIK)
	if not thor.pos.is_finite() or not is_finite(thor.yaw):
		zet_thor_thuis()
		thor_vast = stuurman == 0


## Bediening van de schipper op de Thor; server en speler doen hetzelfde.
static func stuur_thor(t: ThorPhysics, inv: Dictionary) -> void:
	t.lever = inv["lever"]
	t.rudder_cmd = inv["rudder"]
	if bool(inv["motor"]):
		t.start_engine()
	else:
		t.stop_engine()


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
	if id == stuurman:
		zet_thor_thuis()
		thor_vast = false
		return
	if ribs.has(id):
		var st := startplek(boten[id]["plek"])
		ribs[id]["phys"].reset_state(st["x"], st["z"], st["koers"], 0.02)
		boten[id]["resets"] = (int(boten[id]["resets"]) + 1) & 0xFF
		return
	sleep.los(id)
	var b: Dictionary = boten[id]
	# een plek waar nu niemand ligt; de eigen plek eerst
	var keus := startplek(b["plek"])
	for n in range(NetProtocol.MAX_SPELERS * 2):
		var s := startplek((int(b["plek"]) + n) % (NetProtocol.MAX_SPELERS * 2))
		var vrij := true
		for ander: int in boten:
			var q: Vector3 = boten[ander]["phys"].pos
			if ander != id and ander != stuurman and not ribs.has(ander) and Vector2(q.x - s["x"], q.z - s["z"]).length() < 6.0:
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
		uit.append({"a": m - f, "b": m + f, "r": BoatPhysics.HULL_HALF_BEAM, "v": Vector2(v.x, v.z), "mat": "vlet"})
	return uit


func stap() -> void:
	tik += 1
	if not _wind_straks.is_empty() and tik >= int(_wind_straks["tik"]):
		windstand = _wind_straks["stand"]
		zet_wind(env, lake, windstand, _wind_straks["van"])
		_wind_straks = {}
	zet_klok(env, tik)
	golven.op(tik)
	var werk := []
	var standen := []
	for id: int in boten:
		if id == stuurman or ribs.has(id):
			continue
		var p: BoatPhysics = boten[id]["phys"]
		standen.append([id, p.pos, p.get_forward_xz(), p.get_forward_xz() * p.u - p.get_right_xz() * p.v])
	if met_thor:
		_trek_sleep()
	var rand_thor := [thor.capsule()] if met_thor else []
	var rand_rib := {}
	for id: int in ribs:
		var r: RibPhysics = ribs[id]["phys"]
		rand_rib[id] = rib_rand(r.pos, r.forward(), r.vel)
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
				b["laatste"]["lever"] = 0.0
		# hoeveel stappen vooruit hebben we bediening? de speler stelt daar zijn klok op bij
		var nieuwste := int(b["laatste_tik"])
		for t: int in wacht.keys():
			if t < tik:
				wacht.erase(t)
			else:
				nieuwste = maxi(nieuwste, t)
		b["marge"] = nieuwste - tik
		if id == stuurman:
			continue
		if ribs.has(id):
			var om := vast + stootranden(standen, id) + rand_thor
			for ander: int in rand_rib:
				if ander != id:
					om.append(rand_rib[ander])
			_stap_rib(id, om)
			continue
		b["phys"].obstacles = stootranden(standen, id) + rand_thor + rand_rib.values()
		b["phys"].fleet = vloot(standen, id)
		b["phys"].hydro.extra_wh = (golven.voelers["vlet%d" % id] as GolfSporen.Voeler).nu
		werk.append(b)
	if werk.size() > 1:
		var g := WorkerThreadPool.add_group_task(func(i: int) -> void: _stap_boot(werk[i]), werk.size(), -1, true)
		WorkerThreadPool.wait_for_group_task_completion(g)
	elif werk.size() == 1:
		_stap_boot(werk[0])
	if met_thor:
		_stap_thor(stootranden(standen, 0) + rand_rib.values())
	for id: int in boten:
		if id == stuurman or ribs.has(id):
			continue
		var p: BoatPhysics = boten[id]["phys"]
		if p.pos.y < -3.0 or not p.pos.is_finite() or not is_finite(p.yaw):
			reset(id)
	_stap_golven()


## Vijf keer per seconde laat elke varende boot zijn druk op het water achter. Wat elke boot daarvan voelt, rekenen we in
## stukjes uit, elke stap één.
func _stap_golven() -> void:
	if tik % GolfSporen.DRUK_ELKE == 0:
		_golf_slag()
	var wie := golven.voelers.keys().filter(func(id: String) -> bool: return (golven.voelers[id] as GolfSporen.Voeler).bezig())
	if wie.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: golven.reken(wie[i]), wie.size(), -1, true))
	elif wie.size() == 1:
		golven.reken(wie[0])


func _golf_slag() -> void:
	golven.ruim(tik)
	for id: int in boten:
		if id == stuurman or ribs.has(id):
			continue
		var p: BoatPhysics = boten[id]["phys"]
		var v := p.get_world_velocity()
		golven.druk_vlet("vlet%d" % id, tik, p.get_boat_transform(), Vector2(v.x, v.z), p.phi, p.hydro.total_mass)
		golven.voel_vlet("vlet%d" % id, tik, p)
	for id: int in ribs:
		var r: RibPhysics = ribs[id]["phys"]
		golven.druk_rib("rib%d" % id, tik, RibPhysics.bronnen_uit(r.get_transform(), r.drukken()), r.pos, r.vel, r.forward())
		golven.voel_rib("rib%d" % id, tik, r)
	if met_thor and not thor_vast:
		golven.druk_thor("thor", tik, thor)
		golven.voel_thor("thor", tik, thor)


func _stap_boot(b: Dictionary) -> void:
	(b["phys"] as BoatPhysics).step(b["laatste"], env, lake, NetProtocol.TIK)


func pak_standen() -> PackedByteArray:
	var b := PackedByteArray()
	var n := boten.size() - int(stuurman != 0) - ribs.size()      # wie de Thor of een RIB stuurt, heeft geen vlet op het water
	b.resize(6 + n * NetProtocol.STAND_BYTES)
	b.encode_u8(0, NetProtocol.STAND)
	b.encode_u32(1, tik)
	b.encode_u8(5, n)
	var o := 6
	for id: int in boten:
		if id == stuurman or ribs.has(id):
			continue
		var x: Dictionary = boten[id]
		NetProtocol.pak_stand(b, o, id, x["resets"], x["marge"], NetProtocol.stand_van(x["phys"]))
		o += NetProtocol.STAND_BYTES
	b.append(ribs.size())
	for id: int in ribs:
		b.append_array(NetProtocol.pak_rib(id, boten[id]["resets"], boten[id]["marge"], NetProtocol.rib_stand_van(ribs[id]["phys"])))
	b.append(int(met_thor))
	if met_thor:
		b.append_array(NetProtocol.pak_thor(stuurman, thor_resets, boten[stuurman]["marge"] if stuurman != 0 else 0, thor_vast,
			NetProtocol.thor_stand_van(thor), sleep, _krachten))
	return b
