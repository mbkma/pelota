## How good the CPU is against a human player, whatever player it plays: the stats of the players
## stay as they are, so that they still feel different from each other. One resource per level (see
## GameplaySettings).
class_name AiDifficulty
extends Resource

## Seconds the CPU reacts later (or earlier) to the opponent's shot
@export_range(-0.2, 0.5, 0.01, "suffix:s") var reaction_delay: float = 0.0
## Factor of how far its shots land off their targets
@export_range(0.3, 3.0, 0.05) var error_factor: float = 1.0
## Factor of how often it attacks, above all a short ball or an opponent out of position
@export_range(0.0, 2.0, 0.05) var attack_factor: float = 1.0
## Factor of the pace of its serves and groundstrokes
@export_range(0.5, 1.2, 0.01) var pace_factor: float = 1.0
## How much it uses what it learned about the opponent and plays the score (see OpponentMemory)
@export_range(0.0, 1.0, 0.05) var adaptation: float = 0.7
