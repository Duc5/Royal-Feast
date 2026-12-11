class_name LightBeam
extends Node2D
## Draws one lantern's beam and lights the forest along it.
## Re-traces whenever the MoonBoard changes (a landing, an undo or a reset)
## and reports the result, so the level can open gates and record scars.

signal traced(result: Dictionary)

@export var lantern_id: String = "glade"
@export var colour: Color = Color("ff4fd8")
## Turns the gentle flicker off (accessibility: reduced flashing).
@export var reduced_flash: bool = false

var board: MoonBoard
var result: Dictionary = {}
var shining: bool = true
var clock: float = 0.0
var glow: Line2D
var core: Line2D
var lights: Array[PointLight2D] = []

static var light_texture: Texture2D


## A soft round texture shared by every light in the level.
static func soft_light() -> Texture2D:
	if light_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 128
		texture.height = 128
		light_texture = texture
	return light_texture


func _ready() -> void:
	glow = Line2D.new()
	glow.width = 5.0
	glow.default_color = Color(colour, 0.55)
	glow.joint_mode = Line2D.LINE_JOINT_SHARP
	add_child(glow)
	core = Line2D.new()
	core.width = 1.0
	core.default_color = Color("ffe3fb")
	add_child(core)


func setup(moon_board: MoonBoard) -> void:
	board = moon_board
	board.changed.connect(refresh)
	refresh()


## Switches the lantern off or on (the Keepers' lanterns go dark after the kill).
func set_shining(value: bool) -> void:
	shining = value
	refresh()


func refresh() -> void:
	if board == null:
		return
	result = board.trace(lantern_id)
	visible = shining
	if shining:
		draw_beam()
	traced.emit(result)


func draw_beam() -> void:
	var corners: Array = result["corners"]
	var points := PackedVector2Array()
	var size := float(board.cell_size)
	# Start just below the lantern sprite, in the lantern's own cell.
	var start := local_centre(corners[0]) + Vector2(MoonBoard.DIRECTIONS[board.lanterns[lantern_id]["dir"]]) * 6.0
	points.append(start)
	for i in range(1, corners.size() - 1):
		points.append(local_centre(corners[i]))
	var stop: Vector2i = corners[corners.size() - 1]
	var last := Vector2(MoonBoard.DIRECTIONS[result["last_dir"]])
	if result["lit"]:
		# Into the heart of the target.
		points.append(local_centre(stop) - last * 4.0)
	else:
		# Up to the edge of whatever stopped it.
		points.append(local_centre(stop) - last * size * 0.4)
	glow.points = points
	core.points = points
	place_lights(points)


func local_centre(cell: Vector2i) -> Vector2:
	return to_local(board.cell_to_world(cell))


## Spreads small lights along the beam so it lights the tiles it crosses.
func place_lights(points: PackedVector2Array) -> void:
	var spots: Array[Vector2] = []
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var steps := maxi(1, int(a.distance_to(b) / 40.0))
		for s in range(steps + 1):
			spots.append(a.lerp(b, float(s) / steps))
	while lights.size() < spots.size():
		var light := PointLight2D.new()
		light.texture = soft_light()
		light.texture_scale = 0.55
		light.energy = 0.55
		light.color = colour
		add_child(light)
		lights.append(light)
	for i in range(lights.size()):
		lights[i].visible = i < spots.size()
		if i < spots.size():
			lights[i].position = spots[i]


func _process(delta: float) -> void:
	if not visible:
		return
	clock += delta
	# the settings menu turns it off everywhere, F in the forest only does this beam
	var flicker := 0.0 if reduced_flash or State.settings["reduced_flash"] else sin(clock * 9.0) * 0.12 + sin(clock * 23.0) * 0.05
	glow.default_color = Color(colour, 0.55 + flicker)
