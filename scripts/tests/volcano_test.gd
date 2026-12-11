extends Node2D
# run this scene directly (F6) to play level 5 on its own. saving's off so it
# never touches a real save. it pretends the stag was killed since that's the
# usual way in, the spared ending can be tried by swapping the flag

@onready var chef: ChefPlayer = $Chef


func _ready() -> void:
	State.save_enabled = false
	State.region_id = "volcano"
	# unless a test already said the stag was spared, then the cutscene's other line can be checked
	if not State.flags.get("stag_spared", false):
		State.set_flag("stag_killed")
	State.controls_locked = false
	chef.global_position = $Volcano/ChefStart.global_position
	chef.checkpoint = chef.global_position
