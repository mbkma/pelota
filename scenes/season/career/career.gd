## The life of the user's player in a season: what they can do, how fresh and healthy they are,
## their money and team, what they plan for the weeks, and what the newspaper writes. Season moves
## it on week by week; the numbers are in CareerRules.
class_name Career
extends Resource

const NO_DRILL: int = -1
## Articles kept
const MOST_NEWS: int = 60

## The player's ratings: they start as those of the player's data and change with training
@export var stats: PlayerStatsProfile
## Those at the start of the season
@export var season_start_stats: PlayerStatsProfile
## 0 to 100
@export var energy: float = 100.0
@export var health: float = 70.0
## The injury and the weeks it still takes, "" and 0 for a fit player
@export var injury: String = ""
@export var injury_weeks: int = 0
## Whether the player has decided to play with it, and whether it was treated in this match
@export var plays_injured: bool = false
@export var is_treated: bool = false
@export var age: int = 20
@export var best_rank: int = 0

@export var balance: int = 0
## Money of this season and the last, week by week
@export var ledger: Array[LedgerEntry] = []
## 0 to 100: the more popular, the more sponsors pay
@export var popularity: float = 30.0
## 0 to 100: what the player has made of the goals of the past seasons (see SeasonGoals)
@export var reputation: float = 50.0
@export var goals: Array[SeasonGoal] = []
@export var ambition: SeasonGoals.Ambition = SeasonGoals.Ambition.CAREFUL
## Contracts offered or signed this season
@export var deals: Array[SponsorDeal] = []
## The decision to take before the next week, null for none, the last one and the weeks since it
@export var pending_event: CareerEvent
@export var last_event: CareerEvent
@export var weeks_since_event: int = 0
## World ranking after each week, over all seasons
@export var rank_history: Array[int] = []
## The team, by StaffMember.Role
@export var staff: Dictionary[int, StaffMember] = {}
## How much they trust the player, 0 to 100 (see TeamSpirit)
@export var trust: Dictionary[int, float] = {}
## The tactics the player knows and the plan for the next match
@export var playbook := Playbook.new()

## Plans of this season by week; a week without one is for rest
@export var plans: Dictionary[int, WeekPlan] = {}
## Training weeks done with other players, and those who said no this week
@export var sessions: Dictionary[PlayerData, int] = {}
@export var declined: Array[PlayerData] = []
## Medal won in the drill of this week (Drill.Medal), NO_DRILL if it was not played
@export var drill_medal: int = NO_DRILL

## The newspaper, the oldest article first
@export var news: Array[NewsArticle] = []

var rules: CareerRules = CareerRules.load_rules()


static func create(player: PlayerData, rank: int) -> Career:
	var career := Career.new()
	career.stats = player.stats.duplicate()
	career.season_start_stats = player.stats.duplicate()
	career.age = player.age
	career.best_rank = rank
	career.popularity = career.deserved_popularity(rank)
	career.health = clampf(80.0 - 1.5 * maxi(player.age - 24, 0), 45.0, 80.0)
	career.balance = career.rules.start_money + roundi(float(career.rules.start_money_first) / rank)
	return career


func is_injured() -> bool:
	return injury_weeks > 0


## Whether the player cannot play tournaments: injured, and not willing to play with it.
func is_sidelined() -> bool:
	return is_injured() and not plays_injured


## How much better the player plays than usual, in stat points: a tired one plays worse, and a
## mental coach helps.
func form() -> float:
	var tiredness: float = maxf(rules.fresh_energy - energy, 0.0) / rules.fresh_energy
	return strength(StaffMember.Role.MENTAL_COACH) - rules.tired_form * tiredness


## Share of the stamina the player has at the start of a match, in [0, 1] (see PlayerStamina).
func freshness() -> float:
	return lerpf(rules.tired_freshness, 1.0, minf(energy / rules.fresh_energy, 1.0))


func plan_of(week: int) -> WeekPlan:
	return plans[week] if plans.has(week) else WeekPlan.rest()


## How much better the team makes things of `role`, 0 without anybody.
func strength(role: StaffMember.Role) -> float:
	return staff[role].strength * TeamSpirit.factor(self, role) if staff.has(role) else 0.0


#region Team


## Why `member` does not work for a player ranked `rank`, "" if they do.
func hire_refusal(member: StaffMember, rank: int) -> String:
	var needed_rank: int = roundi(member.needed_rank * _by_reputation(rules.reputation_rank))
	if needed_rank > 0 and rank > needed_rank:
		return TranslationServer.translate("Only for the top %d") % needed_rank
	if balance < signing_fee(member):
		return TranslationServer.translate("Too expensive")
	return ""


func signing_fee(member: StaffMember) -> int:
	return member.wage * rules.signing_weeks


## Hires `member` in place of whoever had the role.
func hire(member: StaffMember, season: int, week: int) -> void:
	staff[member.role] = member
	trust[member.role] = rules.first_trust
	book(LedgerEntry.Kind.TEAM, -signing_fee(member), season, week)


func let_go(role: StaffMember.Role) -> void:
	staff.erase(role)


func wages() -> int:
	var sum: int = 0
	for role in staff:
		sum += staff[role].wage
	return sum


#endregion
#region Money


func book(kind: LedgerEntry.Kind, amount: int, season: int, week: int) -> void:
	if amount == 0:
		return
	balance += amount
	var entry := LedgerEntry.new()
	entry.kind = kind
	entry.amount = amount
	entry.season = season
	entry.week = week
	ledger.append(entry)


## Money of `kind` in `season`.
func season_sum(kind: LedgerEntry.Kind, season: int) -> int:
	var sum: int = 0
	for entry in ledger:
		if entry.season == season and entry.kind == kind:
			sum += entry.amount
	return sum


func sponsor_money(rank: int) -> int:
	return roundi(
		(
			rules.sponsors_first
			* pow(rank, -rules.sponsors_fall)
			* (1.0 + strength(StaffMember.Role.MANAGER))
			* _by_reputation(rules.reputation_pay)
			* remap(popularity, 0.0, 100.0, rules.popularity_pay.x, rules.popularity_pay.y)
		)
	)


## `best` with the best reputation, the reciprocal with the worst, 1 with an ordinary one.
func _by_reputation(best: float) -> float:
	return pow(best, (reputation - 50.0) / 50.0)


## The popularity a player of `rank` has in the long run.
func deserved_popularity(rank: int) -> float:
	return rules.popularity_first * pow(rank, -rules.popularity_fall)


func signed_deals() -> Array[SponsorDeal]:
	return deals.filter(func(deal: SponsorDeal) -> bool: return deal.is_signed)


## Money of the contracts per week
func deal_money() -> int:
	var sum: int = 0
	for deal in signed_deals():
		sum += deal.weekly
	return sum


## Signs `deal`: other offers for the same product are off.
func sign_deal(deal: SponsorDeal) -> void:
	deal.is_signed = true
	deals = deals.filter(
		func(other: SponsorDeal) -> bool: return other == deal or other.product != deal.product
	)


## The contracts offered to a player of `rank` for a season, with goals a little above what is to be
## expected.
func offer_deals(rank: int) -> void:
	deals.clear()
	for brand in rules.brands:
		var worth: float = sponsor_money(rank) * rules.deal_weeks
		var deal := SponsorDeal.new()
		deal.brand = brand.brand
		deal.product = brand.product
		deal.weekly = roundi(worth * (1.0 - brand.ambition) / SeasonCalendar.WEEKS / 10.0) * 10
		deal.bonus = roundi(worth * brand.ambition * rules.bonus_factor / 100.0) * 100
		deal.goal = brand.goal
		deal.target = _goal_target(brand.goal, rank, brand.ambition)
		deals.append(deal)


static func _goal_target(goal: SponsorDeal.Goal, rank: int, ambition: float) -> int:
	match goal:
		SponsorDeal.Goal.RANK:
			return maxi(roundi(rank * lerpf(1.1, 0.5, ambition)), 1)
		SponsorDeal.Goal.TITLES:
			return clampi(roundi(8.0 * pow(rank, -0.5)), 1, 6)
		SponsorDeal.Goal.GRAND_SLAM:
			return clampi(roundi(8.0 - log(rank) / log(2.0)), 2, 7)
	return roundi(lerpf(12.0, 45.0, pow(rank, -0.5)))


## What a week of `plan` costs apart from the wages.
func cost_of(plan: WeekPlan) -> int:
	match plan.kind:
		WeekPlan.Kind.TRAINING:
			return rules.training_cost + (rules.partner_cost if plan.partner else 0)
		WeekPlan.Kind.HEALTH:
			return rules.health_cost
		WeekPlan.Kind.TACTICS:
			return rules.tactics_cost
		WeekPlan.Kind.TOURNAMENT:
			return plan.event.category.travel_cost
	return 0


## What `choice` brings or costs a player of `rank`.
func money_of(choice: CareerChoice, rank: int) -> int:
	return roundi(choice.sponsor_weeks * sponsor_money(rank) / 100.0) * 100


## Pays the wages; whoever cannot be paid leaves, the most expensive first. Returns who left.
func pay_team(season: int, week: int) -> Array[StaffMember]:
	var left: Array[StaffMember] = []
	while not staff.is_empty() and balance < wages():
		var most_expensive: StaffMember = null
		for role in staff:
			if not most_expensive or staff[role].wage > most_expensive.wage:
				most_expensive = staff[role]
		let_go(most_expensive.role)
		left.append(most_expensive)
	book(LedgerEntry.Kind.TEAM, -wages(), season, week)
	return left


#endregion
#region Training


## How much `skill` rises in a week of `plan` as things are (rating points).
func gain_of(plan: WeekPlan) -> float:
	var skill: Skill = plan.skill
	var value: float = skill.value(stats)
	var gain: float = (
		rules.training_gain
		* clampf((rules.top_rating - value) / rules.room, rules.room_share.x, rules.room_share.y)
		* clampf(
			remap(age, 20.0, 34.0, rules.learning_by_age.x, rules.learning_by_age.y),
			rules.learning_by_age.y,
			rules.learning_by_age.x
		)
		* (1.0 + strength(skill.trainer))
	)
	if staff.has(skill.trainer) and staff[skill.trainer].specialty == skill:
		gain *= 1.0 + rules.specialty_bonus
	if plan.partner:
		var better: float = skill.value(plan.partner.stats) - value
		gain *= (
			1.0
			+ clampf(
				rules.partner_bonus + rules.partner_bonus_per_point * better,
				0.0,
				rules.most_partner_bonus
			)
		)
	if drill_medal != NO_DRILL:
		gain *= 1.0 + rules.drill_bonus[drill_medal]
	if energy < rules.tired_energy:
		gain *= 0.5
	return gain


## How much better a week makes the player know `tactic`.
func tactics_gain(tactic: Tactic) -> float:
	var open: float = 1.0 - playbook.knowledge_of(tactic) / 100.0
	return rules.tactics_gain * (1.0 + strength(StaffMember.Role.COACH)) * lerpf(0.4, 1.0, open)


## Chance that a player ranked `partner_rank` trains with the user's, ranked `own_rank`.
func acceptance(partner: PlayerData, partner_rank: int, own_rank: int, is_rival: bool) -> float:
	var doublings: float = maxf(log(float(own_rank) / partner_rank) / log(2.0), 0.0)
	var chance: float = rules.invitation_chance - rules.chance_per_doubling * doublings
	chance += rules.chance_per_session * mini(sessions.get(partner, 0), 3)
	chance += rules.manager_chance * strength(StaffMember.Role.MANAGER)
	if is_rival:
		chance += rules.rival_chance
	return clampf(chance, 0.02, 0.97)


#endregion
#region Weeks


## Lives through a week of `plan` with `matches` played: energy, health and skills change. Returns
## the injury the player got or the one that got worse, null for none.
func live_week(plan: WeekPlan, matches: int) -> InjuryType:
	var physio: float = strength(StaffMember.Role.PHYSIO)
	var trained: Skill = null
	var risk: float = matches * rules.match_risk
	var energy_after: float = energy + energy_change(plan, matches)
	var got_worse: bool = false
	if is_injured():
		got_worse = InjuryCare.live_week(self, matches)
	else:
		match plan.kind:
			WeekPlan.Kind.TRAINING:
				trained = plan.skill
				trained.change(stats, gain_of(plan))
				risk += rules.training_risk
				if plan.partner:
					sessions[plan.partner] = sessions.get(plan.partner, 0) + 1
			WeekPlan.Kind.TACTICS:
				playbook.learn(plan.tactic, tactics_gain(plan.tactic))
			WeekPlan.Kind.HEALTH:
				risk += rules.health_risk
				health += health_work_gain()
	for skill in rules.skills:
		if skill != trained:
			skill.change(stats, -rules.skill_decay)
	risk *= _risk_factor(physio)
	energy = clampf(energy_after, 0.0, 100.0)
	health = clampf(health - rules.health_decay - matches * rules.match_wear, 0.0, 100.0)
	declined.clear()
	drill_medal = NO_DRILL
	if got_worse:
		return InjuryCare.current(self)
	# One injury at a time
	return _injure(physio) if not is_injured() and randf() < risk else null


## What a week of `plan` with `matches` played does to the energy.
func energy_change(plan: WeekPlan, matches: int = 0) -> float:
	var effort: float = matches * rules.match_effort
	var recovered: float = rules.recovery
	if (is_injured() and matches == 0) or plan.kind == WeekPlan.Kind.REST:
		recovered += rules.rest_recovery
	elif plan.kind == WeekPlan.Kind.TRAINING:
		effort += plan.skill.effort + (rules.partner_effort if plan.partner else 0.0)
	elif plan.kind == WeekPlan.Kind.TACTICS:
		effort += rules.tactics_effort
	elif plan.kind == WeekPlan.Kind.HEALTH:
		effort += rules.health_effort
	return recovered * (1.0 + strength(StaffMember.Role.PHYSIO)) - effort


## How much a week of health work improves the health.
func health_work_gain() -> float:
	return (
		rules.health_gain
		* (1.0 - health / 100.0)
		* (1.0 + strength(StaffMember.Role.FITNESS_TRAINER))
	)


## Grows a year older. What the player was able to do before is kept for comparison.
func start_year(season: int) -> void:
	age += 1
	var decline: float = maxf(age - rules.decline_age, 0.0) * rules.decline_per_year
	for skill in rules.skills:
		if skill.is_physical():
			skill.change(stats, -decline)
	season_start_stats = stats.duplicate()
	goals.clear()
	plans.clear()
	ledger = ledger.filter(func(entry: LedgerEntry) -> bool: return entry.season >= season - 1)


func add_news(article: NewsArticle) -> void:
	news.append(article)
	if news.size() > MOST_NEWS:
		news.pop_front()


## Injury risk against that of a rested player in average shape
func _risk_factor(physio: float) -> float:
	var tiredness: float = maxf(rules.fresh_energy - energy, 0.0) / rules.fresh_energy
	return lerpf(1.0, rules.tired_risk, tiredness) * (1.6 - health / 100.0) * (1.0 - 0.5 * physio)


func _injure(physio: float) -> InjuryType:
	var type: InjuryType = rules.injuries.pick_random()
	injury = type.display_name
	injury_weeks = maxi(roundi(randi_range(type.weeks.x, type.weeks.y) * (1.0 - 0.4 * physio)), 1)
	health = maxf(health - rules.injury_health_loss, 0.0)
	return type

#endregion
