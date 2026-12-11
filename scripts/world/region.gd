extends Node2D
# shared by the village and the cave. the old forest, mountain and kitchen
# regions had their own branches in here, they were cut along with those maps

@export var region_id: String = "village"
var clock: float = 0.0
var pigeon_arrival_active: bool = false

#Initialise all the positions of the puzzles
func _ready() -> void:
	State.changed.connect(sync)
	sync()

#Update world as player progress
func sync() -> void:

	if region_id == "cave":	
		var solved: bool = State.flags.get("cave_bridge", false)
		$ChasmMiddle/Collision.set_deferred("disabled", solved)   # chasm becomes walkable
		$Bridge.visible = solved                          # bridge appears


	queue_redraw()

func _physics_process(delta: float) -> void:
	if State.controls_locked:
		return
	clock += delta #Gameplay time
	queue_redraw()
