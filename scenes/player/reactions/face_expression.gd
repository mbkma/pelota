## A look on a player's face: how far the mouth opens, the eyes close, and the parts of the face
## move (see FaceModifier).
class_name FaceExpression
extends Resource

## How far the jaw opens
@export_range(0.0, 45.0, 0.5, "radians_as_degrees") var jaw: float = 0.0
## How far the eyes are closed (0 to 1); negative opens them wide
@export_range(-0.5, 1.0, 0.05) var eyes_closed: float = 0.0
## How far (mm) the bones of the left half of the face and of its middle move from their rest: x
## outward, y up, z to the front. The right half mirrors the left one.
@export var moves: Dictionary[StringName, Vector3] = {}
