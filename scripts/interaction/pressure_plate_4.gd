extends Area2D

#@onready var player:ChefPlayer = $"../../Chef"

@onready var seaweed087:Sprite2D = $"../Seaweed087/Sprite"
@onready var seaweed086:Sprite2D = $"../Seaweed086/Sprite"
@onready var seaweed087_collision:CollisionShape2D = $"../Seaweed087/Body/Collision"
@onready var seaweed086_collision:CollisionShape2D = $"../Seaweed086/Body/Collision"

@onready var slab1:StaticBody2D = $"../FlipBoard/FlipSlabMaze"
@onready var slab2:StaticBody2D = $"../FlipBoard/FlipSlabMaze2"
@export var trigger_distance: float = 15

func _process(_delta: float) -> void:
	var slab_dist1 = global_position.distance_to(slab1.global_position)

	print("4:",slab_dist1)
	if slab_dist1 < trigger_distance:
		seaweed087.visible = false
		seaweed086.visible = false
		seaweed087_collision.set_deferred("disabled", true)
		seaweed086_collision.set_deferred("disabled", true)
	else:
		seaweed087.visible = true
		seaweed086.visible = true
		seaweed087_collision.set_deferred("disabled", false)
		seaweed086_collision.set_deferred("disabled", false)
		
