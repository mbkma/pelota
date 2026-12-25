## How a player waits for the opponent's serve, e.g. swaying in a wide stance or upright.
## Where it waits is the player's own (see PlayerData).
class_name ReturnStyle
extends Resource

## Loop the player waits in: one of the inputs of WaitSelect in the player's AnimationTree
@export var waiting_animation: StringName = &"return_sway"
## Steps in this far (m) as the opponent swings at the serve
@export_range(0.0, 1.5, 0.05, "suffix:m") var step_in: float = 0.4
