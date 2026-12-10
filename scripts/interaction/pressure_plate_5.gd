extends Area2D

#@onready var player:ChefPlayer = $"../../Chef"

@onready var seaweed080:Sprite2D = $"../Seaweed080/Sprite"
@onready var seaweed079:Sprite2D = $"../Seaweed079/Sprite"
@onready var seaweed034:Sprite2D = $"../Seaweed034/Sprite"
@onready var seaweed069:Sprite2D = $"../Seaweed069/Sprite"
@onready var seaweed021:Sprite2D = $"../Seaweed021/Sprite"
@onready var seaweed080_collision:CollisionShape2D = $"../Seaweed080/Body/Collision"
@onready var seaweed079_collision:CollisionShape2D = $"../Seaweed079/Body/Collision"
@onready var seaweed034_collision:CollisionShape2D = $"../Seaweed034/Body/Collision"
@onready var seaweed069_collision:CollisionShape2D = $"../Seaweed069/Body/Collision"
@onready var seaweed021_collision:CollisionShape2D = $"../Seaweed021/Body/Collision"

@onready var slab1:StaticBody2D = $"../FlipBoard/FlipSlabMaze"
@onready var slab3:StaticBody2D = $"../FlipBoard/FlipSlabMaze3"
@export var trigger_distance: float = 15

func _process(_delta: float) -> void:
	var slab_dist3 = global_position.distance_to(slab3.global_position)
	print("3:", slab_dist3)

	if slab_dist3 < trigger_distance:
		seaweed080.visible = false
		seaweed079.visible = false
		seaweed034.visible = false
		seaweed069.visible = false
		seaweed021.visible = false
		seaweed080_collision.set_deferred("disabled", true)
		seaweed079_collision.set_deferred("disabled", true)
		seaweed034_collision.set_deferred("disabled", true)
		seaweed069_collision.set_deferred("disabled", true)
		seaweed021_collision.set_deferred("disabled", true)
	else:
		seaweed080.visible = true
		seaweed079.visible = true
		seaweed034.visible = true
		seaweed069.visible = true
		seaweed021.visible = true
		seaweed080_collision.set_deferred("disabled", false)
		seaweed079_collision.set_deferred("disabled", false)
		seaweed034_collision.set_deferred("disabled", false)
		seaweed069_collision.set_deferred("disabled", false)
		seaweed021_collision.set_deferred("disabled", false)
