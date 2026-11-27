extends Node2D
## Local slab platforms and reset. Irrigation and quest state are separate.

@onready var board: FlipBoard = $GardenLayout/FlipBoard
@onready var chef_start: Marker2D = $GardenLayout/PlacementMarkers/ChefStart


func _ready() -> void:
	board.register_socket(Vector2i(7, 4), $GardenLayout/SluiceChamber/WaterBlocker)
	board.register_socket(Vector2i(7, 2), $GardenLayout/BrokenBridgeSocket/WaterBlocker)
	board.changed.connect(sync_platforms)
	sync_platforms()


func sync_platforms() -> void:
	for slab: StaticBody2D in board.initial_cells:
		slab.set_platform_mode(board.get_slab_cell(slab) in board.supported_cells)
	for cell: Vector2i in board.socket_blockers:
		var blocker: StaticBody2D = board.socket_blockers[cell]
		blocker.get_node("Collision").set_deferred("disabled", board.occupants.has(cell))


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
