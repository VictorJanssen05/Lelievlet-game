class_name NetWereld
extends RefCounted
## De wereld zoals de server hem uitrekent (WP-8.1): wind, klok en alle boten, zonder beeld of geluid.
## Elke boot is een gewone BoatPhysics; de boten worden over de processorkernen verdeeld.

## Windkracht 2 t/m 6 in m/s, ook main.gd WIND_LEVELS. 5 en 6 Bft (10,5 en 12,3) zijn gekozen op Victors ervaring met de
## echte vlet (2026-12-24): aan de wind met strakke schoten schep je bij 5 soms water, bij 6 moet je steeds lozen of reven.
const WINDKRACHT: Array[float] = [2.5, 4.5, 6.2, 10.5, 12.3]
const RACE_WINDSTAND := 3   # races: windkracht 5 als de host niets kiest
const STIL_NA := 180        # stappen zonder bediening: schoten los

var env := EnvState.new()
var lake := LakeData.new()
var model := ModelData.new()
var vast: Array = []        # kade, steigers, afgemeerde boten en de Avontuur (alle boten delen deze ene lijst)
var _basis: Array = []      # daarvan alleen wat nooit beweegt
var havens: Havens          # de jachthavens ernaast
var tik := 0
const INLOPEN := 300      # stappen op een kern voor we ze verdelen: code voor het eerst op meer kernen tegelijk kan Godot laten crashen (AISkipper.loop_in)
var _boot_stappen := 0
var _golf_stappen := 0
var windstand := 2
## id -> {phys, invoer: {tik: bytes}, laatste: Dictionary, laatste_tik, plek, resets, marge, stil}
var boten := {}
var _wind_straks := {}
## RIB's: id -> {phys: RibPhysics, om: s op zijn kop, bemand: zit de speler erin?}. Ieder heeft er hooguit een.
## De vlet van wie iets anders doet (lopen, RIB, Thor) blijft gewoon liggen.
var ribs := {}
var _inham := Callable()    # het haventje: smal water dat de kaart als land ziet
## Sleepboot Thor en de sleep erachter (scripts/physics/sleep.gd).
var met_thor := true        # bij een race ligt hij gewoon afgemeerd
var thor := ThorPhysics.new()
var golven := GolfSporen.new()   # de golven die boten bij elkaar voelen
var sleep := Sleep.new()
var stuurman := 0           # id van wie aan het stuurwiel staat, 0 = niemand
var thor_vast := true       # afgemeerd op zijn ligplaats
var thor_resets := 0
## Ligt er in deze haven een Thor of een Avontuur? Zo niet, dan staan ze ver buiten de kaart en kan niemand ze pakken.
var thor_hier := false
var avontuur_hier := false
const NERGENS := Vector3(9000.0, 9000.0, 0.0)
var _thor_thuis := NERGENS     # x, z, yaw
var _anker := Vector2.ZERO
## De vloot (NetVloot): waar de boten liggen die niemand heeft.
var haven: NetVloot
var vletten := NetVletten.new()    # wie welke persoonlijke vlet heeft, met de schade
## De Avontuur: wie hem stuurt rekent hem zelf uit, de server geeft zijn stand door. Zonder stuurman ligt hij stil.
var avontuur := WachtschipPhysics.new()
var avontuur_vast := true
var avontuur_lijnen := 15            # welke landvasten vastzitten, een bit per lijn
var avontuur_man := 0
var _avontuur_tik := 0
var _avontuur_thuis := NERGENS      # x, z, yaw
## Motorboot Baldur: net als de Avontuur rekent wie stuurt hem uit.
var baldur := BaldurPhysics.new()
var baldur_vast := true
var baldur_man := 0
var _baldur_tik := 0
var _baldur_stand_tik := 0            # bij welke stap zijn stand hoort (klok van de stuurman, die loopt voor)
var sleep_baldur := BaldurBuilder.sleep(true)
var _krachten_baldur: Array = []
var _baldur_thuis := Vector3.ZERO        # x, z, yaw
## De botenkar op de helling: van wie hij nu is (0 = vrij) en waar hij staat (HellingMode, LoodsMode).
var kar := {"wie": 0, "vrij": false, "a": MaasgroepSite.SLIP_A, "d": HellingKar.D_ONDER, "hoek": 0.0}
var _krachten: Array = []   # per sleeplijn: gemiddelde kracht op de voorste boot over de laatste stand


func _init(kaart := Kaart.PLAS) -> void:
	lake.load_from_file(Kaart.bestand(kaart))
	model.load_from_file("res://data/lelievlet.json")
	env.amp_scale_cb = Callable(lake, "amp_scale")
	env.shelter_cb = Callable(lake, "shelter_at")
	env.fetch_cb = Callable(lake, "fetch_at")
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	var site := Kaart.site(lake)
	_basis = site.obstacles()
	havens = site.havens
	_inham = func(x: float, z: float) -> bool: return site.near_inlet(x, z, 0.4)
	for l: Dictionary in site.berths:
		if l["kind"] == "thor":
			var w := site.to_world(float(l["a"]), float(l["d"]))
			var wd := site.v * (l["dir"] as Vector2).x + site.u * (l["dir"] as Vector2).y
			thor_hier = true
			_thor_thuis = Vector3(w.x, w.y, atan2(-wd.y, wd.x))
		elif l["kind"] == "wachtschip":
			var w := site.to_world(float(l["a"]), float(l["d"]))
			var wd := site.v * (l["dir"] as Vector2).x + site.u * (l["dir"] as Vector2).y
			avontuur_hier = true
			_avontuur_thuis = Vector3(w.x, w.y, atan2(-wd.y, wd.x))
		elif l["kind"] == "baldur":
			var w := site.to_world(float(l["a"]), float(l["d"]))
			var wd := site.v * (l["dir"] as Vector2).x + site.u * (l["dir"] as Vector2).y
			_baldur_thuis = Vector3(w.x, w.y, atan2(-wd.y, wd.x))
	for thuis: Vector3 in [_thor_thuis, _avontuur_thuis, _baldur_thuis]:
		_basis = zonder(_basis, Vector2(thuis.x, thuis.y))
	haven = NetVloot.new(site)
	avontuur_naar_huis()
	baldur_naar_huis()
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


## De speler drukt op de knop van een sluis (Vaarroute.schut). Geeft "" of waarom het niet kan. De nieuwe stand gaat iets later in,
## dan weet iedereen het op tijd.
func schut(id: int) -> String:
	if lake.route == null or not boten.has(id):
		return "Er is hier geen sluis."
	var p: Vector3 = boten[id]["phys"].pos
	if ribs.has(id) and bool(ribs[id]["bemand"]):
		p = ribs[id]["phys"].pos
	elif id == stuurman:
		p = thor.pos
	elif not (boten[id]["loper"] as Dictionary).is_empty():
		p = Vector3(boten[id]["loper"]["x"], 0.0, boten[id]["loper"]["z"])
	var plekken := _boot_plekken()
	for ander: int in ribs:
		plekken.append(Vector2(ribs[ander]["phys"].pos.x, ribs[ander]["phys"].pos.z))
	if met_thor:
		plekken.append(Vector2(thor.pos.x, thor.pos.z))
	return lake.route.schut(Vector2(p.x, p.z), (tik + 30) * NetProtocol.TIK, plekken)


## Een server die dagen aanstaat moet de klok af en toe op nul zetten: golven en vlagen in beeld worden
## schokkerig bij heel grote tijden. Alleen doen als er niemand vaart.
func klok_terug() -> void:
	if not _wind_straks.is_empty():
		windstand = _wind_straks["stand"]
		zet_wind(env, lake, windstand, _wind_straks["van"])
		_wind_straks = {}
	tik = 0
	if lake.route != null:
		for s: Array in lake.route.schutten:
			s[1] = -1000.0
	golven.leeg()
	if boten.is_empty():      # iedereen weg: de boten weer netjes in hun box
		haven.naar_huis()
		avontuur_naar_huis()
		baldur_naar_huis()
		zet_vast()


## wens = de boot die de speler het liefst heeft (Vloot.BOTEN). Is die bezet, dan krijgt hij een andere. pas = zijn persoonlijke
## vlet (BootPas). Geeft "" of waarom hij zijn eigen vlet hier niet krijgt.
func nieuwe_boot(id: int, wens := -1, pas: Variant = null) -> String:
	var p := BoatPhysics.new()
	p.load_config("res://data/vlet_physics.json")
	p.init_geometry(model)
	p.static_obstacles = vast
	p.havens = havens
	p.meter = SchadeMeter.new()
	var bezet := boten.values().map(func(b: Dictionary) -> int: return b["plek"])
	var plek := 0
	while plek in bezet:
		plek += 1
	boten[id] = {"phys": p, "invoer": {}, "laatste": NetProtocol.lees_invoer(NetProtocol.pak_invoer({})),
		"laatste_tik": -1, "plek": plek, "resets": 0, "marge": 0, "stil": 0,
		# hoe de vlet ligt, zoals de speler het meldt (loper): vastgelegd op moor, of op de kar of in de loods (droog)
		"moor": {}, "neus": {}, "droog": false, "kaal": false, "nr": 0, "loper": {}, "vaar": {}}
	haven.geef(id, wens, vletten.plekken())
	if lake.kaart == Kaart.HARDERHAVEN:      # de Bootjes van de zeilschool zijn van niemand en krijgen geen schade
		pas = null
	var waarom := vletten.erbij(id, pas, int(haven.van.get(id, -1)))
	zet_vast()
	golven.voelers["vlet%d" % id] = GolfSporen.voeler_vlet()
	reset(id)
	return waarom


func weg(id: int) -> void:
	if id == stuurman:
		laat_thor(id)
	laat_avontuur(id)
	laat_baldur(id)
	if int(kar["wie"]) == id:
		kar = {"wie": 0, "vrij": false, "a": MaasgroepSite.SLIP_A, "d": HellingKar.D_ONDER, "hoek": 0.0}
	_van_sleep(id)
	ribs.erase(id)
	boten.erase(id)
	vletten.weg(id)
	haven.terug(id, _boot_plekken())
	zet_vast()
	for g: String in ["vlet%d" % id, "rib%d" % id]:
		golven.vergeet(g)
		golven.voelers.erase(g)


# ---------------------------------------------------------------- de Thor en de sleep

## De vaste randen zonder het schip op deze plek (de Thor, de Avontuur): die rekenen zelf mee, waar ze ook liggen.
static func zonder(randen: Array, plek: Vector2) -> Array:
	return randen.filter(func(o: Dictionary) -> bool: return ((o["a"] + o["b"]) * 0.5 as Vector2).distance_to(plek) > 0.5)


func zet_thor_thuis() -> void:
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
	_basis.append(thor.capsule())
	zet_vast()


func neem_thor(id: int) -> bool:
	if not thor_hier or not met_thor or stuurman != 0 or not boten.has(id):
		return false
	laat_avontuur(id)
	laat_baldur(id)
	if ribs.has(id):
		ribs[id]["bemand"] = false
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


## Het schip waar deze speler op is, aan het stuur of te voet: "thor", "avontuur", "baldur" of "".
func _schip_van(id: int) -> String:
	if id == baldur_man:
		return "baldur"
	var l: Dictionary = boten[id]["loper"]
	var op := NetProtocol.SCHIP_GEEN if l.is_empty() else int(l["schip"])
	return "thor" if id == stuurman or op == NetProtocol.SCHIP_THOR else "avontuur" if id == avontuur_man or op == NetProtocol.SCHIP_AVONTUUR else ""


## Speler id ging van dit schip af de RIB in: het gaat terug naar zijn box, tenzij een ander het stuurt, erop loopt of erachter hangt.
func _schip_naar_huis(schip: String, id: int) -> void:
	if boten.keys().any(func(ander: int) -> bool: return ander != id and _schip_van(ander) == schip):
		return
	var van_id := func(l: Dictionary) -> bool: return int(l["id"]) == id
	if schip == "thor" and not thor_vast and sleep.links.all(van_id):
		zet_thor_thuis()
	elif schip == "avontuur":
		avontuur_naar_huis()
		zet_vast()
	elif schip == "baldur" and sleep_baldur.links.all(van_id):
		baldur_naar_huis()
		zet_vast()


## In de RIB stappen. Heb je er nog geen, dan komt hij op open water naast je te liggen.
func neem_rib(id: int) -> void:
	if not boten.has(id):
		return
	var schip := _schip_van(id)
	var p: Vector3 = {"thor": thor.pos, "avontuur": avontuur.pos, "baldur": baldur.pos}.get(schip, boten[id]["phys"].pos)
	if id == stuurman:
		laat_thor(id)
	laat_avontuur(id)
	laat_baldur(id)
	if schip != "":
		_schip_naar_huis(schip, id)
	if not ribs.has(id):
		var l: Dictionary = boten[id]["loper"]
		var q := _rib_plek(Vector2(l["x"], l["z"]) if not l.is_empty() and schip == "" else Vector2(p.x, p.z))
		var g := lake.land_grad(q.x, q.y)
		leg_rib(id, q, atan2(-g.x, g.y) if g.length() > 1e-4 else 0.0)
	ribs[id]["bemand"] = true
	ribs[id]["om"] = 0.0
	boten[id]["laatste"]["lever"] = 0.0
	boten[id]["resets"] = (int(boten[id]["resets"]) + 1) & 0xFF


## De RIB van deze speler onbemand te water leggen.
func leg_rib(id: int, q: Vector2, koers: float) -> void:
	var r := RibPhysics.new()
	r.water_override = _inham
	r.reset_state(q.x, q.y, koers, 0.02)
	r.trim = 0.4
	r.golf = GolfSporen.voeler_rib()
	golven.voelers["rib%d" % id] = r.golf
	ribs[id] = {"phys": r, "om": 0.0, "bemand": false}


## Uit de RIB stappen: hij blijft liggen. weg = hem ook opruimen.
func laat_rib(id: int, opruimen: bool) -> void:
	if not ribs.has(id):
		return
	ribs[id]["bemand"] = false
	boten[id]["resets"] = (int(boten[id]["resets"]) + 1) & 0xFF
	if opruimen:
		ribs.erase(id)


## Open water dicht bij ref, vrij van de kant en van alles wat er ligt.
func _rib_plek(ref: Vector2) -> Vector2:
	var om: Array = vast + _standranden() + ([thor.capsule()] if met_thor else [])
	for r: Dictionary in ribs.values():
		om.append(rib_rand(r["phys"].pos, r["phys"].forward(), Vector3.ZERO))
	for ver: float in [5.0, 8.0, 12.0, 16.0, 22.0, 30.0, 42.0, 60.0]:
		for k in 16:
			var q := ref + Vector2.from_angle(TAU * k / 16.0) * ver
			if lake.land_sdf(q.x, q.y) > -3.0:
				continue
			if (om + havens.bij(q.x, q.y)).all(func(o: Dictionary) -> bool: return Geometry2D.get_closest_point_to_segment(q, o["a"], o["b"]).distance_to(q) > float(o["r"]) + 2.2):
				return q
	return ref


# ---------------------------------------------------------------- te voet, de vloot, de kar en de Avontuur

## De vaste randen opnieuw: er ligt een boot ergens anders, of de Avontuur is verplaatst.
func zet_vast() -> void:
	vast.assign(_basis + (haven.randen() if haven != null else []))
	var c := avontuur.capsule()
	var w := avontuur.forward() * avontuur.u + avontuur.starboard() * avontuur.v
	c["v"] = Vector2(w.x, w.z)
	vast.append(c)
	vast.append(baldur.capsule())


func avontuur_naar_huis() -> void:
	avontuur.reset_state(_avontuur_thuis.x, _avontuur_thuis.y, _avontuur_thuis.z)
	avontuur.running = false
	avontuur.rpm = 0.0
	avontuur.lever = 0.0
	avontuur.hut_f = 0.0
	avontuur_vast = true
	avontuur_lijnen = 15
	avontuur_man = 0


func neem_avontuur(id: int) -> bool:
	if not avontuur_hier or not met_thor or avontuur_man != 0 or not boten.has(id) or id == stuurman or id == baldur_man or bemant_rib(id):
		return false
	avontuur_man = id
	_avontuur_tik = tik
	return true


## Stuurwiel losgelaten: de motor gaat uit en hij blijft liggen waar hij is.
func laat_avontuur(id: int) -> void:
	if id != avontuur_man:
		return
	avontuur_man = 0
	avontuur.running = false
	for n: String in ["u", "v", "r", "rpm", "lever"]:
		avontuur.set(n, 0.0)
	zet_vast()


## De stand van de Avontuur, van wie hem stuurt. Harder dan 8 m/s verplaatsen kan niet.
func avontuur_van(id: int, s: Dictionary) -> void:
	if id != avontuur_man or s.is_empty():
		return
	var ver := Vector2(float(s["x"]) - avontuur.pos.x, float(s["z"]) - avontuur.pos.z).length()
	if ver > 1.0 + 8.0 * NetProtocol.TIK * (tik - _avontuur_tik):
		return
	_avontuur_tik = tik
	NetProtocol.zet_avontuur(avontuur, s)
	avontuur_vast = s["vast"]
	avontuur_lijnen = s["lijnen"]
	zet_vast()


func baldur_naar_huis() -> void:
	sleep_baldur.links.clear()
	baldur.reset_state(_baldur_thuis.x, _baldur_thuis.y, PI * 0.5 - _baldur_thuis.z)
	baldur.running = false
	baldur_vast = true
	baldur_man = 0


func neem_baldur(id: int) -> bool:
	if not met_thor or baldur_man != 0 or not boten.has(id) or id == stuurman or id == avontuur_man or bemant_rib(id):
		return false
	baldur_man = id
	_baldur_tik = tik
	return true


## Uitgestapt of weg: de motor gaat uit en hij ligt stil waar hij is.
func laat_baldur(id: int) -> void:
	if id != baldur_man:
		return
	baldur_man = 0
	baldur_vast = true
	baldur.running = false
	baldur.vel = Vector3.ZERO
	for n: String in ["u", "speed", "rpm", "lever", "throttle", "rudder"]:
		baldur.set(n, 0.0)
	zet_vast()


## De stand van de Baldur, van wie hem stuurt. Harder dan 20 m/s verplaatsen kan niet.
func baldur_van(id: int, s: Dictionary, zijn_tik: int) -> void:
	if id != baldur_man or s.is_empty():
		return
	var ver := Vector2(float(s["x"]) - baldur.pos.x, float(s["z"]) - baldur.pos.z).length()
	if ver > 1.0 + 20.0 * NetProtocol.TIK * (tik - _baldur_tik):
		return
	_baldur_tik = tik
	_baldur_stand_tik = zijn_tik
	NetProtocol.zet_baldur(baldur, s)
	baldur_vast = s["vast"]
	zet_vast()


func bemant_rib(id: int) -> bool:
	return ribs.has(id) and bool(ribs[id]["bemand"])


## Rekenen de bediening en de voorspelling van deze speler nu aan zijn vlet?
func aan_het_roer(id: int) -> bool:
	return id != stuurman and not bemant_rib(id)


## Is er iemand aan boord van deze vlet?
func onbemand(id: int) -> bool:
	return not aan_het_roer(id) or id == avontuur_man or id == baldur_man or not (boten[id]["loper"] as Dictionary).is_empty()


## Wat een speler meldt over zichzelf (te voet) en over hoe zijn boot ligt.
func loper(id: int, d: Dictionary) -> void:
	if d.is_empty() or not boten.has(id):
		return
	var b: Dictionary = boten[id]
	b["loper"] = d if d["te_voet"] else {}
	if int(kar["wie"]) in [0, id] and (bool(d["kar"]) or int(kar["wie"]) == id):
		kar = {"wie": id if d["kar"] else 0, "vrij": d["kar_vrij"], "a": d["ka"], "d": d["kd"], "hoek": d["kh"]}
	if int(d["nr"]) != int(b["nr"]):      # hoort nog bij de vorige ligplaats
		return
	var p: BoatPhysics = b["phys"]
	var was_droog: bool = b["droog"]
	b["droog"] = bool(d["droog"]) and bool(d["vast"]) and Vector2(d["px"], d["pz"]).distance_to(Vector2(_thor_thuis.x, _thor_thuis.y)) < 90.0
	b["kaal"] = b["droog"] and bool(d["kaal"])
	haven.binnen(id, int(d["loods"]) if b["droog"] else -1)
	b["moor"] = {"x": d["mx"], "z": d["mz"], "hdg": d["mh"]} if d["vast"] and (b["droog"] or Vector2(d["mx"], d["mz"]).distance_to(Vector2(p.pos.x, p.pos.z)) < 4.0) else {}
	var had: bool = not (b["neus"] as Dictionary).is_empty()
	b["neus"] = {}
	if d["neuslijn"] and not d["vast"] and not d["droog"] and not gesleept(id):      # met de neus aan een paal
		var l := {"x": d["mx"], "z": d["mz"], "lang": clampf(d["mh"], NeusLijn.KORT, NeusLijn.LANG)}
		if NeusLijn.paal(l).distance_to(p.get_boat_transform() * Sleep.BOEG) < float(l["lang"]) + NeusLijn.LOS:
			b["neus"] = l
	if had and (b["neus"] as Dictionary).is_empty() and not gesleept(id):
		p.trek = []
	if b["droog"]:      # op de kar of op bokken: de speler zet hem neer, de fysica staat stil
		p.pos = Vector3(d["px"], d["py"], d["pz"])
		p.yaw = d["pyaw"]
		p.pitch = d["ppitch"]
		p.phi = d["pphi"]
		if not was_droog:
			for n: String in ["u", "v", "r", "vy", "p_roll", "q_pitch", "main_hoist", "jib_hoist"]:
				p.set(n, 0.0)


## Een vastgelegde boot trekt naar zijn plek (zelfde sommen als Walker in je eentje).
static func houd_vast(p: BoatPhysics, moor: Dictionary, dt: float) -> void:
	var k := minf(1.0, dt * 1.5)
	p.pos.x = lerpf(p.pos.x, float(moor["x"]), k)
	p.pos.z = lerpf(p.pos.z, float(moor["z"]), k)
	p.u *= 1.0 - k
	p.v *= 1.0 - k
	p.r *= 1.0 - k
	p.yaw += angle_difference(p.yaw, PI * 0.5 - float(moor["hdg"])) * k


func _boot_plekken() -> Array[Vector2]:
	var uit: Array[Vector2] = []
	for id: int in boten:
		uit.append(Vector2(boten[id]["phys"].pos.x, boten[id]["phys"].pos.z))
	return uit


func _leg_neer(id: int, plek: Dictionary) -> void:
	_van_sleep(id)
	var b: Dictionary = boten[id]
	b["phys"].reset_state(plek["x"], plek["z"], plek["hdg"])
	b["phys"].strijk_meteen()
	b["laatste"]["main_hoist"] = 0.0      # tot de speler zelf iets doet; hij kan nog aan het laden zijn
	b["laatste"]["jib_hoist"] = 0.0
	b["phys"].meter.wis()
	b["moor"] = {"x": plek["x"], "z": plek["z"], "hdg": plek["hdg"]}
	b["neus"] = {}
	b["phys"].trek = []
	b["droog"] = false
	b["kaal"] = false
	haven.binnen(id, -1)
	b["resets"] = (int(b["resets"]) + 1) & 0xFF


## De boot van deze speler afgemeerd in een vrije box. Geeft die box.
func leg_in_box(id: int) -> Dictionary:
	var plekken: Array[Vector2] = []
	for ander: int in boten:
		if ander != id:
			plekken.append(Vector2(boten[ander]["phys"].pos.x, boten[ander]["phys"].pos.z))
	var box := haven.box_voor(haven.van[id], plekken)
	_leg_neer(id, box)
	return box


## Je boot afgemeerd in een vrije box, en waar jij dan op de steiger staat.
func naar_steiger(id: int) -> Dictionary:
	laat_thor(id)
	laat_avontuur(id)
	laat_baldur(id)
	if ribs.has(id):
		ribs[id]["bemand"] = false
	var box := leg_in_box(id)
	boten[id]["nr"] = (int(boten[id]["nr"]) + 1) & 0xFFFF
	haven.anders = true      # het nieuwe nummer moet rond: tot dan neemt de speler geen standen van zijn boot over
	return ligplaats(id).merged({"wal": box["wal"]})


func ligplaats(id: int) -> Dictionary:
	return {"nr": boten[id]["nr"], "boot": haven.van[id], "moor": boten[id]["moor"]}


## Overstappen in een boot die niemand heeft; je oude blijft liggen waar hij ligt. nr = het volgnummer van de speler.
func wissel(id: int, naar: int, nr: int) -> bool:
	var b: Dictionary = boten[id]
	var l: Dictionary = b["loper"]
	var doel: Dictionary = haven.liggers.get(naar, {})
	if not vletten.eigenaar(naar) in [0, id]:
		return false
	if doel.is_empty() or l.is_empty() or (b["moor"] as Dictionary).is_empty() or gesleept(id):
		return false
	if int(l["schip"]) == NetProtocol.SCHIP_GEEN and Vector2(l["x"], l["z"]).distance_to(Vector2(doel["x"], doel["z"])) > 8.0:
		return false
	var soort := Vloot.soort(haven.van[id])
	haven.wissel(id, naar, b["moor"])
	if Vloot.soort(naar) != soort:
		b["phys"].load_config(BootType.van(Vloot.soort(naar))["config"])
		b["phys"].init_geometry(BootType.model(Vloot.soort(naar)))
	_leg_neer(id, doel)
	b["droog"] = int(doel["loods"]) >= 0      # uit de loods: hij staat meteen op de kar
	b["kaal"] = b["droog"]
	b["nr"] = nr
	zet_vast()
	return true


## Bediening van de RIB; server en speler doen hetzelfde. De trim van de motor reist mee in "outhaul".
static func stuur_rib(r: RibPhysics, inv: Dictionary) -> void:
	r.throttle = inv["lever"]
	r.steer = inv["rudder"]
	r.trim = inv["outhaul"]


static func rib_rand(p: Vector3, voor: Vector3, snel: Vector3) -> Dictionary:
	var m := Vector2(p.x, p.z)
	var f := Vector2(voor.x, voor.z) * 0.75
	return {"a": m - f, "b": m + f, "r": RibPhysics.BEAM * 0.5, "v": Vector2(snel.x, snel.z), "boot": true, "mat": "rubber"}


func _stap_rib(id: int, randen: Array) -> void:
	var x: Dictionary = ribs[id]
	var r: RibPhysics = x["phys"]
	if bool(x["bemand"]):
		stuur_rib(r, boten[id]["laatste"])
	else:
		r.throttle = 0.0
		r.steer = 0.0
	r.obstacles = randen + havens.bij(r.pos.x, r.pos.z)
	r.step(env, lake, NetProtocol.TIK)
	x["om"] = float(x["om"]) + NetProtocol.TIK if r.is_capsized() or r.pos.y < -2.0 else 0.0
	if float(x["om"]) > 2.0 or not r.pos.is_finite():     # omgeslagen: na even weer rechtop
		x["om"] = 0.0
		if r.pos.is_finite():
			r.reset_state(r.pos.x, r.pos.z, r.get_compass_heading(), 0.05)
			r.pos.y += lake.peil(r.pos.x, r.pos.z, env.sim_time)
		else:
			var s := startplek(boten[id]["plek"])
			r.reset_state(s["x"], s["z"], s["koers"], 0.05)
		boten[id]["resets"] = (int(boten[id]["resets"]) + 1) & 0xFF


func gesleept(id: int) -> bool:
	return sleep.plek(id) >= 0 or sleep_baldur.plek(id) >= 0


func _van_sleep(id: int) -> void:
	sleep.los(id)
	sleep_baldur.los(id)


## Waar de Baldur bij deze stap is: zijn stuurman stuurt twintig keer per seconde een stand, van iets later of eerder.
func _baldur_xf() -> Transform3D:
	var xf := baldur.get_transform()
	if not baldur_vast:
		xf.origin += baldur.vel * Vector3(1, 0, 1) * clampf((tik - _baldur_stand_tik) * NetProtocol.TIK, -0.25, 0.25)
	return xf


func _vletten(s: Sleep) -> Dictionary:
	var uit := {}
	for id: int in s.ids():
		uit[id] = (boten[id]["phys"] as BoatPhysics).get_boat_transform()
	return uit


## Aanhaken achter de Thor of de Baldur, wie er vlak voor ligt. Wie zelf een van de twee stuurt, haakt zijn eigen vlet daarachter.
func haak_aan(id: int) -> bool:
	if not met_thor or bemant_rib(id) or not boten.has(id) or bool(boten[id]["droog"]) or gesleept(id):
		return false
	if not thor_vast and id != baldur_man and _haak(sleep, thor.get_transform(), thor.forward() * thor.u + thor.starboard() * thor.v, id):
		return true
	return not baldur_vast and id != stuurman and _haak(sleep_baldur, _baldur_xf(), baldur.vel, id)


func _haak(s: Sleep, sleper: Transform3D, v_sleper: Vector3, id: int) -> bool:
	var p: BoatPhysics = boten[id]["phys"]
	var punt := s.eind(sleper, _vletten(s))
	var boeg := p.get_boat_transform() * Sleep.BOEG
	var v_punt := v_sleper if s.links.is_empty() else (boten[s.links[-1]["id"]]["phys"] as BoatPhysics).get_world_velocity()
	if not Sleep.kan(punt, boeg, Vector3(v_punt.x, 0, v_punt.z), Vector3(p.get_world_velocity().x, 0, p.get_world_velocity().z)):
		return false
	s.haak(id, punt.distance_to(boeg))
	return s.plek(id) >= 0


## Een vlet gooit zichzelf los; de schipper van de Thor of de Baldur gooit zijn hele sleep los.
func gooi_los(id: int) -> void:
	var s := sleep if id == stuurman else sleep_baldur if id == baldur_man else null
	if s == null:
		_van_sleep(id)
	elif not s.links.is_empty():
		s.los(s.links[0]["id"])


## Vóór de boten: de kracht in elke sleeplijn, op beide boten.
func _trek_sleep() -> void:
	for id: int in boten:
		boten[id]["phys"].trek = []
	var f := _trek(sleep, thor.get_transform(), _krachten)
	thor.trek = [] if sleep.links.is_empty() else [[Sleep.BETING, f]]
	_trek(sleep_baldur, _baldur_xf(), _krachten_baldur)      # zijn eigen kant rekent de stuurman uit (BaldurMode)
	if stuurman == 0 and not thor_vast:
		var b := thor.get_transform() * Vector3(3.5, 0.5, 0.0)
		thor.trek.append([Vector3(3.5, 0.5, 0.0), Sleep.anker(b, _anker)])


## Zet de krachten op de vletten en geeft de kracht op de sleper. krachten: gemiddeld over een stand, voor de spelers.
func _trek(s: Sleep, sleper: Transform3D, krachten: Array) -> Vector3:
	if s.links.is_empty():
		krachten.clear()
		return Vector3.ZERO
	var f := s.stap(sleper, _vletten(s), NetProtocol.TIK)
	krachten.resize(s.links.size())
	var i := 0
	for id: int in s.ids():
		boten[id]["phys"].trek = [[Sleep.BOEG, f[id][0]], [Sleep.HEK, f[id][1]]]
		var oud: Vector3 = krachten[i] if krachten[i] != null else Vector3.ZERO
		krachten[i] = oud.lerp(-(f[id][0] as Vector3), 1.0 / NetProtocol.STAND_ELKE)
		i += 1
	return f["thor"]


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


## Terug naar het begin. Wie de Thor, de Avontuur, de Baldur of een RIB vaart, ligt daarmee weer in de box; anders gaat je vlet naar
## de startplek op het water.
func reset(id: int) -> void:
	if id == stuurman:
		zet_thor_thuis()
		thor_vast = false
		return
	if id == avontuur_man:
		avontuur_naar_huis()
		avontuur_man = id
		_avontuur_tik = tik
		zet_vast()
		return
	if id == baldur_man:
		baldur_naar_huis()
		baldur_man = id
		_baldur_tik = tik
		zet_vast()
		return
	if bemant_rib(id):
		var l := haven.site.rib_launch()
		var q: Vector2 = l["p"]
		var koers := float(l["hdg"])
		var bezet := _boot_plekken().any(func(p: Vector2) -> bool: return p.distance_to(q) < haven.site.rib_ruimte)
		for ander: int in ribs:
			var p: Vector3 = ribs[ander]["phys"].pos
			bezet = bezet or ander != id and Vector2(p.x, p.z).distance_to(q) < 3.0
		if bezet:
			q = _rib_plek(q)
			var g := lake.land_grad(q.x, q.y)
			koers = atan2(-g.x, g.y) if g.length() > 1e-4 else koers
		ribs[id]["phys"].reset_state(q.x, q.y, koers, 0.02)
		ribs[id]["om"] = 0.0
		boten[id]["resets"] = (int(boten[id]["resets"]) + 1) & 0xFF
		return
	_van_sleep(id)
	var b: Dictionary = boten[id]
	b["moor"] = {}
	b["neus"] = {}
	b["phys"].trek = []
	b["droog"] = false
	b["kaal"] = false
	haven.binnen(id, -1)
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
	b["phys"].meter.wis()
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
		uit.append({"a": m - f, "b": m + f, "r": BoatPhysics.HULL_HALF_BEAM, "v": Vector2(v.x, v.z), "boot": true, "mat": "vlet"})
	return uit


func stap() -> void:
	tik += 1
	if not _wind_straks.is_empty() and tik >= int(_wind_straks["tik"]):
		windstand = _wind_straks["stand"]
		zet_wind(env, lake, windstand, _wind_straks["van"])
		_wind_straks = {}
	zet_klok(env, tik)
	havens.klok = env.sim_time
	golven.op(tik)
	var werk := []
	var standen := _varend()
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
		if ribs.has(id):
			var om := vast + stootranden(standen, 0) + rand_thor
			for ander: int in rand_rib:
				if ander != id:
					om.append(rand_rib[ander])
			_stap_rib(id, om)
		if bool(b["droog"]):
			continue
		if aan_het_roer(id):
			b["vaar"] = b["laatste"]
		else:
			b["vaar"] = (b["vaar"] as Dictionary).merged({"rudder": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "wrik": 0.0, "wrikstand": false, "bailing": false,
				"free_helm": gesleept(id)}, true) if not (b["vaar"] as Dictionary).is_empty() else b["laatste"].merged({"rudder": 0.0}, true)
		b["phys"].obstacles = stootranden(standen, id) + rand_thor + rand_rib.values()
		b["phys"].fleet = vloot(standen, id)
		b["phys"].hydro.extra_wh = (golven.voelers["vlet%d" % id] as GolfSporen.Voeler).nu
		werk.append(b)
	_boot_stappen += mini(werk.size(), 1)
	if werk.size() > 1 and _boot_stappen > INLOPEN:
		var g := WorkerThreadPool.add_group_task(func(i: int) -> void: _stap_boot(werk[i]), werk.size(), -1, true)
		WorkerThreadPool.wait_for_group_task_completion(g)
	else:
		for b: Dictionary in werk:
			_stap_boot(b)
	if met_thor:
		_stap_thor(stootranden(standen, 0) + rand_rib.values())
	for id: int in boten:
		var p: BoatPhysics = boten[id]["phys"]
		if p.pos.y < -3.0 or not p.pos.is_finite() or not is_finite(p.yaw):
			reset(id)
	vletten.stap(boten, haven.liggers, haven.van)
	_stap_golven()


## Vijf keer per seconde laat elke varende boot zijn druk op het water achter. Wat elke boot daarvan voelt, rekenen we in
## stukjes uit, elke stap één.
func _stap_golven() -> void:
	if tik % GolfSporen.DRUK_ELKE == 0:
		_golf_slag()
	var wie := golven.voelers.keys().filter(func(id: String) -> bool: return (golven.voelers[id] as GolfSporen.Voeler).bezig())
	_golf_stappen += mini(wie.size(), 1)
	if wie.size() > 1 and _golf_stappen > INLOPEN:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: golven.reken(wie[i]), wie.size(), -1, true))
	else:
		for id: String in wie:
			golven.reken(id)


func _golf_slag() -> void:
	golven.ruim(tik)
	for id: int in boten:
		if bool(boten[id]["droog"]):
			continue
		var p: BoatPhysics = boten[id]["phys"]
		var v := p.get_world_velocity()
		golven.druk_vlet("vlet%d" % id, tik, p.get_boat_transform(), Vector2(v.x, v.z), p.phi, p.hydro.total_mass, p.soort)
		golven.voel_vlet("vlet%d" % id, tik, p)
	for id: int in ribs:
		var r: RibPhysics = ribs[id]["phys"]
		golven.druk_rib("rib%d" % id, tik, r.drukken(), r.pos, r.vel, r.forward())
		golven.voel_rib("rib%d" % id, tik, r)
	if met_thor and not thor_vast:
		golven.druk_thor("thor", tik, thor)
		golven.voel_thor("thor", tik, thor)
	if baldur_man != 0:
		golven.druk_baldur("baldur", tik, baldur)


func _stap_boot(b: Dictionary) -> void:
	var p: BoatPhysics = b["phys"]
	if not (b["moor"] as Dictionary).is_empty() and p.trek.is_empty():
		houd_vast(p, b["moor"], NetProtocol.TIK)
	elif not (b["neus"] as Dictionary).is_empty():
		p.trek = NeusLijn.trek(p, b["neus"])
	p.step(b["vaar"], env, lake, NetProtocol.TIK)


## De vletten in het water: [id, positie, vooruit, snelheid].
func _varend() -> Array:
	var uit := []
	for id: int in boten:
		if bool(boten[id]["droog"]):
			continue
		var p: BoatPhysics = boten[id]["phys"]
		uit.append([id, p.pos, p.get_forward_xz(), p.get_forward_xz() * p.u - p.get_right_xz() * p.v])
	return uit


func _standranden() -> Array:
	return stootranden(_varend(), 0)


func pak_standen() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(6 + boten.size() * NetProtocol.STAND_BYTES)
	b.encode_u8(0, NetProtocol.STAND)
	b.encode_u32(1, tik)
	b.encode_u8(5, boten.size())
	var o := 6
	for id: int in boten:
		var x: Dictionary = boten[id]
		var s := NetProtocol.stand_van(x["phys"])
		s["onbemand"] = onbemand(id)
		s["droog"] = x["droog"]
		s["kaal"] = x["kaal"]
		s["neuslijn"] = not (x["neus"] as Dictionary).is_empty()
		s["wrikstand"] = bool((x["vaar"] as Dictionary).get("wrikstand", false))
		NetProtocol.pak_stand(b, o, id, x["resets"], x["marge"], s)
		o += NetProtocol.STAND_BYTES
	b.append(int(met_thor))
	if met_thor:
		b.append_array(NetProtocol.pak_thor(stuurman, thor_resets, boten[stuurman]["marge"] if stuurman != 0 else 0, thor_vast,
			NetProtocol.thor_stand_van(thor), sleep, _krachten))
	return b


## Het tweede bericht van dezelfde stap: de RIB's, de lopers, de botenkar en de Avontuur.
func pak_los() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(6)
	b.encode_u8(0, NetProtocol.LOS)
	b.encode_u32(1, tik)
	b.encode_u8(5, ribs.size())
	for id: int in ribs:
		b.append_array(NetProtocol.pak_rib(id, boten[id]["resets"], boten[id]["marge"], ribs[id]["bemand"], NetProtocol.rib_stand_van(ribs[id]["phys"])))
	var lopers := boten.keys().filter(func(id: int) -> bool: return not (boten[id]["loper"] as Dictionary).is_empty() and aan_het_roer(id) and id != avontuur_man and id != baldur_man)
	b.append(lopers.size())
	for id: int in lopers:
		b.append_array(NetProtocol.pak_los_loper(id, boten[id]["loper"]))
	var rest := PackedByteArray()
	rest.resize(21)
	rest.encode_s32(0, kar["wie"])
	rest.encode_u8(4, int(bool(kar["vrij"])))
	rest.encode_float(5, kar["a"])
	rest.encode_float(9, kar["d"])
	rest.encode_float(13, kar["hoek"])
	rest.encode_s32(17, avontuur_man)
	b.append_array(rest)
	b.append_array(NetProtocol.pak_avontuur(NetProtocol.avontuur_stand_van(avontuur, avontuur_vast, avontuur_lijnen)))
	var wie := PackedByteArray()
	wie.resize(4)
	wie.encode_s32(0, baldur_man)
	b.append_array(wie)
	b.append_array(NetProtocol.pak_baldur(NetProtocol.baldur_stand_van(baldur, baldur_vast)))
	b.append_array(NetProtocol.pak_lijnen(sleep_baldur, _krachten_baldur))
	return b
