extends SceneTree
## Saves screenshots of Level 4 for the documentation.
## Needs a display (not --headless):
##   xvfb-run -s "-screen 0 1280x720x24" godot --path . --script tools/capture_level4.gd -- <out_dir>

var out_dir := "user://level4_shots"
var fixture: Node2D
var level: Node2D
var chef: CharacterBody2D
var board: MoonBoard


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	call_deferred("run")


func frames(count: int) -> void:
	for i in range(count):
		await process_frame


func shoot(name: String, cell: Vector2i) -> void:
	chef.global_position = board.cell_to_world(cell)
	chef.get_node("Camera2D").reset_smoothing()
	await frames(20)
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func stone(id: String) -> StaticBody2D:
	return board.get_node(id)


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var state := root.get_node("State")
	state.save_enabled = false
	state.reset()
	fixture = load("res://scenes/tests/dark_forest_test.tscn").instantiate()
	root.add_child(fixture)
	level = fixture.get_node("DarkForest")
	chef = fixture.get_node("Chef")
	board = level.board
	await frames(10)
	state.controls_locked = false
	await shoot("01_path_start", Vector2i(6, 17))
	board.move_instant(stone("path_stone"), Vector2i(8, 17))
	await shoot("02_path_open", Vector2i(6, 17))
	await shoot("03_glade_start", Vector2i(16, 9))
	board.move_instant(stone("lantern_stone"), Vector2i(12, 7))
	await shoot("04_glade_astray", Vector2i(16, 9))
	board.move_instant(stone("low_stone"), Vector2i(17, 7))
	board.move_instant(stone("corner_stone"), Vector2i(17, 6))
	await frames(260)
	await shoot("05_glade_lit", Vector2i(16, 9))
	level.on_choice_requested()
	await frames(10)
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(out_dir.path_join("06_choice.png"))
	print("saved 06_choice")
	level.choice.swing.pressed.emit()
	await frames(240)
	await shoot("07_after_kill", Vector2i(16, 9))
	quit(0)
