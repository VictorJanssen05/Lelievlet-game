extends SceneTree
## De golven die boten van elkaar voelen (scripts/physics/golf_sporen.gd): dezelfde hoogte als het getekende veld,
## op server en speler gelijk, geen eigen golf op een rechte koers, en snel genoeg voor een volle server.

const TIK := 1.0 / 60.0
var fails := 0


func _ok(c: bool, msg: String) -> void:
	print("  [%s] %s" % ["PASS" if c else "FAIL", msg])
	if not c:
		fails += 1


func _xf(p: Vector2, richting: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -richting), Vector3(p.x, 0.0, p.y))


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	GolfSporen.laad()
	_vorm()
	_zelfde_als_beeld()
	_eigen()
	_varend_en_voelen()
	_dieper()
	_server_en_speler()
	_tempo()
	print("=== DONE: %d failure(s) ===" % fails)
	quit(1 if fails > 0 else 0)


func _vorm() -> void:
	for h in [0.0, 10.0, 25.0]:
		var schouw := 0.0
		for b in GolfSporen.vlet_bronnen(Transform3D.IDENTITY, deg_to_rad(h), 950.0, BootType.SCHOUW):
			schouw += b.z
		_ok(absf(schouw - 0.95) < 0.001, "schouw %d graden: idem (%.3f m³)" % [h, schouw])
		var som := 0.0
		for b in GolfSporen.vlet_bronnen(Transform3D.IDENTITY, deg_to_rad(h), 900.0):
			som += b.z
		_ok(absf(som - 0.9) < 0.001, "vlet %d graden: de druk is precies zijn gewicht (%.3f m³)" % [h, som])


## Een vlet vaart langs een stilliggende: vergelijk met de som van het getekende veld.
func _zelfde_als_beeld() -> void:
	var green := FileAccess.get_file_as_bytes(BoatWaves.GREEN_BIN).to_float32_array()
	var bw := BoatWaves.new()
	root.add_child(bw)
	bw.setup(64)
	var g := GolfSporen.new()
	g.voelers["stil"] = GolfSporen.voeler_vlet()
	var hier := _xf(Vector2.ZERO, 0.0)
	var top := 0.0
	var fout := 0.0
	var n := 0
	for tik in range(12, 60 * 30, 12):
		var t := tik * TIK
		var p := Vector2(-30.0 + 2.3 * t, 4.0)
		var xf := _xf(p, 0.0)
		g.druk_vlet("varend", tik, xf, Vector2(2.3, 0.0), 0.0, 900.0)
		# het beeld drukt ook op dezelfde tijden
		bw.update(t, p, [{"id": "self", "press": GolfSporen.vlet_bronnen(xf, 0.0, 900.0), "vel": Vector2(2.3, 0.0)}])
		var w: GolfSporen.Voeler = g.voelers["stil"]
		g.voel("stil", tik, hier, Vector2.ZERO, 0.0)
		if p.x > 8.0:      # de jongste drukken liggen dan ver genoeg weg
			for i in [0, 7, 14]:
				var l := w.punt(i)
				var a := bw.height_at(l, t, green)
				top = maxf(top, absf(a))
				fout = maxf(fout, absf(a - w.vorig[i]))
				n += 1
	_ok(n > 50 and top > 0.01 and fout < 0.10 * top + 0.001, "zelfde golf als in beeld: top %.1f cm, grootste verschil %.2f cm" % [top * 100.0, fout * 100.0])
	bw.free()


func _eigen() -> void:
	var g := GolfSporen.new()
	g.voelers["a"] = GolfSporen.voeler_vlet()
	var p := Vector2.ZERO
	var r := 0.0
	var recht := 0.0
	var bocht := 0.0
	for tik in range(12, 60 * 40, 12):
		if tik > 60 * 25:
			r += deg_to_rad(20.0) * 0.2
		var v := Vector2.from_angle(r) * 2.2
		p += v * 0.2
		g.druk_vlet("a", tik, _xf(p, r), v, 0.0, 900.0)
		g.voel("a", tik, _xf(p, r), v, 0.0, true)
		for h in g.voelers["a"].volgend:
			if tik > 60 * 25:
				bocht = maxf(bocht, absf(h))
			else:
				recht = maxf(recht, absf(h))
	_ok(recht < 0.001, "rechtdoor voelt een vlet zijn eigen golven niet (%.2f mm), dat is de golfweerstand" % (recht * 1000.0))
	_ok(bocht > 0.002 and bocht < 0.15, "in een bocht wel (%.1f mm)" % (bocht * 1000.0))


## Elke boot maakt golven en elke boot beweegt erop.
func _varend_en_voelen() -> void:
	var env := EnvState.new()
	env.wind_speed = 0.0
	env.rebuild_waves()
	var bronnen := {
		"Avontuur": [GolfSporen.avontuur_bronnen(_avontuur(2.8)), 2.8, false, 0.0],
		"Thor": [[], 3.4, false, 0.0], "vlet": [[], 2.3, false, 0.0], "RIB": [[], 9.0, true, 0.0]}
	for naam: String in bronnen:
		var g := GolfSporen.new()
		var rib := RibPhysics.new()
		rib.reset_state(0, 0, 0.0, 0.05)
		rib.golf = GolfSporen.voeler_rib()
		g.voelers["rib"] = rib.golf
		env.sim_time = 0.0
		for i in 600:
			rib.step(env, null, TIK)
		var y0 := rib.pos.y
		var vaart: float = bronnen[naam][1]
		var hoog := 0.0
		var beweegt := 0.0
		for tik in range(1, 60 * 26):
			g.op(tik)
			rib.step(env, null, TIK)
			env.sim_time += TIK
			if tik % 12 == 0:
				var xf := _xf(Vector2(-vaart * 13.0 + vaart * tik * TIK, 9.0 if naam == "Avontuur" else 5.0), 0.0)
				var v := Vector2(vaart, 0.0)
				var m := Vector2(xf.origin.x, xf.origin.z)
				match naam:
					"vlet": g.druk_vlet("b", tik, xf, v, 0.0, 900.0)
					"Thor": g.druk("b", tik, BoatWaves.generic_sources(xf, 3.48 * 0.72, ThorPhysics.LWL), v, 0.0, m)
					"RIB":
						var m3 := PackedFloat32Array([0.1, 0.08, 0.03, 0.0, 0.0, 0.0, 0.0])
						g.druk("b", tik, RibPhysics.bronnen_uit(xf, m3), v, 0.0, m, true)
					"Avontuur":
						var a := _avontuur(vaart)
						a.pos = xf.origin
						a.yaw = 0.0
						g.druk_avontuur("b", tik, a)
				g.voel_rib("rib", tik, rib)
				for h in rib.golf.volgend:
					hoog = maxf(hoog, absf(h))
			beweegt = maxf(beweegt, absf(rib.pos.y - y0))
		_ok(hoog > 0.005 and hoog < 0.45 and beweegt > 0.002, "%s op %.1f m/s: golf %.1f cm bij een RIB ernaast, die %.1f cm op en neer gaat" % [naam, vaart, hoog * 100.0, beweegt * 100.0])


func _avontuur(vaart: float) -> WachtschipPhysics:
	var a := WachtschipPhysics.new()
	a.u = vaart
	return a


func _dieper() -> void:
	var top := {}
	for diep in [0.0, 0.35, 1.0]:
		var g := GolfSporen.new()
		g.voelers["x"] = GolfSporen.Voeler.new(2.0, 1.0, diep)
		var m := 0.0
		for tik in range(12, 60 * 30, 12):
			g.druk_vlet("b", tik, _xf(Vector2(-30.0 + 2.3 * tik * TIK, 6.0), 0.0), Vector2(2.3, 0.0), 0.0, 900.0)
			g.voel("x", tik, Transform3D.IDENTITY, Vector2.ZERO, 0.0)
			for h in g.voelers["x"].volgend:
				m = maxf(m, absf(h))
		top[diep] = m
	_ok(top[0.35] < top[0.0] and top[1.0] < top[0.35], "dieper onder water voel je de golf minder (%.1f, %.1f, %.1f mm)" % [top[0.0] * 1000, top[0.35] * 1000, top[1.0] * 1000])


## Een volle server: acht vletten dicht bij elkaar, allemaal in een bocht.
func _tempo() -> void:
	var g := GolfSporen.new()
	for i in 8:
		g.voelers[str(i)] = GolfSporen.voeler_vlet()
	var duur := 0
	var n := 0
	var ergst := 0
	for tik in range(1, 60 * 30):
		var t0 := Time.get_ticks_usec()
		if tik % 12 == 0:
			var r := tik * TIK * 0.1
			for i in 8:
				g.druk_vlet(str(i), tik, _xf(Vector2(i * 7.0, 0.0) + Vector2.from_angle(r - PI / 2.0) * 20.0, r), Vector2.from_angle(r) * 2.0, 0.1, 900.0)
			for i in 8:
				g.voel(str(i), tik, _xf(Vector2(i * 7.0, 0.0) + Vector2.from_angle(r - PI / 2.0) * 20.0, r), Vector2.from_angle(r) * 2.0, -0.1, true)
		for i in 8:
			g.reken(str(i))
		if tik > 60 * 20:
			duur += Time.get_ticks_usec() - t0
			ergst = maxi(ergst, Time.get_ticks_usec() - t0)
			n += 1
	var ms := duur / 1000.0 / n
	print("    acht vletten samen: %.2f ms per stap op één kern (ergste stap %.1f ms)" % [ms, ergst / 1000.0])
	_ok(ms < 40.0, "snel genoeg voor een volle server")


## De server rekent met de echte boten, een speler met berichten die een tijdje onderweg zijn. Toch moeten ze op dezelfde
## stap hetzelfde water voelen. Hier varen een vlet, een RIB en de Thor vlak langs onze eigen vlet.
func _server_en_speler() -> void:
	var w := NetWereld.new()
	w.zet_wind(w.env, w.lake, 0, 0.0)
	for id in [1, 2, 3, 4]:
		w.nieuwe_boot(id)
	w.neem_rib(3)
	w.neem_thor(4)
	var c := NetClient.new()
	c.mijn_id = 1
	for id in [1, 2, 3, 4]:
		c.spelers[id] = {}
	var plek := w.lake.oefen_punt
	w.boten[1]["phys"].reset_state(plek.x, plek.y, 0.0)
	w.boten[2]["phys"].reset_state(plek.x + 5.0, plek.y + 14.0, 0.0)
	w.ribs[3]["phys"].reset_state(plek.x - 6.0, plek.y + 60.0, 0.0, 0.02)
	w.thor.pos = Vector3(plek.x - 8.0, 0.0, plek.y + 30.0)
	w.thor.yaw = PI * 0.5
	w.thor.u = 3.0
	c._golf_soort = "vlet"
	c.golven.voelers["ik"] = GolfSporen.voeler_vlet()
	var post := []      # [aankomst, bericht]
	var top := 0.0
	var fout := 0.0
	var mijn: BoatPhysics = w.boten[1]["phys"]
	for i in 60 * 24:
		w.boten[2]["phys"].u = 2.2
		w.boten[3]["laatste"]["lever"] = 0.6
		w.thor.u = maxf(w.thor.u, 3.0)
		w.stap()
		c.tik = w.tik
		var wc: GolfSporen.Voeler = c.golven.voelers["ik"]
		wc.op(c.tik)
		if i > 60 * 6:
			var ws: GolfSporen.Voeler = w.golven.voelers["vlet1"]
			for j in 15:
				top = maxf(top, absf(ws.nu[j]))
				fout = maxf(fout, absf(ws.nu[j] - wc.nu[j]))
		if w.tik % 3 == 0:
			post.append([w.tik + 12, w.pak_standen(), w.pak_los()])
		while not post.is_empty() and post[0][0] <= w.tik:
			var ber: Array = post.pop_front()
			c._stand(ber[1])
			c._los(ber[2])
		c._golven_eigen(mijn, null, null)
		c.golven.reken("ik")
	_ok(c.golven.sporen.size() == 3, "de speler kent de golven van iedereen (%s)" % [c.golven.sporen.keys()])
	_ok(top > 0.01 and fout < 0.08 * top + 0.001, "server en speler voelen hetzelfde: top %.1f cm, grootste verschil %.2f mm" % [top * 100.0, fout * 1000.0])
	c.free()
