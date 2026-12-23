class_name Klank
extends RefCounted
## Laadt de opgenomen geluiden uit assets/geluid. Bronnen en licenties: assets/geluid/BRONNEN.md.

const MAP := "res://assets/geluid/"


static func stil() -> bool:
	return DisplayServer.get_name() == "headless"


static func opname(naam: String) -> AudioStream:
	return load(MAP + naam + ".ogg")


## Dezelfde opname, maar dan eindeloos. De bestanden zijn zo geknipt dat de naad niet te horen is.
static func lus(naam: String) -> AudioStream:
	var s: AudioStreamOggVorbis = opname(naam).duplicate()
	s.loop = true
	return s


## Een paar opnames door elkaar, elke keer iets anders van toon en sterkte, zodat het niet mechanisch klinkt.
static func wissel(namen: Array, toon := 1.08, sterkte := 2.0) -> AudioStreamRandomizer:
	var r := AudioStreamRandomizer.new()
	r.random_pitch = toon
	r.random_volume_offset_db = sterkte
	for n: String in namen:
		r.add_stream(-1, opname(n))
	return r


static func db(sterkte: float) -> float:
	return linear_to_db(maxf(sterkte, 0.0001))
