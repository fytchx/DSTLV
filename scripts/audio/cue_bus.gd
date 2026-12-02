class_name CueBus
extends Node
## One audio bus for combat cues, with a silent placeholder per cue.
##
## T22 ships the hooks only: every player is created on the "Combat" bus ready
## for a stream, and a missing stream is a no-op instead of an error. T23 drops
## the CC0 sounds into the same names, so wiring stays untouched.

const BUS_NAME: String = "Combat"
const CUES: Array[String] = [
	"cast_start",
	"cast_complete",
	"cast_interrupted",
	"ability_ready",
	"resource_full",
]

var _players: Dictionary = {}


class CuePlayer extends AudioStreamPlayer:
	## Silent placeholder: has a name, a bus and no stream until T23.
	pass


func _ready() -> void:
	_ensure_bus()
	for cue: String in CUES:
		var player := CuePlayer.new()
		player.name = cue.capitalize().replace(" ", "")
		player.bus = BUS_NAME
		add_child(player)
		_players[cue] = player


func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS_NAME) >= 0:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS_NAME)


func has_cue(cue: String) -> bool:
	return _players.has(cue)


## True when a sound actually played; false for an unknown or still-silent cue.
func play_cue(cue: String) -> bool:
	var player: AudioStreamPlayer = _players.get(cue)
	if player == null or player.stream == null:
		return false
	player.play()
	return true


func player_for(cue: String) -> AudioStreamPlayer:
	return _players.get(cue)


func silent_cue_count() -> int:
	var silent: int = 0
	for player: AudioStreamPlayer in _players.values():
		if player.stream == null:
			silent += 1
	return silent
