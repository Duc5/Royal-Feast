extends Node2D
## Run this scene directly to exercise the farm without entering the main quest.

@onready var board: FlipBoard = $"../FlipBoard"
@onready var farm: Node2D = $TutorialFarm
@onready var chef: ChefPlayer = $Chef


func _ready() -> void:
	State.save_enabled = false
	State.controls_locked = false
	State.region_id = "tutorial_farm"
	farm.reset_puzzle()

func sync_platforms() -> void:
	for slab: StaticBody2D in board.initial_cells:
		slab.set_platform_mode(true)
