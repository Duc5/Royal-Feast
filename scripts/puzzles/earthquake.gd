extends Node2D

@export var ingredient_id: String = "mushroom" 
@export var shake_time: float = 120.0
@export var shake_strength: float = 6.0
@export var rock_interval: float = 0.45
@export var spawn_min_x: float = 560.0
@export var spawn_max_x: float = 920.0
# only the cave has a Rumble, the volcano reuses this script for its eruption shake
@onready var rumble: AudioStreamPlayer = get_node_or_null("Rumble")

var active: bool = false
var shake_left: float = 0.0
var rock_clock: float = 0.0
var camera: Camera2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	State.changed.connect(check_trigger)

func check_trigger() -> void: # checks whether ingredient claimed and need to shake
	if active:
		return
	if ingredient_id in State.inventory:
		start()
		
func start() -> void:
	active = true
	shake_left = shake_time
	Sound.effect("whack")
	var chef := get_tree().get_first_node_in_group("player")
	if rumble != null:
		rumble.play()
		Sound.music.stop() # the rumble takes over from the cave music
	if chef != null:
		camera = chef.get_node_or_null("Camera2D") # ensures the correct camera
		
		
func _exit_tree() -> void: # stops the rumble once player leaves cave
	if rumble != null:
		rumble.stop()
	if camera != null:
		camera.offset = Vector2.ZERO # ensure correct camera
		
		
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if not active:
		return
	if camera != null and shake_left > 0.0:
		shake_left = maxf(0.0, shake_left - delta)
		var amount := shake_strength * (shake_left / shake_time)
		# screen shake can be turned off in settings, the rocks still fall
		if not State.settings["shake"]:
			amount = 0.0
		camera.offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount)) # what creates actual shake
	elif camera != null:
		camera.offset = Vector2.ZERO
