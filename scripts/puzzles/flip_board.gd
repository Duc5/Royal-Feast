@tool
class_name FlipBoard
extends Node2D
## A local slab grid inside a free-moving region.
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


signal changed

@export var water_cells: Array[Vector2i] = []
@export var supported_cells: Array[Vector2i] = []

# Occupancy changes only when a flip lands. The pending move reserves both cells.
var occupants: Dictionary = {}
var initial_cells: Dictionary = {}
var socket_blockers: Dictionary = {}
var active_slab: StaticBody2D
var pending_source := Vector2i.ZERO
var pending_destination := Vector2i.ZERO
# undo history, one entry per finished flip: the slab and the cell it left.
# simulated playtest: level 3's maze is 23 hits and one slip meant pressing R
# and doing the lot again, so Z takes back just the last flip
var history: Array[Dictionary] = []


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

	if not accepts_slab(cell) or occupants.has(cell):
		push_error("FlipSlab starts in a blocked or occupied cell.")
		return false

	occupants[cell] = slab
	initial_cells[slab] = cell
	slab.global_position = cell_to_world(cell)
	return true

#Get cell coordinate of slab
func get_slab_cell(slab: StaticBody2D) -> Vector2i:
	var cell: Variant = occupants.find_key(slab)
	return Vector2i(-1, -1) if cell == null else cell

#Check if a cell is valid for slab to be flipped into 
func accepts_slab(cell: Vector2i) -> bool:
	return contains_cell(cell) and cell not in blocked_cells and (
		cell not in water_cells or cell in supported_cells
	)


func is_busy() -> bool:
	return active_slab != null


func valid_standing_position(world_position: Vector2, slab: StaticBody2D, direction: Vector2i) -> bool:
#	Cell player need to stand on to flip slab on the direction passed in
	var standing_cell := get_slab_cell(slab) - direction
	#check if player's position is valid
	if world_to_cell(world_position) == standing_cell:
		return true
	# bushes cover half of some cells in level 3, so the exact cell can be hard
	# to get into. being lined up right behind the slab and close to it counts too
	var offset := cell_to_world(get_slab_cell(slab)) - world_position
	var along := offset.dot(Vector2(direction))
	var across := absf(offset.dot(Vector2(direction.y, -direction.x)))
	return along > 0.0 and along <= cell_size * 1.4 and across < cell_size * 0.45

#A socket is a water cell that can become walkable when slab is flipped on
#Registers the socket cells at runtime
func register_socket(cell: Vector2i, blocker: StaticBody2D) -> void:
	assert(cell in supported_cells)
	socket_blockers[cell] = blocker

#Update state of flip board
func finish_flip(slab: StaticBody2D) -> void:
	if slab != active_slab:
		return
	history.append({"slab": slab, "from": pending_source})
	occupants.erase(pending_source)
	occupants[pending_destination] = slab
	active_slab = null
	changed.emit()


## takes back the last flip. says no while a slab is mid-flip, or if the chef
## (or anything else) is in the cell the slab would go back to, so undo can
## never drop a slab on top of you
func undo_flip(chef_position: Vector2) -> bool:
	if is_busy() or history.is_empty():
		return false
	var last: Dictionary = history.back()
	var slab: StaticBody2D = last["slab"]
	var from: Vector2i = last["from"]
	if occupants.has(from) or chef_position.distance_to(cell_to_world(from)) < cell_size * 0.8:
		return false
	history.pop_back()
	occupants.erase(get_slab_cell(slab))
	occupants[from] = slab
	slab.reset_motion(cell_to_world(from))
	changed.emit()
	return true


func reset_puzzle() -> void:
	active_slab = null
	history.clear()
	occupants.clear()
	for slab: StaticBody2D in initial_cells:
#		Get initial cell coordinate of this slab
		var cell: Vector2i = initial_cells[slab]
#		Update cell states to move slabs to initial cell
		occupants[cell] = slab
#		Physically move slab
		slab.reset_motion(cell_to_world(cell))
	changed.emit()


func request_flip(slab: StaticBody2D,direction: Vector2i,body_size: Vector2) -> bool:
	if is_busy():
		return false
	#magnitude of flip direction must be exactly 1
	if absi(direction.x) + absi(direction.y) != 1:
		return false

	#unknown slab is not allowed to be requested 
	if not occupants.values().has(slab):
		return false

	var source := get_slab_cell(slab)
	var destination := source + direction

#	Check if to-be-flipped cell can accept this slab
	if not accepts_slab(destination):
		return false

	# reject flip if another slab is already in the destination
	if occupants.has(destination):
		return false

	# check other physical obstacles in the village, decoration assets
	# The helper returns true when the movement space is empty.
	if not is_movement_space_clear(slab,source,direction,body_size):
		return false

	active_slab = slab
	pending_source = source
	pending_destination = destination
	return true

#Check if the entire flipping motion is not colliding with anything
func is_movement_space_clear(slab: StaticBody2D,source: Vector2i,direction: Vector2i,body_size: Vector2) -> bool:
	# Convert a one-cell direction into pixel movement.
	# Example: right on a 32px grid becomes Vector2(32, 0).
	var movement := Vector2(direction) * float(cell_size)

	# Make a rectangle covering the slab's starting footprint, its landing footprint, 
	# and the space between them.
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
	
	# socket water blocks block walking, but may receive a slab. Other water and
	# every unrelated World body still participate in the physical sweep.
	for cell in [source, source + direction]:
#		if cell is the socket blocker, exclue it from the check
		if socket_blockers.has(cell):
			var blocker: StaticBody2D = socket_blockers[cell]
			query.exclude = query.exclude + [blocker.get_rid()]

	# Ask Godot whether anything overlaps the rectangle.
	# One result is enough to know the movement is blocked.
	var physics_space := get_world_2d().direct_space_state
	
#	Check for collision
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
