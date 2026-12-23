extends CanvasLayer
## Eén scherm voor het opbouwen van het menu en de eerste vaart.
## De balk telt afgeronde bouwstappen, geen geschatte seconden.
var _tekst := Label.new()
var _balk := ProgressBar.new()

const FILM := "res://assets/laadfilm.ogv"      # gemaakt met tools/laadfilm
const FILM_MAAT := Vector2(16.0, 9.0)
static var _film_t := 0.0                       # s, waar het vorige laadscherm gebleven was
var _film: VideoStreamPlayer = null

static var nu: CanvasLayer = null      # het laadscherm dat nu open is
static var _beeld_ms := 0               # wanneer het vorige beeld klaar was
var _klaar := 0
var _totaal := 1
var _tik := 0

static var actief := DisplayServer.get_name() != "headless"


func _ready() -> void:
	nu = self
	tree_exiting.connect(func() -> void: nu = null)
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	var vlak := ColorRect.new()
	vlak.color = Color("#0c1c29")
	add_child(vlak)
	vlak.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_zet_film(vlak)
	var midden := CenterContainer.new()
	vlak.add_child(midden)
	midden.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _film != null:      # de balk onderin, zodat je de plas en de stad ziet
		midden.anchor_top = 0.82
	var kolom := VBoxContainer.new()
	kolom.custom_minimum_size.x = 440
	kolom.add_theme_constant_override("separation", 18)
	midden.add_child(kolom)
	var titel := Label.new()
	titel.text = "Lelievlet op de Kralingse Plas"
	titel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titel.add_theme_font_size_override("font_size", 28)
	kolom.add_child(titel)
	_balk.custom_minimum_size.y = 10
	_balk.show_percentage = false
	for stijl in ["background", "fill"]:
		var vorm := StyleBoxFlat.new()
		vorm.bg_color = Color("#263e50") if stijl == "background" else Color("#ffad5c")
		vorm.set_corner_radius_all(5)
		_balk.add_theme_stylebox_override(stijl, vorm)
	kolom.add_child(_balk)
	_tekst.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tekst.modulate = Color("#ceddea")
	kolom.add_child(_tekst)


## Dronevlucht boven de plas achter de balk: kant-en-klare video, dus het spel hoeft hier niets voor te tekenen.
## Hij loopt door van het ene laadscherm in het volgende. Zonder videobestand blijft het vlak gewoon donker.
func _zet_film(vlak: Control) -> void:
	if not ResourceLoader.exists(FILM):
		return
	vlak.clip_contents = true
	_film = VideoStreamPlayer.new()
	_film.stream = load(FILM)
	_film.expand = true
	_film.loop = true
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vlak.add_child(_film)
	var passen := func() -> void:      # beeldvullend, wat niet past valt buiten beeld
		var maat := FILM_MAAT * maxf(vlak.size.x / FILM_MAAT.x, vlak.size.y / FILM_MAAT.y)
		_film.size = maat
		_film.position = (vlak.size - maat) * 0.5
	vlak.resized.connect(passen)
	passen.call()
	_film.play()
	if _film_t > 0.0:
		_film.stream_position = _film_t
	else:
		_film.modulate.a = 0.0
		create_tween().tween_property(_film, "modulate:a", 1.0, 0.5)
	_film.tree_exiting.connect(func() -> void: _film_t = _film.stream_position)
	# donker verloop onderin, dan blijft de tekst leesbaar op het water
	var kleuren := Gradient.new()
	kleuren.set_color(0, Color(0.03, 0.07, 0.11, 0.0))
	kleuren.set_color(1, Color(0.03, 0.07, 0.11, 0.85))
	var verloop := GradientTexture2D.new()
	verloop.gradient = kleuren
	verloop.fill_to = Vector2(0.0, 1.0)
	var schaduw := TextureRect.new()
	schaduw.texture = verloop
	schaduw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	schaduw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vlak.add_child(schaduw)
	schaduw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	schaduw.anchor_top = 0.55


func stap(klaar: int, totaal: int, taak: String) -> void:
	_klaar = klaar
	_totaal = totaal
	_tik = 0
	_balk.step = 0.001
	_balk.max_value = totaal
	_balk.value = klaar
	_tekst.text = "%s   ·   %d%%" % [taak, roundi(100.0 * klaar / totaal)]
	# Ook vanuit _ready kan het eerste process_frame nog vóór het tekenen vallen.
	await get_tree().process_frame
	await get_tree().process_frame
	_beeld_ms = Time.get_ticks_msec()


## Tussendoor even een beeld tekenen tijdens een lange bouwstap, zodat het venster blijft reageren en de balk doorloopt.
## Zonder laadscherm (tests, server) gaat het bouwen gewoon in één keer door.
static func adem(taak := "") -> void:
	if nu == null or not is_instance_valid(nu) or not actief:
		return
	nu._tik += 1
	if Time.get_ticks_msec() - _beeld_ms < 40:
		return
	nu._vooruit(taak)
	await (Engine.get_main_loop() as SceneTree).process_frame
	_beeld_ms = Time.get_ticks_msec()


func _vooruit(taak: String) -> void:
	_balk.value = _klaar + 1.0 - pow(0.9, _tik)      # kruipt naar de volgende stap toe, er nooit voorbij
	var naam := taak if taak != "" else _tekst.text.get_slice("   ·", 0)
	_tekst.text = "%s   ·   %d%%" % [naam, floori(100.0 * _balk.value / _totaal)]
