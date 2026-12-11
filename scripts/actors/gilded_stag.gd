extends FeastInteractable
## The Gilded Stag. Appears when the moonwell is lit, walks one lap of the
## well along its Path2D, leaving golden hoofprints, then stands still.
## Talking to it (E) or hitting it with the spatula opens the choice.

signal settled
signal choice_requested

const HOOFPRINT := preload("res://assets/level4/hoofprint.png")
const LAP_SECONDS := 3.6

var follow: PathFollow2D
var walking: bool = false
var standing: bool = false
var print_clock: float = 0.0
var last_x: float = 0.0

@onready var body_sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	super._ready()
	kind = "stag"
	follow = get_parent() as PathFollow2D
	visible = false


func eligible() -> bool:
	return visible and standing


func prompt() -> String:
	return "E  Approach · The Gilded Stag"


## Starts the lap around the well.
func appear() -> void:
	visible = true
	standing = false
	walking = true
	if follow:
		follow.progress_ratio = 0.0
		last_x = follow.global_position.x
	body_sprite.play(&"walk")


## Already circled on an earlier visit: just stand by the well.
func appear_standing() -> void:
	visible = true
	walking = false
	standing = true
	if follow:
		follow.progress_ratio = 0.0
	body_sprite.play(&"idle")


func leave() -> void:
	standing = false
	walking = false
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 1.2)
	tween.tween_callback(hide)
	tween.tween_callback(func(): modulate.a = 1.0)


func _process(delta: float) -> void:
	if not walking or follow == null:
		return
	follow.progress_ratio = minf(1.0, follow.progress_ratio + delta / LAP_SECONDS)
	# Face the way it is walking.
	var x := follow.global_position.x
	if absf(x - last_x) > 0.01:
		body_sprite.flip_h = x < last_x
	last_x = x
	print_clock -= delta
	if print_clock <= 0.0:
		print_clock = 0.16
		drop_hoofprint()
	if follow.progress_ratio >= 1.0:
		walking = false
		standing = true
		body_sprite.play(&"idle")
		settled.emit()


func drop_hoofprint() -> void:
	var hoof := Sprite2D.new()
	hoof.texture = HOOFPRINT
	hoof.z_index = 1
	hoof.global_position = global_position + Vector2(0, 2)
	get_tree().get_first_node_in_group("dark_forest").add_child(hoof)
	hoof.global_position = global_position + Vector2(0, 2)
	var tween := hoof.create_tween()
	tween.tween_interval(2.0)
	tween.tween_property(hoof, "modulate:a", 0.0, 1.5)
	tween.tween_callback(hoof.queue_free)


func interact(_actor: Node2D) -> void:
	choice_requested.emit()


## The same spatula hit as every flip also brings up the choice.
func receive_hit(_aim: Vector2, reflected: bool) -> void:
	if reflected or not eligible() or State.controls_locked:
		return
	choice_requested.emit()


func _draw() -> void:
	if selected:
		draw_arc(Vector2(0, -6), 14, 0, TAU, 20, Color(1, 0.95, 0.66, 0.8), 1)
