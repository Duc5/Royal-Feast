extends Node2D
## Run this scene directly to exercise the farm without entering the main quest.

@onready var farm: Node2D = $TutorialFarm
@onready var chef: ChefPlayer = $Chef


func _ready() -> void:
	State.save_enabled = false
	State.controls_locked = false
	State.region_id = "tutorial_farm"
	farm.reset_puzzle()
