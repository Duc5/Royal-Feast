class_name GuessCost
extends Node
# makes guessing cost something on the sun/moon stone puzzles, the way the
# scars do in level 4. you get free_hits to work out the links (the moonlight
# streaks show you them), after that every extra hit cracks the stone you hit.
# cracks never heal, R doesn't fix them, and they count as marks in the
# volcano ending along with the forest scars and forge scorches.
# put it next to a stone puzzle and point puzzle at it. anything with a
# flipped(index) signal and the stones as children works (the cave's
# slab_manager.gd and the volcano's MoonStoneChain)

const CRACK := preload("res://assets/custom/stone_crack.png")

@export var puzzle: Node
# how many hits are free before they start cracking stones. the cave needs 3
# and has 5 links to learn, the volcano needs 2 and has 4
@export var free_hits: int = 10
# saved list of cracked stone indexes, also read by volcano.gd's mark_count
@export var flag: String = "l2_cracks"
# no cracks once the puzzle's solved
@export var solved_flag: String = "cave_bridge"
@export_multiline var first_crack_message: String = "The stone cracks under the spatula. Careless hits leave marks."

var stones: Array = []


func _ready() -> void:

	for child in puzzle.get_children():
		if child.has_method("set_face"):
			stones.append(child)

	puzzle.flipped.connect(on_flipped)

	# cracks from earlier visits come back with the room
	for index: int in cracked():
		show_crack(index)


func on_flipped(index: int) -> void:

	if State.flags.get(solved_flag, false):
		return

	# the count is saved too, otherwise leaving and coming back would reset it
	var hits: int = State.flags.get(flag + "_hits", 0) + 1
	State.flags[flag + "_hits"] = hits

	if hits > free_hits:
		crack(index)


func crack(index: int) -> void:
	var cracks := cracked()

	# one crack per stone, a second one wouldn't show up anyway
	if index in cracks:
		return

	cracks.append(index)
	State.set_flag(flag, cracks)
	show_crack(index)

	if cracks.size() == 1:
		State.notified.emit(first_crack_message)


## the stones that are cracked so far, by index
func cracked() -> Array:
	return State.flags.get(flag, []).duplicate()


func show_crack(index: int) -> void:

	if index >= stones.size():
		return

	var visual: Node2D = stones[index].get_node("Visual")

	if visual.has_node("Crack"):
		return

	var mark := Sprite2D.new()
	mark.name = "Crack"
	mark.texture = CRACK
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.z_index = 1
	visual.add_child(mark)
