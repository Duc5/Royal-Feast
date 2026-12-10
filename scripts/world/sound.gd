extends Node
var music: AudioStreamPlayer
var muted: bool = false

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
	if id == "level_3_terrain":
		track = "forest"
	music.stream = load("res://assets/game/" + track + ".ogg")
	music.play()

#Play small sounds like footsteps, fireball shot, etc.
func effect(id: String) -> void:
	if DisplayServer.get_name() == "headless": return
	var audio := AudioStreamPlayer.new()
	audio.stream = load("res://assets/custom/footstep.wav" if id == "footstep" else "res://assets/game/"+id+".wav")
	audio.volume_db = -24 if id in ["footstep","fireball"] else -16
	
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

#Muting function
func toggle() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)

func stop_all() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null

func _exit_tree() -> void:
	stop_all()
