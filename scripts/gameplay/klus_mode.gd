class_name KlusMode
extends Node
## Klussen aan je vlet in first person (Vrij rondzeilen). Loop in de loods naar de verfhoek, pak met E wat je nodig hebt
## en werk de schrammen op je geparkeerde vlet weg: schuren, wassen met ammonia, spoelen, laten drogen, verven. Of doe de
## giek op de schragen en de riem op de werkbank (LoodsHout): schuren, stof afnemen, laten drogen, lakken.
## De regels staan in KlusPlek, de schrammen in BootSchade, je handen in KlusHanden.
##
## Naar het voorbeeld van spellen als House Flipper en PowerWash Simulator: je ziet meteen wat je doet, er is geen
## haast en geen straf, een stap maakt zichzelf af als vrijwel alles gedaan is en je hoort dan een tinkje.

const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
const OOG := 1.62
const BEREIK := 1.45              # m, armlengte plus een stap naar voren leunen
const PAK_R := 1.9
const HOEK_R := 1.7               # m van de spullen: dan verschijnt de aanwijzing
const WEG_R := 18.0               # verder van de hoek stopt het klussen vanzelf
const HOUT_R := 1.3               # m, zo dicht bij de giek of riem klus je daaraan, als je ernaar kijkt
const LOOP := 0.5                 # rustiger lopen dan buiten
const DEUK := ["brander", "hamer"]
const VOL := {"verf": 2.6, "sop": 3.2, "water": 3.2}      # s werken voordat je opnieuw doopt

var main: Node
var site: MaasgroepSite
var hoek: Verfhoek
var schade: BootSchade
var handen: KlusHanden
var hud: KlusHud
var geluid: KlusGeluid
var klussers: LoodsKlussers    # scouts die altijd in de loods bezig zijn
var actief := false
var heb: Array[String] = []       # wat je bij je hebt
var nu := ""                      # wat je in je hand hebt
var werkt := false                # houd je de knop vast?
var kijk_p := 0.0                 # omhoog/omlaag kijken (rad, + = omhoog)
var _vol := 0.0
var boot := -1                    # waar je aan klust: de dichtstbijzijnde vlet (index in Vloot.BOTEN), houtwerk (LoodsHout) of -1
var _raak := {}
var _romp := {}                   # goede verf onder het vizier: {zone, punt, normaal}
var _spul := ""                   # ding in de verfhoek onder het vizier
var _cam_was := [5.5, 0.22, 0]
var _kras_t := 0.0


func setup(m: Node) -> void:
	main = m
	site = main.world_builder.site
	var sb: MaasgroepBuilder = main.world_builder.site_builder
	hoek = Verfhoek.new()
	var v: Dictionary = MaasgroepSite.VERFHOEK
	hoek.position = Vector3(float(v["d1"]), MaasgroepSite.QUAY_H + 0.05, (float(v["a0"]) + float(v["a1"])) * 0.5)
	sb.root.add_child(hoek)
	hoek.bouw(sb.tm)
	await Laadscherm.adem()
	var hout := LoodsHout.new()
	sb.root.add_child(hout)
	hout.bouw(sb.tm)
	await Laadscherm.adem()
	schade = BootSchade.new()
	schade.hout = hout
	add_child(schade)
	await schade.setup(main)
	handen = KlusHanden.new()
	add_child(handen)
	handen.visible = false
	hud = KlusHud.new()
	add_child(hud)
	hud.visible = false
	await Laadscherm.adem()
	geluid = KlusGeluid.new()
	add_child(geluid)
	await Laadscherm.adem()
	klussers = LoodsKlussers.new()
	sb.root.add_child(klussers)
	klussers.setup(self)


# ------------------------------------------------------------------ beginnen en stoppen
## Aanwijzing bij de verfhoek (InteractPrompts), of {}.
func aanwijzing() -> Dictionary:
	if actief or not _in_loods():
		return {}
	var midden := hoek.to_global(Vector3(-Verfhoek.DIEP, 0.0, 0.0))
	var l := hoek.to_local(main.walker.p)
	if l.x > 0.0 or Vector2(l.x + Verfhoek.DIEP, maxf(0.0, absf(l.z) - Verfhoek.BREED * 0.5)).length() > HOEK_R:
		return {}
	return {"key": "E", "text": "Klussen: spullen pakken", "pos": midden + Vector3(0, 1.75, 0), "act": begin}


func _in_loods() -> bool:
	return main.walker.on_foot and site.in_loods(main.walker.p.x, main.walker.p.z)


func begin() -> void:
	if actief or not main.walker.on_foot:
		return
	actief = true
	_cam_was = [main.cam_dist, main.cam_pitch, main.cam_mode]
	main.cam_mode = 0
	main.cam_pitch = 0.0
	kijk_p = -0.30
	# met je gezicht naar de spullen
	var r: Vector3 = hoek.to_global(Vector3(0, 0, clampf(hoek.to_local(main.walker.p).z, -0.9, 0.9))) - main.walker.p
	main.cam_yaw = atan2(r.z, -r.x)
	main.walker.tempo = LOOP
	Pad.muis_vast = true
	handen.visible = true
	hud.visible = true
	werkt = false
	_kies_boot()
	handen.neem(nu)
	hud.tip("Kijk naar een ding en pak het met %s. Handschoenen heb je al aan." % Pad.toets("E") if heb.is_empty() else "Verder klussen!", 5.0)


func stop() -> void:
	if not actief:
		return
	actief = false
	werkt = false
	Pad.muis_vast = false
	main.cam_dist = _cam_was[0]
	main.cam_pitch = _cam_was[1]
	main.cam_mode = _cam_was[2]
	main.walker.tempo = 1.0
	handen.visible = false
	hud.visible = false
	geluid.werk("", false)
	schade.wijs_aan(null)
	schade.kies(-1)
	boot = -1
	schade.bewaar()


func _leg_alles_terug() -> void:
	heb.clear()
	nu = ""
	handen.neem("")
	for id in KlusSpullen.LIJST:
		hoek.zet_weg(id, true)


func _exit_tree() -> void:
	Pad.muis_vast = false


# ------------------------------------------------------------------ invoer
## Eerst hier, dan pas de rest van het spel. true = afgehandeld.
func handle_input(ev: InputEvent) -> bool:
	if not actief:
		return false
	if ev is InputEventMouseMotion:
		var k := Voorkeuren.kijk(ev.relative)
		main.cam_yaw -= k.x * 0.0028
		kijk_p = clampf(kijk_p - k.y * 0.0028, -1.35, 1.2)
		return true
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT and (werkt or main.walker.buk > 0.0):
			# op een Mac wordt Ctrl + klik een rechterklik: gebukt werkt die net zo
			_druk(ev.pressed)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			volgende(-1)
		elif ev.pressed and ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			volgende(1)
		return true
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return false
	var code := Toetsen.code(ev)
	match code:
		KEY_ESCAPE, KEY_H:
			werkt = false
			return false
		KEY_ENTER: stop()
		KEY_E: pak()
		KEY_Q: volgende(-1)
		KEY_TAB: volgende(1)
		KEY_F: draai_om()
		KEY_SPACE: return false
	var i := KlusSpullen.TOETSEN.find(ev.keycode)
	if i >= 0:
		kies(KlusSpullen.LIJST[i])
	return true


func _druk(neer: bool) -> void:
	if neer and not werkt:
		_waarom_niet()
	werkt = neer
	if not neer and _vol < 0.6 * float(VOL.get(KlusSpullen.soort(nu), 0.0)):
		_doop()      # alvast een volle kwast voor de volgende streek


func pak() -> void:
	if _spul == "":
		hud.tip("Alles wat je nodig hebt ligt in de verfhoek.")
		return
	if hoek.ligt_er(_spul):
		hoek.zet_weg(_spul, false)
		heb.append(_spul)
		var eerste := nu == ""
		if eerste or not KlusSpullen.soort(nu) == "schuur":
			kies(_spul)
		hud.tip("%s gepakt" % KlusSpullen.naam(_spul), 1.8)
	else:
		hoek.zet_weg(_spul, true)
		heb.erase(_spul)
		hud.tip("%s teruggezet" % KlusSpullen.naam(_spul), 1.5)
		if nu == _spul:
			nu = ""
			if not heb.is_empty():
				kies(heb[0])
			handen.neem(nu)


func kies(id: String) -> void:
	if not heb.has(id):
		hud.tip("Dat ligt nog in de verfhoek: %s." % KlusSpullen.naam(id).to_lower())
		return
	if id == nu:
		return
	nu = id
	_vol = float(VOL.get(KlusSpullen.soort(id), 0.0))
	handen.neem(id)
	if KlusSpullen.soort(id) == "schuur":
		hud.tip("%s is te grof voor hout: daar komen krassen van." % KlusSpullen.kort(id) if LoodsHout.is_hout(boot) and KlusSpullen.korrel(id) < 150
			else KlusSpullen.KORREL_TIP[id], 3.0)


func volgende(stap: int) -> void:
	var i := KlusSpullen.LIJST.find(nu)
	for k in KlusSpullen.LIJST.size():
		i = posmod(i + stap, KlusSpullen.LIJST.size())
		if heb.has(KlusSpullen.LIJST[i]):
			kies(KlusSpullen.LIJST[i])
			return


func _doop() -> void:
	if VOL.has(KlusSpullen.soort(nu)):
		handen.doop()
		_vol = float(VOL[KlusSpullen.soort(nu)])


# ------------------------------------------------------------------ klussen
## Waarom je nu nog niet aan de boot kunt werken ("" = het kan).
func boot_klaar() -> String:
	if boot < 0:
		return "Er staat geen vlet binnen. Trek er een de helling op, of klus aan de giek of de riem."
	if not LoodsHout.is_hout(boot) and not Vloot.mag_in(boot):
		return Vloot.VAN_ANDER
	return ""


## De vlet op zijn plek omdraaien: aan de kant van de muur kun je er niet bij.
func draai_om() -> void:
	if LoodsHout.is_hout(boot):
		hud.tip("De %s ligt zo prima." % _naam())
		return
	var m: Dictionary = {}
	if boot >= 0 and boot == main.haven.mijn and main.walker.moor != null:
		m = main.walker.moor
	for l: Dictionary in main.haven.liggers:
		if int(l["i"]) == boot:
			m = l
	if m.is_empty():
		hud.tip("Er staat geen vlet binnen.")
		return
	m["hdg"] = wrapf(float(m["hdg"]) + PI, -PI, PI)
	if boot == main.haven.mijn:
		main.phys.yaw = PI * 0.5 - float(m["hdg"])
	_raak = {}
	hud.donker()
	hud.tip("Hup, met z'n allen: omgedraaid!")


func _naam() -> String:
	return LoodsHout.naam(boot) if LoodsHout.is_hout(boot) else (Vloot.naam(boot) if boot >= 0 else "")


## Het houtwerk waar je naar kijkt en vlakbij staat, of -1.
func _bij_hout(p: Vector2) -> int:
	var kijk := Vector2(-cos(main.cam_yaw), sin(main.cam_yaw))
	for i in range(LoodsHout.EERSTE, LoodsHout.EERSTE + LoodsHout.NAMEN.size()):
		var q := LoodsHout.dichtst(i, p)
		var w := site.to_world(q.x, q.y) - Vector2(main.walker.p.x, main.walker.p.z)
		if w.length() < HOUT_R and w.normalized().dot(kijk) > 0.4:
			return i
	return -1


## Waar klus je aan? Het houtwerk waar je naar kijkt, anders de dichtstbijzijnde vlet die binnen staat; terwijl je werkt
## verandert dat niet.
func _kies_boot() -> void:
	if LoodsHout.is_hout(boot) and (werkt or Pad.gas > 0.35):
		return
	var l: LoodsMode = main.helling.loods if main.helling != null else null
	var p := site.to_local(main.walker.p.x, main.walker.p.z)
	var best := -1
	var bd := INF
	var hout := _bij_hout(p)
	for i in (MaasgroepSite.LOODS_PLEKKEN.size() if l != null and hout < 0 else 0):
		var k := l.bezet(i)
		if k < 0:
			continue
		if k == boot and (werkt or Pad.gas > 0.35):
			return
		var s: Dictionary = MaasgroepSite.LOODS_PLEKKEN[i]
		var q := LoodsMode.lijn(s["a"], s["d"], s["hoek"], Vloot.soort(k))
		var af := MaasgroepSite._seg_dist(p, Vector2(q[0], q[1]), Vector2(q[2], q[3]))
		if af < bd:
			bd = af
			best = k
	if hout >= 0:
		best = hout
	if best != boot:
		_raak = {}
		boot = best
	schade.kies(boot)


func _waarom_niet() -> void:
	if nu == "":
		hud.tip("Je hebt niets in je hand. De spullen liggen in de verfhoek.")
		return
	if boot_klaar() != "":
		hud.tip(boot_klaar(), 4.0)
		return
	if _raak.is_empty():
		if _romp.is_empty():
			hud.tip("Kijk naar de %s en ga er vlak bij staan." % _naam() if LoodsHout.is_hout(boot)
				else "Kijk naar de romp van %s en ga er vlak bij staan. Laag plekje? Buk met %s." % [_naam(), Pad.toets("Ctrl")], 3.5)
		elif nu in DEUK or KlusSpullen.soort(nu) != "verf" and Vloot.is_eigen(boot) and float(SpelerProfiel.vlet()["vuil"]) > 0.0:
			pass
		elif KlusSpullen.soort(nu) != "schuur":
			hud.tip("Eerst schuren, anders pakt het niet.")
		return
	if nu in DEUK:
		return
	var b: String = (_raak["plek"] as KlusPlek).bezwaar(nu)
	if b != "":
		hud.tip(b)
	elif nu == "ammonia" and not heb.has("water"):
		hud.tip("Een scheut ammonia gaat in een emmer water: pak die ook.")


func _kan_werken() -> bool:
	return not _raak.is_empty() and nu != "" and (_raak["plek"] as KlusPlek).bezwaar(nu) == "" and not (nu == "ammonia" and not heb.has("water"))


## Op goede verf: schuren opent daar een nieuwe plek, met ander gereedschap wrijf je alleen. true = de hand beweegt.
func _op_gaaf() -> bool:
	if _romp.is_empty() or nu == "":
		return false
	var eigen := Vloot.is_eigen(boot)
	if KlusSpullen.soort(nu) in ["sop", "water"] and eigen and float(SpelerProfiel.vlet()["vuil"]) > 0.0:
		var v := SpelerProfiel.vlet()
		v["vuil"] = maxf(0.0, float(v["vuil"]) - get_process_delta_time() * 0.12)
		if v["vuil"] == 0.0:
			geluid.ting(true)
			hud.tip("Weer schoon! De krassen zitten er nog, die moet je schuren en verven.", 4.0)
			SpelerProfiel.nieuwe_versie()
		return true
	if KlusSpullen.soort(nu) == "schuur":
		var b := schade.begin_plek(_romp)
		if b != "" and hud.tip_tekst() != b:
			hud.tip(b)
	return true


## Een deuk eruit halen: heet stoken met de gasbrander en dan met de hamer erop, zolang het staal heet is.
func _deuk(dt: float) -> bool:
	var q: Vector3 = _raak["punt"] if not _raak.is_empty() else _romp["punt"]
	match schade.stook(q, dt) if nu == "brander" else schade.deuk_uit(q, dt):
		"heet":
			geluid.ting(false)
			hud.tip("Gloeiend heet! Nu snel de hamer%s." % ("" if heb.has("hamer") else ": die ligt nog in de verfhoek"), 4.0)
		"koud":
			hud.tip("Het staal is te koud en geeft niet mee. Eerst heet stoken met de gasbrander.")
		"klaar":
			geluid.ting(true)
			hud.tip("Deuk eruit! De verf is verbrand: nu schuren, schoonmaken, gronden en verven.", 5.0)
		"":
			hud.tip("Hier zit geen deuk. Niet zomaar stoken, dan verbrandt je goede verf." if nu == "brander" else "Hier zit geen deuk.")
			return nu == "hamer"
	return true


func _werk(dt: float) -> void:
	var k: KlusPlek = _raak["plek"]
	if VOL.has(KlusSpullen.soort(nu)):
		_vol -= dt
		if _vol <= 0.0:
			_doop()
			return
	match k.werk(nu, _raak["uv"], dt):
		"kras":
			_kras_t += dt
			if _kras_t > 0.6:
				_kras_t = 0.0
				hud.tip("Au, krassen in het hout! %s is te grof: neem 150 of fijner." % KlusSpullen.kort(nu), 3.0)
		"stap":
			geluid.ting(true)
			schade.bewaar()
			match k.stap:
				KlusPlek.Stap.WASSEN: hud.tip("Losse verf eraf%s. Nu het stof en vet eraf met ammonia." % (", en wat goede verf erbij: dat verf je straks mee" if k.erbij() > 0.25 else ""), 4.0)
				KlusPlek.Stap.SPOELEN: hud.tip("Mooi glad! Neem het stof af met een natte spons." if k.hout() else "Ontvet. Spoel de ammonia eraf met schoon water.", 3.5)
				KlusPlek.Stap.DROGEN: hud.tip("Schoon! Even laten drogen voordat je %s." % ("lakt" if k.hout() else "verft"), 3.5)
				KlusPlek.Stap.KLAAR:
					var over := schade.open_plekken()
					hud.tip("Zo goed als nieuw!" if over > 0 else "Alles gerepareerd. De %s is weer als nieuw!" % _naam(), 5.0)


# ------------------------------------------------------------------ elk beeldje (na de camera van main.gd)
func update(dt: float) -> void:
	schade.update(dt)
	klussers.update(dt)
	if not actief:
		if not heb.is_empty() and not _in_loods():
			_leg_alles_terug()      # wie naar buiten loopt, zet alles eerst terug
		return
	var w: Walker = main.walker
	if not w.on_foot or w.away or w.p.distance_to(hoek.global_position) > WEG_R or not _in_loods() \
			or main.course_mode != null and main.course_mode.is_active():
		stop()
		return
	main.cam_idle = 0.0
	kijk_p = clampf(kijk_p - main.cam_pitch, -1.35, 1.2)      # de rechterstick draait aan cam_pitch
	main.cam_pitch = 0.0
	w.sailor.visible = false
	var cam: Camera3D = main.camera
	var oog := w.p + Vector3(0, OOG - w.zak(), 0)
	var y: float = main.cam_yaw
	var kijk := Vector3(-cos(y) * cos(kijk_p), sin(kijk_p), sin(y) * cos(kijk_p))
	cam.look_at_from_position(oog, oog + kijk, Vector3.UP)
	_kies_boot()
	_zoek(oog, kijk)
	var druk := werkt or Pad.gas > 0.35
	var bezig := druk and _kan_werken() and handen.doop_t <= 0.0
	if bezig:
		_werk(dt)
		bezig = handen.doop_t <= 0.0 and not _raak.is_empty() and (_raak["plek"] as KlusPlek).bezwaar(nu) == ""
	elif druk and nu in DEUK and not (_raak.is_empty() and _romp.is_empty()):
		bezig = _deuk(dt)
	elif druk and _raak.is_empty() and handen.doop_t <= 0.0:
		bezig = _op_gaaf()
	handen.update(dt, cam, _hand_doel(), bezig, clampf(w.speed / 1.5, 0.0, 1.0))
	geluid.werk(nu, bezig, handen._fase)
	if bezig:
		Pad.tril(0.12 if KlusSpullen.soort(nu) == "schuur" else 0.0, 0.0, 0.05)
	var k: KlusPlek = _raak.get("plek")
	schade.wijs_aan(k if k != null and not druk else null)
	var aan := ""
	if _spul != "":
		aan = "%s  %s %s" % [Pad.toets("E"), KlusSpullen.naam(_spul), "pakken" if hoek.ligt_er(_spul) else "terugzetten"]
	var hier: Dictionary = schade.deuk_bij(_raak["punt"] if not _raak.is_empty() else _romp["punt"]) if not _raak.is_empty() or not _romp.is_empty() else {}
	hud.deuk_warm = schade.warm(hier) if not hier.is_empty() else -1.0
	hud.update(dt, heb, nu, k, aan, boot_klaar(), schade.open_plekken(), _naam())


func _zoek(oog: Vector3, kijk: Vector3) -> void:
	_spul = ""
	var beste := 0.13
	for id in KlusSpullen.LIJST:
		var d := hoek.plek_van(id) - oog
		var langs := d.dot(kijk)
		if langs < 0.2 or langs > PAK_R:
			continue
		var naast := (d - kijk * langs).length()
		if naast < beste:
			beste = naast
			_spul = id
	var vast: KlusPlek = _raak.get("plek") if werkt or Pad.gas > 0.35 else null
	_raak = {}
	_romp = {}
	if _spul != "" or boot < 0:
		return
	var b: Transform3D = schade.groep(boot).global_transform
	var om := b.affine_inverse()
	var r := (om.basis * kijk).normalized()
	_raak = schade.raak(om * oog, r, BEREIK, vast)
	if _raak.is_empty():
		_romp = schade.op_romp(om * oog, r, BEREIK)


## Waar de hand heen gaat, in de wereld.
func _hand_doel() -> Dictionary:
	if boot < 0:
		return {}
	var b: Transform3D = schade.groep(boot).global_transform
	if not _romp.is_empty() and nu != "":
		var n := (b.basis * (_romp["normaal"] as Vector3)).normalized()
		var langs := b.basis.x if absf(n.dot(b.basis.x)) < 0.8 else b.basis.z
		return {"punt": b * (_romp["punt"] as Vector3), "normaal": n, "langs": (langs - n * n.dot(langs)).normalized(),
			"stof": KlusSpullen.kleur(_romp["zone"]).lerp(Color(0.85, 0.8, 0.76), 0.55)}
	if _raak.is_empty() or not nu in DEUK and not _kan_werken():
		return {}
	var k: KlusPlek = _raak["plek"]
	return {"punt": b * (_raak["punt"] as Vector3), "normaal": (b.basis * k.n).normalized(), "langs": (b.basis * k.t).normalized(),
		"stof": KlusSpullen.kleur(k.zone).lerp(Color(0.85, 0.8, 0.76), 0.55)}
