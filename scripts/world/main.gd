extends Node2D

#region references which area of the map is loaded into scene
var region: Node2D

@onready var chef: ChefPlayer = $Chef
@onready var hud: Control = $HUD/Canvas
# how much of the screen the hud's top and bottom bars cover. the camera is
# allowed to go this far past the map so nothing important sits under them
const HUD_TOP := 44
const HUD_BOTTOM := 24

# one line on how each early level's puzzle works, shown once on arrival
const FIRST_TIPS: Dictionary = {
	"tutorial_farm": "Left-click a slab to flip it away from you. Z undoes a flip, R puts them all back.",
	"cave": "Hit a stone and watch where the moonlight jumps. R resets.",
	"level_3_terrain": "Flip slabs onto the orange plates to sink the weed. Z undoes, R resets."}

func _ready() -> void:
#	Register event listener, connecting game state to calling its corresponding function 
	State.travel_requested.connect(travel)
	State.ending_requested.connect(hud.begin_ending)
	hud.new_game_requested.connect(new_game)
	hud.continue_requested.connect(continue_game)
	State.collected.connect(sparkle)
	
#	Starting map
	load_region("village")
	
	State.controls_locked = true

# a burst of gold sparks around the chef whenever an ingredient goes in the
# bag, parented to the chef so it draws on top of the map. done here instead of in each pickup since the tomatoes, the venison and
# the rest all get collected in different ways
func sparkle(_id: String) -> void:
	var burst: CPUParticles2D = preload("res://scenes/effects/pickup_sparkle.tscn").instantiate()
	burst.position = Vector2(0, -12)
	chef.add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)

#If there is a save, player can choose to restart or continue game
func new_game() -> void:
	State.reset()
	load_region("village")
	State.controls_locked = false
	hud.mode = "none"
	State.save_game()

func continue_game() -> void:
	if State.load_game():
		load_region(State.region_id,State.chef_position)
		State.controls_locked = false
		hud.mode = "none"
	else:
		new_game()

#wrapper function for load_region, to change region/scence
func travel(id: String) -> void:
#	Guard clause
	if State.controls_locked:
		return

	# remember where we came from, so the next region can put the chef
	# next to its gate back there instead of all the way at the start
	var from: String = State.region_id
	load_region(id, Vector2.INF, from)
	State.save_game()
	# the first time into a puzzle level the arrival popup also says how its
	# puzzle is worked. levels 4 and 5 already do this themselves. simulated
	# playtest: levels 1-3 only explained it if you talked to the npc first
	var message: String = "Arrived · " + hud.REGION_NAMES[id]
	if id in FIRST_TIPS and not State.flags.get("tip_" + id, false):
		State.flags["tip_" + id] = true
		message += "\n" + FIRST_TIPS[id]
	State.notified.emit(message)
	
#load new current region into region slot and change game state
func load_region(id: String, spawn: Vector2 = Vector2.INF, from: String = "") -> void:
	if is_instance_valid(region):
#		detach current region from regionSlot node
		$RegionSlot.remove_child(region)
		region.queue_free()

	State.region_id = id
	region = load("res://scenes/regions/"+id+".tscn").instantiate()
	$RegionSlot.add_child(region)

	# The garden's slabs reset when the scene loads, so resume at its puzzle start.
	if id == "tutorial_farm":
		spawn = region.get_node("GardenLayout/PlacementMarkers/ChefStart").global_position

		# tomatoes already in the bag means the garden's done, so don't make them
		# rebuild the bridge just to reach the exit again after a continue
		if "tomato" in State.inventory and region.has_node("AfterTomatoes"):
			spawn = region.get_node("AfterTomatoes").global_position

	elif spawn == Vector2.INF:
		if id == "village":
			spawn = region.get_node("HomeStart").global_position
		# walking back through a gate lands you by that gate (a From_<region> marker),
		# otherwise going back to level 3 meant solving the whole river again
		elif from != "" and region.has_node("From_" + from):
			spawn = region.get_node("From_" + from).global_position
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
	var camera: Camera2D = chef.get_node("Camera2D")
	var bounds := State.region_size()
	camera.limit_right = bounds.x
	camera.limit_bottom = bounds.y + HUD_BOTTOM
	# the top bar covers the first 44px of the screen, so without this the top
	# row of every map was hidden behind it (level 3's top plate was under it)
	camera.limit_top = -HUD_TOP
	camera.position = Vector2.ZERO
	chef.interaction.target = null
	camera.reset_smoothing()
	State.chef_position = spawn
	Sound.region(id)
	
#	Signal game state changed
	State.changed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		State.save_game()

func _exit_tree() -> void:
	Sound.stop_all()
