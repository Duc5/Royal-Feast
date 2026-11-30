extends Node2D
class_name Slab_Manager


@onready var slabs: Array = [$Slab1, $Slab2, $Slab3, $Slab4, $Slab5]
var solved: bool = false


const FLIP_CHART := { # the best solution is 1,3,4
	0: [1, 3, 4],
	1: [4, 2, 0],
	2: [1, 3],
	3: [1],
	4: [3, 1, 2]
	}
	
func each_flip(i: int) -> void: # we
	if solved:
		return
	slabs[i].set_face()
	for target: int in FLIP_CHART.get(i, []):
		slabs[target].set_face()
	check_win()

func check_win() -> void:
	for slab in slabs:
		if slab == null or slab.is_sun:
			return
	solved = true

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.
