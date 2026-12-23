class_name RouteGids
extends Node
## Onderweg naar de Coolhaven: legt de mast plat bij een lage brug als de zeilen gestreken zijn, en zegt wat er aankomt
## (een te lage brug, of hoe je door de sluis komt).

const BRUG_ZEG := 45.0        # m
const MAST_PLAT := 28.0       # m van de brug: hier gaat een kale mast omlaag
const STRIJKTIJD := 3.0       # s
const HOEK := 1.42            # rad achterover

var _phys: BoatPhysics
var _env: EnvState
var _zeg: Callable
var _scharnier: Node3D
var _groep: Node3D            # de boot waar het scharnier in zit (de speler kan van boot wisselen)
var plat := 0.0               # 0 staat, 1 ligt
var _t := 0.0
var _dicht := false
var _brug_gezegd: Variant = null
var _sluis_gezegd: Array = []
var _main: Node


func setup(main: Node, phys: BoatPhysics, env: EnvState, zeg: Callable) -> void:
	name = "RouteGids"
	_main = main
	_phys = phys
	_env = env
	_zeg = zeg


## Mast en windvaan aan één scharnier bij de mastvoet hangen; de giek blijft waar hij is. De stagen gaan los als de mast ligt.
static func maak_scharnier(boot: Dictionary) -> Node3D:
	var delen: Array = (boot["parts"] as Dictionary).get("mast_delen", [])
	if delen.is_empty():
		return null
	var vaan: Dictionary = boot["parts"]["vane"]
	vaan["plek"] = (vaan["root"] as Node3D).position      # de wind op de top blijft op de goede plek gerekend
	var s := Node3D.new()
	s.name = "MastScharnier"
	s.position = Vector3(float(boot["parts"]["mast_x"]), 0.75, 0.0)
	(boot["group"] as Node3D).add_child(s)
	for d: Node3D in delen:
		d.reparent(s, false)
		d.position -= s.position
	return s


func update(dt: float, boot: Dictionary) -> void:
	var p := Vector2(_phys.pos.x, _phys.pos.z)
	var ver := p.x > -760.0
	if ver and _ik().x > -745.0:
		_sluis_gezegd = []
	if ver and plat <= 0.0 and _ik().x > -745.0:
		return
	_t -= dt
	if _t <= 0.0:
		_t = 0.2
		_kijk(p, ver)
	var wil := 1.0 if _dicht and maxf(_phys.main_hoist, _phys.jib_hoist) < 0.05 else 0.0
	plat = move_toward(plat, wil, dt / STRIJKTIJD)
	if _groep != boot["group"]:
		_groep = boot["group"]
		_scharnier = _groep.get_node_or_null("MastScharnier")
		if _scharnier == null:
			_scharnier = maak_scharnier(boot)
	if _scharnier != null:
		_scharnier.rotation.z = smoothstep(0.0, 1.0, plat) * HOEK
		if boot["parts"].has("verstaging"):
			(boot["parts"]["verstaging"] as Node3D).visible = plat <= 0.0


func _kijk(p: Vector2, ver: bool) -> void:
	var b := {} if ver else Vaarroute.brug_bij(p, BRUG_ZEG)
	_dicht = not b.is_empty() and float(b["afstand"]) < MAST_PLAT
	if b.is_empty():
		_brug_gezegd = null
	elif _brug_gezegd != b["brug"]["midden"] and maxf(_phys.main_hoist, _phys.jib_hoist) > 0.05:
		_brug_gezegd = b["brug"]["midden"]
		var hoog := ("%.1f" % float(b["brug"]["onder"])).replace(".", ",")
		_zeg.call("Lage brug, %s m doorvaart. Strijk grootzeil en fok, dan gaat de mast plat en wrik je eronderdoor." % hoog)
	_sluis()


# ------------------------------------------------------------------ sluis
## Waar je nu bent: te voet, in de RIB, op de Thor of in je vlet.
func _ik() -> Vector2:
	var p: Vector3 = _phys.pos
	if _main.walker != null and _main.walker.on_foot:
		p = _main.walker.p
	elif _main.tender != null and _main.tender.driving:
		p = _main.tender.rib.pos
	elif _main.op_schip():
		p = _main.schip_nu().ship.pos
	return Vector2(p.x, p.z)


func bij_sluis() -> int:
	return Vaarroute.knop_bij(_ik())


## Voor het actiewiel: wat doet de sluis nu?
func sluis_stand() -> String:
	var nr := bij_sluis()
	return "" if nr < 0 else ("is bezig" if _route().bezig(nr, _env.sim_time) > 0.0 else "deuren open aan de kant van " + _kant(nr, _route().schutten[nr][0]))


func _route() -> Vaarroute:
	return _main.lake.route


static func _kant(nr: int, kant: int) -> String:
	return ["de plas", "de Boezem", "de Schie"][Vaarroute.water_aan(nr, kant)]


static func _naam(nr: int) -> String:
	return ["Sluis Kralingseverlaat", "Bergsluis"][nr]


## Op de knop van de sluis drukken.
func bedien(net: NetClient) -> void:
	if net != null:
		if bij_sluis() < 0:
			_zeg.call("Vaar of loop eerst naar de sluis.")
		else:
			net.vraag_sluis()
		return
	var boten: Array = [Vector2(_phys.pos.x, _phys.pos.z)]
	if _main.tender != null and _main.tender.active:
		boten.append(Vector2(_main.tender.rib.pos.x, _main.tender.rib.pos.z))
	if _main.thor != null:
		boten.append(Vector2(_main.thor.ship.pos.x, _main.thor.ship.pos.z))
	if _main.baldur != null:
		boten.append(Vector2(_main.baldur.ship.pos.x, _main.baldur.ship.pos.z))
	var waarom := _route().schut(_ik(), _env.sim_time, boten)
	if waarom != "":
		_zeg.call(waarom)


## Zegt één keer wat je bij deze stand van de sluis kunt doen.
func _sluis() -> void:
	var p := _ik()
	var nr := Vaarroute.knop_bij(p)
	if nr < 0:
		_sluis_gezegd = []
		return
	var t := _env.sim_time
	var r := _route()
	var g := Vaarroute.gebied(p.x, p.y)
	var naar: int = r.schutten[nr][0]
	var wacht := r.bezig(nr, t)
	var fase := 0 if wacht <= 0.0 else (1 if wacht > Vaarroute.VUL + Vaarroute.OPEN else (2 if wacht > Vaarroute.OPEN else 3))
	var nu := [nr, g, naar, fase]
	if nu == _sluis_gezegd:
		return
	_sluis_gezegd = nu
	var toets := Toetsen.naam("sluis")
	var in_kolk := g >= Vaarroute.KOLK
	var zeg := ""
	match fase:
		0:
			if in_kolk:
				zeg = "%s: leg aan de kant vast (%s) en druk op %s. De deuren gaan dicht en het water gaat naar de hoogte van %s." % [_naam(nr), Toetsen.naam("losgooien"), toets, _kant(nr, 1 - naar)]
			elif Vaarroute.water_aan(nr, naar) == g:
				zeg = "%s: de deuren staan open. Strijk je zeilen, wrik de kolk in en druk dan op %s." % [_naam(nr), toets]
			else:
				zeg = "%s: aan deze kant dicht. Druk op %s, leg aan bij de steiger en wacht op groen." % [_naam(nr), toets]
		1:
			zeg = "De deuren gaan dicht. Blijf weg bij de deuren."
		2:
			if in_kolk:
				var om: float = Vaarroute.PEIL[Vaarroute.water_aan(nr, naar)] - Vaarroute.PEIL[Vaarroute.water_aan(nr, 1 - naar)]
				zeg = "Het water %s %s m." % ["stijgt" if om > 0.0 else "zakt", ("%.2f" % absf(om)).replace(".", ",")]
	if zeg != "":
		_zeg.call(zeg)
