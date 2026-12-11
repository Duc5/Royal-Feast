class_name LavaSpring
extends AnimatedSprite2D
# the spout in the west wall the lava pours out of. playtest: once the gate
# was plugged the spring kept pouring like nothing happened, so now it slows
# to a drip, the mouth crusts over and it lets off steam for a bit. the light
# it throws fades with it. volcano.gd calls set_cold from sync_lava

@onready var glow: PointLight2D = $Glow
@onready var steam: CPUParticles2D = $Steam
var cold: bool = false
var fade: Tween


## instant is for loading a save, no point playing the cooling on the way in
func set_cold(value: bool, instant: bool = false) -> void:
	if value == cold:
		return
	cold = value
	if fade:
		fade.kill()
	if cold:
		play(&"cold" if instant else &"cool")
		steam.emitting = not instant
		fade = create_tween()
		fade.tween_property(glow, "energy", 0.0, 0.0 if instant else 1.6)
	else:
		play(&"flow")
		steam.emitting = false
		fade = create_tween()
		fade.tween_property(glow, "energy", 0.5, 0.0 if instant else 0.5)


func _ready() -> void:
	# cool runs once and lands on the cold frame
	animation_finished.connect(func() -> void:
		if animation == &"cool":
			play(&"cold"))
