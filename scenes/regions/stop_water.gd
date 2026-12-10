extends Area2D

@onready var terrain2:TileMapLayer = $"../Terrain2"
@onready var terrain1:TileMapLayer = $"../Terrain"

@onready var slab:StaticBody2D = $"../FlipBoard/FlipSlab24"

@export var trigger_distance: float = 15

func _process(_delta: float) -> void:
	var slab_dist = global_position.distance_to(slab.global_position)
	if slab_dist < trigger_distance:
		terrain1.visible = false
		terrain2.visible = true
	else: 
		terrain1.visible = true
		terrain2.visible = false
