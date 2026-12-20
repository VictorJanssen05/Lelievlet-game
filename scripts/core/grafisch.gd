class_name Grafisch
extends RefCounted
## Beeldkwaliteit in vier niveaus (knop "Beeld" in het hoofdmenu, bewaard in user://grafisch.cfg).
## Laag is voor laptops zonder losse videokaart (en later de browser), Ultra voor een sterke videokaart.
## Andere code vraagt alleen: Grafisch.wil("sprieten") enz. Een wijziging geldt bij het volgende laden van het spel.
## Testen: godot --path . -- --kwaliteit=laag|normaal|hoog|ultra

enum Niveau { LAAG, NORMAAL, HOOG, ULTRA }
const NAMEN := ["Laag", "Normaal", "Hoog", "Ultra"]
const BESTAND := "user://grafisch.cfg"

## Per niveau: [Laag, Normaal, Hoog, Ultra]
const TABEL := {
	"detail": [false, true, true, true],           # normalmaps en vuil op muren en tegels
	"sprieten": [0, 1800, 5200, 11000],            # echte grassprieten per m2 vlak bij de camera
	"gras_ver": [0.0, 24.0, 45.0, 70.0],           # tot hoe ver er sprieten staan (m)
	"bladeren": [0.22, 0.45, 0.75, 1.0],           # bladeren aan de bomen op het terrein
	"bosblad": [false, true, true, true],          # bladerkronen in plaats van bollen rond de plas
	"schaduw": [1024, 2048, 4096, 8192],
	"schaduw_ver": [60.0, 100.0, 140.0, 140.0],
	"msaa": [0, 1, 2, 2],                          # Viewport.MSAA_*
	"schaal": [0.75, 1.0, 1.0, 1.0],               # rendergrootte
	"ssao": [false, true, true, true],
	"ssil": [false, false, true, true],
	"mist": [false, false, true, true],            # volumetrische mist
	"gi": [false, false, false, true],             # SDFGI: licht dat van muren en gras weerkaatst
	"spiegel": [false, false, true, true],         # reflection probe voor de ramen
	"bootspiegel": [false, false, false, true],    # probe die met de boot meevaart (elk frame, zwaar)
}

static var _niveau := -1


static func niveau() -> int:
	if _niveau >= 0:
		return _niveau
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kwaliteit="):
			for i in NAMEN.size():
				if String(NAMEN[i]).to_lower() == a.get_slice("=", 1).to_lower():
					_niveau = i
					return i
	if DisplayServer.get_name() == "headless":
		_niveau = Niveau.LAAG
		return _niveau
	var cfg := ConfigFile.new()
	if cfg.load(BESTAND) == OK:
		_niveau = clampi(int(cfg.get_value("beeld", "niveau", -1)), -1, 3)
	if _niveau < 0:
		_niveau = _gok()
	return _niveau


## Eerste keer: kijk welke videokaart erin zit.
static func _gok() -> int:
	if OS.has_feature("web") or RenderingServer.get_current_rendering_method() != "forward_plus":
		return Niveau.LAAG
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return Niveau.HOOG
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
			return Niveau.LAAG
	return Niveau.NORMAAL


static func zet(n: int) -> void:
	_niveau = clampi(n, 0, 3)
	var cfg := ConfigFile.new()
	cfg.load(BESTAND)
	cfg.set_value("beeld", "niveau", _niveau)
	cfg.save(BESTAND)


static func naam() -> String:
	return NAMEN[niveau()]


static func wil(sleutel: String) -> Variant:
	return TABEL[sleutel][niveau()]


## Zet omgeving, zon en viewport op het gekozen niveau (main.gd, na het opbouwen van de Environment).
static func pas_toe(e: Environment, zon: DirectionalLight3D, vp: Viewport) -> void:
	e.ssao_enabled = e.ssao_enabled and wil("ssao")
	e.ssil_enabled = e.ssil_enabled and wil("ssil")
	e.volumetric_fog_enabled = e.volumetric_fog_enabled and wil("mist")
	if wil("gi"):
		e.sdfgi_enabled = true
		e.sdfgi_min_cell_size = 0.2
		e.sdfgi_cascades = 4
		e.sdfgi_use_occlusion = true
		e.sdfgi_bounce_feedback = 0.2
		e.sdfgi_energy = 1.5
	RenderingServer.directional_shadow_atlas_set_size(int(wil("schaduw")), true)
	zon.directional_shadow_max_distance = wil("schaduw_ver")
	if niveau() == Niveau.LAAG:
		zon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	vp.msaa_3d = int(wil("msaa")) as Viewport.MSAA
	vp.scaling_3d_scale = wil("schaal")
	if float(wil("schaal")) < 1.0:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
