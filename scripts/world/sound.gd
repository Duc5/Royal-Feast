extends Node
var music: AudioStreamPlayer

#Initialise audio player object
func _ready() -> void:
	music = AudioStreamPlayer.new()
	music.volume_db = -18
	add_child(music)
	music.finished.connect(music.play)

#Change soundtrack depending on region player is in
func region(id: String) -> void:
	if DisplayServer.get_name() == "headless": return
	var track := "village" if id == "tutorial_farm" else id
	# every level gets its own track now (the old kitchen and mountain tunes
	# went to level 3 and level 4 when those regions were cut). the pack ran
	# out before the volcano, so its one is made by tools/make_volcano_music.py
	if id == "level_3_terrain":
		track = "river"
	if id == "volcano":
		music.stream = load("res://assets/custom/volcano.wav")
	else:
		music.stream = load("res://assets/game/" + track + ".ogg")
	music.play()

#Play small sounds like footsteps, fireball shot, etc.
func effect(id: String) -> void:
	if DisplayServer.get_name() == "headless": return
	var audio := AudioStreamPlayer.new()
	# footstep, the solve chime and the spatula hit are ours, the rest are from the ninja adventure pack
	audio.stream = load("res://assets/custom/"+id+".wav" if id in ["footstep","solve","hit"] else "res://assets/game/"+id+".wav")
	audio.volume_db = -24 if id in ["footstep","fireball"] else -16
	
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

func stop_all() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null

func _exit_tree() -> void:
	stop_all()
