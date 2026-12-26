class_name SoundManager
extends Node

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0

const SFX_FILES := {
	"card_place": "res://assets/audio/card_place.wav",
	"card_slide": "res://assets/audio/card_slide.wav",
	"card_flip": "res://assets/audio/card_flip.wav",
	"card_shuffle": "res://assets/audio/card_shuffle.wav",
	"special_reset_2": "res://assets/audio/special_reset_2.wav",
	"special_burn_10": "res://assets/audio/special_burn_10.wav",
	"pickup_pile": "res://assets/audio/pickup_pile.wav",
	"ui_click": "res://assets/audio/ui_click.wav",
	"victory_fanfare": "res://assets/audio/victory_fanfare.wav",
	"defeat_chord": "res://assets/audio/defeat_chord.wav",
	"intro_keytick": "res://assets/audio/intro_keytick.wav",
	"intro_reveal": "res://assets/audio/intro_reveal.wav",
}


func _ready() -> void:
	for key in SFX_FILES:
		var path: String = SFX_FILES[key]
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	# Pool of 12 concurrent AudioStreamPlayers so rapid card deals never clip
	for i in range(12):
		var asp := AudioStreamPlayer.new()
		asp.bus = "Master"
		add_child(asp)
		_players.append(asp)


func play_sfx(key: String, volume_db: float = -4.0, pitch_jitter: float = 0.06) -> void:
	if muted or not _streams.has(key):
		return
	var asp: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	asp.stream = _streams[key]
	asp.volume_db = volume_db
	asp.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	asp.play()


func set_muted(value: bool) -> void:
	muted = value
