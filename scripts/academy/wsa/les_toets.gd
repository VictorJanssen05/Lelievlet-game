class_name LesToets
extends RefCounted
## Knoppen in lesteksten. In de lessen staat {sturen}, {schoot_aan}, ...; hier wordt dat de toets die de speler echt gebruikt,
## of de knop van de controller.

const TOETSEN := {"schoot_aan": "groot_aan", "schoot_los": "groot_vier", "fok_aan": "fok_aan", "fok_los": "fok_vier", "fok_over": "fok_stand"}


static func tekst(t: String) -> String:
	t = t.replace("{sturen}", Pad.naam(Pad.STICK_L) if Pad.actief else "%s en %s" % [Toetsen.naam("roer_bb"), Toetsen.naam("roer_sb")])
	for k: String in TOETSEN:
		t = t.replace("{%s}" % k, _pad(k) if Pad.actief else Toetsen.naam(TOETSEN[k]))
	t = t.replace("{opnieuw} vasthouden", "in het pauzemenu" if Pad.actief else Toetsen.naam("reset") + " vasthouden")
	t = t.replace("{anker}", "het actiewiel" if Pad.actief else Toetsen.naam("losgooien"))
	t = t.replace("{groot_strijk}", "het actiewiel" if Pad.actief else Toetsen.naam("hijs_groot"))
	return t.replace("{fok_strijk}", "het actiewiel" if Pad.actief else Toetsen.naam("hijs_fok"))


static func _pad(k: String) -> String:
	match k:
		"schoot_aan": return Pad.naam(Pad.TRIGGER_R)
		"schoot_los": return Pad.naam(JOY_BUTTON_RIGHT_SHOULDER)
		"fok_aan": return Pad.naam(Pad.TRIGGER_L)
		"fok_los": return Pad.naam(JOY_BUTTON_LEFT_SHOULDER)
	return Pad.naam(JOY_BUTTON_A)
