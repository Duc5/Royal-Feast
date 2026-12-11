class_name SeaweedPlate
extends Area2D
# yash's level 3 pressure plates. there used to be five copies of this script
# (pressure_plate.gd to pressure_plate_5.gd), one per plate, each with its own
# seaweed paths typed in. now every plate uses this one and the seaweed it
# clears is picked in the inspector. same behaviour as before: a slab sitting
# on the plate clears its seaweed, taking it off brings the seaweed back


signal pressed_changed(is_pressed: bool)

# the maze slab that presses this plate
@export var slab: Node2D
#gets walls
@export var seaweeds: Array[Node2D] = []
# seaweed that shows again when the slab leaves but stays walkable. plate 2's
# first two strands always worked like this in yash's version, so it's kept
@export var always_walkable: Array[Node2D] = []
@export var trigger_distance: float = 15

var pressed: bool = false
var applied: bool = false


func _process(_delta: float) -> void:
	#finds distance between slab and pressure plate
	var now_pressed := global_position.distance_to(slab.global_position) < trigger_distance

	# only touch the seaweed when it actually changes, the old scripts set
	# every collision every frame
	if applied and now_pressed == pressed:
		return

	applied = true
	pressed = now_pressed
	#if slab is on top then make the maze area disappear
	#when the slab has been removed the maze area reappears
	for weed in seaweeds:
		weed.get_node("Sprite").visible = not pressed
		var walkable := pressed or weed in always_walkable
		weed.get_node("Body/Collision").set_deferred("disabled", walkable)

	pressed_changed.emit(pressed)
