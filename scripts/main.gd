extends Node2D
## Scene wiring: gives the HUD its player, and keeps the arena quiet.

@onready var player: GreyboxPlayer = $Player
@onready var hud: BattleHUD = $HUD/Root


func _ready() -> void:
	hud.bind(player)
