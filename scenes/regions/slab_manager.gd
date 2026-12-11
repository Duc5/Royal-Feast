extends Node2D
class_name Slab_Manager

# guess_cost.gd listens to this to crack stones when you hit too many times
signal flipped(index: int)

@onready var slabs: Array = [$Slab1, $Slab2, $Slab3, $Slab4, $Slab5]
var solved: bool = false


const FLIP_CHART := { # the best solution is 1,3,4
	0: [1, 3, 4],
	1: [4, 2, 0],
	2: [1, 3],
	3: [1],
	4: [3, 1, 2]
	}
	
# for each flip, check if we are solved
# then flip that slab, along with the other target slabs from the flip chart
func each_flip(i: int) -> void:
	if solved: # ensures once solved the moons stay the same
		return
	slabs[i].set_face()
	for target: int in FLIP_CHART.get(i, []):
		slabs[target].set_face()
	show_links(i)
	flipped.emit(i)
	check_win()

# you couldn't see which stones were linked, so it came down to guessing. now a streak of moonlight jumps from the hit stone to every stone
# it flipped, then fades. the chart and the answer are exactly the same as before
func show_links(i: int) -> void:
	for target: int in FLIP_CHART.get(i, []):
		var line := Line2D.new()
		line.width = 2.0
		line.default_color = Color(0.75, 0.85, 1.0, 0.9)
		line.z_index = 5
		line.add_point(slabs[i].position)
		line.add_point(slabs[target].position)
		add_child(line)
		var tween := line.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, 0.8)
		tween.tween_callback(line.queue_free)

# R puts every stone back on its starting face, same key as level 1. does
# nothing once it's solved so you can't undo the bridge
func _unhandled_input(event: InputEvent) -> void:
	if solved or State.controls_locked:
		return
	# the "reset" action, R or Y on a controller
	if not event.is_echo() and event.is_action_pressed("reset"):
		reset_slabs()
		get_viewport().set_input_as_handled()

func reset_slabs() -> void:
	for slab in slabs:
		slab.is_sun = slab.starts_sun
		slab.update_face()
	State.notified.emit("The stones settle back to how they started.")

func check_win() -> void:
	for slab in slabs:
		if slab == null or slab.is_sun:
			return
	solved = true
	State.set_flag("cave_bridge")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# only the bridge flag gets saved, not the stones, so coming back after
	# solving it showed sun stones next to a finished bridge. flip them to moon
	if State.flags.get("cave_bridge", false):
		for slab in slabs:
			slab.is_sun = false
			slab.update_face()
		solved = true
