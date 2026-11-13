@tool
class_name FlipBoard
extends Node2D
## A local puzzle grid. The rest of the village remains free-moving.
## Keep this node unrotated and at its normal scale.


# Distance between neighbouring cell centres, in pixels.
@export var cell_size: int = 32:
	set(value):
		cell_size = maxi(value, 1)
		queue_redraw()

# Number of columns and rows.
@export var dimensions: Vector2i = Vector2i(5, 5):
	set(value):
		dimensions = Vector2i(
			maxi(value.x, 1),
			maxi(value.y, 1)
		)
		queue_redraw()

# Optional cells that level designers explicitly want to block.
# Existing village physics obstacles are checked separately.
@export var blocked_cells: Array[Vector2i] = []:
	set(value):
		blocked_cells = value
		queue_redraw()


# Keys are grid cells; values are the slab bodies occupying them.
# This is the authoritative record of each slab's logical position.
var occupants: Dictionary = {}


func contains_cell(cell: Vector2i) -> bool:
	return (
		cell.x >= 0 and cell.y >= 0 and cell.x < dimensions.x and cell.y < dimensions.y
	)


#convert cell coordinate to world pixel coordinate
func cell_to_world(cell: Vector2i) -> Vector2:
	# The board's origin is the top-left corner of cell (0, 0).
	# Add half a cell to get the centre where a slab should sit.
	var local_centre := (Vector2(cell) + Vector2(0.5, 0.5)) * float(cell_size)
	return to_global(local_centre)

# convert world pixel coordinate to cell coordinate 
func world_to_cell(world_position: Vector2) -> Vector2i:
	# Convert a world position into the board's local coordinates,
	# then divide by cell size to find its column and row.
	var local_position := to_local(world_position)

	return Vector2i(
		floori(local_position.x / cell_size),
		floori(local_position.y / cell_size)
	)


func register_slab(slab: StaticBody2D) -> bool:
	# The designer places the slab in the editor. On startup,
	# snap it to the centre of the cell containing that position.
	var cell := world_to_cell(slab.global_position)

	if not contains_cell(cell):
		push_error("FlipSlab starts outside its FlipBoard.")
		return false

	if cell in blocked_cells or occupants.has(cell):
		push_error("FlipSlab starts in a blocked or occupied cell.")
		return false

	occupants[cell] = slab
	slab.global_position = cell_to_world(cell)
	return true


func get_slab_cell(slab: StaticBody2D) -> Vector2i:
	# Called only after registration has succeeded.
	return occupants.find_key(slab)


func request_flip(slab: StaticBody2D,direction: Vector2i,body_size: Vector2) -> bool:
	
	#reject anything except a one-cell move.
	if absi(direction.x) + absi(direction.y) != 1:
		return false

	#unknown slab is not allowed to be requested 
	if not occupants.values().has(slab):
		return false

	var source := get_slab_cell(slab)
	var destination := source + direction

	#reject flip if flip out of bounds
	if not contains_cell(destination):
		return false

	#reject flip if flip is a blocked cell
	if destination in blocked_cells:
		return false

	# reject flip if another slab is already in the destination
	if occupants.has(destination):
		return false

	# Then check physical obstacles in the village.
	# The helper returns true when the movement space is empty.
	if not is_movement_space_clear(slab,source,direction,body_size):
		return false

	# Every check passed: update the board's logical position.
	occupants.erase(source)
	occupants[destination] = slab
	return true

func is_movement_space_clear(slab: StaticBody2D,source: Vector2i,direction: Vector2i,body_size: Vector2) -> bool:
	# Convert a one-cell direction into pixel movement.
	# Example: right on a 32px grid becomes Vector2(32, 0).
	var movement := Vector2(direction) * float(cell_size)

	# Make a rectangle covering the slab's starting footprint,
	# its landing footprint, and the space between them.
	var movement_check_shape := RectangleShape2D.new()
	movement_check_shape.size = body_size + movement.abs()

	# Place the checking rectangle halfway along the movement.
	var check_centre := cell_to_world(source) + movement * 0.5

	# Describe the collision check we want Godot to perform.
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = movement_check_shape
	query.transform = Transform2D(0.0, check_centre)

	# Check World bodies (1) and the Chef body (2).
	query.collision_mask = 3
	query.collide_with_bodies = true

	# Spatula hitboxes and interaction areas must not block flips.
	query.collide_with_areas = false
	query.margin = 0.0

	# The slab occupies part of the checking rectangle, so ignore
	# its own physical body when looking for obstructions.
	query.exclude = [slab.get_rid()]

	# Ask Godot whether anything overlaps the rectangle.
	# One result is enough to know the movement is blocked.
	var physics_space := get_world_2d().direct_space_state
	var obstacles := physics_space.intersect_shape(query, 1)

	# Empty results mean the movement space is clear.
	return obstacles.is_empty()


func _draw() -> void:
	# This grid helps teammates position puzzle objects in the
	# editor. It is not drawn while playing the game.
	if not Engine.is_editor_hint():
		return

	var board_size := Vector2(dimensions) * float(cell_size)
	var grid_colour := Color(0.4, 0.8, 1.0, 0.45)

	for column in range(dimensions.x + 1):
		var x := float(column * cell_size)
		draw_line(
			Vector2(x, 0),
			Vector2(x, board_size.y),
			grid_colour
		)

	for row in range(dimensions.y + 1):
		var y := float(row * cell_size)
		draw_line(
			Vector2(0, y),
			Vector2(board_size.x, y),
			grid_colour
		)

	for cell in blocked_cells:
		draw_rect(
			Rect2(
				Vector2(cell) * float(cell_size),
				Vector2.ONE * float(cell_size)
			),
			Color(1.0, 0.3, 0.3, 0.25)
		)
