extends Area2D

#@onready var player:ChefPlayer = $"../../Chef"

@onready var seaweed043:Sprite2D = $"../Seaweed043/Sprite"
@onready var seaweed042:Sprite2D = $"../Seaweed042/Sprite"
@onready var seaweed065:Sprite2D = $"../Seaweed065/Sprite"
@onready var seaweed043_collision:CollisionShape2D = $"../Seaweed043/Body/Collision"
@onready var seaweed042_collision:CollisionShape2D = $"../Seaweed042/Body/Collision"
@onready var seaweed065_collision:CollisionShape2D = $"../Seaweed065/Body/Collision"

@onready var slab3:StaticBody2D = $"../FlipBoard/FlipSlabMaze3"

@export var trigger_distance: float = 15

func _process(_delta: float) -> void:
	var slab_dist3 = global_position.distance_to(slab3.global_position)
	print("2:",slab_dist3)
	if slab_dist3 < trigger_distance:
		seaweed043.visible = false
		seaweed042.visible = false
		seaweed065.visible = false
		seaweed043_collision.set_deferred("disabled", true)
		seaweed042_collision.set_deferred("disabled", true)
		seaweed065_collision.set_deferred("disabled", true)
	else:
		seaweed043.visible = true
		seaweed042.visible = true
		seaweed065.visible = true
		seaweed043_collision.set_deferred("disabled", false)
		seaweed042_collision.set_deferred("disabled", false)
		seaweed065_collision.set_deferred("disabled", false)
		
