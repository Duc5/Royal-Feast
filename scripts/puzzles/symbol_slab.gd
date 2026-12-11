extends StaticBody2D

@export var index: int = 0 # number of stone
@export var starts_sun: bool = true # which face we start on

var is_sun: bool = true # track the state of our slab

@onready var sun_slab: Sprite2D = $Visual/SunSlab
@onready var moon_slab: Sprite2D = $Visual/MoonSlab

# whatever parent runs the puzzle. the cave uses Slab_Manager, the volcano uses
# MoonStoneChain, both just need an each_flip(index) function
var manager: Node

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	is_sun = starts_sun
	if get_parent().has_method("each_flip"):
		manager = get_parent()
	update_face()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func update_face() -> void: # switch the slab pngs when hit
	sun_slab.visible = is_sun
	moon_slab.visible = not is_sun
	
func set_face() -> void: # change the bool and call the visual changer
	is_sun = not is_sun
	update_face()
	
func receive_hit(aim: Vector2, reflected: bool) -> void: # detect hits
	if State.controls_locked: 
		return
	if manager != null: 
		manager.each_flip(index)
	else:
		set_face() # incase slab has no manager
	Sound.effect("whack")
	
	
		
	
	
