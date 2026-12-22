class_name BootnamenUi
extends SpelPaneel
## Samen zeilen: alle bootnamen onder elkaar. Iedereen kan een naam melden; wie het spel openzette kan hem afkeuren en een
## woord aan het filter toevoegen.

var net: NetClient


func _init(c: NetClient) -> void:
	super("Bootnamen")
	net = c
	doos.add_child(InstelRegels.alinea("Keur je een naam af, dan ziet iedereen een neutrale naam en moet de speler een andere kiezen." if net.beheerder
		else "Staat er een naam op een boot die niet kan? Meld hem hier, dan kijkt wie het spel openzette ernaar.", 14))
	var n := 0
	for plek: int in net.passen:
		var p: Dictionary = net.passen[plek]
		var id := int(p["speler"])
		if id == net.mijn_id:
			continue
		n += 1
		var rij := HBoxContainer.new()
		rij.add_theme_constant_override("separation", 10)
		var t := InstelRegels.alinea("%s\n%s, zeilnummer %s" % [p["naam"], net.spelers.get(id, {}).get("naam", "?"), p["nummer"]], 16, InstelRegels.TEKST)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rij.add_child(t)
		var b := InstelRegels.knop("Afkeuren" if net.beheerder else "Melden", false, 15)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void:
			net.vraag("keur_naam_af" if net.beheerder else "meld_naam", {"wie": id})
			b.disabled = true)
		rij.add_child(b)
		doos.add_child(rij)
	if n == 0:
		doos.add_child(InstelRegels.alinea("Er is nu niemand anders met een eigen vlet.", 15))
	if net.beheerder:
		doos.add_child(InstelRegels.tekst("Woord verbieden", 15, InstelRegels.GEEL))
		var w := LineEdit.new()
		w.max_length = NaamFilter.MAX
		w.placeholder_text = "Mag in geen enkele bootnaam"
		doos.add_child(w)
		knop("Toevoegen", func() -> void:
			if w.text.strip_edges() != "":
				net.vraag("woord", {"woord": w.text})
				w.text = "")
	knop("Sluiten", sluit, true).grab_focus.call_deferred()
