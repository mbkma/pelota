## Money earned or spent in a week.
class_name LedgerEntry
extends Resource

enum Kind { PRIZE_MONEY, SPONSORS, TEAM, TRAVEL, TRAINING, MEDICAL }

const KIND_NAMES: Dictionary[Kind, String] = {
	Kind.PRIZE_MONEY: "Prize money",
	Kind.SPONSORS: "Sponsors",
	Kind.TEAM: "Team",
	Kind.TRAVEL: "Travel",
	Kind.TRAINING: "Training",
	Kind.MEDICAL: "Health",
}

@export var season: int = 1
@export var week: int = 1
@export var kind: Kind = Kind.PRIZE_MONEY
## $, negative for money spent
@export var amount: int = 0


func kind_name() -> String:
	return TranslationServer.translate(KIND_NAMES[kind])


## "$1,250,000" or "-$800"
static func money_text(dollars: int) -> String:
	var digits: String = str(absi(dollars))
	for place in range(digits.length() - 3, 0, -3):
		digits = digits.insert(place, ",")
	return ("-$" if dollars < 0 else "$") + digits
