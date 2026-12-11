extends Node2D
## Platforms and water flow follow landed slab positions.

const WATER_GATE := Vector2i(7, 4)
const PRACTICE_GAP := Vector2i(16, 9)

# Whether water flows to the garden.
var water_flowing := true
var practice_hint_shown := false

@onready var board: FlipBoard = $GardenLayout/FlipBoard
@onready var chef_start: Marker2D = $GardenLayout/PlacementMarkers/ChefStart
@onready var water_sound: AudioStreamPlayer2D = $GardenLayout/WaterGate/WaterFlow
@onready var wet_pipe: TileMapLayer = $GardenLayout/WaterSystem/HorizontalPipe/Wet
@onready var dry_pipe: TileMapLayer = $GardenLayout/WaterSystem/HorizontalPipe/Dry
@onready var water_animation: AnimationPlayer = $GardenLayout/WaterSystem/HorizontalPipe/AnimationPlayer
@onready var practice_slab: StaticBody2D = $GardenLayout/FlipBoard/SlabC


func _ready() -> void:
	board.register_socket(WATER_GATE, $GardenLayout/WaterGate/WaterBlocker)
	board.register_socket(Vector2i(7, 2), $GardenLayout/BridgeGap/WaterBlocker)
	board.register_socket(PRACTICE_GAP, $GardenLayout/PracticeGap/WaterBlocker)
	board.changed.connect(sync_environment)
	sync_environment()


func _process(_delta: float) -> void:
	if practice_hint_shown or State.controls_locked:
		return
	if not State.conversations.has("alfie"):
		return
	var chef := get_tree().get_first_node_in_group("player") as ChefPlayer
	if chef == null:
		return
	if chef.global_position.distance_to(practice_slab.global_position) <= 64:
		State.notified.emit("Stand beside a slab and left-click to flip it. Press R to reset.")
		practice_hint_shown = true


func sync_environment() -> void:
	# The board emits changed on landing and reset, never at take-off.
	sync_platforms()
	
#	whether slab is on the water gate
	water_flowing = not board.occupants.has(WATER_GATE)
	
	wet_pipe.visible = water_flowing
	dry_pipe.visible = not water_flowing
	if water_flowing:
		if not water_animation.is_playing():
			water_animation.play(&"flow")
	else:
		water_animation.stop()
	if water_flowing:
		if not water_sound.playing:
			water_sound.play()
	else:
		water_sound.stop()

#Make certain cells walkable on conidtion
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

#Detece R key to reset puzzle
func _unhandled_input(event: InputEvent) -> void:
	
#	When key is pressed and not when released
	if not event.is_echo():
#		if key is R then reset puzzle (the "reset" action, Y on a controller too)
		if event.is_action_pressed("reset") and not State.controls_locked:
			get_viewport().set_input_as_handled()
			reset_puzzle.call_deferred()
#		Z takes back just the last flip (flip_board.gd keeps the history)
		elif event.is_action_pressed("undo") and not State.controls_locked:
			get_viewport().set_input_as_handled()
			var chef := get_tree().get_first_node_in_group("player") as Node2D
			if not board.undo_flip(chef.global_position):
				State.notified.emit("Nothing to undo." if board.history.is_empty() else "Step out of the slab's way to undo.")

#Reset all configurations to redo the puzzle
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
	chef.attack_time = 0.0
	chef.attack_cooldown = 0.0
	chef.dodge_time = 0.0
	chef.hit_ids.clear()
	chef.interaction.target = null
	chef.get_node("Camera2D").position = Vector2.ZERO
	chef.get_node("Camera2D").reset_smoothing()
	State.chef_position = chef.global_position
	State.input_grace_frames = 2
