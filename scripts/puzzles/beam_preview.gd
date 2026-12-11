class_name BeamPreview
extends Node2D
# shows where the light would go before you hit a crystal stone. playtesters
# couldn't link "hit this stone" with "the beam moves over there", so when the
# chef is lined up behind a stone this draws a faint dotted beam for the move
# they're about to make, plus a ghost of the stone where it would land.
# it only ever looks one hit ahead, so the puzzle still needs working out.
# a gold ring at the end means that lantern would hit its target, a red cross
# means the light would land somewhere and scar it

@export var board: MoonBoard

const GHOST := Color(1.0, 0.95, 0.75, 0.55)
const GOOD := Color("ffd75a")
const BAD := Color("ff5a5a")

# what to draw this frame, worked out in _process
var ghost_cell := Vector2i(-1, -1)
var previews: Array[Dictionary] = []


func _ready() -> void:
	z_index = 10


func _process(_delta: float) -> void:
	var before := ghost_cell
	ghost_cell = Vector2i(-1, -1)
	previews.clear()
	var chef := get_tree().get_first_node_in_group("player") as ChefPlayer
	if board != null and chef != null and not State.controls_locked and not board.is_busy():
		work_out(chef)
	if ghost_cell != before or not previews.is_empty():
		queue_redraw()


func work_out(chef: ChefPlayer) -> void:
	var direction := cardinal(chef.aim)
	for stone in board.grooves:
		if stone.global_position.distance_to(chef.global_position) > 50.0:
			continue
		if board.beat_of(stone) in board.frozen_beats:
			continue
		if not board.valid_standing_position(chef.global_position, stone, direction):
			continue
		var from := board.get_slab_cell(stone)
		var to := from + direction
		# same rules as a real hit: it has to stay in its groove and the cell has to be free
		if to not in board.grooves[stone] or board.occupants.has(to):
			continue
		ghost_cell = to
		var cells: Array[Vector2i] = []
		for cell: Vector2i in board.occupants:
			cells.append(to if cell == from else cell)
		for id: String in board.lanterns:
			var now := board.trace(id)
			var next := board.trace(id, cells)
			# only show lanterns this hit would actually change
			if next["corners"] != now["corners"]:
				previews.append(next)
		return


func cardinal(vector: Vector2) -> Vector2i:
	if absf(vector.x) >= absf(vector.y):
		return Vector2i.RIGHT if vector.x >= 0 else Vector2i.LEFT
	return Vector2i.DOWN if vector.y >= 0 else Vector2i.UP


func _draw() -> void:
	if ghost_cell.x < 0:
		return
	var size := float(board.cell_size)
	var centre := to_local(board.cell_to_world(ghost_cell))
	draw_rect(Rect2(centre - Vector2(11, 11), Vector2(22, 22)), GHOST, false, 1.5)
	# the face the stone would show there, same rule as the floor
	var half := 7.0
	if MoonBoard.face_of(ghost_cell) == "/":
		draw_line(centre + Vector2(-half, half), centre + Vector2(half, -half), GHOST, 1.5)
	else:
		draw_line(centre + Vector2(-half, -half), centre + Vector2(half, half), GHOST, 1.5)

	for result in previews:
		var corners: Array = result["corners"]
		for i in range(corners.size() - 1):
			var a := to_local(board.cell_to_world(corners[i]))
			var b := to_local(board.cell_to_world(corners[i + 1]))
			draw_dashed_line(a, b, GHOST, 1.5, 4.0)
		var stop := to_local(board.cell_to_world(result["stop"]))
		if result["lit"]:
			draw_arc(stop, size * 0.35, 0, TAU, 20, GOOD, 2.0)
		else:
			draw_line(stop + Vector2(-6, -6), stop + Vector2(6, 6), BAD, 2.0)
			draw_line(stop + Vector2(-6, 6), stop + Vector2(6, -6), BAD, 2.0)
