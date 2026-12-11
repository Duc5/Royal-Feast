extends Node2D
## Run this scene directly (F6) to play Level 4 without the rest of the quest.
## Saving is off, so playtests here never touch a real save file.

@onready var chef: ChefPlayer = $Chef


func _ready() -> void:
	State.save_enabled = false
	State.region_id = "dark_forest"
	State.controls_locked = false
	chef.global_position = $DarkForest/ChefStart.global_position
	chef.checkpoint = chef.global_position
