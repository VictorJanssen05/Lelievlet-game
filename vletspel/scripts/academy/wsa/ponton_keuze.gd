class_name PontonKeuze
extends SpelPaneel
## Bij een ponton: welke manoeuvre wil je oefenen, en met hoeveel hulp? Het spel vaart door terwijl dit openstaat.

const BREED := 470.0


func _init(o: PontonOefening, nr: int) -> void:
	super("Oefenen bij %s" % Pontons.naam(nr), BREED, 0.25)
	if o.bezig():
		var s := MenuKnop.maak("Stoppen met oefenen", "stoppen", MenuStijl.RUSTIG, func() -> void:
			sluit()
			o.stop(), 52.0, 18)
		doos.add_child(s)
	doos.add_child(MenuKeuze.nieuw("Hulp en tips", "boek", MenuStijl.RUSTIG, range(1, Leerlijn.NIVEAUS + 1).map(func(n: int) -> Array: return [n, "WSA %d" % n]),
		PontonOefening.hulp_niveau, o.zet_niveau))
	var eerste: MenuKnop = null
	for x: Dictionary in PontonOefening.lijst():
		var id: String = x["id"]
		var b := MenuKnop.maak(x["naam"], x["icoon"], MenuStijl.LEREN, func() -> void:
			sluit()
			o.kies(nr, id), 52.0, 19)
		var wie := o.wie(nr, id)
		var ster := PontonOefening.sterren(id)
		b.zet_rechts(", ".join(wie) if not wie.is_empty() else "" if ster > 0 else "WSA %d" % int(x["wsa"]), ster)
		doos.add_child(b)
		if eerste == null or id == str(o.oefening.get("id", "")):
			eerste = b
	doos.add_child(MenuKnop.maak("Sluiten", "terug", MenuStijl.RUSTIG, sluit, 52.0, 18))
	eerste.grab_focus.call_deferred()
