extends "res://tests/test_opstarten.gd"
## Dezelfde laadroute, maar dan met Harderhaven gekozen in het menu: ook dan mag het laadscherm niet stilvallen.
## godot --headless -s tests/test_harderhaven_opstarten.gd


func _initialize() -> void:
	kaart = Kaart.HARDERHAVEN
	super()
