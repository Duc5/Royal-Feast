extends StaticBody2D
## Receives the existing spatula hit and displays approved flips.
## Must be a direct child of a FlipBoard.


@export_range(0.1, 0.6, 0.01) var flip_duration: float = 0.24

var board: FlipBoard
var moving: bool = false
var elapsed: float = 0.0
var is_platform: bool = false

# World positions used to reserve the route and place the body at landing.
var flip_start: Vector2
var flip_end: Vector2

# Remember the normal collision size so it can be restored.
var resting_body_size: Vector2

@onready var collision: CollisionShape2D = $Collision
@onready var visual: Node2D = $Visual
@onready var sprite: AnimatedSprite2D = $Visual/AnimatedSprite2D


func _ready() -> void:
	board = get_parent() as FlipBoard

	if board == null:
		push_error("FlipSlab must be a direct child of FlipBoard.")
		return

	# Each slab needs its own shape resource. Otherwise resizing
	# one slab's collision could resize another slab's collision.
	collision.shape = collision.shape.duplicate()

	var rectangle := collision.shape as RectangleShape2D
	resting_body_size = rectangle.size

	if not board.register_slab(self):
		board = null


func receive_hit(
	aim: Vector2,
	reflected: bool
) -> void:
	# Match the interface already used by the player's attack.
	# Reflected projectiles should not activate this mechanic.
	if reflected or moving or board == null:
		return

	if State.controls_locked:
		return

	var chef := get_tree().get_first_node_in_group(
		"player"
	) as ChefPlayer

	if chef == null:
		return

	# For this first version the chef must be on the ground.
	if chef.height > 0 or chef.dodge_time > 0:
		return

	if aim.is_zero_approx():
		return

	var direction := cardinal_direction(aim)
	var towards_slab := global_position - chef.global_position

	# The attack hitbox already provides the main range check.
	# This extra check makes the receiver's own rules explicit.
	if towards_slab.length() > 50.0:
#		Too far
		return

	# Example: an eastward flip requires the chef to be west
	# of the slab. Aiming east from its north side is rejected.
	if not board.valid_standing_position(chef.global_position, self, direction):
		# playtesters kept swinging from the side and thinking the slab was
		# stuck, so say what's wrong instead of doing nothing. the swing hits
		# every slab nearby, so only the one you're actually aiming at says it
		if cardinal_direction(towards_slab) == direction:
			refuse("Stand right behind it to push it that way.")
		return
		
#	Check if flip is illegal (obstructed, out of board,etc.)
	if not board.request_flip(	self,direction,resting_body_size):
		refuse("It won't budge that way, something's in the way.")
		return

	start_flip(direction)


# a little wiggle and a hint when a hit doesn't move the slab. the hint only
# shows every couple of seconds so mashing the spatula doesn't spam it
static var last_hint_time := -10.0

func refuse(hint: String) -> void:
	var wiggle := create_tween()
	wiggle.tween_property(visual, "position:x", 2.0, 0.04)
	wiggle.tween_property(visual, "position:x", -2.0, 0.08)
	wiggle.tween_property(visual, "position:x", 0.0, 0.04)
	var now := Time.get_ticks_msec() / 1000.0
	if now - last_hint_time > 2.0:
		last_hint_time = now
		State.notified.emit(hint)


func cardinal_direction(vector: Vector2) -> Vector2i:
	# Whichever axis is stronger determines the direction.
	# Exact diagonal ties consistently choose the horizontal axis.
	if absf(vector.x) >= absf(vector.y):
		return Vector2i.RIGHT if vector.x >= 0 else Vector2i.LEFT

	return Vector2i.DOWN if vector.y >= 0 else Vector2i.UP


func start_flip(direction: Vector2i) -> void:
	moving = true
	elapsed = 0.0

	# Frames already contain the tipping motion and one-cell travel.
	# Select the direction without starting a second animation timer.
	sprite.animation = animation_for_direction(direction)
	sprite.frame = 0

#	Start and end global position
	flip_start = global_position
	flip_end = board.cell_to_world(board.pending_destination)

	var movement := flip_end - flip_start

	# Temporarily cover both the starting and landing footprint.
	# This reserves the movement strip physically, preventing the
	# chef from entering it while the visible slab is in the air.
	var rectangle := collision.shape as RectangleShape2D
	rectangle.size = resting_body_size + movement.abs()
	collision.position = movement * 0.5
	# Even a traversable platform reserves its whole swept area while tipping.
	collision.set_deferred("disabled", false)

#return the corresponding flip direction asset depending on the animation
func animation_for_direction(direction: Vector2i) -> StringName:
	match direction:
		Vector2i.RIGHT:
			return &"flip_right"
		Vector2i.LEFT:
			return &"flip_left"
		Vector2i.UP:
			return &"flip_up"
		Vector2i.DOWN:
			return &"flip_down"
	return &"idle"


func _physics_process(delta: float) -> void:
	if not moving:
		return

	# Pause the animation when dialogue or a menu locks controls,
	# matching the existing world's behaviour.
	if State.controls_locked:
		return

	
	elapsed = minf(elapsed + delta, flip_duration)
	var progress := elapsed / flip_duration


	var frame_count := sprite.sprite_frames.get_frame_count(sprite.animation)
#	choose displaying frame depending on progress of flip
	sprite.frame = mini(int(progress * frame_count), frame_count - 1)

	if progress >= 1.0:
		finish_flip()


func finish_flip() -> void:
	# Snap to the exact grid centre. Never accumulate animation
	# positions, which could introduce drift after many flips.
	global_position = flip_end

	# Return collision and artwork to their resting configuration.
	var rectangle := collision.shape as RectangleShape2D
	rectangle.size = resting_body_size
	collision.position = Vector2.ZERO

	visual.position = Vector2.ZERO
	# The last flip frame shows the slab at the destination relative
	# to its old root. After moving the root, use the centred idle pose.
	sprite.animation = &"idle"
	sprite.frame = 0
	moving = false
	board.finish_flip(self)
	collision.set_deferred("disabled", is_platform)


func set_platform_mode(enabled: bool) -> void:
	is_platform = enabled
	if not moving: #only disable collision if not flipping
		collision.set_deferred("disabled", enabled) #disable collision


func reset_motion(world_position: Vector2) -> void:
	moving = false
	elapsed = 0.0
	is_platform = false
	global_position = world_position
	flip_start = world_position
	flip_end = world_position
	var rectangle := collision.shape as RectangleShape2D
	rectangle.size = resting_body_size
	collision.position = Vector2.ZERO
	collision.set_deferred("disabled", false)
	visual.position = Vector2.ZERO
	sprite.animation = &"idle"
	sprite.frame = 0
