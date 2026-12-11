class_name ForestTerrain
extends Node2D
## Builds the Dark Forest from the level file: moon-tile floor, moss grooves,
## forest edge, great trees and the collision walls the chef bumps into.
## Scars (withered spots) are drawn by the child ScarLayer so they can be
## added during play without redrawing the whole map.

const TILE_PALE := preload("res://assets/level4/tile_pale.png")
const TILE_DARK := preload("res://assets/level4/tile_dark.png")
const BUSHES := preload("res://assets/level4/bushes.png")
const TREE := preload("res://assets/level4/tree.png")
const SCAR := preload("res://assets/level4/scar.png")
## Map characters the chef cannot walk through. "B" (briar) has its own body.
const SOLID_CHARS := "#TLWp"

var board: MoonBoard
var tree_sprites: Array[Sprite2D] = []
var grooves: Node2D
var scar_layer: Node2D
var scars: Array[Vector2i] = []


func build(moon_board: MoonBoard) -> void:
	board = moon_board
	z_index = -2
	build_walls()
	build_trees()
	grooves = Node2D.new()
	grooves.name = "Grooves"
	grooves.z_index = 1
	grooves.draw.connect(draw_grooves)
	add_child(grooves)
	scar_layer = Node2D.new()
	scar_layer.name = "ScarLayer"
	scar_layer.z_index = 9  # above the forest edge and the tree canopies
	scar_layer.draw.connect(draw_scars)
	add_child(scar_layer)
	queue_redraw()


## One StaticBody2D, with one rectangle per horizontal run of solid cells.
func build_walls() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var size := float(board.cell_size)
	for y in range(board.dimensions.y):
		var x := 0
		while x < board.dimensions.x:
			if not SOLID_CHARS.contains(board.char_at(Vector2i(x, y))):
				x += 1
				continue
			var start := x
			while x < board.dimensions.x and SOLID_CHARS.contains(board.char_at(Vector2i(x, y))):
				x += 1
			var shape := RectangleShape2D.new()
			shape.size = Vector2((x - start) * size, size)
			var collision := CollisionShape2D.new()
			collision.shape = shape
			collision.position = to_local(board.to_global(Vector2((start + x) * 0.5 * size, (y + 0.5) * size)))
			body.add_child(collision)


## Each great tree stands on a 2x2 trunk footprint; its canopy rises above it.
func build_trees() -> void:
	var size := float(board.cell_size)
	for cell: Vector2i in board.trees:
		var sprite := Sprite2D.new()
		sprite.texture = TREE
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# 80 x 80 art centred on the 64 x 64 footprint; the trunk base sits on its bottom edge.
		sprite.position = to_local(board.to_global(Vector2(cell.x * size - 8, (cell.y + 2) * size - 80)))
		sprite.z_index = 8  # in front of the chef (z 5), so the chef can walk behind
		add_child(sprite)
		tree_sprites.append(sprite)


## Fades a canopy when the chef is underneath it, so nobody gets lost.
func fade_canopies(chef_position: Vector2) -> void:
	for sprite in tree_sprites:
		var rect := Rect2(sprite.global_position, Vector2(80, 80))
		var target := 0.45 if rect.has_point(chef_position) else 1.0
		sprite.modulate.a = move_toward(sprite.modulate.a, target, 0.08)


func cell_rect(cell: Vector2i) -> Rect2:
	var size := float(board.cell_size)
	return Rect2(to_local(board.to_global(Vector2(cell) * size)), Vector2(size, size))


# the forest and the path are both painted in the ForestArt tile layers in
# dark_forest.tscn now. the big checker tiles made the map look chunky, and the
# stones show their own face plus the beam preview shows where light goes, so
# the floor doesn't need to carry the facets any more. nothing to draw here
func _draw() -> void:
	pass


func draw_bush(cell: Vector2i, withered: bool) -> void:
	var variant := (cell.x * 7 + cell.y * 13) % 4
	var source := Rect2(variant * 32, 32 if withered else 0, 32, 32)
	draw_texture_rect_region(BUSHES, cell_rect(cell), source)


## Moss grooves: teal channels joining the cells each stone can roll along.
func draw_grooves() -> void:
	for id: String in board.stone_data:
		var groove: Array = board.stone_data[id]["groove"]
		var centres: Array[Vector2] = []
		for cell: Vector2i in groove:
			centres.append(grooves.to_local(board.cell_to_world(cell)))
		for i in range(centres.size() - 1):
			grooves.draw_line(centres[i], centres[i + 1], Color("173a63"), 10.0)
			grooves.draw_line(centres[i], centres[i + 1], Color("2f7fbf"), 2.0)
		for centre in centres:
			grooves.draw_circle(centre, 7.0, Color("173a63"))
			grooves.draw_circle(centre, 2.5, Color("2f7fbf"))


## Withered spots stay for good: a grey bush on the forest edge, a grey patch
## on a tree. The sapling has its own sprite that swaps when it is scarred.
func set_scars(cells: Array[Vector2i]) -> void:
	scars = cells
	scar_layer.queue_redraw()


func draw_scars() -> void:
	for cell in scars:
		var ch := board.char_at(cell)
		var rect := cell_rect(cell)
		rect.position = scar_layer.to_local(to_global(rect.position))
		# a grey bush square would sit on top of the painted trees, so the
		# forest edge gets the same withered patch as everything else
		if ch != "p":
			scar_layer.draw_texture(SCAR, rect.position)
