extends Node

var music := AudioStreamPlayer.new()
var cues := AudioStreamPlayer.new()
var streams := {}
var effects_volume := 0.75

func _ready() -> void:
	add_child(music)
	add_child(cues)
	var loop: AudioStreamWAV = preload("res://assets/audio/music.wav").duplicate()
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	music.stream = loop
	for name in ["select", "place", "dice", "attack", "occupy", "trade", "advance", "victory", "defeat", "move"]:
		streams[name] = load("res://assets/audio/%s.wav" % name)
	if DisplayServer.get_name() != "headless":
		music.play()

func settings(music_level: float, effects_level: float) -> void:
	music.volume_db = linear_to_db(maxf(0.0001, music_level))
	effects_volume = effects_level

func cue(name: String) -> void:
	if not streams.has(name) or effects_volume <= 0:
		return
	cues.stream = streams[name]
	cues.volume_db = linear_to_db(effects_volume * 0.48)
	cues.play()


func _exit_tree() -> void:
	music.stop()
	cues.stop()
