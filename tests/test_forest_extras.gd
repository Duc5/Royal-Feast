extends SceneTree
# tests for the playtest changes to level 4: the one-cell trees, nothing you
# can walk through, and the dotted beam preview. vik's own tests are untouched.
# run with: godot --headless --path . --fixed-fps 60 --script tests/test_forest_extras.gd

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


func free_at(point: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	var dot := CircleShape2D.new()
	dot.radius = 5.0
	query.shape = dot
	query.transform = Transform2D(0.0, point)
	query.collision_mask = 1
	return game.chef.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


# every tree is a single cell now, and its sprite fits inside that cell so
# the chef can't end up drawn half inside a canopy
func test_trees() -> void:
	await open_region("dark_forest")
	var board: MoonBoard = game.region.get_node("MoonBoard")
	var trees := 0
	for child in game.region.get_node("ForestArt").get_children():
		if not str(child.name).begins_with("Tree_"):
			continue
		trees += 1
		var sprite := child as Sprite2D
		var cell := board.world_to_cell(sprite.global_position)
		expect(board.char_at(cell) == "T", "%s stands on a tree cell" % sprite.name)
		expect(sprite.region_rect.size.x <= board.cell_size, "%s isn't wider than its cell" % sprite.name)
		expect(not free_at(sprite.global_position), "%s is solid" % sprite.name)
	expect(trees == 2, "two trees in the level (found %d)" % trees)


# wren and the moon spirit used to be walk-through
func test_people_are_solid() -> void:
	await open_region("dark_forest")
	for id in ["Wren", "MoonSpirit"]:
		var person: Node2D = game.region.get_node(id)
		expect(not free_at(person.global_position + Vector2(0, -2)), "%s can't be walked through" % id)
		# the moon spirit stands in the dead-end nook by the lantern post now, so
		# only wren is in the way of anything
		if id == "Wren":
			expect(free_at(person.global_position + Vector2(11, -2)), "but you can still squeeze past %s" % id)


func test_preview() -> void:
	await open_region("dark_forest")
	var board: MoonBoard = game.region.get_node("MoonBoard")
	var preview = game.region.get_node("BeamPreview")
	var stone: Node2D = board.get_node("path_stone")
	# stand north of the path stone, aiming down, like the first hit
	game.chef.global_position = stone.global_position + Vector2(0, -32)
	await frames(2)
	game.chef.aim = Vector2.DOWN
	preview.work_out(game.chef)
	expect(preview.ghost_cell == board.get_slab_cell(stone) + Vector2i.DOWN, "the ghost stone sits one cell down")
	expect(preview.previews.size() == 1 and preview.previews[0]["lit"], "the preview says that hit lights the briar")

	# aiming sideways out of its groove shows nothing
	preview.ghost_cell = Vector2i(-1, -1)
	preview.previews.clear()
	game.chef.global_position = stone.global_position + Vector2(-32, 0)
	await frames(2)
	game.chef.aim = Vector2.RIGHT
	preview.work_out(game.chef)
	expect(preview.ghost_cell == Vector2i(-1, -1), "no preview for a hit the groove won't allow")

	# a careless glade hit previews a scar, not a lit well
	var lantern_stone: Node2D = board.get_node("lantern_stone")
	game.chef.global_position = lantern_stone.global_position + Vector2(0, 32)
	await frames(2)
	game.chef.aim = Vector2.UP
	preview.previews.clear()
	preview.work_out(game.chef)
	expect(not preview.previews.is_empty() and not preview.previews[0]["lit"], "moving the lantern stone first previews light landing in the wrong place")


func run_tests() -> void:
	state = root.get_node("State")
	state.save_enabled = false
	viewport = SubViewport.new()
	viewport.size = Vector2i(640, 360)
	root.add_child(viewport)

	await test_trees()
	await test_people_are_solid()
	await test_preview()

	if is_instance_valid(game):
		game.queue_free()
		await frames(2)
	print("Forest extras tests finished: %d checks, %s." % [checks, "FAILED" if failed else "all passed"])
	quit(1 if failed else 0)
