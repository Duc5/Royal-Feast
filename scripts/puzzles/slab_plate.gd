class_name SlabPlate
extends Node2D
# a pressure plate only a FlipSlab can hold down, the chef's too light.
# no physics checks, it just asks the FlipBoard whether a slab is on its cell
# every time the board changes. whatever it opens connects to pressed_changed,
# so the plate doesn't need to know if it's a door, a bridge or anything else


signal pressed_changed(is_pressed: bool)

@export var board: FlipBoard

var cell := Vector2i.ZERO
var pressed: bool = false


func _ready() -> void:

	if board == null:
		push_error("SlabPlate needs a FlipBoard set in the inspector.")
		return

	# works out its cell from where it was dropped in the editor, like the slabs do
	cell = board.world_to_cell(global_position)
	global_position = board.cell_to_world(cell)

	board.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var now_pressed := board.occupants.has(cell)

	if now_pressed == pressed:
		return

	pressed = now_pressed
	show_pressed(pressed)
	Sound.effect("reflect")
	pressed_changed.emit(pressed)


# how it looks when the slab is on it. a plate sinks a bit and warms up,
# anything that extends this (slab_lever.gd) can draw it its own way
func show_pressed(is_pressed: bool) -> void:
	var sprite := get_node_or_null("Sprite") as Sprite2D

	if sprite == null:
		return

	sprite.position.y = 2.0 if is_pressed else 0.0
	sprite.modulate = Color(1.0, 0.75, 0.45) if is_pressed else Color.WHITE
