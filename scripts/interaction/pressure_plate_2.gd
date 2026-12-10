extends Area2D

#@onready var player:ChefPlayer = $"../../Chef"

@onready var seaweed017:Sprite2D = $"../Seaweed017/Sprite"
@onready var seaweed003:Sprite2D = $"../Seaweed003/Sprite"
@onready var seaweed052:Sprite2D = $"../Seaweed052/Sprite"
@onready var seaweed057:Sprite2D = $"../Seaweed057/Sprite"
@onready var seaweed093:Sprite2D = $"../Seaweed093/Sprite"
@onready var seaweed017_collision:CollisionShape2D = $"../Seaweed017/Body/Collision"
@onready var seaweed003_collision:CollisionShape2D = $"../Seaweed003/Body/Collision"
@onready var seaweed052_collision:CollisionShape2D = $"../Seaweed052/Body/Collision"
@onready var seaweed057_collision:CollisionShape2D = $"../Seaweed057/Body/Collision"
@onready var seaweed093_collision:CollisionShape2D = $"../Seaweed093/Body/Collision"


@onready var slab2:StaticBody2D = $"../FlipBoard/FlipSlabMaze2"

@export var trigger_distance: float = 25

func _process(_delta: float) -> void:
	var slab_dist2 = global_position.distance_to(slab2.global_position)
	print(slab_dist2)
	if slab_dist2 < trigger_distance:
		seaweed017.visible = false
		seaweed003.visible = false
		seaweed052.visible = false
		seaweed057.visible = false
		seaweed093.visible = false
		seaweed017_collision.set_deferred("disabled", true)
		seaweed003_collision.set_deferred("disabled", true)
		seaweed052_collision.set_deferred("disabled", true)
		seaweed057_collision.set_deferred("disabled", true)
		seaweed093_collision.set_deferred("disabled", true)
	else:
		seaweed017.visible = true
		seaweed003.visible = true
		seaweed052.visible = true
		seaweed057.visible = true
		seaweed093.visible = true
		seaweed017_collision.set_deferred("disabled", true)
		seaweed003_collision.set_deferred("disabled", true)
		seaweed052_collision.set_deferred("disabled", false)
		seaweed057_collision.set_deferred("disabled", false)
		seaweed093_collision.set_deferred("disabled", false)
