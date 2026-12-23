class_name RouteGids
extends Node
## Onderweg naar de Coolhaven: legt de mast plat bij een lage brug als de zeilen gestreken zijn, en zegt wat er aankomt
## (een te lage brug, of een sluis die nog dicht is).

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
var _sluis_gezegd := -1


func setup(phys: BoatPhysics, env: EnvState, zeg: Callable) -> void:
	name = "RouteGids"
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
	if ver and plat <= 0.0:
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
	var nu := -1
	for s: Dictionary in Vaarroute.sluizen:
		for kant in 2:
			var d: Vector2 = s["a"] if kant == 0 else s["b"]
			if d.distance_to(p) < 18.0:
				nu = int(s["nr"]) * 2 + kant
				var w := Vaarroute.wachttijd(s, kant, _env.sim_time)
				if nu != _sluis_gezegd and w > 0.0:
					_zeg.call("%s: de deuren gaan over %d s open. Wacht op groen." % ["Bergsluis" if int(s["nr"]) == 1 else "Sluis Kralingseverlaat", ceili(w)])
	_sluis_gezegd = nu
