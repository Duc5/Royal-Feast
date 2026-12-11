class_name ChefPlayer
extends CharacterBody2D
# the chef. handles walking, dodging, jumping, the spatula
# and pressing E on things. picking the interact target lives in its own
# component. the updraft hopping and stone throwing from the first
# prototype's mountain level were taken out when that level was cut, and so
# were the ash imps and their fireballs from the old forge
signal fell
@export var speed: float = 92.0
@export var dodge_speed: float = 240.0
var aim: Vector2 = Vector2.RIGHT
var facing: Vector2 = Vector2.DOWN
# fake z axis. the game is top down, so "height" is just how far up we
# draw the chef, it doesn't move the collision at all
var height: float = 0.0
var vertical_speed: float = 0.0
var attack_time: float = 0.0
var attack_cooldown: float = 0.0
var dodge_time: float = 0.0
var dodge_direction: Vector2 = Vector2.DOWN
var anim_clock: float = 0.0
var footstep_clock: float = 0.0
var checkpoint: Vector2 = Vector2.ZERO
var hit_ids: Array[int] = []
@onready var interaction: InteractionComponent = $Interaction
@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hitbox: Area2D = $AttackHitbox

func _ready() -> void:
	add_to_group("player")
	checkpoint = global_position
	# every region is 960x768, so the camera stops at the edge of the map
	$Camera2D.limit_right = 960
	$Camera2D.limit_bottom = 768

func _physics_process(delta: float) -> void:
	# swallows input for a few frames after closing dialogue, otherwise the
	# E press that closed it would instantly start talking to them again
	if State.input_grace_frames > 0:
		State.input_grace_frames -= 1
		velocity = Vector2.ZERO
		return
	if State.controls_locked:
		velocity = Vector2.ZERO
		return
	anim_clock += delta
	# aim follows the mouse, falls back to facing if the cursor is right on top of the chef.
	# on a controller it's the right stick, or the way you're walking if it's let go
	if State.using_pad:
		var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		aim = stick.normalized() if stick.length() > 0.3 else facing
	else:
		aim = (get_global_mouse_position()-global_position).normalized()
	if aim.length() < 0.1:
		aim = facing
	attack_time = maxf(0,attack_time-delta)
	attack_cooldown = maxf(0,attack_cooldown-delta)
	dodge_time = maxf(0,dodge_time-delta)
	var movement: Vector2 = Input.get_vector("left","right","up","down")
	if movement.length() > 0:
		facing = movement.normalized()
		
	# dodge goes the way you're walking, or the way you're facing if standing still
	if Input.is_action_just_pressed("dodge") and dodge_time <= 0:
		dodge_time = 0.22
		dodge_direction = facing if movement == Vector2.ZERO else movement

	# a small hop, only from the ground
	if Input.is_action_just_pressed("jump") and height <= 0:
		Sound.effect("jump")
		vertical_speed = 115.0
		height = maxf(height,1)

	if height > 0:
		vertical_speed -= delta*300
		height = maxf(0,height+vertical_speed*delta)
	# camera rises a bit with the chef so jumps don't leave them off the top of the screen
	$Camera2D.position.y = -height*0.5
	
	velocity = dodge_direction*dodge_speed if dodge_time > 0 else movement*speed
	move_and_slide()
	footstep_clock -= delta
	if velocity.length() > 10 and height <= 0 and footstep_clock <= 0:
		Sound.effect("footstep")
		footstep_clock = 0.31
		
	# keeps the chef inside the region, the 56 at the top leaves room for the hud
	global_position = global_position.clamp(Vector2(24,56),Vector2(936,736))
	interaction.scan(self, facing)
	if Input.is_action_just_pressed("interact"):
		interaction.activate(self)
	if Input.is_action_just_pressed("attack"):
		attack()
	
	# moves the spatula hitbox out in front of wherever we're aiming	
	hitbox.position = aim*19.0 + Vector2(0,-5)
	if attack_time > 0:
		# hit_ids stops one swing hitting the same enemy every frame it overlaps
		for area: Area2D in hitbox.get_overlapping_areas():
			var receiver: Node = area.get_parent()
			if receiver.has_method("receive_hit") and receiver.get_instance_id() not in hit_ids:
				hit_ids.append(receiver.get_instance_id())
				receiver.receive_hit(aim,false)
				impact(area.global_position)

	# Update the chef's position for saving
	State.chef_position = global_position
	animate()

## the feel of a hit landing: a thunk, a dust puff where it landed and a tiny
## freeze. the freeze is a few hundredths of a second of slow motion, which is
## what makes the hit read as solid. it goes off with screen shake, same idea
func impact(where: Vector2) -> void:
	Sound.effect("hit")
	var puff: CPUParticles2D = preload("res://scenes/effects/hit_puff.tscn").instantiate()
	puff.global_position = where
	get_parent().add_child(puff)
	puff.burst(aim)
	if State.settings["shake"] and Engine.time_scale == 1.0:
		Engine.time_scale = 0.05
		# the timer ignores time scale, otherwise it'd take 20 times as long. it
		# calls Engine directly so it still resets if the chef's freed (level change)
		get_tree().create_timer(0.06, true, false, true).timeout.connect(Engine.set.bind("time_scale", 1.0))

## swings the spatula. can't attack mid dodge, and the cooldown stops
## you spamming click to hit the same thing over and over
func attack() -> void:
	if attack_cooldown > 0 or dodge_time > 0:
		return
	attack_cooldown = 0.4
	attack_time = 0.18
	hit_ids.clear()
	Sound.effect("whack")

func animate() -> void:
	# later checks win, so attacking overrides rolling, rolling overrides jumping etc
	var id: String = "idle"
	if velocity.length() > 1: id = "walk"
	if height > 0: id = "jump"
	if dodge_time > 0: id = "roll"
	if attack_time > 0: id = "attack"
	var direction: String = "down"
	if absf(facing.x) > absf(facing.y): direction = "left" if facing.x < 0 else "right"
	elif facing.y < 0: direction = "up"
	sprite.animation = id+"_"+direction
	var count: int = sprite.sprite_frames.get_frame_count(sprite.animation)
	var frame: int = int(anim_clock*sprite.sprite_frames.get_animation_speed(sprite.animation)) % count
	if id == "attack": frame = mini(count-1,int((1.0-attack_time/0.18)*count))
	elif id == "roll": frame = mini(count-1,int((1.0-dodge_time/0.22)*count))
	elif id == "jump": frame = 1 if absf(vertical_speed) < 30 else (0 if vertical_speed > 0 else 2)
	sprite.frame = maxi(0,frame)
	sprite.position.y = -16-height
	$Costume.visible = true


## sends the chef back to the checkpoint (the volcano uses this after the eruption).
## resets the jump so we don't respawn mid air
func respawn() -> void:
	global_position = checkpoint
	height = 0
	vertical_speed = 0
	$Camera2D.position = Vector2.ZERO
	State.chef_position = global_position
	fell.emit()
	State.notified.emit("Back at the last checkpoint. Your map and ingredients are safe.")
