## The numbers of the career: what can be trained, who can be hired, and how training, energy,
## health, injuries, invitations and money work. Edit them in career_rules.tres.
class_name CareerRules
extends Resource

const PATH: String = "res://scenes/season/career/career_rules.tres"

@export var skills: Array[Skill] = []
@export var staff: Array[StaffMember] = []
@export var injuries: Array[InjuryType] = []
@export var events: Array[CareerEvent] = []
## The decision after an injury the player can play with
@export var injury_event: CareerEvent
@export var brands: Array[SponsorBrand] = []
@export var tactics: Array[Tactic] = []

@export_group("Training")
## Rating points a week brings a player of the usual age for a skill rated `top_rating` minus
## `room` (less the closer it gets to the top)
@export var training_gain: float = 0.75
@export var top_rating: float = 100.0
@export var room: float = 25.0
## Least and most of that share
@export var room_share := Vector2(0.12, 1.4)
## How much a player of 20 or less and one of 34 or more learns, against the usual
@export var learning_by_age := Vector2(1.25, 0.7)
## Rating points a skill loses in a week it is not trained
@export var skill_decay: float = 0.015
## Energy below which training brings only half
@export var tired_energy: float = 30.0
## How much more training brings with a partner as good at the skill, how much more per rating point
## the partner is better, and at most
@export var partner_bonus: float = 0.15
@export var partner_bonus_per_point: float = 0.02
@export var most_partner_bonus: float = 0.6
## How much more it brings to play the week's drill: without a medal, for bronze, silver and gold
@export var drill_bonus: Array[float] = [0.05, 0.15, 0.3, 0.5]
## Age from which the physical skills fall every year, and how much per year above it
@export var decline_age: int = 30
@export var decline_per_year: float = 0.4

@export_group("Tactics")
## Knowledge a week brings of a tactic nobody has taught the player yet (less the more is known)
@export var tactics_gain: float = 30.0
@export var tactics_effort: float = 9.0
@export var tactics_cost: int = 500
## Stat points the player is better with a perfect plan that is followed all the time
@export var plan_bonus: float = 7.0

@export_group("Team Spirit")
## Trust (0 to 100) of somebody new, and how well somebody works without any and with all of it,
## against the usual
@export var first_trust: float = 50.0
@export var trust_factor := Vector2(0.7, 1.3)
## Trust below which somebody may leave, and the chance for it in a week
@export var trust_to_stay: float = 18.0
@export var leaving_chance: float = 0.2
## How much more training brings for the skill somebody is best at
@export var specialty_bonus: float = 0.25
## How many times worse the ranking may be for the best people and how many times more sponsors pay
## with the best reputation; the other way round with the worst
@export var reputation_rank: float = 1.6
@export var reputation_pay: float = 1.25

@export_group("Energy and Health")
## Energy that comes back in a week, and on top in a week of rest
@export var recovery: float = 10.0
@export var rest_recovery: float = 30.0
@export var match_effort: float = 7.0
@export var partner_effort: float = 3.0
@export var health_effort: float = 8.0
## Energy below which the player plays worse, and by how many stat points at 0
@export var fresh_energy: float = 60.0
@export var tired_form: float = 5.0
## Share of the stamina a player without any energy starts a match with
@export_range(0.0, 1.0, 0.05) var tired_freshness: float = 0.55
## Health a week of health work brings from 0 (less the better it is), and what a week and a match
## take of it
@export var health_gain: float = 7.0
@export var health_decay: float = 0.3
@export var match_wear: float = 0.2
## Chance of an injury of a player in average shape: per match, in a training week and in a week of
## health work
@export var match_risk: float = 0.007
@export var training_risk: float = 0.01
@export var health_risk: float = 0.001
## How many times higher the risk is without any energy
@export var tired_risk: float = 5.0
@export var injury_health_loss: float = 8.0

@export_group("Invitations")
## Chance that a player of the same rank trains with the user's, and how much lower it is each time
## the rank is twice as good
@export var invitation_chance: float = 0.9
@export var chance_per_doubling: float = 0.28
## Change of the chance per session together before (up to three), for the rival, and with a manager
## of full strength
@export var chance_per_session: float = 0.08
@export var rival_chance: float = -0.3
@export var manager_chance: float = 0.25

@export_group("Money")
## Money at the start: at least, and what the best player of the world has on top (others less by
## their rank)
@export var start_money: int = 20000
@export var start_money_first: int = 2000000
## What sponsors pay the best player per week, and how fast it falls with the rank
@export var sponsors_first: float = 45000.0
@export var sponsors_fall: float = 0.8
@export var training_cost: int = 600
@export var partner_cost: int = 400
@export var health_cost: int = 800
@export var injury_cost: int = 5000
## Weeks of wages a new member of the team gets for signing
@export var signing_weeks: int = 2
## Contracts of sponsors can be signed up to this week
@export var last_signing_week: int = 12
## Worth of a contract over the season, in weeks of what sponsors pay anyway
@export var deal_weeks: float = 16.0
## How much the bonus of a contract is worth against the pay it replaces, as it may not be reached
@export var bonus_factor: float = 2.2

@export_group("Popularity")
## Popularity of the best player at the start, and how fast it falls with the rank
@export var popularity_first: float = 90.0
@export var popularity_fall: float = 0.3
## Popularity for each match won, for a title per 1000 points of the tournament, and how much of the
## difference to what the ranking deserves goes away in a week
@export var popularity_per_win: float = 0.3
@export var popularity_per_title: float = 5.0
@export var popularity_drift: float = 0.02
## What sponsors pay an unknown and the most popular player, against the usual
@export var popularity_pay := Vector2(0.6, 1.5)

@export_group("Events")
## Chance of a decision to take in a week, and weeks without one after it
@export var event_chance: float = 0.3
@export var event_pause: int = 2


static func load_rules() -> CareerRules:
	return load(PATH)


func staff_for(role: StaffMember.Role) -> Array[StaffMember]:
	return staff.filter(func(member: StaffMember) -> bool: return member.role == role)
