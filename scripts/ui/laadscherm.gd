extends CanvasLayer
## Eén scherm voor het opbouwen van het menu en de eerste vaart.
## De balk telt afgeronde bouwstappen, geen geschatte seconden.
var _tekst := Label.new()
var _balk := ProgressBar.new()

const FILM := "res://assets/laadfilm.ogv"      # gemaakt met tools/laadfilm
const FILM_MAAT := Vector2(16.0, 9.0)
static var _film_t := 0.0                       # s, waar het vorige laadscherm gebleven was
var _film: VideoStreamPlayer = null
var titel := Label.new()
var _kaart := Kaart.PLAS

static var nu: CanvasLayer = null      # het laadscherm dat nu open is
static var _hoofd := OS.get_main_thread_id()
static var _beurt_ms := 0               # wanneer de bouwdraad voor het laatst op een beeld wachtte
const BEURT := 8                        # ms, zo lang bouwt de draad door voordat hij wacht tot dat verwerkt is
const HULP := 9                         # ms per beeld waarin de hoofddraad verwerkt wat de bouwdraad klaarzet
var _slot := Mutex.new()                # _klaar, _tik en _taak komen ook van de bouwdraad
var _klaar := 0
var _totaal := 1
var _tik := 0
var _taak := ""
var _deel := -2.0                       # meld(): 0..1 = balk, -1 = alleen tekst, -2 = de balk volgt de bouwstappen
var kolom := VBoxContainer.new()        # onder de balk mag de opstarter er een knop bij zetten
var _rondes := 0                        # telt hoe vaak de hoofddraad dat gedaan heeft
var _draad: Thread = null
var _weg := false

static var actief := DisplayServer.get_name() != "headless"


func _ready() -> void:
	nu = self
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
	var plek := func() -> void:      # de balk onderin, zodat je de plas en de stad ziet; hoger als er een knop bij staat
		if _film != null:
			midden.anchor_top = 0.82 if kolom.get_combined_minimum_size().y < 125.0 else 0.62
	kolom.minimum_size_changed.connect(plek)
	kolom.custom_minimum_size.x = 440
	kolom.add_theme_constant_override("separation", 18)
	midden.add_child(kolom)
	titel.text = "Lelievlet op de Kralingse Plas"
	titel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titel.add_theme_font_size_override("font_size", 28)
	kolom.add_child(titel)
	_balk.custom_minimum_size.y = 10
	_balk.show_percentage = false
	_balk.step = 0.001
	for stijl in ["background", "fill"]:
		var vorm := StyleBoxFlat.new()
		vorm.bg_color = Color("#263e50") if stijl == "background" else Color("#ffad5c")
		vorm.set_corner_radius_all(5)
		_balk.add_theme_stylebox_override(stijl, vorm)
	kolom.add_child(_balk)
	_tekst.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tekst.modulate = Color("#ceddea")
	kolom.add_child(_tekst)
	plek.call()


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


## Een ander vaargebied dan de plas: zijn eigen naam, en een foto uit het spel in plaats van de vlucht boven de plas.
func zet_kaart(id: String) -> void:
	if id == _kaart:
		return
	_kaart = id
	titel.text = Kaart.LIJST[id]["laadtitel"]
	var pad: String = Kaart.LIJST[id]["beeld"]
	if _film == null or not ResourceLoader.exists(pad):
		return
	var foto := TextureRect.new()
	foto.texture = load(pad)
	foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foto.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	foto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film.add_sibling(foto)
	foto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_film.paused = true


## Tekst en balk zelf bepalen in plaats van bouwstappen tellen (de opstarter, bij het ophalen van een update).
## deel = 0..1, of -1 voor alleen tekst. De eerstvolgende stap() telt weer gewoon.
func meld(tekst: String, deel := -1.0) -> void:
	_deel = deel
	_taak = tekst
	_balk.modulate.a = 1.0 if deel >= 0.0 else 0.0


## Waar de film nu is, zodat een volgend venster daar verder kan gaan.
static func film_plek() -> float:
	return nu._film.stream_position if nu != null and nu._film != null else _film_t


## Het laadscherm dat al open is, of een nieuw. Tussen twee scènes blijft het hangen, dan loopt de film gewoon door.
static func open(ouder: Node) -> CanvasLayer:
	if nu == null:
		ouder.add_child(new())
	return nu


## Naar een andere scène, met het laadscherm ervoor terwijl die van schijf komt. De nieuwe scène sluit het laadscherm.
static func naar(boom: SceneTree, scene: String, taak: String, totaal: int) -> void:
	if not actief:
		boom.change_scene_to_file(scene)
		return
	var scherm := open(boom.root)
	if boom.current_scene != null:      # wat er nog achter hangt, doet niets meer
		boom.root.gui_release_focus()
		boom.current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	await scherm.stap(0, totaal, taak)
	ResourceLoader.load_threaded_request(scene)
	while ResourceLoader.load_threaded_get_status(scene) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await boom.process_frame
	boom.change_scene_to_packed(ResourceLoader.load_threaded_get(scene))


func sluit() -> void:
	hide()
	queue_free()


func _exit_tree() -> void:
	nu = null
	_weg = true
	if _draad != null:      # het spel wordt gesloten tijdens het laden
		_draad.wait_to_finish()


## De balk schuift rustig naar waar het bouwen is.
func _process(dt: float) -> void:
	_help_draad()
	if _deel > -2.0:
		_balk.max_value = 1.0
		_balk.value = maxf(0.0, _deel)
		_tekst.text = _taak if _deel < 0.0 else "%s   ·   %d%%" % [_taak, floori(100.0 * _deel)]
		return
	_slot.lock()
	var doel := minf(_klaar + 1.0 - pow(0.9, _tik), _totaal)
	var taak := _taak
	_slot.unlock()
	_balk.max_value = _totaal
	_balk.value = maxf(_balk.value, lerpf(_balk.value, doel, 1.0 - exp(-6.0 * dt)))
	_tekst.text = "%s   ·   %d%%" % [taak, floori(100.0 * _balk.value / _totaal)]


## De bouwdraad mag niet zelf bij de videokaart: vormen en plaatjes gaan in een rij die de hoofddraad afwerkt. Vaker dan één
## keer per beeld, want op sommige antwoorden (de punten van een vorm) staat de bouwdraad te wachten.
func _help_draad() -> void:
	var eind := Time.get_ticks_msec() + HULP
	while _draad != null and _draad.is_alive() and Time.get_ticks_msec() < eind:
		RenderingServer.force_sync()
		_rondes += 1
		OS.delay_usec(100)


static func op_hoofddraad() -> bool:
	return OS.get_thread_caller_id() == _hoofd


func stap(klaar: int, totaal: int, taak: String) -> void:
	_slot.lock()
	if (totaal != _totaal or _deel > -2.0) and op_hoofddraad():
		_deel = -2.0
		_balk.modulate.a = 1.0
		_balk.max_value = totaal
		_balk.value = 0.0
	_klaar = klaar
	_totaal = totaal
	_tik = 0
	_taak = taak
	_slot.unlock()
	if not op_hoofddraad():
		rust()
		return
	# Ook vanuit _ready kan het eerste process_frame nog vóór het tekenen vallen.
	await get_tree().process_frame
	await get_tree().process_frame


## Bouw iets op een eigen draad, zodat het laadscherm vloeiend doorloopt. werk mag niets aanraken wat al in de scèneboom
## hangt: hang wat je bouwt er pas daarna in. Zonder laadscherm (tests, server) gebeurt alles gewoon hier.
static func op_draad(werk: Callable) -> void:
	if nu == null or not actief or not op_hoofddraad():
		await werk.call()
		return
	var scherm := nu
	var draad := Thread.new()
	scherm._draad = draad
	draad.start(werk)
	while draad.is_alive():
		await (Engine.get_main_loop() as SceneTree).process_frame
	scherm._draad = null
	draad.wait_to_finish()


## Op de bouwdraad: geef de videokaart de kans om te verwerken wat er tot nu toe gebouwd is. Anders komt alles in één keer
## en staat het beeld alsnog stil. Zet dit in lange lussen; op de hoofddraad doet het niets.
static func rust(taak := "") -> void:
	var scherm := nu
	if scherm == null or not actief or op_hoofddraad():
		return
	scherm._slot.lock()
	scherm._tik += 1
	if taak != "":
		scherm._taak = taak
	scherm._slot.unlock()
	if Time.get_ticks_msec() - _beurt_ms < BEURT:
		return
	var r: int = scherm._rondes
	while scherm._rondes == r and not scherm._weg:
		OS.delay_usec(100)
	_beurt_ms = Time.get_ticks_msec()


## Tussen twee bouwstappen. Op de bouwdraad hetzelfde als rust(), op de hoofddraad wachten we op het volgende beeld.
static func adem(taak := "") -> void:
	if nu == null or not actief:
		return
	if not op_hoofddraad():
		rust(taak)
		return
	nu._tik += 1
	if taak != "":
		nu._taak = taak
	await (Engine.get_main_loop() as SceneTree).process_frame
