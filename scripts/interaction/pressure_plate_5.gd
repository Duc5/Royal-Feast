#extends Area2D
#
##@onready var player:ChefPlayer = $"../../Chef"
#
#@onready var seaweed017:Sprite2D = $"../Seaweed017/Sprite"
#@onready var seaweed003:Sprite2D = $"../Seaweed003/Sprite"
#@onready var seaweed085:Sprite2D = $"../Seaweed085/Sprite"
#@onready var seaweed075:Sprite2D = $"../Seaweed075/Sprite"
#@onready var seaweed074:Sprite2D = $"../Seaweed074/Sprite"
#@onready var seaweed017_collision:CollisionShape2D = $"../Seaweed017/Body/Collision"
#@onready var seaweed003_collision:CollisionShape2D = $"../Seaweed003/Body/Collision"
#@onready var seaweed085_collision:CollisionShape2D = $"../Seaweed085/Body/Collision"
#@onready var seaweed075_collision:CollisionShape2D = $"../Seaweed075/Body/Collision"
#@onready var seaweed074_collision:CollisionShape2D = $"../Seaweed074/Body/Collision"
#
#@onready var slab1:StaticBody2D = $"../FlipBoard/FlipSlabMaze"
#@onready var slab3:StaticBody2D = $"../FlipBoard/FlipSlabMaze3"
#@export var trigger_distance: float = 15
#
#func _process(_delta: float) -> void:
	#var slab_dist3 = global_position.distance_to(slab3.global_position)
	#print("5:", slab_dist3)
#
	#if slab_dist3 < trigger_distance:
		#seaweed017.visible = false
		#seaweed003.visible = false
		#seaweed085.visible = false
		#seaweed075.visible = false
		#seaweed074.visible = false
		#seaweed017_collision.set_deferred("disabled", true)
		#seaweed003_collision.set_deferred("disabled", true)
		#seaweed085_collision.set_deferred("disabled", true)
		#seaweed075_collision.set_deferred("disabled", true)
		#seaweed074_collision.set_deferred("disabled", true)
	#else:
		#seaweed017.visible = true
		#seaweed003.visible = true
		#seaweed085.visible = true
		#seaweed075.visible = true
		#seaweed074.visible = true
		#seaweed017_collision.set_deferred("disabled", false)
		#seaweed003_collision.set_deferred("disabled", false)
		#seaweed085_collision.set_deferred("disabled", false)
		#seaweed075_collision.set_deferred("disabled", false)
		#seaweed074_collision.set_deferred("disabled", false)
		#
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
