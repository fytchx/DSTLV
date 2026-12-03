extends Node2D
## Scene wiring: gives the HUD its player, the hero its strip and the scene its
## combat cue bus.

@onready var player: GreyboxPlayer = $Player
@onready var hud: BattleHUD = $HUD/Root

var cues: CueBus
var strip: CharacterStrip


func _ready() -> void:
	hud.bind(player)
	cues = CueBus.new()
	cues.name = "Cues"
	add_child(cues)
	strip = CharacterStrip.new()
	strip.name = "Strip"
	player.add_child(strip)
	strip.bind(player.combat, cues)
	player.combat.cast_completed.connect(_on_cast_completed)
	player.combat.cast_interrupted.connect(_on_cast_interrupted)
	Tuning.bind(player, $Spawner as EnemySpawner)


func _on_cast_completed(_ability_name: String) -> void:
	cues.play_cue("cast_complete")


func _on_cast_interrupted(_ability_name: String) -> void:
	cues.play_cue("cast_interrupted")
