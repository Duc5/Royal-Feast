extends "res://scripts/puzzles/mirror_stone.gd"
# a crystal stone in the volcano forge. it's just vik's MirrorStone with a
# different flag and a warmer glow, so it looks like part of the forge
# instead of something that wandered in from the dark forest


func _ready() -> void:
	super._ready()

	if board == null:
		return

	# mirror_stone tints it purple, swap that for ember orange
	sprite.modulate = Color(1.1, 0.85, 0.7)


func solved_flag() -> String:
	return "l5_furnace_lit"
