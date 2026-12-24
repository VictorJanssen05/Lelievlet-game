class_name SchroefBronnen
extends RefCounted
## Welke schroeven er draaien, voor het schroefwater (Schroefwater). Rekent met wat iedereen van een boot weet (handel, toeren
## en vaart), dus bij samen zeilen zie je hetzelfde achter de boten van de anderen.


static func van(main: Node) -> Array:
	var uit: Array = []
	if main.tender != null and main.tender.active:
		uit.append(rib("rib", main.tender.rib))
	for m: BaldurMode in main.motorboten:
		uit.append(rib(m.soort, m.ship, m.soort))
	if main.thor != null:
		uit.append(thor("thor", main.thor.ship))
	if main.wachtschip != null:
		uit.append(avontuur("avontuur", main.wachtschip.ship))
	if main.net_spel != null:
		uit.append_array(main.net_spel.schroeven())
	return uit


## De RIB of een motorboot (Bijboot.SOORTEN).
static func rib(id: String, r: RibPhysics, soort := "rib") -> Dictionary:
	var lucht := r.airborne and r.speed > 0.5
	return buitenboord(id, soort, r.get_transform(), r.schroef(), 0.0 if lucht or r.on_land else r.throttle, r.uitslag(), r.vel, r.vent, r.turbo)


static func buitenboord(id: String, soort: String, xf: Transform3D, plek: Vector3, gas: float, hoek: float, vel: Vector3, vent := 0.0, turbo := false) -> Dictionary:
	var vaart := vel.dot(xf.basis.x)
	var kracht := 0.0
	var stil: float = Schroefwater.SOORT[soort]["vol"]      # trekkracht bij stilstand
	if gas > 0.0:
		var vol := RibPhysics.T_TURBO if turbo else stil
		var watt := RibPhysics.P_TURBO if turbo else RibPhysics.P_MAX * stil / RibPhysics.T_STATIC
		kracht = gas * minf(vol, watt * RibPhysics.PROP_EFF / maxf(absf(vaart), 0.5))
	else:
		kracht = gas * stil * RibPhysics.REVERSE_FRAC
	return Schroefwater.bron(id, soort, xf * plek, kracht, xf.basis * Vector3(cos(hoek), 0.0, -sin(hoek)), vaart, vent)


static func thor(id: String, s: ThorPhysics) -> Dictionary:
	var kracht := _stuw(s.lever, ThorPhysics.NEUTRAL, s.rpm / 60.0 / ThorPhysics.GEAR, s.u * (1.0 - ThorPhysics.WAKE), ThorPhysics.PROP_D, ThorPhysics.KT0, ThorPhysics.J_T)
	return Schroefwater.bron(id, "thor", s.get_transform() * Vector3(ThorPhysics.PROP_X, ThorPhysics.PROP_Y, 0.0), kracht, _achter_roer(s.forward(), s.starboard(), s.rudder, kracht), s.u)


static func avontuur(id: String, s: WachtschipPhysics) -> Dictionary:
	var kracht := _stuw(s.lever, WachtschipPhysics.NEUTRAL, s.rpm / 60.0 / WachtschipPhysics.GEAR, s.u * (1.0 - WachtschipPhysics.WAKE), WachtschipPhysics.PROP_D, WachtschipPhysics.KT0, WachtschipPhysics.J_T)
	return Schroefwater.bron(id, "avontuur", s.get_transform() * (s.vorm["prop_pos"] as Vector3), kracht, _achter_roer(s.forward(), s.starboard(), s.rudder, kracht), s.u)


## Stuwkracht uit de schroefkromme, zoals in de fysica van de schepen.
static func _stuw(handel: float, neutraal: float, n: float, va: float, d: float, kt0: float, j_t: float) -> float:
	if absf(handel) < neutraal or n < 0.05:
		return 0.0
	var j := va / (n * d) * signf(handel)
	var kt := kt0 * (1.0 - j / j_t) if j >= 0.0 else kt0 * (1.0 - 0.4 * j)
	return signf(handel) * maxf(kt, 0.0) * 1000.0 * n * n * pow(d, 4.0)


## Vooruit staat het roer in de straal en buigt hem om (ruim de helft van de roerhoek). Achteruit niet.
static func _achter_roer(voor: Vector3, stuurboord: Vector3, roer: float, kracht: float) -> Vector3:
	var a := roer * 0.6 if kracht > 0.0 else 0.0
	return voor * cos(a) - stuurboord * sin(a)
