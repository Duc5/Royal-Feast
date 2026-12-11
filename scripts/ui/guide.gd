extends Control
# the "where do i go next" helper. the maps are big and markers only get 10
# minutes, so this keeps a one line objective under the top bar and draws a
# little gold arrow at the edge of the screen pointing at the next thing to do.
# it only ever points at a gate or an ingredient, never at a puzzle answer, so
# the puzzles still have to be worked out. the arrow can be turned off in settings

# which gates lead where, so it can work out the next step towards a region.
# the cave is a dead end off the cave exterior
const ROUTES := {
	"village": ["tutorial_farm"],
	"tutorial_farm": ["cave_outside"],
	"cave_outside": ["cave", "level_3_terrain"],
	"cave": ["cave_outside"],
	"level_3_terrain": ["dark_forest"],
	"dark_forest": ["level_3_terrain", "volcano"],
	"volcano": ["dark_forest"],
}
const REGION_NAMES = preload("res://scripts/ui/hud.gd").REGION_NAMES
# close enough that the arrow would just be in the way
const NEAR := 36.0

var target: Node2D
var recheck: float = 0.0
var clock: float = 0.0

@onready var objective: Label = $Objective
@onready var hud: Control = get_parent().get_parent()


func _process(delta: float) -> void:
	clock += delta
	# looking through every interactable each frame is wasteful, a few times
	# a second is plenty for something the player walks towards
	recheck -= delta
	if recheck <= 0.0:
		recheck = 0.25
		find_target()
	objective.visible = hud.mode == "none" and objective.text != ""
	queue_redraw()


## the first ingredient still missing. sparing the stag means there's no
## venison, so that one gets skipped once the choice is made
func next_item() -> String:
	for id: String in State.ITEMS:
		if id in State.inventory:
			continue
		if id == "venison" and State.flags.get("stag_spared", false):
			continue
		return id
	return ""


func find_target() -> void:
	target = null
	var letter := find_interactable("letter", "")
	var item := next_item()

	# the letter is the very first thing, it's what sends you to the farm
	if letter != null and letter.visible:
		target = letter
		objective.text = "Read the King's letter."
		return

	if item == "":
		objective.text = ""
		return

	var quest: IngredientData = load("res://data/quests/%s.tres" % item)
	if State.region_id == quest.region_id:
		# in the right place, so the clue says what to do and the arrow points
		# at the ingredient if it's out yet (the stag hides until he's called)
		objective.text = quest.clue
		if item == "mushroom" and not State.flags.get("cave_bridge", false):
			objective.text = "Turn all five stones to the moon to bring back the bridge."
		target = item_node(item)
	else:
		var hop := next_hop(State.region_id, quest.region_id)
		target = find_gate(hop)
		objective.text = "Head for " + REGION_NAMES.get(hop, "the next area") + "."


# breadth first search over ROUTES, gives the first region to walk into
func next_hop(from: String, to: String) -> String:
	var came_from := {from: ""}
	var queue: Array[String] = [from]

	while not queue.is_empty():
		var region: String = queue.pop_front()
		if region == to:
			break
		for next: String in ROUTES.get(region, []):
			if not came_from.has(next):
				came_from[next] = region
				queue.append(next)

	if not came_from.has(to):
		return ""
	# walk back from the goal until the step right after where we are
	var step := to
	while came_from[step] != from and came_from[step] != "":
		step = came_from[step]
	return step


func find_interactable(kind: String, id: String) -> FeastInteractable:
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var thing := node as FeastInteractable
		if thing == null or not thing.is_inside_tree():
			continue
		if thing.kind == kind and (id == "" or thing.stable_id == id):
			return thing
	return null


func find_gate(destination: String) -> Node2D:
	for node: Node in get_tree().get_nodes_in_group("interactable"):
		var thing := node as FeastInteractable
		if thing != null and thing.kind == "gate" and thing.destination == destination:
			return thing
	return null


# the tomatoes and the venison aren't normal pickups, the farm has a whole
# garden and the venison comes from the stag, so those two are looked up by name.
# the mushroom points at the moon stones until they're solved, then the mushroom
func item_node(item: String) -> Node2D:
	match item:
		"mushroom":
			var stones := get_tree().root.find_child("SlabManager", true, false)
			if stones != null and not State.flags.get("cave_bridge", false):
				return stones.get_node_or_null("Slab3") as Node2D
		"tomato":
			return get_tree().root.find_child("TomatoGarden", true, false) as Node2D
		"venison":
			var stag := get_tree().root.find_child("GildedStag", true, false) as Node2D
			return stag if stag != null and stag.visible else null
	var pickup := find_interactable("ingredient", item)
	return pickup if pickup != null and pickup.visible else null


func _draw() -> void:
	if not is_instance_valid(target) or hud.mode != "none" or not State.settings["guide"]:
		return
	var chef := get_tree().get_first_node_in_group("player") as Node2D
	if chef != null and chef.global_position.distance_to(target.global_position) < NEAR:
		return

	var screen: Vector2 = get_viewport().get_canvas_transform() * target.global_position
	var area := get_viewport_rect().grow(-26)
	# keep it clear of the top bar and the controls strip at the bottom
	area.position.y += 50
	area.size.y -= 78

	if area.has_point(screen):
		# on screen, so a small bobbing marker over the target instead
		var tip := screen + Vector2(0, -24 + sin(clock * 4.0) * 2.0)
		draw_arrow(tip, Vector2.DOWN)
	else:
		var middle := area.get_center()
		var direction := (screen - middle).normalized()
		draw_arrow(edge_point(area, middle, direction), direction)


# where a line from the middle of the area hits its edge
func edge_point(area: Rect2, middle: Vector2, direction: Vector2) -> Vector2:
	var half := area.size / 2.0
	var scale_x := INF if is_zero_approx(direction.x) else half.x / absf(direction.x)
	var scale_y := INF if is_zero_approx(direction.y) else half.y / absf(direction.y)
	return middle + direction * minf(scale_x, scale_y)


# a gold triangle with a dark outline so it shows up on grass, water and lava
func draw_arrow(tip: Vector2, direction: Vector2) -> void:
	var side := direction.orthogonal()
	# a bit bigger and steadier than it was, it was easy to miss at the top
	var back := tip - direction * 13.0
	var points := PackedVector2Array([tip, back + side * 7.0, back - side * 7.0])
	var pulse := 0.9 + sin(clock * 5.0) * 0.1
	draw_colored_polygon(points, Color(1.0, 0.82, 0.3, pulse))
	points.append(tip)
	draw_polyline(points, Color(0.2, 0.12, 0.05, pulse), 1.5)
