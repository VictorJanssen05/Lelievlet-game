extends SceneTree
## Headless test: elke schram die BootSchade.maak_schade maakt, is te repareren. Voor een paar honderd zaden sta je naast
## de boot in de loods en veeg je over de plek; het vizier (BootSchade.raak) moet dan genoeg vakjes onder je hand krijgen.
## Run: godot --headless --path . --script res://tests/test_schrammen.gd

const ZADEN := 300
const STAP := 0.31                # s tussen twee meetpunten van de veeg
const PUNTEN := 90

var _fails := 0
var s: BootSchade


func _check(ok: bool, wat: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", wat)
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


## Welk deel van de plek komt onder je hand als je er in de loods naast staat (0..1)?
func _bereik(k: KlusPlek, oog_y: float) -> float:
	var oog := Vector3(k.p.x, oog_y, k.p.z) + (k.n * Vector3(1, 0, 1)).normalized() * 0.85
	var straal := 0.9 * KlusPlek.KWAST_R / (2.0 * k.r)      # iets krap: aan de rand van je hand gaat het langzamer
	var geraakt := PackedVector2Array()
	for i in PUNTEN:
		var t := i * STAP
		var op := k.p + k.t * k.r * 0.84 * sin(t * 2.6) + k.b() * k.r * 0.5 * sin(t * 0.9)
		var h := s.raak(oog, (op - oog).normalized(), KlusMode.BEREIK, k)
		if h.get("plek") == k:
			geraakt.append(h["uv"])
	var goed := 0
	for i in k._doet_mee:
		var q := Vector2(i % KlusPlek.N + 0.5, i / KlusPlek.N + 0.5) / KlusPlek.N
		for u in geraakt:
			if u.distance_squared_to(q) < straal * straal:
				goed += 1
				break
	return float(goed) / maxi(1, k.grootte())


## Maak voor elk zaad één schram met maak(zaad) en kijk of je hem kunt repareren.
func _zaden(wat: String, boot: int, maak: Callable) -> void:
	s._wissel(boot)
	var oog_y := MaasgroepSite.QUAY_H + KlusMode.OOG - LoodsMode.boot_y(Vloot.soort(boot))
	var geen := 0
	var mis := 0
	var slechtst := 1.0
	for zaad in ZADEN:
		s.plekken.clear()
		s._rng.seed = zaad
		var k: KlusPlek = maak.call(zaad)
		if k == null:
			geen += 1
			continue
		var deel := _bereik(k, oog_y)
		slechtst = minf(slechtst, deel)
		if deel < KlusPlek.GENOEG:
			mis += 1
			if mis <= 5:
				print("    zaad %d: %.0f%% van %s bij %s, normaal %s, %d vakjes" % [zaad, deel * 100.0, k.zone, k.p, k.n, k.grootte()])
		s._weg(k)
	s.plekken.clear()
	_check(geen == 0 and mis == 0, "%s: %d zaden, %d zonder schram, %d niet te repareren (minstens %.0f%% bereikbaar)" % [wat, ZADEN, geen, mis, slechtst * 100.0])


func _run() -> void:
	print("=== Elke schram is te repareren ===")
	var gs: Node = root.get_node_or_null("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	var m := current_scene
	m.set_process(false)
	s = m.klus.schade
	var vlet: int = m.haven.mijn
	for zone: String in ["geel", "rood", "beige"]:      # dezelfde klap als in test_klussen
		_zaden("vlet, %s bij x -0,6" % zone, vlet, func(_z: int) -> KlusPlek: return s.maak_schade(-0.6, 1.0, 1.6, zone))
	var rondom := func(z: int) -> KlusPlek: return s.maak_schade(-2.4 + 4.85 * fmod(z * 0.618, 1.0), 1.0 if z % 2 == 0 else -1.0, 0.6 + 1.8 * fmod(z * 0.377, 1.0))
	_zaden("vlet, rondom", vlet, rondom)
	_zaden("schouw, rondom", Vloot.KEUS + 3, rondom)
	# een schram op de onderrand die al in een oud bestand stond
	s._wissel(vlet)
	var oud := KlusPlek.laad({"zone": "geel", "p": [-0.586368, 0.20827, 0.87358], "n": [-0.081489, -0.861227, 0.501644], "r": 0.207, "zaad": 7, "stap": 0})
	s.plekken.assign([oud])
	_check(s._toon(oud) and _bereik(oud, MaasgroepSite.QUAY_H + KlusMode.OOG - LoodsMode.BOOT_Y) >= KlusPlek.GENOEG, "ook een eerder opgeslagen schram op de onderrand")
	print("DONE %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)
