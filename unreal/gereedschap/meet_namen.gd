extends SceneTree
## Wat het naamfilter van Godot van duizenden namen vindt, voor zeilkern/net/test_namen.cpp. De namen komen uit tests/test_naamfilter.gd.
## Run: godot --headless --path . --script res://unreal/gereedschap/meet_namen.gd -- uit=/tmp/zeilkern

const Test := preload("res://tests/test_naamfilter.gd")

func _initialize() -> void:
	var map := "/tmp/zeilkern"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("uit="):
			map = a.trim_prefix("uit=")
	var namen: Array = Test.GEWOON + Test.SPELERS + Test.LEK + Test.GETIK
	for v: String in Test.VOOR:
		for w: String in Test.NA:
			namen.append("%s %s" % [v, w])
			namen.append(v + w.to_lower())
	NaamFilter.ongepast("")
	for f: String in ["ernstig", "samenstelling", "heel_woord", "combinaties"]:
		for r in NaamFilter._regels(NaamFilter.MAP + "eigen_%s.txt" % f):
			namen.append_array(_vermom(r[0].replace("+", " ")))
	for b: String in NaamFilter.BRON:
		for r in NaamFilter._regels(NaamFilter.MAP + "bron_%s.txt" % b):
			namen.append(r[0].to_upper())
	var f := FileAccess.open(map + "/namen_godot.txt", FileAccess.WRITE)
	for n: String in namen:
		f.store_line("%s\t%d\t%s" % [n, int(NaamFilter.ongepast(n)), NaamFilter.oordeel_speler(n)])
	print("%d namen" % namen.size())
	quit()


func _vermom(w: String) -> Array:
	var uit := [w, w.capitalize(), w[0] + " " + w.substr(1), " ".join(w.split("")), ".".join(w.split("")), char(0x200B).join(w.split("")), w + "boot", "super" + w, "De %s 3" % w,
		w + w.right(1).repeat(3), w.reverse(), w.substr(1) + w[0]]
	for t: Dictionary in [Test.LEET, Test.DUBBELGANGER, {"a": "@", "s": "$", "i": "!", "e": "€"}, {"a": "Ä", "e": "Ë", "i": "Ï", "o": "Ö", "u": "Ü", "n": "Ñ", "c": "Ç"}, {"g": "q", "u": "v", "i": "j"}]:
		var u := ""
		for c in w:
			u += t.get(c, c)
		uit.append(u)
	return uit
