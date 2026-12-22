extends CanvasLayer
## Eén scherm voor het opbouwen van het menu en de eerste vaart.
## De balk telt afgeronde bouwstappen, geen geschatte seconden.
var _tekst := Label.new()
var _balk := ProgressBar.new()


static var actief := DisplayServer.get_name() != "headless"


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	var vlak := ColorRect.new()
	vlak.color = Color("#0c1c29")
	add_child(vlak)
	vlak.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var midden := CenterContainer.new()
	vlak.add_child(midden)
	midden.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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


func stap(klaar: int, totaal: int, taak: String) -> void:
	_balk.max_value = totaal
	_balk.value = klaar
	_tekst.text = "%s   ·   %d%%" % [taak, roundi(100.0 * klaar / totaal)]
	# Ook vanuit _ready kan het eerste process_frame nog vóór het tekenen vallen.
	await get_tree().process_frame
	await get_tree().process_frame
