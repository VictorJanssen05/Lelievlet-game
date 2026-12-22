class_name Grafisch
extends RefCounted
## Beeldkwaliteit: een niveau (Zeer laag, Laag, Normaal, Hoog, Ultra) plus losse instellingen die daarvan afwijken.
## WELKE instellingen er zijn staat in BeeldLijst (scripts/core/beeld_lijst.gd); hier staat hoe je ze opvraagt,
## wijzigt, bewaart (user://grafisch.cfg) en toepast. Uitleg voor wie een menu bouwt: BEELDINSTELLINGEN.md.
## Laag is voor laptops zonder losse videokaart (en later de browser), Ultra voor een sterke videokaart.
## Andere code vraagt alleen: Grafisch.wil("sprieten") enz.
## Testen: godot --path . -- --kwaliteit=zeer_laag|laag|normaal|hoog|ultra (losse instellingen tellen dan niet mee)

enum Niveau { ZEER_LAAG, LAAG, NORMAAL, HOOG, ULTRA }
const NAMEN := ["Zeer laag", "Laag", "Normaal", "Hoog", "Ultra"]
const VERSIE := 2      # van grafisch.cfg; tot 2 bestond Zeer laag nog niet en was 0 = Laag
const BESTAND := "user://grafisch.cfg"

static var bestand := BESTAND          # tests zetten hier een eigen bestand neer
static var _niveau := -1
static var _los := {}                  # sleutel -> waarde die afwijkt van het niveau
static var _luisteraars: Array[Callable] = []
static var _env: WeakRef = null        # de wereld die nu geladen is
static var _zon: WeakRef = null
static var _vp: WeakRef = null
static var auto_schaal := 1.0          # verlaging door AutoSchaal bovenop de rendergrootte van de speler (1 = geen)
static var zelf_gekozen := false       # koos de speler zelf een niveau? Dan blijft het spel daar vanaf
static var _gebouwd := {}              # waarden van de "direct: false"-instellingen toen de wereld geladen werd


# ---------------------------------------------------------------- opvragen

static func niveau() -> int:
	if _niveau < 0:
		_laad()
	return _niveau


static func naam() -> String:
	return NAMEN[niveau()]


## De waarde die nu geldt.
static func wil(sleutel: String) -> Variant:
	var n := niveau()
	return _los[sleutel] if _los.has(sleutel) else standaard(sleutel, n)


## De waarde die bij een niveau hoort (of de vaste beginwaarde).
static func standaard(sleutel: String, n := -1) -> Variant:
	var d: Dictionary = BeeldLijst.LIJST[sleutel]
	return d["vast"] if d.has("vast") else d["niveaus"][niveau() if n < 0 else n]


## Wijkt deze instelling af van het niveau? Zonder sleutel: wijkt er iets af dat bij het niveau hoort?
static func is_aangepast(sleutel := "") -> bool:
	niveau()
	if sleutel != "":
		return _los.has(sleutel)
	for s in _los:
		if BeeldLijst.LIJST[s].has("niveaus"):
			return true
	return false


## Sleutels van een groep, in de volgorde van de lijst. Wat nog niet werkt ("gepland") blijft weg.
static func in_groep(groep: String) -> Array[String]:
	var uit: Array[String] = []
	for s in BeeldLijst.LIJST:
		if BeeldLijst.LIJST[s]["groep"] == groep and not BeeldLijst.LIJST[s].get("gepland", false):
			uit.append(s)
	return uit


## Waarde als tekst voor in het menu, bijvoorbeeld "4x", "75%" of "140 m".
static func tekst(sleutel: String, waarde: Variant = null) -> String:
	var d: Dictionary = BeeldLijst.LIJST[sleutel]
	var w: Variant = wil(sleutel) if waarde == null else waarde
	match d["soort"]:
		"aanuit":
			return "Aan" if w else "Uit"
		"keuze":
			for o in d["opties"]:
				if is_equal_approx(float(o[0]), float(w)):
					return o[1]
			return str(w)
	match d["eenheid"]:
		"%":
			return "%d%%" % roundi(float(w) * 100.0)
		"":
			return str(snappedf(float(w), 0.01))
	var getal := snappedf(float(w), 0.1)
	return "%s %s" % [str(int(getal)) if getal == floorf(getal) else str(getal), d["eenheid"]]


## Staat er iets anders dan waarmee de huidige wereld geladen is? Dan is opnieuw laden nodig om dat te zien.
static func herladen_nodig() -> bool:
	if _env == null or _env.get_ref() == null:
		return false
	for s in _gebouwd:
		if _gebouwd[s] != wil(s):
			return true
	return false


# ---------------------------------------------------------------- wijzigen

## Kies een niveau. Losse afwijkingen vervallen, persoonlijke keuzes ("vast", zoals kijkhoek) blijven.
static func zet(n: int) -> void:
	niveau()
	_niveau = clampi(n, 0, NAMEN.size() - 1)
	zelf_gekozen = true
	for s in _los.keys():
		if BeeldLijst.LIJST[s].has("niveaus"):
			_los.erase(s)
	_bewaar()
	ververs()


## Automatisch: het niveau dat voor deze computer gemeten is. Ook weg: alles wat je zelf had aangepast.
static func zet_automatisch() -> void:
	niveau()
	zelf_gekozen = false
	for s in _los.keys():
		if BeeldLijst.LIJST[s].has("niveaus"):
			_los.erase(s)
	_niveau = _gemeten()
	if _niveau < 0:
		_niveau = _gok()
	_bewaar()
	ververs()


## Uitkomst van de meting (Hardware). Geldt alleen als de speler zelf geen niveau koos.
static func zet_gemeten(n: int, pc: String, gpu_ms: float, cpu_ms: float) -> void:
	niveau()
	if not _test():
		var cfg := ConfigFile.new()
		cfg.load(bestand)
		cfg.set_value("beeld", "versie", VERSIE)
		cfg.set_value("beeld", "auto_niveau", n)
		cfg.set_value("meting", "pc", pc)
		cfg.set_value("meting", "gpu_ms", snappedf(gpu_ms, 0.01))
		cfg.set_value("meting", "cpu_ms", snappedf(cpu_ms, 0.01))
		cfg.save(bestand)
	if not zelf_gekozen:
		_niveau = n
		ververs()


## Moet deze computer (nog) gemeten worden? Niet als de speler zelf een niveau koos.
static func meten_nodig() -> bool:
	niveau()
	if zelf_gekozen or _test():
		return false
	var cfg := ConfigFile.new()
	return cfg.load(bestand) != OK or str(cfg.get_value("meting", "pc", "")) != Hardware.vingerafdruk()


## Bij de volgende start van het menu opnieuw meten.
static func vergeet_meting() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(bestand) == OK and cfg.has_section("meting"):
		cfg.erase_section("meting")
		cfg.save(bestand)


static func _gemeten() -> int:
	var cfg := ConfigFile.new()
	cfg.load(bestand)
	return clampi(int(cfg.get_value("beeld", "auto_niveau", -1)), -1, NAMEN.size() - 1)


## Deze computer haalt het gekozen (gegokte) niveau niet: een niveau lager, en dat onthouden voor de volgende keer.
## Geeft false als de speler zelf koos of als het al op Zeer laag staat.
static func lager() -> bool:
	if niveau() <= 0 or zelf_gekozen or _test():
		return false
	_stel_bij(-1)
	return true


## Er is ruim rekenkracht over: een niveau hoger. Ultra kiest het spel nooit tijdens het varen, want het
## aanzetten daarvan hapert.
static func hoger() -> bool:
	if niveau() >= Niveau.HOOG or zelf_gekozen or _test():
		return false
	_stel_bij(1)
	return true


static func _stel_bij(d: int) -> void:
	_niveau += d
	var cfg := ConfigFile.new()
	cfg.load(bestand)
	cfg.set_value("beeld", "versie", VERSIE)
	cfg.set_value("beeld", "auto_niveau", _niveau)
	cfg.save(bestand)
	ververs()


## Wijzig één instelling. Wordt bewaard, en is meteen zichtbaar als "direct" true is.
static func zet_los(sleutel: String, waarde: Variant) -> void:
	niveau()
	var w: Variant = _netjes(sleutel, waarde)
	if w == standaard(sleutel):
		_los.erase(sleutel)
	else:
		_los[sleutel] = w
	_bewaar()
	ververs(sleutel)


## Eén instelling terug naar de standaard, of zonder sleutel alles (het niveau blijft staan).
static func herstel(sleutel := "") -> void:
	niveau()
	var scherm := in_groep("scherm").filter(func(s: String) -> bool: return _los.has(s))
	if sleutel == "":
		_los.clear()
	else:
		_los.erase(sleutel)
	_bewaar()
	ververs(sleutel)
	if sleutel == "":
		for s in scherm:
			_scherm(s)


## Laat een functie (zonder argumenten) aanroepen bij elke wijziging, en nu meteen een keer.
## Gebruik een gewone functie van je node, geen lambda: na queue_free() vervalt hij dan vanzelf.
static func luister(f: Callable) -> void:
	if not _luisteraars.has(f):
		_luisteraars.append(f)
	f.call()


# ---------------------------------------------------------------- toepassen

## Zet omgeving, zon en viewport op de gekozen instellingen (na het opbouwen van de Environment in main.gd).
## Vanaf dat moment volgen ze ook elke wijziging, tot de wereld weg is.
static func pas_toe(e: Environment, zon: DirectionalLight3D, vp: Viewport) -> void:
	# wat de scene zelf instelde blijft de basis: het lab heeft bijvoorbeeld geen SSAO
	e.set_meta("basis", {"ssao": e.ssao_enabled, "ssil": e.ssil_enabled, "mist": e.volumetric_fog_enabled, "gloed": e.glow_enabled,
		"nevel": e.fog_density, "mist_dicht": e.volumetric_fog_density, "gloed_sterk": e.glow_intensity, "belichting": e.tonemap_exposure,
		"kleur": e.adjustment_enabled, "contrast": e.adjustment_contrast, "verzadiging": e.adjustment_saturation})
	_env = weakref(e)
	_zon = weakref(zon)
	_vp = weakref(vp)
	_gebouwd.clear()
	for s in BeeldLijst.LIJST:
		if not BeeldLijst.LIJST[s]["direct"] and not BeeldLijst.LIJST[s].get("gepland", false):
			_gebouwd[s] = wil(s)
	_wereld(e, zon, vp)


## Alleen bij het opstarten: venster, vsync en maximum fps zoals de speler ze eerder koos.
static func pas_scherm_toe() -> void:
	for s in in_groep("scherm"):
		if is_aangepast(s):
			_scherm(s)


static func ververs(sleutel := "") -> void:
	if sleutel != "" and BeeldLijst.LIJST[sleutel]["groep"] == "scherm":
		_scherm(sleutel)
	var e: Environment = _env.get_ref() if _env else null
	var zon: DirectionalLight3D = _zon.get_ref() if _zon else null
	var vp: Viewport = _vp.get_ref() if _vp else null
	if e != null and zon != null and vp != null:
		_wereld(e, zon, vp)
		if sleutel == "kijkhoek" or sleutel == "":
			var cam := vp.get_camera_3d()
			if cam != null:
				cam.fov = wil("kijkhoek")
	_luisteraars = _luisteraars.filter(func(f: Callable) -> bool: return f.is_valid())
	for f in _luisteraars:
		f.call()


static func _wereld(e: Environment, zon: DirectionalLight3D, vp: Viewport) -> void:
	var b: Dictionary = e.get_meta("basis")
	# licht
	e.ssao_enabled = b["ssao"] and wil("ssao")
	e.ssil_enabled = b["ssil"] and wil("ssil")
	var q := int(wil("ao_kwaliteit"))
	RenderingServer.environment_set_ssao_quality(q as RenderingServer.EnvironmentSSAOQuality, _project("ssao/half_size", true), _project("ssao/adaptive_target", 0.5), _project("ssao/blur_passes", 2), _project("ssao/fadeout_from", 50.0), _project("ssao/fadeout_to", 300.0))
	RenderingServer.environment_set_ssil_quality(q as RenderingServer.EnvironmentSSILQuality, _project("ssil/half_size", true), _project("ssil/adaptive_target", 0.5), _project("ssil/blur_passes", 4), _project("ssil/fadeout_from", 50.0), _project("ssil/fadeout_to", 300.0))
	e.sdfgi_enabled = wil("gi")
	if e.sdfgi_enabled:
		e.sdfgi_min_cell_size = 0.2
		e.sdfgi_cascades = 4
		e.sdfgi_use_occlusion = true
		e.sdfgi_bounce_feedback = 0.2
		e.sdfgi_energy = 1.5
	# nevel en gloed
	e.fog_density = b["nevel"] * float(wil("nevel"))
	e.fog_aerial_perspective = wil("nevel_lucht")
	e.volumetric_fog_enabled = b["mist"] and wil("mist")
	e.volumetric_fog_density = b["mist_dicht"] * float(wil("mist_dicht"))
	if b["mist"]:
		e.volumetric_fog_length = wil("mist_ver")
	e.glow_enabled = b["gloed"] and wil("gloed")
	e.glow_intensity = b["gloed_sterk"] * float(wil("gloed_sterk"))
	# kleur
	e.tonemap_exposure = b["belichting"] * float(wil("belichting"))
	e.adjustment_enabled = b["kleur"] or is_aangepast("contrast") or is_aangepast("verzadiging")
	e.adjustment_contrast = b["contrast"] * float(wil("contrast"))
	e.adjustment_saturation = b["verzadiging"] * float(wil("verzadiging"))
	vp.use_debanding = wil("kleurbanden")
	# schaduwen
	zon.shadow_enabled = wil("schaduwen")
	# Preserve some diffuse sky fill under the sails, especially at sunset.
	zon.shadow_opacity = 0.68
	RenderingServer.directional_shadow_atlas_set_size(int(wil("schaduw")), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(wil("schaduw_filter")) as RenderingServer.ShadowQuality)
	zon.directional_shadow_max_distance = wil("schaduw_ver")
	zon.directional_shadow_mode = int(wil("schaduw_delen")) as DirectionalLight3D.ShadowMode
	zon.light_angular_distance = wil("zongrootte")
	vp.mesh_lod_threshold = float(wil("modeldetail"))
	vp.texture_mipmap_bias = float(wil("textuur"))
	if e.sky != null and e.sky.sky_material is ShaderMaterial:
		(e.sky.sky_material as ShaderMaterial).set_shader_parameter("u_wolk", int(wil("wolken")))
	# scherpte en randen
	var schaal: float = maxf(float(wil("schaal")) * (auto_schaal if wil("auto_schaal") else 1.0), 0.4)
	var methode := int(wil("schaalmethode"))
	if methode == 1 and schaal >= 1.0:
		methode = 0      # FSR 1 kan alleen vergroten
	elif methode == 2 and schaal > 1.0:
		methode = 0      # FSR 2 ook, maar op 100% maakt hij nog wel de randen glad
	vp.scaling_3d_scale = schaal
	vp.scaling_3d_mode = methode as Viewport.Scaling3DMode
	vp.fsr_sharpness = 2.0 * (1.0 - float(wil("verscherpen")))     # Godot: 0 = scherpst, 2 = zachtst
	vp.msaa_3d = int(wil("msaa")) as Viewport.MSAA
	vp.screen_space_aa = int(wil("randfilter")) as Viewport.ScreenSpaceAA
	vp.use_taa = wil("taa") and methode != 2      # FSR 2 doet dit zelf al
	vp.anisotropic_filtering_level = int(wil("anisotropie")) as Viewport.AnisotropicFiltering


static func _scherm(sleutel: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	match sleutel:
		"venster":
			DisplayServer.window_set_mode([DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][int(wil("venster"))])
		"vsync":
			DisplayServer.window_set_vsync_mode(int(wil("vsync")) as DisplayServer.VSyncMode)
		"max_fps":
			Engine.max_fps = int(wil("max_fps"))


static func _project(pad: String, anders: Variant) -> Variant:
	return ProjectSettings.get_setting("rendering/environment/" + pad, anders)


# ---------------------------------------------------------------- bewaren

## Zorg dat een waarde bij de instelling past: juiste type, binnen het bereik, bestaande keuze.
static func _netjes(sleutel: String, w: Variant) -> Variant:
	var d: Dictionary = BeeldLijst.LIJST[sleutel]
	match d["soort"]:
		"aanuit":
			return bool(w) if w is bool or w is int or w is float else standaard(sleutel)
		"schuif":
			return clampf(snappedf(float(w), d["stap"]), d["min"], d["max"]) if w is int or w is float else standaard(sleutel)
	for o in d["opties"]:
		if (w is int or w is float) and is_equal_approx(float(o[0]), float(w)):
			return o[0]
	return standaard(sleutel)


static func _laad() -> void:
	_los = {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kwaliteit="):
			for i in NAMEN.size():
				if String(NAMEN[i]).to_lower().replace(" ", "_") == a.get_slice("=", 1).to_lower():
					_niveau = i
					zelf_gekozen = true
					return
	if _test():
		_niveau = Niveau.LAAG
		return
	var cfg := ConfigFile.new()
	if cfg.load(bestand) == OK:
		if int(cfg.get_value("beeld", "versie", 1)) < VERSIE:
			_schuif_op(cfg)
		_niveau = clampi(int(cfg.get_value("beeld", "niveau", -1)), -1, NAMEN.size() - 1)
	zelf_gekozen = _niveau >= 0
	if _niveau < 0:
		_niveau = clampi(int(cfg.get_value("beeld", "auto_niveau", -1)), -1, NAMEN.size() - 1)      # eerder gemeten op deze computer
	if _niveau < 0:
		_niveau = _gok()
	if cfg.has_section("los"):
		for s in cfg.get_section_keys("los"):
			if BeeldLijst.LIJST.has(s):      # oude of onbekende sleutels overslaan
				var w: Variant = _netjes(s, cfg.get_value("los", s))
				if w != standaard(s, _niveau):
					_los[s] = w


## Bestand van vóór Zeer laag: zelf gekozen niveaus een plek opschuiven. Een gok van toen meten we liever opnieuw.
static func _schuif_op(cfg: ConfigFile) -> void:
	var oud := int(cfg.get_value("beeld", "niveau", -1))
	if oud >= 0:
		cfg.set_value("beeld", "niveau", oud + 1)
	if cfg.has_section_key("beeld", "auto_niveau"):
		cfg.erase_section_key("beeld", "auto_niveau")
	cfg.set_value("beeld", "versie", VERSIE)
	cfg.save(bestand)


static func _bewaar() -> void:
	if _test():
		return
	var cfg := ConfigFile.new()
	cfg.load(bestand)
	cfg.set_value("beeld", "versie", VERSIE)
	if zelf_gekozen:
		cfg.set_value("beeld", "niveau", _niveau)
	elif cfg.has_section_key("beeld", "niveau"):
		cfg.erase_section_key("beeld", "niveau")
	if cfg.has_section("los"):
		cfg.erase_section("los")
	for s in _los:
		cfg.set_value("los", s, _los[s])
	cfg.save(bestand)


## Headless tests draaien altijd op Laag en blijven van het bestand van de speler af.
static func _test() -> bool:
	return DisplayServer.get_name() == "headless" and bestand == BESTAND


## Eerste keer: kijk welke videokaart erin zit.
static func _gok() -> int:
	if OS.has_feature("web") or RenderingServer.get_current_rendering_method() != "forward_plus":
		return Niveau.ZEER_LAAG
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return Niveau.HOOG
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
			return Niveau.LAAG
	return Niveau.NORMAAL
