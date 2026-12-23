class_name HavenKlank
extends AudioStreamPlayer
## Rust aan de steiger: een opname van kabbelend water, zolang je in het menu naar je vlet kijkt.


func _ready() -> void:
	Voorkeuren.luister(_volume)
	if Klank.stil():
		return
	stream = Klank.lus("water")
	play()


func _volume() -> void:
	volume_db = Klank.db(0.35 * float(Voorkeuren.wil("vol_natuur")))
