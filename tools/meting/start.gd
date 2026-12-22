extends Node
func _ready() -> void:
	var m := preload("res://tools/meting/meting.gd").new()
	m.name = "Meting"
	get_tree().root.add_child.call_deferred(m)
