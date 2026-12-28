extends Node
## Sound effects. Replace any .wav in res://sfx (same name) to change a sound.
var on := true
var _players: Array[AudioStreamPlayer] = []
var _lib := {}
var _next := 0

func _ready() -> void:
	for n in ["select", "swap", "bad", "land", "win", "lose", "shuffle", "make", "zap", "boom", "nova",
			"match1", "match2", "match3", "match4", "match5", "match6", "match7", "match8"]:
		_lib[n] = load("res://sfx/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

## A tile speaking up, in packs that have voices.
func speak(kind: int) -> void:
	var look := Packs.look()
	play_file(look.voice_path % [look.voices[kind], randi_range(1, look.voice_takes)], randf_range(.93, 1.08))

func play_file(path: String, pitch := 1.0) -> void:
	if path not in _lib:
		_lib[path] = load(path)
	play(path, pitch)

func play(n: String, pitch := 1.0, volume := 0.0) -> void:
	if not on:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _lib[n]
	p.pitch_scale = pitch
	p.volume_db = volume
	p.play()
