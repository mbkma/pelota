## A racket a player plays with: its brand and model, and the textures of its frame and strings
## (see Racket). The player's bench shows it too, with the bag that goes with it (see TennisBag).
class_name RacketDesign
extends Resource

enum Brand { HEAD, TECNIFIBRE, WILSON, BABOLAT, YONEX, DUNLOP, DIADEM, OTHER }

@export var brand: Brand = Brand.HEAD
## Model as printed on the frame
@export var model: String = ""
## The racket's shape: a box beam, a round (aero) one, or a head with a square top (isometric)
@export var mesh: ArrayMesh
## The paint of the frame and the white overgrip; its alpha is how metallic they are (see
## pelota-files/racket/make_rackets.py)
@export var frame_texture: Texture2D
@export var strings_texture: Texture2D
## The paint of the tennis bag that goes with it (see TennisBag and pelota-files/bag/make_bags.py)
@export var bag_texture: Texture2D
