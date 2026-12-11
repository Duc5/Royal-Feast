extends SceneTree
## Level 4 (The Gilded Stag) tests, in the style of Duc's farm tests.
## Run with: godot --headless --path . --fixed-fps 60 --script tests/test_dark_forest.gd
##
## Every puzzle claim in docs/LEVEL_4_THE_GILDED_STAG.md is checked here by
## playing the level with real spatula swings, not by poking at variables.

var viewport: SubViewport
var fixture: Node2D
var level: Node2D
var chef: CharacterBody2D
var board: MoonBoard
var state: Node
var failed := false
var checks := 0

# second playtest: five glade stones. the low stone comes back from the far
# end in steps, the ledge stone moves out of the light's last stretch, and
# the low stone's last step has to wait until the tall stone has started
# climbing. the lantern stone still goes last
const SCAR_FREE := [["low_stone", Vector2i.LEFT], ["low_stone", Vector2i.LEFT],
	["ledge_stone", Vector2i.RIGHT], ["corner_stone", Vector2i.LEFT], ["corner_stone", Vector2i.LEFT],
	["tall_stone", Vector2i.UP], ["low_stone", Vector2i.LEFT], ["tall_stone", Vector2i.UP],
	["tall_stone", Vector2i.UP], ["lantern_stone", Vector2i.UP]]
# the lantern stone first throws the light into the bushes, then back down to
# carry on with the clean order
const CARELESS := [["lantern_stone", Vector2i.UP], ["lantern_stone", Vector2i.DOWN]] + SCAR_FREE


func _initialize() -> void:
	call_deferred("run_tests")


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed = true
		push_error("FAILED: " + message)
		print("FAILED: ", message)


func frames(count: int = 1) -> void:
	for i in range(count):
		await physics_frame
		await process_frame


## A fresh copy of the level with an empty save.
func load_level(flags: Dictionary = {}) -> void:
	if is_instance_valid(fixture):
		fixture.queue_free()
		await frames(2)
	state.reset()
	state.flags = flags.duplicate(true)
	state.controls_locked = false
	fixture = load("res://scenes/tests/dark_forest_test.tscn").instantiate()
	viewport.add_child(fixture)
	level = fixture.get_node("DarkForest")
	chef = fixture.get_node("Chef")
	board = level.board
	chef.get_node("Camera2D").position_smoothing_enabled = false
	await frames(4)
	state.controls_locked = false


func stone(id: String) -> StaticBody2D:
	return board.get_node(id)


func place_chef(cell: Vector2i) -> void:
	chef.global_position = board.cell_to_world(cell)
	chef.velocity = Vector2.ZERO
	chef.get_node("Camera2D").reset_smoothing()
	await frames(3)


## Aim the mouse and swing the spatula, exactly as a player would.
func swing(direction: Vector2i) -> void:
	var camera := chef.get_node("Camera2D") as Camera2D
	camera.force_update_scroll()
	var motion := InputEventMouseMotion.new()
	motion.position = viewport.get_canvas_transform() * (chef.global_position + Vector2(direction) * 64.0)
	motion.global_position = motion.position
	viewport.push_input(motion, true)
	Input.action_press("attack")
	await frames(3)
	Input.action_release("attack")
	for i in range(40):
		if not board.is_busy():
			break
		await frames()
	await frames(14)  # attack cooldown before the next swing


## Stand behind a stone and hit it one cell in a direction.
func hit(id: String, direction: Vector2i) -> void:
	var cell := board.get_slab_cell(stone(id))
	await place_chef(cell - direction)
	await swing(direction)


func cell_of(id: String) -> Vector2i:
	return board.get_slab_cell(stone(id))


func scars() -> Array:
	return level.saved_scars()


# --------------------------------------------------------------------- tests

func test_layout() -> void:
	await load_level()
	expect(board.dimensions == Vector2i(30, 24) and board.cell_size == 32, "board is 30x24 cells of 32 px")
	expect(cell_of("path_stone") == Vector2i(8, 16), "path stone starts at (8,16)")
	expect(cell_of("lantern_stone") == Vector2i(12, 8), "lantern stone starts at (12,8)")
	expect(cell_of("low_stone") == Vector2i(16, 7), "low stone starts at (16,7)")
	expect(cell_of("ledge_stone") == Vector2i(14, 4), "ledge stone starts at (14,4)")
	expect(cell_of("tall_stone") == Vector2i(13, 6), "tall stone starts at (13,6)")
	expect(cell_of("corner_stone") == Vector2i(16, 3), "corner stone starts at (16,3)")
	for id in ["path_stone", "lantern_stone", "low_stone", "ledge_stone", "tall_stone", "corner_stone"]:
		var facet: Sprite2D = stone(id).get_node("Facet")
		var expected: Texture2D = stone(id).FACE_SLASH if MoonBoard.face_of(cell_of(id)) == "/" else stone(id).FACE_BACKSLASH
		expect(facet.texture == expected, id + " shows the face of its tile")
	expect(board.world_to_cell(chef.global_position) == Vector2i(6, 21), "chef starts at the path entrance")
	expect(not level.glade_beam.result["lit"] and not level.path_beam.result["lit"], "nothing is lit at the start")
	expect(scars().is_empty(), "no scars at the start")


## The same proof as tools/moonpath_solver.py, run on the game's own tracer.
func test_every_layout() -> void:
	await load_level()
	var glade_ids := ["lantern_stone", "low_stone", "ledge_stone", "corner_stone", "tall_stone"]
	var lit := []
	var total := 0
	for a in range(2):
		for b in range(4):
			for c in range(2):
				for e in range(3):
					for f in range(4):
						total += 1
						var cells: Array[Vector2i] = [board.stone_data["path_stone"]["groove"][0]]
						var picks := [a, b, c, e, f]
						for i in range(5):
							cells.append(board.stone_data[glade_ids[i]]["groove"][picks[i]])
						if board.trace("glade", cells)["lit"]:
							lit.append(picks)
	expect(total == 192, "the glade has 192 layouts")
	expect(lit.size() == 1, "exactly one glade layout lights the well (found %d)" % lit.size())
	expect(lit.size() == 1 and lit[0] == [0, 0, 1, 0, 0], "the lit layout is the one in the level file")
	var path_lit := 0
	for k in range(3):
		var cells: Array[Vector2i] = [board.stone_data["path_stone"]["groove"][k]]
		if board.trace("path", cells)["lit"]:
			path_lit += 1
	expect(path_lit == 1, "exactly one path layout reaches the briar")


func test_grooves_and_standing() -> void:
	await load_level()
	await hit("path_stone", Vector2i.RIGHT)
	expect(cell_of("path_stone") == Vector2i(8, 16), "a stone cannot leave its groove")
	await hit("path_stone", Vector2i.UP)
	expect(cell_of("path_stone") == Vector2i(8, 16), "a stone cannot roll past the end of its groove")
	await place_chef(Vector2i(7, 16))
	await swing(Vector2i.DOWN)
	expect(cell_of("path_stone") == Vector2i(8, 16), "you must stand behind the stone to roll it")


func test_lantern_path() -> void:
	await load_level()
	expect(not briar_open(), "the briar starts closed")
	await hit("path_stone", Vector2i.DOWN)
	expect(cell_of("path_stone") == Vector2i(8, 17), "one hit rolls the stone onto the dark tile")
	expect(MoonBoard.face_of(Vector2i(8, 17)) == "\\", "the dark tile reads \\")
	expect(level.path_beam.result["lit"], "the light bends east into the briar")
	expect(briar_open() and state.flags.get("l4_briar_open", false), "the briar withers and the way opens")
	expect(scars().is_empty(), "the correct hit leaves no scar")
	await hit("path_stone", Vector2i.DOWN)
	expect(cell_of("path_stone") == Vector2i(8, 18), "a second hit rolls one tile too far")
	expect(scars() == [Vector2i(4, 18)], "the light drops into the sapling and scars it")
	expect(level.sapling.texture == level.SAPLING_WITHERED, "the sapling greys")
	expect(briar_open(), "the briar stays open")
	await place_chef(Vector2i(6, 16))
	expect(level.undo(), "Z undoes the last roll")
	expect(cell_of("path_stone") == Vector2i(8, 17), "undo rolls the stone back")
	expect(scars() == [Vector2i(4, 18)], "undo does not heal the scar")


func briar_open() -> bool:
	return level.briar.get_node("Collision").disabled


func play(sequence: Array) -> void:
	for step in sequence:
		await hit(step[0], step[1])


func test_scar_free_solution() -> void:
	await load_level({"l4_briar_open": true})
	await play(SCAR_FREE)
	expect(cell_of("low_stone") == Vector2i(13, 7) and cell_of("tall_stone") == Vector2i(13, 3) and cell_of("ledge_stone") == Vector2i(15, 4)
		and cell_of("corner_stone") == Vector2i(14, 3) and cell_of("lantern_stone") == Vector2i(12, 7), "the 10 hits put the stones on their solved cells")
	expect(level.glade_beam.result["lit"] and state.flags.get("l4_well_lit", false), "the well is lit")
	expect(scars().is_empty(), "moving the lantern stone last leaves no scars")
	expect(level.crystal.texture == level.CRYSTAL_GOLD, "the crystal turns gold")
	expect(level.glade_hits == 10, "10 hits counted")
	await hit("lantern_stone", Vector2i.DOWN)
	expect(cell_of("lantern_stone") == Vector2i(12, 7), "the glade stones stay put once the well is lit")
	expect(level.stag.visible and not level.stag.eligible(), "the stag appears and walks its lap")
	await frames(260)
	expect(level.stag.eligible(), "after one lap the stag stands still and can be approached")


func test_careless_order() -> void:
	await load_level({"l4_briar_open": true})
	await play(CARELESS)
	expect(state.flags.get("l4_well_lit", false), "the careless order also solves the puzzle")
	expect(scars() == [Vector2i(16, 18)], "moving the lantern stone first scars the path south of the glade (found %s)" % str(scars()))
	expect(level.lines_for("spirit_solved_scarred")[0].contains("one grove"), "the Moon Spirit counts the scars")


func test_hints_and_reset() -> void:
	await load_level({"l4_briar_open": true})
	for i in range(3):
		await hit("low_stone", Vector2i.LEFT)
		await hit("low_stone", Vector2i.RIGHT)
	expect(level.hint_level == 1, "Wren's first hint arrives after 6 glade hits")
	expect(level.dialogue_key("wren") == "wren_hint_1", "talking to Wren repeats the hint")
	await hit("corner_stone", Vector2i.LEFT)
	await place_chef(Vector2i(16, 8))
	level.reset_beat()
	await frames(3)
	expect(cell_of("corner_stone") == Vector2i(16, 3), "R puts the glade stones back")
	expect(board.world_to_cell(chef.global_position) == Vector2i(16, 9), "R returns the chef to the glade entrance")
	for i in range(3):
		await hit("low_stone", Vector2i.LEFT)
		await hit("low_stone", Vector2i.RIGHT)
	expect(level.hint_level == 2, "the second hint arrives after 12 glade hits")


func test_determinism() -> void:
	await load_level({"l4_briar_open": true})
	await play(CARELESS)
	var first := scars()
	await load_level({"l4_briar_open": true})
	await play(CARELESS)
	expect(scars() == first, "the same hits always give the same result")


func solved_flags() -> Dictionary:
	return {"l4_briar_open": true, "l4_well_lit": true}


func test_kill() -> void:
	await load_level(solved_flags())
	expect(level.stag.eligible(), "on return the stag is standing by the lit well")
	expect(cell_of("corner_stone") == Vector2i(14, 3) and level.glade_beam.result["lit"], "solved stones are restored")
	level.on_choice_requested()
	expect(level.choice.is_open and state.controls_locked, "the choice opens and pauses the world")
	expect(level.choice.swing.has_focus(), "the cursor starts on Swing")
	level.choice.swing.pressed.emit()
	await frames(220)
	expect(state.flags.get("stag_killed", false), "swinging sets stag_killed for Level 5")
	expect("venison" in state.inventory, "the Gilded Venison is collected")
	expect(not level.stag.visible, "the stag is gone")
	expect(not level.glade_beam.visible and not level.path_beam.visible, "the Keepers' lanterns go dark")
	expect(not state.controls_locked, "control returns after the cut to black")
	expect(level.dialogue_key("wren") == "wren_after_kill", "Wren's line changes")


func test_spare() -> void:
	await load_level(solved_flags())
	level.on_choice_requested()
	level.choice.lower.pressed.emit()
	await frames(100)
	expect(state.flags.get("stag_spared", false), "lowering the spatula sets stag_spared")
	expect(not state.flags.get("stag_killed", false), "the stag lives")
	expect("venison" not in state.inventory, "you leave empty-handed")
	expect(not level.stag.visible, "the stag leaves")
	expect(not state.all_collected(), "the King's list stays incomplete")
	var flags: Dictionary = state.flags.duplicate(true)
	await load_level(flags)
	expect(level.stag.eligible(), "come back later and the stag is waiting: you can choose again")


func test_hit_opens_choice() -> void:
	await load_level(solved_flags())
	var stag: Node2D = level.stag
	await place_chef(board.world_to_cell(stag.global_position) + Vector2i.LEFT)
	stag.receive_hit(Vector2.RIGHT, false)
	expect(level.choice.is_open, "a spatula hit on the stag brings up the choice")
	level.choice.choose(false)


## Level 4 inside the real game: main scene, HUD, saving and loading.
func test_main_game() -> void:
	if is_instance_valid(fixture):
		fixture.queue_free()
		await frames(2)
	state.reset()
	var game: Node2D = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(game)
	await frames(4)
	game.load_region("dark_forest")
	await frames(4)
	var hud: Control = game.get_node("HUD/Canvas")
	hud.mode = "none"
	await frames(3)
	var forest: Node2D = game.region
	expect(forest.is_in_group("dark_forest"), "the main game loads the Dark Forest")
	expect(game.chef.global_position.distance_to(forest.get_node("ChefStart").global_position) < 1.0, "the chef arrives at ChefStart")
	expect(hud.get_node("HUDOverlay/TopBar/Content/Location/Region").text == "The Dark Forest", "the HUD names the region")
	expect(hud.get_node("HUDOverlay/TopBar/Content/Ingredients").get_child_count() == state.ITEMS.size(), "the HUD has a slot for the venison")
	state.save_enabled = true
	state.set_flag("l4_briar_open")
	var path := "user://test_dark_forest_save.json"
	expect(state.save_game(path), "the game saves in the Dark Forest")
	state.flags.clear()
	state.region_id = "village"
	expect(state.load_game(path) and state.region_id == "dark_forest" and state.flags.get("l4_briar_open", false),
		"loading returns to the Dark Forest with progress kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	state.save_enabled = false
	game.queue_free()
	await frames(2)


func run_tests() -> void:
	state = root.get_node("State")
	state.save_enabled = false
	viewport = SubViewport.new()
	viewport.size = Vector2i(640, 360)
	root.add_child(viewport)
	viewport.notify_mouse_entered()
	await test_layout()
	await test_every_layout()
	await test_grooves_and_standing()
	await test_lantern_path()
	await test_scar_free_solution()
	await test_careless_order()
	await test_hints_and_reset()
	await test_determinism()
	await test_kill()
	await test_spare()
	await test_hit_opens_choice()
	await test_main_game()
	print("Dark Forest tests finished: %d checks, %s." % [checks, "FAILED" if failed else "all passed"])
	quit(1 if failed else 0)
