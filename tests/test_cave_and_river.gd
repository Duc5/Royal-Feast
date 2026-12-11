extends SceneTree
# tests for the bits added to level 2 and level 3, the cave's links and reset
# and the river crossing's wheat. same setup as the other test files.
# run with: godot --headless --path . --fixed-fps 60 --script tests/test_cave_and_river.gd

var viewport: SubViewport
var state: Node
var game: Node2D
var hud: Control
var failed := false
var checks := 0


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


# the real main scene with the hud closed, dropped into one region
func open_region(id: String) -> void:

	if is_instance_valid(game):
		game.queue_free()
		await frames(2)

	state.reset()
	game = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(game)
	await frames(4)
	game.load_region(id)
	await frames(4)
	hud = game.get_node("HUD/Canvas")
	hud.mode = "none"
	await frames(3)


func press_r() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_R
	key.pressed = true
	viewport.push_input(key, true)
	await frames(2)


func faces(manager: Node) -> Array:
	return manager.slabs.map(func(slab: Node) -> bool: return slab.is_sun)


# every combination of hits on the five stones (32 of them), only 1, 3, 4 works.
# this is just to prove the new streaks didn't change ari's puzzle
func test_cave_answer() -> void:
	await open_region("cave")
	var manager: Node = game.region.get_node("SlabManager")
	var winners: Array = []

	for combo in range(32):
		var sun: Array = [true, true, true, true, true]

		for i in range(5):
			if combo & (1 << i):
				for target: int in [i] + manager.FLIP_CHART[i]:
					sun[target] = not sun[target]

		if not sun.has(true):
			winners.append(combo)

	expect(winners == [1 | 4 | 8], "only stones 1, 3 and 4 solve the cave")


func test_cave_streaks_and_reset() -> void:
	await open_region("cave")
	var manager: Node = game.region.get_node("SlabManager")

	manager.each_flip(0)
	await frames(1)
	var streaks: Array = manager.get_children().filter(func(child: Node) -> bool: return child is Line2D)
	expect(streaks.size() == 3, "hitting stone 1 sends a streak to each of the 3 stones it flips")
	expect(faces(manager) == [false, false, true, false, false], "stone 1 flips 1, 2, 4 and 5")

	await frames(70)
	streaks = manager.get_children().filter(func(child: Node) -> bool: return child is Line2D)
	expect(streaks.is_empty(), "the streaks fade and clean themselves up")

	await press_r()
	expect(faces(manager) == [true, true, true, true, true], "R puts every stone back to sun")

	for i in [0, 2, 3]:
		manager.each_flip(i)
	expect(manager.solved and state.flags.get("cave_bridge", false), "1, 3, 4 still opens the bridge")

	await press_r()
	expect(not faces(manager).has(true), "R does nothing once the bridge is built")


func test_wheat() -> void:
	await open_region("level_3_terrain")
	var wheat: Node = game.region.get_node("Ingredient")
	var gate: Node = game.region.get_node("ToDarkForest")

	expect(wheat.kind == "ingredient" and wheat.stable_id == "wheat", "the goal of the maze is the wheat pickup")
	expect("wheat" in state.ITEMS and state.ITEMS.find("wheat") == 2, "the wheat is the third ingredient on the list")
	expect(hud.get_node("HUDOverlay/TopBar/Content/Ingredients").get_child_count() == 5, "the hud has 5 slots")
	expect(hud.get_node("HUDOverlay/TopBar/Content/Location/Region").text == "The River Crossing", "the hud names level 3")

	gate.interact(game.chef)
	await frames(4)
	expect(game.region.is_in_group("dark_forest") == false and state.region_id == "level_3_terrain", "the forest gate stays shut without the wheat")

	wheat.interact(game.chef)
	await frames(3)
	expect("wheat" in state.inventory, "the wheat can be gathered")
	expect(not wheat.visible, "the wheat disappears once it's in the bag")
	expect(hud.toast == "Obtained · Goldencrest Wheat", "gathering it names the wheat")
	expect(hud.get_node("HUDOverlay/TopBar/Content/Count").text == "INGREDIENTS   1 / 5", "the counter goes up")
	var slot := hud.get_node("HUDOverlay/TopBar/Content/Ingredients").get_child(2) as TextureRect
	expect(slot.modulate == Color.WHITE and slot.texture.resource_path == "res://assets/custom/goldencrest_wheat.png", "the wheat slot lights up")

	gate.interact(game.chef)
	await frames(6)
	expect(state.region_id == "dark_forest", "with the wheat the gate goes on to the dark forest")


func test_river_reset() -> void:
	await open_region("level_3_terrain")
	var board: Node = game.region.get_node("FlipBoard")
	var start: Vector2 = game.region.get_node("ChefStart").global_position

	game.chef.global_position = start + Vector2(-120, -200)
	await frames(2)
	await press_r()
	await frames(2)
	expect(game.chef.global_position.distance_to(start) < 1.0, "R takes the chef back to the start of the crossing")
	expect(hud.toast == "The slabs wash back to where they started.", "R says what it did")
	var home := true
	for slab: Node in board.initial_cells:
		if board.get_slab_cell(slab) != board.initial_cells[slab]:
			home = false
	expect(home, "every slab is on its starting cell after R")

	state.inventory.append("wheat")
	game.chef.global_position = start + Vector2(-120, -200)
	await press_r()
	expect(game.chef.global_position.distance_to(start) > 1.0, "R does nothing once the wheat is picked up")


# Z takes back one flip, but never drops the slab back onto the chef
func test_undo() -> void:
	await open_region("level_3_terrain")
	var board: FlipBoard = game.region.get_node("FlipBoard")
	var slab: Node2D = board.get_node("FlipSlab")
	var home := board.get_slab_cell(slab)
	expect(await hit(board, slab, Vector2i.UP), "a river slab flips")
	# the chef is stood right behind where the slab came from, so that's fine
	game.chef.global_position = board.cell_to_world(home + Vector2i.DOWN)
	await press_key(KEY_Z)
	expect(board.get_slab_cell(slab) == home, "Z puts it back where it was")
	expect(await hit(board, slab, Vector2i.UP), "it flips again")
	game.chef.global_position = board.cell_to_world(home)
	await press_key(KEY_Z)
	expect(board.get_slab_cell(slab) == home + Vector2i.UP and hud.toast.begins_with("Step out"), "but not on top of the chef")
	game.chef.global_position = board.cell_to_world(home + Vector2i.DOWN)
	await press_key(KEY_Z)
	await press_key(KEY_Z)
	expect(hud.toast == "Nothing to undo.", "and says so when there's nothing left")


# the same undo in the garden. the readme's first move is B left
func test_farm_undo() -> void:
	await open_region("tutorial_farm")
	var board: FlipBoard = game.region.get_node("GardenLayout/FlipBoard")
	var slab: Node2D = board.get_node("SlabB")
	var home := board.get_slab_cell(slab)
	expect(await hit(board, slab, Vector2i.LEFT), "slab B flips left in the garden")
	await press_key(KEY_Z)
	expect(board.get_slab_cell(slab) == home, "Z puts it back in the garden too")
	expect(await hit(board, slab, Vector2i.LEFT), "and the puzzle carries on after an undo")


func press_key(code: int) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	viewport.push_input(key, true)
	await frames(2)
	key = key.duplicate()
	key.pressed = false
	viewport.push_input(key, true)
	await frames(2)


# the guide arrow and the objective line, following the route from the start
func test_guide() -> void:
	await open_region("village")
	var guide: Node = hud.get_node("HUDOverlay/Guide")
	await frames(20)
	expect(guide.objective.text == "Read the King's letter." and guide.target.name == "Letter", "it starts by pointing at the letter")

	state.set_flag("letter")
	await frames(20)
	expect(guide.target != null and guide.target.destination == "tutorial_farm", "then it points at the farm gate")
	expect(guide.objective.text == "Head for Tomato Garden.", "and says where to go")

	expect(guide.next_hop("tutorial_farm", "cave") == "cave_outside", "from the farm the cave is through the cave exterior")
	expect(guide.next_hop("cave", "level_3_terrain") == "cave_outside", "from the cave you go back out first")
	expect(guide.next_hop("level_3_terrain", "volcano") == "dark_forest", "the forge is through the dark forest")

	state.inventory.append("tomato")
	state.inventory.append("mushroom")
	state.set_flag("stag_spared")
	expect(guide.next_item() == "wheat", "the next ingredient is the wheat")
	state.inventory.append("wheat")
	expect(guide.next_item() == "pepper", "sparing the stag skips the venison")

	await open_region("cave")
	guide = hud.get_node("HUDOverlay/Guide")
	state.inventory.append("tomato")
	await frames(20)
	expect(guide.target != null and guide.target.name == "Slab3", "in the cave it points at the stones first")
	state.set_flag("cave_bridge")
	await frames(20)
	expect(guide.target != null and guide.target.name == "Ingredient", "once they're solved it points at the mushroom")
	state.inventory.append("mushroom")
	await frames(20)
	expect(guide.target != null and guide.target.destination == "cave_outside", "with the mushroom it points back out of the cave")


# the river crossing's answer, worked out with a solver over the real
# collision shapes. [slab, direction] for each hit, in order
const RIVER := [["FlipSlab", Vector2i.UP], ["FlipSlab", Vector2i.UP], ["FlipSlab7", Vector2i.LEFT],
	["FlipSlab17", Vector2i.RIGHT], ["FlipSlab20", Vector2i.RIGHT], ["FlipSlab24", Vector2i.UP],
	["FlipSlab9", Vector2i.LEFT]]
const MAZE := [["FlipSlabMaze", Vector2i.UP], ["FlipSlabMaze", Vector2i.UP],
	["FlipSlabMaze", Vector2i.LEFT], ["FlipSlabMaze", Vector2i.LEFT], ["FlipSlabMaze", Vector2i.LEFT],
	["FlipSlabMaze3", Vector2i.LEFT], ["FlipSlabMaze3", Vector2i.LEFT], ["FlipSlabMaze3", Vector2i.LEFT],
	["FlipSlabMaze3", Vector2i.UP], ["FlipSlabMaze3", Vector2i.UP],
	["FlipSlabMaze2", Vector2i.UP], ["FlipSlabMaze2", Vector2i.RIGHT], ["FlipSlabMaze2", Vector2i.RIGHT],
	["FlipSlabMaze2", Vector2i.RIGHT], ["FlipSlabMaze2", Vector2i.RIGHT],
	["FlipSlabMaze", Vector2i.RIGHT], ["FlipSlabMaze", Vector2i.RIGHT], ["FlipSlabMaze", Vector2i.RIGHT],
	["FlipSlabMaze", Vector2i.RIGHT], ["FlipSlabMaze", Vector2i.RIGHT], ["FlipSlabMaze", Vector2i.RIGHT],
	["FlipSlabMaze", Vector2i.RIGHT], ["FlipSlabMaze", Vector2i.RIGHT]]


# stands the chef behind the slab and swings at it with the mouse, like a player
func hit(board: FlipBoard, slab: Node2D, direction: Vector2i) -> bool:
	var from := board.get_slab_cell(slab)
	game.chef.global_position = board.cell_to_world(from - direction)
	game.chef.velocity = Vector2.ZERO
	game.chef.get_node("Camera2D").reset_smoothing()
	await frames(3)
	game.chef.get_node("Camera2D").force_update_scroll()
	var motion := InputEventMouseMotion.new()
	motion.position = viewport.get_canvas_transform() * (game.chef.global_position + Vector2(direction) * 64.0)
	motion.global_position = motion.position
	viewport.push_input(motion, true)
	Input.action_press("attack")
	await frames(3)
	Input.action_release("attack")
	for i in range(40):
		if not board.is_busy():
			break
		await frames()
	await frames(14)
	return board.get_slab_cell(slab) == from + direction


func play(board: FlipBoard, steps: Array, label: String) -> bool:
	for i in range(steps.size()):
		var moved: bool = await hit(board, board.get_node(steps[i][0]), steps[i][1])
		if not moved:
			print("  %s step %d (%s %s) didn't move" % [label, i + 1, steps[i][0], steps[i][1]])
			return false
	return true


func test_level_3_solution() -> void:
	await open_region("level_3_terrain")
	var board: FlipBoard = game.region.get_node("FlipBoard")
	expect(await play(board, RIVER, "river"), "the 7 river hits all work")
	expect(await play(board, MAZE, "maze"), "the 23 maze hits all work")
	await frames(4)
	var wheat: Vector2 = game.region.get_node("Ingredient").global_position
	var params := PhysicsShapeQueryParameters2D.new()
	var dot := CircleShape2D.new()
	dot.radius = 5.0
	params.shape = dot
	params.transform = Transform2D(0.0, wheat + Vector2(0, 8))
	params.collision_mask = 1
	expect(game.chef.get_world_2d().direct_space_state.intersect_shape(params, 1).is_empty(), "nothing blocks the wheat once the maze is done")


# after the river the checkpoint flag is set, R only moves the maze slabs,
# and coming back into the level puts the river bridge back down
func test_checkpoint() -> void:
	await open_region("level_3_terrain")
	var board: FlipBoard = game.region.get_node("FlipBoard")
	expect(await play(board, RIVER, "river"), "the river can be crossed")
	game.chef.global_position = game.region.get_node("MazeCheckpoint").global_position
	await frames(4)
	expect(state.flags.get("l3_crossed", false), "getting over the river sets the checkpoint")
	var maze := board.get_node("FlipSlabMaze")
	await hit(board, maze, Vector2i.UP)
	var river_cell := board.get_slab_cell(board.get_node("FlipSlab9"))
	await press_r()
	await frames(2)
	expect(board.get_slab_cell(maze) == board.initial_cells[maze], "R puts the maze slab back")
	expect(board.get_slab_cell(board.get_node("FlipSlab9")) == river_cell, "R leaves the river slabs alone")
	expect(game.chef.global_position.distance_to(game.region.get_node("MazeCheckpoint").global_position) < 1.0, "R takes the chef to the checkpoint")

	# leave and come back, the bridge should already be there
	game.load_region("cave_outside")
	await frames(4)
	game.load_region("level_3_terrain")
	await frames(6)
	board = game.region.get_node("FlipBoard")
	expect(board.get_slab_cell(board.get_node("FlipSlab9")) == Vector2i(7, 14), "coming back lays the river bridge down again")
	expect(board.get_slab_cell(board.get_node("FlipSlab24")) == Vector2i(9, 13), "and the slab on the north bank too")


# the five level 3 plates share one script now, each should still clear
# exactly its own seaweed and bring it back when the slab leaves
func test_plates() -> void:
	await open_region("level_3_terrain")
	var region: Node2D = game.region
	for plate_name in ["Pressure plate", "Pressure plate2", "Pressure plate3", "Pressure plate4", "Pressure plate5"]:
		var plate = region.get_node(plate_name)
		expect(plate.get_script() == load("res://scripts/interaction/pressure_plate.gd"), plate_name + " uses the shared plate script")
		var weed: Node2D = plate.seaweeds[plate.seaweeds.size() - 1]
		await frames(3)
		expect(weed.get_node("Sprite").visible and not weed.get_node("Body/Collision").disabled, plate_name + "'s seaweed is up with no slab on it")
		var slab: Node2D = plate.slab
		var home := slab.global_position
		slab.global_position = plate.global_position
		await frames(3)
		expect(not weed.get_node("Sprite").visible and weed.get_node("Body/Collision").disabled, plate_name + " clears its seaweed with a slab on it")
		slab.global_position = home
		await frames(3)
		expect(weed.get_node("Sprite").visible and not weed.get_node("Body/Collision").disabled, plate_name + "'s seaweed comes back when the slab leaves")
	var keep: Node2D = region.get_node("Seaweed017")
	expect(keep.get_node("Sprite").visible and keep.get_node("Body/Collision").disabled, "plate 2's first strands show but stay walkable, like before")


# hits past the first 10 crack the stone you hit, once per stone, and the
# cracks are saved so they count as marks in the volcano ending
func test_guess_cost() -> void:
	await open_region("cave")
	var manager: Node = game.region.get_node("SlabManager")
	for i in range(10):
		manager.each_flip(1)
	expect(state.flags.get("l2_cracks", []).is_empty(), "the first 10 hits are free")
	manager.each_flip(1)
	manager.each_flip(1)
	expect(state.flags.get("l2_cracks", []) == [1], "the 11th hit cracks the stone, and it only cracks once")
	expect(manager.slabs[1].get_node("Visual").has_node("Crack"), "the crack shows on the stone")
	await press_r()
	expect(manager.slabs[1].get_node("Visual").has_node("Crack"), "R doesn't fix it")
	game.load_region("cave_outside")
	await frames(3)
	game.load_region("cave")
	await frames(3)
	expect(game.region.get_node("SlabManager").slabs[1].get_node("Visual").has_node("Crack"), "the crack is still there after coming back")
	game.region.get_node("SlabManager").each_flip(2)
	expect(state.flags.get("l2_cracks", []) == [1, 2], "the hit count carries over too")
	state.flags.erase("l2_cracks")
	state.flags.erase("l2_cracks_hits")


func run_tests() -> void:
	state = root.get_node("State")
	state.save_enabled = false
	viewport = SubViewport.new()
	viewport.size = Vector2i(640, 360)
	root.add_child(viewport)

	await test_cave_answer()
	await test_cave_streaks_and_reset()
	await test_guess_cost()
	await test_wheat()
	await test_river_reset()
	await test_undo()
	await test_farm_undo()
	await test_guide()
	await test_plates()
	await test_level_3_solution()
	await test_checkpoint()

	if is_instance_valid(game):
		game.queue_free()
		await frames(2)
	print("Cave and river tests finished: %d checks, %s." % [checks, "FAILED" if failed else "all passed"])
	quit(1 if failed else 0)
