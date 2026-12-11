class_name SlabLever
extends SlabPlate
# a lever the slab knocks over. playtesters didn't read a plate on the floor
# as "put the slab here", a lever with its handle sticking up in front of the
# slab spot does. it works exactly like SlabPlate underneath (watches one
# board cell, emits pressed_changed), this only swaps how it looks


@onready var handle: AnimatedSprite2D = $Handle


func show_pressed(is_pressed: bool) -> void:

	# the handle tips over when the slab lands, and stands back up when it leaves
	if is_pressed:
		handle.play(&"push")
	else:
		handle.play_backwards(&"push")
