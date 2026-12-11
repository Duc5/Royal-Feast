extends "res://scripts/puzzles/flip_slab.gd"
## A crystal stone for Level 4. It is Duc's FlipSlab (same hit rules, same
## tipping animation) with three additions:
##  - it starts on the cell the level file gives it and registers its groove
##  - its crystal face always matches the tile it lands on ("/" or "\")
##  - it reports every roll, so the level can keep an undo history

signal rolled(stone: StaticBody2D, from_cell: Vector2i, to_cell: Vector2i)

const FACE_SLASH := preload("res://assets/level4/facet_slash.png")
const FACE_BACKSLASH := preload("res://assets/level4/facet_backslash.png")

## Must match a stone id in data/levels/dark_forest.json.
@export var stone_id: String = ""
## Which beat this stone belongs to ("path" or "glade"), read from the level file.
var beat: String = ""

@onready var facet: Sprite2D = $Facet


func _ready() -> void:
	var moon_board := get_parent() as MoonBoard
	if moon_board == null:
		push_error("MirrorStone must be a direct child of a MoonBoard.")
		return
	beat = moon_board.stone_data[stone_id]["beat"]
	var solved := bool(State.flags.get(solved_flag(), false))
	# Place the stone before FlipBoard registers it by position.
	global_position = moon_board.cell_to_world(moon_board.start_cell_for(stone_id, solved))
	super._ready()
	if board == null:
		return
	moon_board.register_groove(self, moon_board.stone_data[stone_id]["groove"])
	# A faint crystal tint tells these stones apart from the farm's plain slabs.
	sprite.modulate = Color(0.86, 0.8, 1.08)
	update_facet()


func solved_flag() -> String:
	return "l4_briar_open" if beat == "path" else "l4_well_lit"


func start_flip(direction: Vector2i) -> void:
	super.start_flip(direction)
	# The face is hidden mid-roll; it reappears turned over on landing.
	facet.visible = false


func finish_flip() -> void:
	# Report the roll first, so the level counts it before the light is re-traced
	# (the winning hit must count as a hit before it lights the well).
	rolled.emit(self, board.pending_source, board.pending_destination)
	super.finish_flip()
	update_facet()
	puff_dust()


## A small burst of dust where the stone lands (juice: the roll feels heavy).
func puff_dust() -> void:
	var dust := CPUParticles2D.new()
	dust.one_shot = true
	dust.emitting = false
	dust.amount = 10
	dust.lifetime = 0.45
	dust.explosiveness = 1.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(12, 3)
	dust.position = Vector2(0, 12)
	dust.direction = Vector2.UP
	dust.spread = 70.0
	dust.initial_velocity_min = 10.0
	dust.initial_velocity_max = 26.0
	dust.gravity = Vector2(0, 40)
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.0
	dust.color = Color(0.82, 0.77, 0.95, 0.8)
	dust.finished.connect(dust.queue_free)
	add_child(dust)
	dust.emitting = true


func reset_motion(world_position: Vector2) -> void:
	super.reset_motion(world_position)
	update_facet()


func update_facet() -> void:
	if board == null or facet == null:
		return
	facet.visible = true
	var cell := board.world_to_cell(global_position)
	facet.texture = FACE_SLASH if MoonBoard.face_of(cell) == "/" else FACE_BACKSLASH
