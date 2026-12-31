## A logo or lettering on a garment (see KitDesign.logos): a picture whose alpha is its shape, laid
## onto the garment of the body in its rest pose.
class_name KitLogo
extends Resource

## Where on the kit the logo is
enum Place {
	CHEST_LEFT,
	CHEST_RIGHT,
	CHEST_CENTER,
	NECK_BACK,
	SLEEVE_LEFT,
	SLEEVE_RIGHT,
	SHORTS_LEFT,
	SHORTS_RIGHT,
	CAP_FRONT,
	SHOE_OUTSIDES,
	HEADBAND_FRONT,
}

## Garment (mesh slot of the body) of each place
const SLOTS: Dictionary[Place, StringName] = {
	Place.CHEST_LEFT: &"Shirt",
	Place.CHEST_RIGHT: &"Shirt",
	Place.CHEST_CENTER: &"Shirt",
	Place.NECK_BACK: &"Shirt",
	Place.SLEEVE_LEFT: &"Shirt",
	Place.SLEEVE_RIGHT: &"Shirt",
	Place.SHORTS_LEFT: &"Shorts",
	Place.SHORTS_RIGHT: &"Shorts",
	Place.CAP_FRONT: &"Cap",
	Place.SHOE_OUTSIDES: &"Shoes",
	Place.HEADBAND_FRONT: &"Headband",
}
## Middle of each place (m) in the rest positions of the garments, which are those of the default
## body (see player_body_import.gd; x to its left, y up, z ahead)
const POSITIONS: Dictionary[Place, Vector3] = {
	Place.CHEST_LEFT: Vector3(0.07, 1.415, 0.12),
	Place.CHEST_RIGHT: Vector3(-0.07, 1.415, 0.12),
	Place.CHEST_CENTER: Vector3(0.0, 1.375, 0.12),
	Place.NECK_BACK: Vector3(0.0, 1.505, -0.12),
	Place.SLEEVE_LEFT: Vector3(0.293, 1.395, 0.0),
	Place.SLEEVE_RIGHT: Vector3(-0.293, 1.395, 0.0),
	Place.SHORTS_LEFT: Vector3(0.133, 0.76, 0.1),
	Place.SHORTS_RIGHT: Vector3(-0.133, 0.76, 0.1),
	Place.CAP_FRONT: Vector3(0.0, 1.831, 0.1),
	Place.SHOE_OUTSIDES: Vector3(0.0, 0.052, 0.075),
	Place.HEADBAND_FRONT: Vector3(0.0, 1.837, 0.14),
}
## Direction each place faces; the logo shows on the cloth turned toward it
const FACINGS: Dictionary[Place, Vector3] = {
	Place.CHEST_LEFT: Vector3(0, 0, 1),
	Place.CHEST_RIGHT: Vector3(0, 0, 1),
	Place.CHEST_CENTER: Vector3(0, 0, 1),
	Place.NECK_BACK: Vector3(0, 0, -1),
	Place.SLEEVE_LEFT: Vector3(0.755, 0.655, 0),
	Place.SLEEVE_RIGHT: Vector3(-0.755, 0.655, 0),
	Place.SHORTS_LEFT: Vector3(0, 0, 1),
	Place.SHORTS_RIGHT: Vector3(0, 0, 1),
	Place.CAP_FRONT: Vector3(0, 0, 1),
	Place.SHOE_OUTSIDES: Vector3(1, 0, 0),
	Place.HEADBAND_FRONT: Vector3(0, 0, 1),
}

@export var texture: Texture2D
@export var place: Place = Place.CHEST_LEFT
@export var color: Color = Color.WHITE
## Width on the cloth; the height follows from the picture
@export_range(0.01, 0.4, 0.001, "suffix:m") var width: float = 0.04
## How far it is moved to the side and up from the middle of its place
@export var offset: Vector2 = Vector2.ZERO


## The garment (mesh slot) it is on.
func get_slot() -> StringName:
	return SLOTS[place]


## Where it is laid on the garment, for the logo_places of kit.gdshader: takes a point of the
## reference body to the picture's x and y in [0, 1] over the logo, and its distance (m) ahead of
## the place.
func get_projection() -> Projection:
	var ahead: Vector3 = FACINGS[place]
	var right: Vector3 = Vector3.UP.cross(ahead).normalized()
	var up: Vector3 = ahead.cross(right)
	var middle: Vector3 = POSITIONS[place] + right * offset.x + up * offset.y
	var height: float = width * texture.get_height() / texture.get_width()
	var frame := Transform3D(Basis(right * width, -up * height, ahead), middle)
	var to_picture := Transform3D(Basis.IDENTITY, Vector3(0.5, 0.5, 0.0)) * frame.affine_inverse()
	return Projection(to_picture)
