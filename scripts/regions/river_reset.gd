extends Node
# R for the river crossing, the same key as the other levels. yash's plates
# work out what to show from where the slabs are, so putting the slabs back is
# all a reset needs. the chef gets moved too, otherwise a reset could shut the
# weed behind them and leave them stuck in the middle of the maze.
# the level is in two halves, the river then the maze. once you're over the
# river that's a checkpoint, so R only puts the three maze slabs back and you
# don't have to cross the river again, even after quitting and coming back

@export var board: FlipBoard
@export var start: Marker2D
# where the chef goes back to once the river's done, on the north bank
@export var checkpoint: Marker2D
@export var maze_slabs: Array[Node2D] = []

const CROSSED_FLAG := "l3_crossed"
# where the river slabs sit once the crossing is done. used to lay the
# bridge back down when you come back to the level after the checkpoint
const BRIDGE := {
	"FlipSlab": Vector2i(9, 18), "FlipSlab7": Vector2i(7, 19), "FlipSlab17": Vector2i(9, 17),
	"FlipSlab20": Vector2i(10, 16), "FlipSlab24": Vector2i(9, 13), "FlipSlab9": Vector2i(7, 14),
}


func _ready() -> void:
	if State.flags.get(CROSSED_FLAG, false):
		lay_bridge.call_deferred()


func _physics_process(_delta: float) -> void:
	if State.flags.get(CROSSED_FLAG, false):
		return
	var chef := get_tree().get_first_node_in_group("player") as Node2D
	# anywhere north of the checkpoint counts as over the river
	if chef != null and chef.global_position.y < checkpoint.global_position.y + 8.0:
		State.set_flag(CROSSED_FLAG)
		State.notified.emit("Checkpoint! The river is behind you. R now only resets the maze.")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or State.controls_locked:
		return
	if event.is_action_pressed("undo") and not "wheat" in State.inventory:
		get_viewport().set_input_as_handled()
		undo()
		return
	# the "reset" action, R or Y on a controller
	if not event.is_action_pressed("reset"):
		return
	# once the wheat's picked up there's nothing left to reset
	if "wheat" in State.inventory:
		return
	get_viewport().set_input_as_handled()
	if State.flags.get(CROSSED_FLAG, false):
		reset_maze.call_deferred()
	else:
		reset_crossing.call_deferred()


## Z takes back the last flip. once over the river only maze flips can be
## taken back, the bridge behind you stays put like it does for R
func undo() -> void:
	var chef := get_tree().get_first_node_in_group("player") as Node2D
	if board.history.is_empty():
		State.notified.emit("Nothing to undo.")
		return
	if State.flags.get(CROSSED_FLAG, false) and board.history.back()["slab"] not in maze_slabs:
		State.notified.emit("The river bridge stays. Z only undoes the maze now.")
		return
	if not board.undo_flip(chef.global_position if chef else Vector2.INF):
		State.notified.emit("Step out of the slab's way to undo.")


func reset_crossing() -> void:
	board.reset_puzzle()
	move_chef(start)
	State.notified.emit("The slabs wash back to where they started.")


## puts just the maze slabs back on their starting cells. the river slabs are
## left alone so the way back over the river stays open
func reset_maze() -> void:
	for slab in maze_slabs:
		move_slab(slab, board.initial_cells[slab])
	board.history.clear()
	board.changed.emit()
	move_chef(checkpoint)
	State.notified.emit("The maze slabs wash back to where they started.")


# the board starts every slab at home when the level loads, so after the
# checkpoint the river slabs get put straight back into a finished bridge
func lay_bridge() -> void:
	for slab_name in BRIDGE:
		var slab := board.get_node_or_null(slab_name) as Node2D
		if slab != null:
			move_slab(slab, BRIDGE[slab_name])
	board.history.clear()
	board.changed.emit()


func move_slab(slab: Node2D, cell: Vector2i) -> void:
	# something else already in that cell, leave this one where it is
	if board.occupants.has(cell) and board.occupants[cell] != slab:
		return
	board.active_slab = null
	board.occupants.erase(board.get_slab_cell(slab))
	board.occupants[cell] = slab
	slab.reset_motion(board.cell_to_world(cell))


func move_chef(spot: Marker2D) -> void:
	var chef := get_tree().get_first_node_in_group("player") as ChefPlayer
	if chef == null:
		return
	chef.global_position = spot.global_position
	chef.velocity = Vector2.ZERO
	chef.get_node("Camera2D").reset_smoothing()
	State.chef_position = chef.global_position
