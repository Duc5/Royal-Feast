extends Node2D

#region references which area of the map is loaded into scene
var region: Node2D

@onready var chef: ChefPlayer = $Chef
@onready var hud: Control = $HUD/Canvas

func _ready() -> void:
#	Register event listener, connecting game state to calling its corresponding function 
	State.travel_requested.connect(travel)
	State.ending_requested.connect(hud.begin_ending)
	hud.new_game_requested.connect(new_game)
	hud.continue_requested.connect(continue_game)
	
#	Starting map
	load_region("village")
	
	State.controls_locked = true

#If there is a save, player can choose to restart or continue game
func new_game() -> void:
	State.reset()
	load_region("village")
	chef.health.restore()
	State.controls_locked = false
	hud.mode = "none"
	State.save_game()

func continue_game() -> void:
	if State.load_game():
		load_region(State.region_id,State.chef_position)
		chef.health.restore()
		State.controls_locked = false
		hud.mode = "none"
	else:
		new_game()

#wrapper function for load_region, to change region/scence
func travel(id: String) -> void:
#	Guard clause
	if State.controls_locked:
		return

	load_region(id)
	State.save_game()
	State.notified.emit("Arrived · " + hud.REGION_NAMES[id])
	
#load new current region into region slot and change game state
func load_region(id: String, spawn: Vector2 = Vector2.INF) -> void:
	if is_instance_valid(region):
#		detach current region from regionSlot node
		$RegionSlot.remove_child(region)
		region.queue_free()

#	clear projectiles associated with that region rocks/fireballs
	var projectiles := get_tree().get_nodes_in_group("projectile")
	for projectile in projectiles:
		projectile.queue_free()

	State.region_id = id
	region = load("res://scenes/regions/"+id+".tscn").instantiate()
	$RegionSlot.add_child(region)

	# The garden's slabs reset when the scene loads, so resume at its puzzle start.
	if id == "tutorial_farm":
		spawn = region.get_node("GardenLayout/PlacementMarkers/ChefStart").global_position

	elif spawn == Vector2.INF:
		if id == "village":
			spawn = region.get_node("HomeStart").global_position
#		Each region should have a ChefStart marker
		elif region.has_node("ChefStart"):
			spawn = region.get_node("ChefStart").global_position
		else:
			spawn = Vector2(480, 688)
#	clear player interaction with previous region, reset movements and position 
	chef.position = spawn
	chef.checkpoint = spawn
	chef.velocity = Vector2.ZERO
	chef.dodge_time = 0.0
	chef.attack_time = 0.0
	chef.attack_cooldown = 0.0
	chef.height = 0
	chef.vertical_speed = 0
	chef.hovering = false
	chef.launch_wind = null
	var camera: Camera2D = chef.get_node("Camera2D")
	var bounds := State.region_size()
	camera.limit_right = bounds.x
	camera.limit_bottom = bounds.y
	camera.position = Vector2.ZERO
	chef.interaction.target = null
	camera.reset_smoothing()
	State.chef_position = spawn
	State.has_rock = false
	Sound.region(id)
	
#	Signal game state changed
	State.changed.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and not event.is_echo():
		if not State.controls_locked:
			if State.region_id in ["cave", "level_3_terrain"]:
				get_viewport().set_input_as_handled()
				restart_region.call_deferred()


func restart_region() -> void:
	if State.controls_locked or State.region_id not in ["cave", "level_3_terrain"]:
		return
	if State.region_id == "cave":
		if "mushroom" in State.inventory:
			State.notified.emit("You have already completed this puzzle.")
			return
		State.flags.erase("cave_bridge")
	load_region(State.region_id)
	chef.hit_ids.clear()
	State.input_grace_frames = 2
	State.save_game()
	State.notified.emit("Puzzle restarted.")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		State.save_game()

func _exit_tree() -> void:
	Sound.stop_all()
