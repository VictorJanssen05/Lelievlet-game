extends SceneTree
## Headless test: de opgenomen geluiden zijn er, de wind blijft zacht, en motor, stappen en botsingen reageren goed.
## Run: godot --headless --path . --script res://tests/test_geluid.gd

const NAMEN := ["wind", "water", "rib_laag", "rib_hoog", "diesel_klein", "diesel_groot_laag", "diesel_groot_hoog", "hoorn_klein", "hoorn_groot",
	"bots_zacht_1", "bots_zacht_2", "bots_zacht_3", "bots_hard_1"]

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	print("== opnames")
	var namen: Array = NAMEN.duplicate()
	for o: String in Stappen.ONDERGROND:
		namen.append_array(Stappen.ONDERGROND[o])
	for k: String in KlusGeluid.KLANK:
		if not namen.has(KlusGeluid.KLANK[k][0]):
			namen.append(KlusGeluid.KLANK[k][0])
	namen.append_array(KlusGeluid.HAMER + ["klus_bel_1"])
	var bronnen := FileAccess.get_file_as_string("res://assets/geluid/BRONNEN.md")
	for n: String in namen:
		var s := Klank.opname(n)
		_assert(s is AudioStreamOggVorbis and s.get_length() > 0.05, "%s laadt" % n)
		_assert(bronnen.contains("`%s`" % n), "%s: bron en licentie staan in BRONNEN.md" % n)
	_assert((Klank.lus("wind") as AudioStreamOggVorbis).loop and not (Klank.opname("wind") as AudioStreamOggVorbis).loop, "een lus herhaalt, de opname zelf niet")

	print("== wind en water")
	var kalm := SailingAudio.sterktes(2.0, 0.0)
	var storm := SailingAudio.sterktes(20.0, 3.0)
	_assert(kalm.x < 0.05 and storm.x > kalm.x and storm.x < SailingAudio.WIND_MAX + 0.001, "wind is bij een zuchtje bijna stil en blijft ook bij storm zacht")
	_assert(storm.y > kalm.y and kalm.y > 0.0, "water klinkt harder als je sneller vaart")

	print("== botsen")
	_assert(SailingAudio.klap_sterkte(0.1) == 0.0, "zachtjes aanleggen maakt geen klap")
	_assert(SailingAudio.klap_sterkte(2.0) > SailingAudio.klap_sterkte(0.4) and SailingAudio.klap_sterkte(9.0) <= 1.0, "harder botsen klinkt harder")

	_assert(SailingAudio.dreun_deel(0.4) == 0.0 and SailingAudio.dreun_deel(2.0) == 1.0, "zacht botsen is een tik, hard botsen een dreun")

	print("== motor")
	_assert(MotorKlank.menging(900.0, 900.0, 4500.0) == 0.0 and MotorKlank.menging(4500.0, 900.0, 4500.0) == 1.0, "stationair hoor je de lage lus, op toeren de hoge")

	print("== lopen")
	var fase := 0.0
	var nr := 0
	var stappen := 0
	MensBeweging.laad()
	for i in 600:      # 10 s stevig doorstappen
		fase = fposmod(fase + Walker.WALK_V / 60.0 * MensBeweging.fase_per_m(Walker.WALK_V), 1.0)
		if Stappen.stap_nr(fase) != nr:
			nr = Stappen.stap_nr(fase)
			stappen += 1
	_assert(stappen >= 17 and stappen <= 32, "lopen klinkt als een mens: %.1f stappen per seconde" % (stappen / 10.0))

	print("== klussen")
	_assert(KlusGeluid.slag_nr(PI + 0.01) - KlusGeluid.slag_nr(PI - 0.01) == 1, "de hamer klinkt als hij het staal raakt")
	var zonder := KlusSpullen.LIJST.filter(func(id: String) -> bool: return not KlusGeluid.KLANK.has(id) and not KlusGeluid.KLANK.has(KlusSpullen.soort(id)) and id != "hamer")
	_assert(zonder.is_empty(), "alles waarmee je klust heeft een geluid %s" % [zonder])

	print("\n%s" % ("ALLES GROEN" if _failures == 0 else "%d FOUT" % _failures))
	quit(1 if _failures > 0 else 0)
