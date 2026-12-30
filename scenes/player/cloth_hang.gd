## How a loose piece of the player's clothes hangs (see ClothBones and SpringBoneSimulator3D).
class_name ClothHang
extends Resource

## How strongly the cloth goes back to the shape it is sewn in, and how strongly it falls down
@export_range(0.0, 10.0, 0.05) var stiffness: float = 1.5
@export_range(0.0, 10.0, 0.05) var gravity: float = 0.8
## Share of its swing the cloth loses each frame
@export_range(0.0, 1.0, 0.01) var drag: float = 0.45
## Distance (m) the cloth keeps from the shapes of the body
@export_range(0.0, 0.05, 0.001) var joint_radius: float = 0.01
