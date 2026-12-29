class_name BijbootPhysics
extends BaldurPhysics
## De Whaly en de Animal van de zeilschool: zelfde krachten als de Baldur (waterdruk per paneel van de echte romp, planeerlift,
## wrijving, golfweerstand), met hun eigen romp, gewicht en motor uit Bijboot.MATEN. Ze hebben geen vinnen.
##
## Whaly: 4,35 m kunststof, 329 kg met stuurman, Mercury 15 pk. Animal: 5 m aluminium, 300 kg met stuurman, Yamaha 25 pk;
## Victor (2026-12-24): die haalt 60 km/u.


func _init(soort_ := Bijboot.WHALY) -> void:
	soort = soort_
	super()


func _build_points() -> void:
	var m: Dictionary = Bijboot.MATEN[soort]
	var k := Bijboot.kop(soort)
	massa_kg = float(k["kg"])
	lang = m["lang"]
	breed = m["breed"]
	statisch = m["stuw"]
	vermogen = m["vermogen"]
	schroef_eta = m["eta"]
	kantel_vrij = m["kantel"]
	kantel = kantel_vrij
	staart = m["staart"]
	lucht = m["lucht"]
	c_zuig = m["zuig"]
	c_wrijf = m["wrijf"]
	c_grip = m["grip"]
	c_zij = m["zij"]
	poot = m["poot"]
	rem_los = 0.0
	uitloop = 0.0
	lang_demp = 1.0
	klap = 0.0
	golf_lang = m["wl_lang"]
	golf_deel = m["golf"]
	inertia_body = m["traagheid"]
	vinnen = false
	_druk.resize(SECTIES)
	_pts.clear(); _nrm.clear(); _area.clear(); _paneel_v.clear(); _vin.clear()
	schroef_plek = Bijboot.plek(soort, m["klem"]) + Buitenboordmotor.schroef_vanaf_klem(m["motor_schaal"], m["motor_langer"])
	_lees_huid(k)
