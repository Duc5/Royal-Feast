extends "res://tests/test_tutorial_farm.gd"
## Searches flip sequences using the actual scenery collision, including paths
## outside FlipBoard. Run separately from the scripted walking tests.

const STEP := 8
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var floor_points: Dictionary = {}
var slab_masks: Dictionary = {}
var water_masks: Dictionary = {}
var sweeps: Dictionary = {}
var components: Dictionary = {}

func slab_component(start: Vector2i) -> Dictionary:
	var found := {start: true}
	var queue: Array[Vector2i] = [start]
	var index := 0
	while index < queue.size():
		var cell := queue[index]
		index += 1
		for direction: Vector2i in DIRECTIONS:
			var next := cell + direction
			if board.accepts_slab(next) and not found.has(next) and sweeps.get(str(cell) + str(direction), false):
				found[next] = true
				queue.append(next)
	return found

func overlaps(point: Vector2, centre: Vector2, half_size: Vector2) -> bool:
	var outside := (point - centre).abs() - half_size
	return Vector2(maxf(outside.x, 0), maxf(outside.y, 0)).length_squared() <= 25.0

func sample_mask(cell: Vector2i, half_size: Vector2) -> Dictionary:
	var result := {}
	var centre := board.cell_to_world(cell)
	var middle := Vector2i(centre / STEP)
	for y in range(middle.y - 3, middle.y + 4):
		for x in range(middle.x - 3, middle.x + 4):
			var sample := Vector2i(x, y)
			if overlaps(Vector2(sample * STEP), centre, half_size):
				result[sample] = true
	return result

func reachable(a: Vector2i, b: Vector2i, start: Vector2i, practice := Vector2i(16, 9)) -> Dictionary:
	var pair := str(a) + "/" + str(b) + "/" + str(practice)
	if components.has(pair):
		for existing: Dictionary in components[pair]:
			if existing.has(start):
				return existing
	else:
		components[pair] = []
	var blocked := {}
	for cell in [a, b, practice]:
		if cell not in board.supported_cells:
			blocked.merge(slab_masks[cell])
	for cell: Vector2i in board.supported_cells:
		if cell not in [a, b, practice]:
			blocked.merge(water_masks[cell])
	var found := {}
	var queue: Array[Vector2i] = []
	if floor_points.has(start) and not blocked.has(start):
		found[start] = true
		queue.append(start)
	var index := 0
	while index < queue.size():
		var point := queue[index]
		index += 1
		for direction: Vector2i in DIRECTIONS:
			var next := point + direction
			if floor_points.has(next) and not found.has(next) and not blocked.has(next):
				found[next] = true
				queue.append(next)
	components[pair].append(found)
	return found

func state_key(a: Vector2i, b: Vector2i, area: Dictionary) -> String:
	var representative := 1000000
	for point: Vector2i in area:
		representative = mini(representative, point.y * 121 + point.x)
	return str(a) + "/" + str(b) + "/" + str(representative)

func has_goal(area: Dictionary) -> bool:
	for point: Vector2i in area:
		var world := point * STEP
		if world.x >= 528 and world.y < 288:
			return true
	return false

func run_tests() -> void:
	state = root.get_node("State")
	fixture = load("res://scenes/tests/tutorial_farm_test.tscn").instantiate()
	root.add_child(fixture)
	farm = fixture.get_node("TutorialFarm")
	chef = fixture.get_node("Chef")
	board = farm.board
	slab_a = board.get_node("SlabA")
	slab_b = board.get_node("SlabB")
	await frames(4)
	# Treat all slabs as movable while sampling the permanent scenery.
	var excluded: Array[RID] = []
	for slab: StaticBody2D in board.initial_cells:
		excluded.append(slab.get_rid())
	for blocker: StaticBody2D in board.socket_blockers.values():
		excluded.append(blocker.get_rid())
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	query.shape = circle
	query.collision_mask = 1
	query.exclude = excluded
	query.margin = 0
	var space := chef.get_world_2d().direct_space_state
	var room: Vector2i = farm.get_meta("room_size")
	for y in range(0, room.y + 1, STEP):
		for x in range(0, room.x + 1, STEP):
			query.transform = Transform2D(0, Vector2(x, y))
			if space.intersect_shape(query, 1).is_empty():
				floor_points[Vector2i(x / STEP, y / STEP)] = true
	for y in range(board.dimensions.y):
		for x in range(board.dimensions.x):
			var cell := Vector2i(x, y)
			if not board.accepts_slab(cell):
				continue
			slab_masks[cell] = sample_mask(cell, Vector2(14, 14))
			for direction: Vector2i in DIRECTIONS:
				if not board.accepts_slab(cell + direction):
					continue
				var movement := Vector2(direction) * board.cell_size
				var rectangle := RectangleShape2D.new()
				rectangle.size = Vector2(28, 28) + movement.abs()
				query.shape = rectangle
				query.transform = Transform2D(0, board.cell_to_world(cell) + movement * 0.5)
				sweeps[str(cell) + str(direction)] = space.intersect_shape(query, 1).is_empty()
	for cell: Vector2i in board.supported_cells:
		water_masks[cell] = sample_mask(cell, Vector2(16, 16))
	var practice: StaticBody2D = board.get_node("SlabC")
	var practice_area := slab_component(board.initial_cells[practice])
	var main_area := slab_component(board.initial_cells[slab_a])
	for cell: Vector2i in practice_area:
		expect(not main_area.has(cell), "Practice slab can connect to the main slab area at " + str(cell))
		expect(not (cell.x < 11 and cell.y < 9), "Practice slab can enter the original puzzle at " + str(cell))
	for cell: Vector2i in slab_component(board.initial_cells[slab_b]):
		expect(not practice_area.has(cell), "B can escape into the practice slab area")
	print("PASS: all three slabs checked against permanent scenery; C is isolated from A/B. Practice cells=", practice_area.size())
	# C cannot enter the main puzzle or its sockets. Search A/B with C already
	# supporting the compulsory crossing; moving C later cannot add main routes.
	var a: Vector2i = board.initial_cells[slab_a]
	var b: Vector2i = board.initial_cells[slab_b]
	var start := Vector2i(farm.chef_start.global_position / STEP)
	var enclosed := reachable(a, b, start, board.initial_cells[practice])
	for point: Vector2i in enclosed:
		expect(point.x * STEP > 848, "Starting area bypasses the practice crossing")
	expect(enclosed.has(Vector2i(board.cell_to_world(Vector2i(18, 9)) / STEP)), "Practice standing cell is unreachable")
	expect(sweeps.get(str(Vector2i(17, 9)) + str(Vector2i.LEFT), false), "Practice flip has a physical obstruction")
	print("PASS: initial area is enclosed and the one westward practice flip opens its only crossing.")
	var initial_area := reachable(a, b, start)
	expect(not has_goal(initial_area), "Tomato garden can be reached without flipping")
	var initial := {"a": a, "b": b, "chef": start, "depth": 0, "ways": 1, "moves": []}
	var queue := [initial]
	var known := {state_key(a, b, initial_area): initial}
	var index := 0
	var minimum := -1
	var solutions := 0
	while index < queue.size():
		var entry: Dictionary = queue[index]
		index += 1
		if minimum >= 0 and entry.depth > minimum:
			break
		var area := reachable(entry.a, entry.b, entry.chef)
		if has_goal(area):
			minimum = entry.depth
			solutions += entry.ways
			print("Physical route ", entry.moves)
			continue
		for slab in range(2):
			var source: Vector2i = entry.a if slab == 0 else entry.b
			for direction: Vector2i in DIRECTIONS:
				var destination := source + direction
				if not board.accepts_slab(destination) or destination in [entry.a, entry.b]:
					continue
				if not sweeps.get(str(source) + str(direction), false):
					continue
				var standing := source - direction
				var move := Vector2(direction) * board.cell_size
				var centre := board.cell_to_world(source) + move * 0.5
				var half := (Vector2(28, 28) + move.abs()) * 0.5
				var outcomes := {}
				for point: Vector2i in area:
					var world := Vector2(point * STEP)
					if board.world_to_cell(world) != standing or world.distance_to(board.cell_to_world(source)) > 50:
						continue
					if overlaps(world, centre, half):
						continue
					var next_a: Vector2i = destination if slab == 0 else entry.a
					var next_b: Vector2i = destination if slab == 1 else entry.b
					var next_area := reachable(next_a, next_b, point)
					var key := state_key(next_a, next_b, next_area)
					if next_area.is_empty() or outcomes.has(key):
						continue
					outcomes[key] = true
					if not known.has(key):
						var moves: Array = entry.moves.duplicate()
						moves.append(["A" if slab == 0 else "B", direction])
						var next := {"a": next_a, "b": next_b, "chef": point,
							"depth": entry.depth + 1, "ways": entry.ways, "moves": moves}
						known[key] = next
						queue.append(next)
					elif known[key].depth == entry.depth + 1:
						known[key].ways += entry.ways
	expect(minimum == 8 and solutions == 1, "Physical scenery changed the shortest solution: " + str([minimum, solutions]))
	print("PASS: physical scenery search, including outside-board walking, finds one shortest eight-flip route. States=", known.size())
	fixture.queue_free()
	await frames(2)
	quit(1 if failed else 0)
