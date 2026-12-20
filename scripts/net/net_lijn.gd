class_name NetLijn
extends RefCounted
## Alleen voor proeven: houdt berichten even vast en laat er af en toe één vallen, zoals een slechte wifi.
## Alleen de snelle berichten (bediening en standen) vallen weg; de andere stuurt ENet in het echt ook opnieuw.

var vertraging_ms := 0.0
var wisseling_ms := 0.0
var verlies := 0.0
var _rij: Array = []
var _rng := RandomNumberGenerator.new()


func _init(vertraging := 0.0, wisseling := 0.0, weg := 0.0) -> void:
	vertraging_ms = vertraging
	wisseling_ms = wisseling
	verlies = weg
	_rng.seed = 7


func leg_in(van: int, b: PackedByteArray) -> void:
	var snel := not b.is_empty() and (b[0] == NetProtocol.INVOER or b[0] == NetProtocol.STAND)
	if snel and _rng.randf() < verlies:
		return
	_rij.append([Time.get_ticks_usec() + int((vertraging_ms + (_rng.randf() * wisseling_ms if snel else 0.0)) * 1000.0), van, b])


func haal_uit() -> Array:
	var nu := Time.get_ticks_usec()
	var uit := []
	var rest := []
	for x: Array in _rij:
		if x[0] <= nu:
			uit.append([x[1], x[2]])
		else:
			rest.append(x)
	_rij = rest
	return uit
