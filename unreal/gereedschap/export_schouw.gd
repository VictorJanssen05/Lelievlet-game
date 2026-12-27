extends SceneTree
# godot --path . --resolution 320x180 --script res://unreal/gereedschap/export_schouw.gd      (met een scherm, dus niet --headless)
# Haalt de lelieschouw in losse delen uit het spel: schouw_*.glb, schouw.json, schouw_*.png en schouw_stuurman.bin.
# Een eigen begin, los van export.gd, want in Godot zitten er in de schouw nog poppetjes. De echte mensen van de vlet
# kunnen er ook in zitten als MensZit de doften en de vloer van de schouw kent; dat moet geregeld zijn voor het spel laadt.
const PLAATS := "res://scripts/render/mens_zit.gd"
# wat er in mens_zit.gd anders moet, gemeten aan data/schouw_dek.json en de doorsneden in data/lelieschouw.json
const ANDERS := {
	"const DEK_ACHTER := -1.45": "const DEK_ACHTER := -2.37",
	"const DEK_VOOR := 1.27": "const DEK_VOOR := 2.05",
	"const DOFTEN := [Vector2(-0.68, -0.47), Vector2(0.31, 0.51)]": "const DOFTEN := [Vector2(-1.97, -1.63), Vector2(-0.62, -0.38), Vector2(0.93, 1.22)]",
	"{\"x\": -1.58, \"z\": 0.46,": "{\"x\": -1.74, \"z\": 0.50,",
	"{\"x\": -0.60, \"z\": 0.60,": "{\"x\": -0.46, \"z\": 0.66,",
	"{\"x\": 0.39, \"z\": 0.62,": "{\"x\": 1.11, \"z\": 0.66,",
	"{\"x\": 1.41, \"z\": 0.36,": "{\"x\": 99.0, \"z\": 0.36,",      # op het voordek zit niemand
	"const VAKKEN := [Vector2(-1.36, -0.83), Vector2(-0.38, 0.16), Vector2(0.60, 1.12)]": "const VAKKEN := [Vector2(-1.50, -0.80), Vector2(-0.26, 0.75), Vector2(1.36, 1.85)]",
	"if az < 0.10 and x > 0.15 and x < 0.88:": "if false:      # geen zwaardkast",
	"return -0.09 - 0.022 * (x + 0.8) + maxf(0.0, az - 0.60) * 1.0": "return 0.01 + (-0.164 - 0.13 * (x + 1.48) if x < -0.98 else (-0.23 - 0.066 * (x + 0.98) if x < 0.04 else (-0.297 if x < 1.05 else -0.285 + 0.10 * (x - 1.05)))) + maxf(0.0, az - 0.62) * 1.0",
	"return 0 if x < -0.605 else (1 if x < 0.38 else 2)": "return 0 if x < -0.50 else (1 if x < 1.07 else 2)",
	"wil.x > 0.02 and wil.x < 0.97": "false",
}

class Plaatsvervanger:      # wat export/basis.gd van het menu nodig heeft
	var boat: Dictionary
	var phys: BoatPhysics
	var builder: BoatBuilder
	var camera: Camera3D

func _initialize():
	seed(95)
	_go.call_deferred()

func _go():
	var s: GDScript = load(PLAATS)
	var tekst := s.source_code
	for oud: String in ANDERS:
		if tekst.count(oud) != 1: push_error("mens_zit.gd is veranderd: " + oud)
		tekst = tekst.replace(oud, ANDERS[oud])
	s.source_code = tekst
	print("zitplaatsen van de schouw: ", error_string(s.reload(true)))
	var Schouw = load("res://unreal/gereedschap/export/schouw.gd")
	var Gedeeld = load("res://unreal/gereedschap/export/basis.gd")

	var p := Plaatsvervanger.new()
	p.phys = BoatPhysics.new()
	p.phys.load_config(BootType.van(BootType.SCHOUW)["config"])
	p.phys.init_geometry(BootType.model(BootType.SCHOUW))
	p.phys.crew_count = 3
	p.phys.reset_state(0.0, 0.0, 0.0)
	var env := EnvState.new()
	for i in 30: p.phys.step({"crew_count": 3, "board": 1.0, "sheet": 0.3, "jib_sheet": 0.3}, env, null, 1.0 / 60.0)
	p.camera = Camera3D.new()
	root.add_child(p.camera)
	p.camera.make_current()
	p.builder = BootType.bouwer(BootType.SCHOUW, Vector3(-0.47, 0.45, 0.76))
	var opties := {"logo": true, "crew": true, "fsi": true, "helm_look": SailorStore.load_look(), "crew_seed": 72}
	opties.merge(Vloot.opties(9), true)
	p.boat = p.builder.build_lelievlet(opties)
	root.add_child(p.boat.group)
	for c: Dictionary in p.boat.parts["crew"]:
		(c["node"] as Sailor).visible = true
		if (c["node"] as Sailor).word_mens(): c["zit"] = MensZit.new()
	for i in p.phys.hydro.crew_positions.size(): print("bemanning ", p.phys.hydro.crew_positions[i])
	Gedeeld.v = p
	Gedeeld.data = JSON.parse_string(FileAccess.get_file_as_string(Gedeeld.UIT + "scene.json"))
	await process_frame
	var basis_ = Gedeeld.new()
	await Schouw.new().boot(basis_.maak_palet())
	var f := FileAccess.open(Gedeeld.UIT + "scene.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(Gedeeld.data))
	f.close()
	print("klaar ", Time.get_ticks_msec())
	quit()
