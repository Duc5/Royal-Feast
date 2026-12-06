extends Node2D
## Platforms and water flow follow landed slab positions.

const WATER_GATE := Vector2i(7, 4)

# Whether water flows to the garden.
var water_flowing := true

@onready var board: FlipBoard = $GardenLayout/FlipBoard
@onready var chef_start: Marker2D = $GardenLayout/PlacementMarkers/ChefStart
@onready var horizontal_pipe: Node2D = $GardenLayout/WaterSystem/HorizontalPipe
@onready var water_sound: AudioStreamPlayer2D = $GardenLayout/WaterGate/WaterFlow
@onready var water_animations: Array[Node] = horizontal_pipe.find_children("*", "AnimatedSprite2D", true, false)


func _ready() -> void:
	board.register_socket(WATER_GATE, $GardenLayout/WaterGate/WaterBlocker)
	board.register_socket(Vector2i(7, 2), $GardenLayout/BridgeGap/WaterBlocker)
	board.changed.connect(sync_environment)
	sync_environment()


func sync_environment() -> void:
	# The board emits changed on landing and reset, never at take-off.
	sync_platforms()
	water_flowing = not board.occupants.has(WATER_GATE)
	# Both appearances are configured in the scene, under one movable section.
	for section in horizontal_pipe.get_children():
		section.get_node("Wet").visible = water_flowing
		section.get_node("Dry").visible = not water_flowing
	for animation: AnimatedSprite2D in water_animations:
		if water_flowing:
			if not animation.is_playing():
				animation.play(&"flow")
		else:
			animation.stop()
	if water_flowing:
		if not water_sound.playing:
			water_sound.play()
	else:
		water_sound.stop()


func sync_platforms() -> void:
	
#	disable collision of slab when it is in position
	for slab: StaticBody2D in board.initial_cells: 
		var current_cell = board.get_slab_cell(slab)
#		#if slab's current position is in the list of change-into-walkable cekks
		var is_supported = current_cell in board.supported_cells
		slab.set_platform_mode(is_supported)

#	disable collision of water cell if needed
	for cell: Vector2i in board.socket_blockers:
		var blocker: StaticBody2D = board.socket_blockers[cell]
		var has_slab = board.occupants.has(cell)
		var water_collision = blocker.get_node("Collision")
		
 #		change collision of water cell depending on if slab on it 
		water_collision.set_deferred("disabled", has_slab)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R and not State.controls_locked:
			get_viewport().set_input_as_handled()
			reset_puzzle.call_deferred()


func reset_puzzle() -> void:
	board.reset_puzzle()
	var chef := get_tree().get_first_node_in_group("player") as ChefPlayer
	if chef == null:
		return
	chef.global_position = chef_start.global_position
	chef.checkpoint = chef_start.global_position
	chef.velocity = Vector2.ZERO
	chef.height = 0.0
	chef.vertical_speed = 0.0
	chef.hovering = false
	chef.launch_wind = null
	chef.attack_time = 0.0
	chef.attack_cooldown = 0.0
	chef.dodge_time = 0.0
	chef.hit_ids.clear()
	chef.interaction.target = null
	chef.get_node("Camera2D").position = Vector2.ZERO
	chef.get_node("Camera2D").reset_smoothing()
	State.chef_position = chef.global_position
	State.input_grace_frames = 2
