extends Area2D

#@onready var player:ChefPlayer = $"../../Chef"
#gets walls
@onready var seaweed045:Sprite2D = $"../Seaweed045/Sprite"
@onready var seaweed046:Sprite2D = $"../Seaweed046/Sprite"
@onready var seaweed045_collision:CollisionShape2D = $"../Seaweed045/Body/Collision"
@onready var seaweed046_collision:CollisionShape2D = $"../Seaweed046/Body/Collision"

@onready var slab1:StaticBody2D = $"../FlipBoard/FlipSlabMaze"

@export var trigger_distance: float = 15

func _process(_delta: float) -> void:
	#finds distance between slab and pressure plate
	var slab_dist1 = global_position.distance_to(slab1.global_position)
	print("1:",slab_dist1)
	if slab_dist1 < trigger_distance:
		#if slab is on top then make the maze area disappear
		seaweed045.visible = false
		seaweed046.visible = false
		seaweed045_collision.set_deferred("disabled", true)
		seaweed046_collision.set_deferred("disabled", true)
	else: 
		#when the slab has been removed the maze area reappears
		seaweed045.visible = true
		seaweed046.visible = true
		seaweed045_collision.set_deferred("disabled", false)
		seaweed046_collision.set_deferred("disabled", false)
		
