class_name InteractPrompts
extends CanvasLayer
## Toets-aanwijzingen bij objecten als je te voet bent ("[E] Deur openen", "[Enter] Instappen"),
## zoals in elk ander spel: een toetsdopje met de actie, zwevend boven het object.
##
## Interacties op het terrein van Maasgroep 18:
##   E      bij de schuifdeur van de groene loods   -> deur open/dicht
##   E      bij de motor op de motorbok             -> RIB te water laten (in het haventje) / ophalen
##   E      bij het touw van de kar op de helling    -> touw pakken (HellingMode)
##   E      bij de verfhoek in de loods           -> klussen in first person (KlusMode)
##   Enter  bij elke vlet aan onze steiger, de RIB, een motorboot of de Avontuur -> instappen (afgehandeld door Walker/TenderMode/WachtschipMode)
## Wordt aangemaakt en bijgewerkt door TenderMode (Vrij rondzeilen, ook samen).

const DOOR_R := 2.2
const MOTOR_R := 1.9

var main: Node
var tender: TenderMode
var _box: PanelContainer
var _key: Label
var _txt: Label
var _cur := {}          # actieve interactie: {"key", "text", "pos": Vector3, "act": Callable}


func setup(m: Node, t: TenderMode) -> void:
	main = m
	tender = t
	layer = 7
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.11, 0.78)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8; sb.content_margin_right = 12
	sb.content_margin_top = 5; sb.content_margin_bottom = 5
	_box.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	_box.add_child(row)
	var cap := PanelContainer.new()
	var kb := StyleBoxFlat.new()
	kb.bg_color = Color(0.95, 0.95, 0.93)
	kb.set_corner_radius_all(5)
	kb.border_width_bottom = 3
	kb.border_color = Color(0.6, 0.6, 0.58)
	kb.content_margin_left = 7; kb.content_margin_right = 7
	kb.content_margin_top = 1; kb.content_margin_bottom = 1
	cap.add_theme_stylebox_override("panel", kb)
	row.add_child(cap)
	_key = Label.new()
	_key.add_theme_font_size_override("font_size", 17)
	_key.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(_key)
	_txt = Label.new()
	_txt.add_theme_font_size_override("font_size", 17)
	_txt.add_theme_color_override("font_color", Color(1, 1, 1))
	_txt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_txt.add_theme_constant_override("outline_size", 3)
	row.add_child(_txt)
	_box.visible = false
	add_child(_box)


func _site() -> MaasgroepSite:
	var wb = main.get("world_builder")
	return wb.site if wb != null else null


func _site_builder() -> MaasgroepBuilder:
	var wb = main.get("world_builder")
	return wb.site_builder if wb != null else null


## Zoek de dichtstbijzijnde interactie voor de wandelaar (of niets).
func _find() -> Dictionary:
	var w = main.get("walker")
	var site := _site()
	if w == null or site == null or not w.enabled or tender.driving:
		return {}
	if not w.on_foot:      # aan boord: alleen de paal waar je lijn omheen kan
		var paal: Vector2 = w.paal_lijn.keus()
		return {} if paal == Vector2.INF else {"key": PaalLijn.knop("losgooien"), "text": "Lijn van de neus om de paal", "pos": Vector3(paal.x, 2.2, paal.y), "act": Callable()}
	var p: Vector3 = w.p
	var best := {}
	var bd := 1e9
	# Het touw van de botenkar
	if w.helling != null:
		if w.helling.bezig():
			return {}
		var hd: float = w.helling.touw_afstand(p)
		if hd < HellingMode.TOUW_R:
			bd = hd
			best = {"key": "E", "text": "Touw van de kar pakken", "pos": p + Vector3(0, 2.1, 0), "act": w.helling.pak_touw}
		# De kar duwen, een vlet uit de loods halen, de schuifdeuren
		var la: Dictionary = w.helling.loods.aanwijzing(p)
		if not la.is_empty() and float(la["afstand"]) < bd:
			bd = la["afstand"]
			best = la
	# Je eigen vlet in de loods: naam, nummer, beslag en onderhoud
	if w.helling != null and SpelerProfiel.heeft_vlet() and site.in_loods(p.x, p.z):
		var g: Node3D = main.haven.groep(Vloot.eigen_plek()) if main.haven != null else null
		if g != null and site.in_loods(g.global_position.x, g.global_position.z):
			var q := g.global_transform.affine_inverse() * p
			var kop := Vector2(maxf(0.0, absf(q.x) - 1.9), q.z).length()
			if q.x > 1.2 and kop < 1.7:      # bij de boeg, waar de naam staat; verderop pak je de kar
				return {"key": "E", "text": "%s: naam, beslag en onderhoud" % SpelerProfiel.toon_naam(), "pos": g.global_transform * Vector3(2.0, 1.3, 0.0), "act": _mijn_vlet}
	# De verfhoek
	var kl = main.get("klus")
	if kl != null:
		if kl.actief:
			return {}
		var ka: Dictionary = kl.aanwijzing()
		if not ka.is_empty():
			return ka
	# Schuifdeur van de loods
	var dl := site.to_world(float(MaasgroepSite.SHED["a0"]), float(MaasgroepSite.SHED["door_d"]))
	var dd := Vector2(p.x - dl.x, p.z - dl.y).length()
	if site.heeft_loods and dd < DOOR_R and dd < bd:
		bd = dd
		best = {"key": "E", "text": "Deur sluiten" if site.shed_door_open else "Deur openen",
			"pos": Vector3(dl.x, MaasgroepSite.QUAY_H + 2.1, dl.y), "act": _toggle_door}
	# RIB-motor op de motorbok
	var ml := site.shed_motor_local()
	var mw := site.to_world(ml.x, ml.y)
	var md := Vector2(p.x - mw.x, p.z - mw.y).length()
	if md < MOTOR_R and md < bd and not (site.rib_klaar and tender.active):
		bd = md
		best = {"key": "E", "text": "RIB ophalen" if tender.active else "RIB te water laten",
			"pos": Vector3(mw.x, MaasgroepSite.QUAY_H + 1.9, mw.y), "act": _motor}
	# Instappen: de RIB (de vletten onderaan)
	if tender.active:
		var rd: float = tender._foot_dist()
		if rd < TenderMode.BOARD_R and rd < bd:
			bd = rd
			best = {"key": "Enter", "text": "In de RIB stappen", "pos": tender.rib.pos + Vector3(0, 1.3, 0), "act": Callable()}
	for mb: BaldurMode in main.motorboten:
		var ba: Dictionary = mb.aanwijzing()
		if not ba.is_empty() and float(ba["afstand"]) < bd:
			bd = ba["afstand"]
			best = ba
	# Avontuur: loopplank, deuren van de stuurhut en het stuurwiel (gaan voor alles wat ernaast ligt)
	var ws = main.get("wachtschip")
	if ws != null and not ws.driving:
		var aa: Dictionary = ws.lopen.aanwijzing()
		if not aa.is_empty():
			return aa
	# Sleepboot Thor: de deur en het stuurwiel (gaan voor alles wat ernaast ligt)
	if w.thor != null:
		var ta: Dictionary = w.thor.aanwijzing()
		if not ta.is_empty():
			return ta
	if best.is_empty() and w.moor == null and not (w.helling != null and w.helling.vast) and w._boat_dist() < Walker.BOARD_R:
		return {"key": "E", "text": "Je boot vastleggen", "pos": main.phys.pos + Vector3(0, 1.6, 0), "act": w.losgooien}
	if best.is_empty():
		var vlet: Dictionary = w.instap()
		if not vlet.is_empty():
			best = {"key": "Enter", "text": ("Varen met de %s" if w.vletten != null and not w.vletten.aan_boord.is_empty() else "In de %s stappen") % vlet["naam"], "pos": vlet["pos"] + Vector3(0, 1.6, 0), "act": Callable()}
	return best


func _mijn_vlet() -> void:
	main.add_child(LoodsVlet.new(main))


func _toggle_door() -> void:
	var site := _site()
	site.shed_door_open = not site.shed_door_open


func _motor() -> void:
	if tender.active:
		tender.retrieve()
	else:
		tender.launch_from_shed()


## E afhandelen (aangeroepen via TenderMode.handle_key). true = afgehandeld.
func handle_key(ev: InputEventKey) -> bool:
	if Toetsen.code(ev) != KEY_E:
		return false
	var c := _find()
	if c.is_empty() or not (c["act"] as Callable).is_valid():
		return false
	(c["act"] as Callable).call()
	return true


func update(_dt: float) -> void:
	_cur = _find()
	var cam: Camera3D = main.get("camera")
	if _cur.is_empty() or cam == null or cam.is_position_behind(_cur["pos"]):
		_box.visible = false
		return
	_key.text = Pad.toets(_cur["key"])
	_txt.text = _cur["text"]
	var sp := cam.unproject_position(_cur["pos"])
	_box.reset_size()
	_box.position = sp - Vector2(_box.size.x * 0.5, _box.size.y)
	_box.visible = true


## Huidige aanwijzing als tekst (voor tests): "E: Deur openen" of "".
func current_text() -> String:
	return "" if _cur.is_empty() else "%s: %s" % [_cur["key"], _cur["text"]]
