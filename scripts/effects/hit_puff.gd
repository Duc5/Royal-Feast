extends CPUParticles2D
# the little dust puff where the spatula connects. pointed back along the
# swing so the dust flies off the thing you hit, then cleans itself up

## aim is the swing direction, the puff mostly carries on that way
func burst(aim: Vector2) -> void:
	direction = aim
	spread = 70.0
	emitting = true
	finished.connect(queue_free)
