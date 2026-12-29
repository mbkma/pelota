## A made-up company that sponsors players.
class_name SponsorBrand
extends Resource

@export var brand: String = ""
@export var product: String = ""
## Share of the pay that depends on the goal: a careful sponsor wants little and pays mostly by the
## week, an ambitious one the other way round
@export_range(0.0, 1.0, 0.05) var ambition: float = 0.3
@export var goal: SponsorDeal.Goal = SponsorDeal.Goal.WINS
