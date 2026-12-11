class_name MoonStoneChain
extends Node2D
# the four chained moon stones on the far bank of the volcano. each stone is
# ari's SymbolSlab scene, but the links live in the inspector instead of being
# hardcoded like the cave's chart, so any row of stones can reuse this.
# hitting a stone flips it and everything it's linked to. with the default
# links and a start of sun, moon, sun, sun, the only answer is hit A and C


signal solved
signal flipped(index: int)
# a solved row got knocked out of line again (volcano only, see lock_when_solved)
signal broken

# stone index -> the other stones that flip along with it
@export var links: Dictionary = {
	0: [1],
	1: [0, 2],
	2: [1, 3],
	3: [2],
}

# saved once all of them show the moon, so they stay cold after a reload
@export var solved_flag: String = "l5_stones_cold"

# the cave locks its stones once they're solved. the volcano doesn't any more,
# the forge fire can knock them back out of line, so it turns this off
@export var lock_when_solved: bool = true

var stones: Array = []
var is_solved: bool = false
var hits: int = 0


func _ready() -> void:

	# the children are the stones, A to D from west to east
	for child in get_children():

		if child.has_method("set_face"):
			stones.append(child)

	# once solved they stay that way for good, even after coming back
	if State.flags.get(solved_flag, false):
		show_all_moon()
		is_solved = true


## called by a SymbolSlab when the spatula hits it. index is which stone
func each_flip(index: int) -> void:

	# locked once solved, same as the cave, so you can't undo it by accident
	if is_solved and lock_when_solved:
		return

	hits += 1
	stones[index].set_face()

	for other: int in links.get(index, []):
		stones[other].set_face()

	show_links(index)
	flipped.emit(index)
	check_win()


# same moonlight streak as the cave's stones (slab_manager.gd), so you can see
# which stones a hit dragged along with it instead of having to guess.
# playtest: a straight streak sat right on top of the chain line between the
# stones and nobody could see it, so here it arcs over the top instead, is
# thicker, and the stones it reaches flash blue
func show_links(index: int) -> void:

	for other: int in links.get(index, []):
		var from: Vector2 = stones[index].position + Vector2(0, -8)
		var to: Vector2 = stones[other].position + Vector2(0, -8)
		var glow := Line2D.new()
		glow.width = 5.0
		glow.default_color = Color(0.55, 0.7, 1.0, 0.45)
		glow.z_index = 5
		var core := Line2D.new()
		core.width = 2.0
		core.default_color = Color(0.9, 0.95, 1.0, 1.0)

		# a little hop between the two stones, 8 points is smooth enough
		for i in range(9):
			var t := i / 8.0
			var point := from.lerp(to, t) + Vector2(0, -22.0 * sin(t * PI))
			glow.add_point(point)
			core.add_point(point)

		glow.add_child(core)
		add_child(glow)

		var fade := glow.create_tween()
		fade.tween_interval(0.5)
		fade.tween_property(glow, "modulate:a", 0.0, 0.7)
		fade.tween_callback(glow.queue_free)

		var stone: Node2D = stones[other]
		stone.modulate = Color(0.7, 0.85, 1.6)
		var flash := stone.create_tween()
		flash.tween_property(stone, "modulate", Color.WHITE, 0.6)


func check_win() -> void:

	for stone in stones:

		if stone.is_sun:

			# only happens with lock_when_solved off, a hit broke a solved row
			if is_solved:
				is_solved = false
				State.set_flag(solved_flag, false)
				broken.emit()

			return

	if is_solved:
		return

	is_solved = true
	State.set_flag(solved_flag)
	solved.emit()


## puts every stone back on its starting face for the R key. does
## nothing once solved
func reset_faces() -> void:

	if is_solved and lock_when_solved:
		return

	is_solved = false
	State.set_flag(solved_flag, false)

	for stone in stones:
		stone.is_sun = stone.starts_sun
		stone.update_face()


func show_all_moon() -> void:

	for stone in stones:
		stone.is_sun = false
		stone.update_face()


## tries every set of hits and returns the ones that solve it. each stone
## only needs 0 or 1 hits since two hits cancel out. the tests use this to
## prove there's only one answer
func winning_combinations() -> Array:
	var winners: Array = []
	var count := stones.size()

	for mask in range(1 << count):
		var faces: Array = []

		for stone in stones:
			faces.append(stone.starts_sun)

		for i in range(count):

			if mask & (1 << i):
				faces[i] = not faces[i]

				for other: int in links.get(i, []):
					faces[other] = not faces[other]

		if not faces.has(true):
			winners.append(mask)

	return winners
