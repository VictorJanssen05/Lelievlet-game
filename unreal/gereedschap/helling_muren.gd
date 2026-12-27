extends SceneTree
# Schrijft zeilkern/helling/muren.cpp: de gebouwen, muren en hekken van het terrein van Maasgroep 18, voor de kar en wie er meeduwt.
#   godot --headless --path . --script res://unreal/gereedschap/helling_muren.gd

func _initialize():
	var site := MaasgroepSite.new(null)
	var t := "// Gemaakt uit scripts/world/maasgroep_site.gd door gereedschap/helling_muren.gd; niet met de hand veranderen.\n#include \"terrein.h\"\n\nnamespace helling {\n\n"
	t += "extern const std::vector<Vak> VAKKEN = {\n"
	for b: Dictionary in site.buildings:
		t += "\t{%s, %s, %s, %s},      // %s\n" % [_g(b["a0"]), _g(b["a1"]), _g(b["d0"]), _g(b["d1"]), b["name"]]
	t += "};\n\nextern const std::vector<Lijn> MUREN = {\n"
	for w: Array in site.walls: t += "\t{%s, %s, %s, %s, 0.1},\n" % [_g(w[0]), _g(w[1]), _g(w[2]), _g(w[3])]
	var s := MaasgroepSite.SHED      # de deur van de groene loods blijft dicht
	t += "\t{%s, %s, %s, %s, 0.1},\n" % [_g(s["a0"]), _g(s["door_d"] - s["door_w"] * 0.5), _g(s["a0"]), _g(s["door_d"] + s["door_w"] * 0.5)]
	t += "};\n\n}  // namespace helling\n"
	var f := FileAccess.open("res://unreal/zeilkern/helling/muren.cpp", FileAccess.WRITE)
	f.store_string(t)
	f.close()
	print("vakken ", site.buildings.size(), " muren ", site.walls.size() + 1)
	quit()

func _g(x: float) -> String:
	var t := String.num(x, 4)
	return t if t.contains(".") else t + ".0"
