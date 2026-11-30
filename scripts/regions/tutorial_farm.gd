extends Node2D
## Socket platforms and irrigation follow landed slab occupancy.

const CHAMBER_CELL := Vector2i(7, 4)
const DRY_CHANNEL_OFFSET := Vector2(0, 32)

var irrigation_flowing := true
var wet_channel_regions: Dictionary = {}

@onready var board: FlipBoard = $GardenLayout/FlipBoard
@onready var chef_start: Marker2D = $GardenLayout/PlacementMarkers/ChefStart
@onready var downstream: Node2D = $GardenLayout/IrrigationVisuals/DownstreamCulvert
@onready var flow_sound: AudioStreamPlayer2D = $GardenLayout/SluiceChamber/WaterFlow
@onready var flow_sprites: Array[Node] = downstream.find_children("*", "AnimatedSprite2D", true, false)


func _ready() -> void:
	board.register_socket(Vector2i(7, 4), $GardenLayout/SluiceChamber/WaterBlocker)
	board.register_socket(Vector2i(7, 2), $GardenLayout/BrokenBridgeSocket/WaterBlocker)
	# Keep the approved atlas crops, including any edits made in the scene.
	# Each instance needs its own textures so one garden cannot dry another.
	for child in downstream.get_children():
		if child is Sprite2D:
			child.texture = child.texture.duplicate()
			wet_channel_regions[child] = child.texture.region
	board.changed.connect(sync_environment)
	sync_environment()


func sync_environment() -> void:
	# The board emits changed on landing and reset, never at take-off.
	sync_platforms()
	irrigation_flowing = not board.occupants.has(CHAMBER_CELL)
	for channel: Sprite2D in wet_channel_regions:
		var region: Rect2 = wet_channel_regions[channel]
		if not irrigation_flowing:
			region.position += DRY_CHANNEL_OFFSET
		channel.texture.region = region
	for ripple: AnimatedSprite2D in flow_sprites:
		ripple.visible = irrigation_flowing
		if irrigation_flowing:
			if not ripple.is_playing():
				ripple.play(&"flow")
		else:
			ripple.stop()
	if irrigation_flowing:
		if not flow_sound.playing:
			flow_sound.play()
	else:
		flow_sound.stop()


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
