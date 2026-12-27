extends SceneTree
# Meet de helling en de botenloods in Godot, voor zeilkern/spel/test_helling.cpp: trekkracht, waar de kar past, muren, en een rit van de kar.
#   godot --headless --path . --script res://unreal/gereedschap/meet_helling.gd -- uit=/tmp/zeilkern

const DT := 1.0 / 60.0

func _initialize():
	_go.call_deferred()

func _go():
	var uit := "/tmp/zeilkern"
	for q in OS.get_cmdline_user_args():
		if q.begins_with("uit="): uit = q.trim_prefix("uit=")
	var gs: Node = root.get_node("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10: await process_frame
	var m: Node = current_scene
	m.set_process(false)
	var h: HellingMode = m.helling
	var l: LoodsMode = h.loods
	var site: MaasgroepSite = h.site
	site.losse_blokken = []
	site.losse_lijnen = []
	var data := {"nul": [site.origin.x, site.origin.y]}
	# trekkracht met een boot en leeg, en hoeveel ervan op de balken rust
	h.vast = true
	var kracht := []
	for i in 40:
		var d := lerpf(HellingKar.D_ONDER, HellingKar.D_BOVEN, i / 39.0)
		h.vast = true
		var vol := h.nodig(d)
		h.vast = false
		kracht.append([d, vol, h.nodig(d), h._gelicht(d)])
	data["kracht"] = kracht
	# past de kar hier? met de deuren open en dicht
	var past := []
	for open in [false, true]:
		site.loods_open = open
		for i in 60:
			for k in 60:
				for r in 4:
					var a := lerpf(2.0, 30.0, i / 59.0)
					var d := lerpf(-34.0, -6.0, k / 59.0)
					past.append(1 if l.past(a, d, r * PI * 0.25 + 0.1) else 0)
	data["past"] = past
	# muren voor wie er loopt
	var muur := []
	site.loods_open = true
	for i in 120:
		for k in 120:
			var w := site.to_world(lerpf(-3.0, 31.0, i / 119.0), lerpf(-51.0, 0.0, k / 119.0))
			muur.append(1 if site.blocked(w.x, w.y, 0.35) else 0)
	data["muur"] = muur
	# de kar op de rails omhoog, met een, drie en zes man
	var ritten := []
	for man in [1, 3, 6]:
		var kar := HellingKar.D_ONDER
		var v := 0.0
		var fase := 0.0
		var lijst := []
		h.vast = true
		for i in 60 * 240:
			fase += DT * 4.2
			var doel: float = minf(HellingMode.TREK_MAX, man * HellingMode.MENS_W / h.nodig(kar)) * (1.0 + 0.8 * sin(fase))
			v = lerpf(v, doel, minf(1.0, DT * 6.0))
			kar = clampf(kar - v * DT, HellingKar.D_BOVEN, HellingKar.D_ONDER)
			if i % 60 == 59: lijst.append(kar)
			if kar == HellingKar.D_BOVEN: break
		ritten.append({"man": man, "kar": lijst})
	h.vast = false
	data["ritten"] = ritten
	# een rit over het erf met vaste toetsen: rijden, draaien, tegen een muur
	site.loods_open = false
	l.vrij = true
	l.a = MaasgroepSite.SLIP_A
	l.d = HellingKar.D_BOVEN
	l.hoek = 0.0
	var rit := []
	for stuk in [["loop_achter", "", 90], ["loop_rechts", "", 180], ["loop_voor", "loop_rechts", 90], ["loop_voor", "", 150], ["loop_voor", "loop_links", 60], ["loop_voor", "", 500], ["loop_achter", "loop_links", 200], ["loop_voor", "loop_rechts", 300]]:
		for t in 2:
			if stuk[t] != "": _druk(stuk[t], true)
		for i in int(stuk[2]):
			l._rijden(DT)
			if i % 10 == 9: rit.append([l.a, l.d, l.hoek, 1 if site.loods_open else 0])
		for t in 2:
			if stuk[t] != "": _druk(stuk[t], false)
	data["rit"] = rit
	var f := FileAccess.open(uit + "/helling_godot.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "", true, true))
	f.close()
	print("helling gemeten: ", past.count(1), " van ", past.size(), " plekken passen, rit eindigt op ", rit[-1])
	quit()

func _druk(actie: String, aan: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = Toetsen.toets(actie)
	ev.physical_keycode = ev.keycode
	ev.pressed = aan
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
