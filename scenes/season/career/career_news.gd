## Writes the newspaper of the season: what happened at the tournaments, in the ranking, and to the
## user's player. The texts are filled in where they are read (see NewsArticle).
class_name CareerNews
extends RefCounted

## Weight of the stories: the player's own come first, then the bigger tournaments
const OWN: int = 1000
const RANKING: int = 900

## Headline and text of each story
const SEASON_BEGINS: PackedStringArray = [
	"Season %d Begins", "%s starts it as world no. %d. Who will be on top at the end of the year?"
]
const SEASON_ENDS: PackedStringArray = [
	"%s Is the Player of the Year",
	"World no. 1 at the end of the season. %s finishes it as no. %d."
]
const TITLE: PackedStringArray = [
	"%s Wins the %s!", "%s is beaten %s in the final. The champion takes home %s."
]
const RUN: PackedStringArray = [
	"%s Out at the %s", "Matches won: %d. Then %s was too good: %s. Prize money: %s."
]
const CHAMPION: PackedStringArray = [
	"%s Wins the %s", "%s is beaten %s in the final. Points for the ranking: %d."
]
const NEW_FIRST: PackedStringArray = [
	"%s Is the New World No. 1", "The change at the top of the ranking: %s is no longer first."
]
const NEW_BEST: PackedStringArray = [
	"%s Reaches the Top %d", "World no. %d is the best ranking of the career so far."
]
const INJURY: PackedStringArray = [
	"Injury Worries for %s", "Diagnosis: %s. Weeks without tennis: %d."
]
const WORSE: PackedStringArray = [
	"%s Pays the Price",
	"Playing with the injury has made it worse. %s: %d more weeks without tennis."
]
const GOALS_REACHED: PackedStringArray = [
	"Promise Kept: What a Year for %s", "Goals reached this season: %d of %d. The sponsors notice."
]
const GOALS_MISSED: PackedStringArray = [
	"%s Falls Short", "Goals reached this season: %d of %d. The questions are getting louder."
]
const LEFT_FOR: PackedStringArray = [
	"%s Leaves %s", '"There was no trust left." The next job: the team of %s.'
]
const RIVAL_AHEAD: PackedStringArray = [
	"%s and %s on Collision Course", "They can meet at the %s: %s. The record so far: %d-%d."
]
const RIVAL_BEATEN: PackedStringArray = [
	"%s Wins the Big Duel", "%s is beaten %s at the %s. The record is now %d-%d."
]
const RIVAL_WINS: PackedStringArray = [
	"%s Has the Last Word", "%s is beaten %s at the %s. The record is now %d-%d."
]
const FIT_AGAIN: PackedStringArray = [
	"%s Is Fit Again", "The injury has healed. The training goes on."
]
const TOGETHER: PackedStringArray = [
	"%s and %s Train Together", "They worked on one thing above all: %s."
]
const HIRED: PackedStringArray = ["%s Joins the Team of %s", "The new job: %s."]
const UNPAID: PackedStringArray = [
	"%s Quits", "There was no money left for the wages in the team of %s."
]
const GOAL: PackedStringArray = [
	"%s Pays a Bonus to %s", "The goal of the contract is reached. The bonus: %s."
]
const QUALIFIED: PackedStringArray = [
	"%s Qualifies for the %s", "The qualifying is won. The main draw begins this week."
]
const LUCKY_LOSER: PackedStringArray = [
	"%s Gets In as a Lucky Loser",
	"Somebody is injured, and a place in the main draw of the %s is free."
]
const RETIRED: PackedStringArray = [
	"%s Retires", "The career ends at the age of %d. The last world ranking: no. %d."
]
const NEWCOMER: PackedStringArray = [
	"Remember the Name: %s", "Aged %d, from this country: %s. A new face on the tour."
]
const MEDALS: PackedStringArray = [
	"Olympic Gold for %s", "%s is beaten in the final and takes silver. Bronze goes to %s."
]
const OWN_MEDAL: PackedStringArray = [
	"%s Wins an Olympic Medal", "It is %s. The whole country celebrates: %s."
]
const TEAM_CUP: PackedStringArray = [
	"%s Wins the Nations Cup", "The team is celebrated at home. The final ends %s."
]
const NATIONAL_PREVIEW: PackedStringArray = [
	"This Week: %s", "%s expects the best of every country. They play for honor, not for money."
]
const PREVIEW: PackedStringArray = [
	"This Week: %s", "%s expects the players. The champion gets %d points and %s."
]
## Rankings worth a story when reached for the first time
const MILESTONES: Array[int] = [100, 75, 50, 30, 20, 10, 5, 3, 1]


static func season_begins(season: Season) -> void:
	var own: String = season.player.full_name()
	var article: NewsArticle = _write(
		season, SEASON_BEGINS, [season.number], [own, season.rank_of(season.player)], OWN
	)
	article.player = season.player
	week_begins(season)


static func season_ends(season: Season) -> void:
	var first: PlayerData = season.ranking()[0].player
	var article: NewsArticle = _write(
		season,
		SEASON_ENDS,
		[first.full_name()],
		[season.player.full_name(), season.year_end_ranks[-1]],
		OWN
	)
	article.player = first


static func tournament_over(season: Season, played: Tournament, result: SeasonResult) -> void:
	var category: TournamentCategory = result.info.category
	var event: String = result.info.display_name
	var champion: String = result.champion.full_name()
	var article: NewsArticle
	if result.is_title():
		var prize: String = LedgerEntry.money_text(category.prize_for(result.rounds_won))
		article = _write(
			season,
			TITLE,
			[champion, event],
			[result.finalist.full_name(), result.score, prize],
			OWN + category.points[0]
		)
	else:
		if played.player:
			_write_run(season, played, result)
		article = _write(
			season,
			CHAMPION,
			[champion, event],
			[result.finalist.full_name(), result.score, category.points[0]],
			mini(category.points[0], RANKING - 1)
		)
	article.player = result.champion


static func ranking_changed(season: Season, rank_before: int, first_before: SeasonEntry) -> void:
	var first: SeasonEntry = season.ranking()[0]
	if first != first_before:
		var article: NewsArticle = _write(
			season,
			NEW_FIRST,
			[first.player.full_name()],
			[first_before.player.full_name()],
			RANKING
		)
		article.player = first.player
	var rank: int = season.rank_of(season.player)
	if rank >= mini(rank_before, season.career.best_rank):
		return
	var reached: int = 0
	for milestone in MILESTONES:
		if rank <= milestone and season.career.best_rank > milestone:
			reached = milestone
	# The first place is a story of its own.
	if reached > 1:
		var own: String = season.player.full_name()
		_write(season, NEW_BEST, [own, reached], [rank], OWN).player = season.player


static func injured(season: Season) -> void:
	var values: Array = [season.career.injury, season.career.injury_weeks]
	var article: NewsArticle = _write(
		season, INJURY, [season.player.full_name()], values, OWN + 500
	)
	article.player = season.player


static func injury_got_worse(season: Season) -> void:
	var values: Array = [season.career.injury, season.career.injury_weeks]
	_write(season, WORSE, [season.player.full_name()], values, OWN + 500).player = season.player


static func goals_reviewed(season: Season, reached: int, count: int) -> void:
	var story: PackedStringArray = GOALS_REACHED if reached * 2 > count else GOALS_MISSED
	_write(season, story, [season.player.full_name()], [reached, count], OWN + 100).player = (
		season.player
	)


## Somebody of the team goes to the rival, or to the best player without one.
static func left_for(season: Season, member: StaffMember) -> void:
	var rival: SeasonEntry = season.rival()
	if not rival:
		rival = season.ranking()[0 if season.ranking()[0].player != season.player else 1]
	var article: NewsArticle = _write(
		season,
		LEFT_FOR,
		[member.full_name, season.player.full_name()],
		[rival.player.full_name()],
		OWN + 200
	)
	article.player = rival.player


## The rival is in the draw of the tournament that begins, too.
static func rival_ahead(season: Season) -> void:
	var rival: SeasonEntry = season.rival()
	if not rival or not season.tournament.has_entrant(rival.player):
		return
	var round_index: int = season.tournament.meeting_round(season.player, rival.player)
	var article: NewsArticle = _write(
		season,
		RIVAL_AHEAD,
		[season.player.full_name(), rival.player.full_name()],
		[
			season.tournament.info.display_name,
			season.tournament.round_key(round_index),
			rival.beaten,
			rival.lost_to,
		],
		OWN + 50
	)
	article.player = rival.player


static func rival_met(season: Season, meeting: Meeting) -> void:
	var rival: SeasonEntry = season.rival()
	var own: String = season.player.full_name()
	var other: String = rival.player.full_name()
	var record: Array = [rival.beaten, rival.lost_to]
	if not meeting.won:
		record.reverse()
	var article: NewsArticle = _write(
		season,
		RIVAL_BEATEN if meeting.won else RIVAL_WINS,
		[own if meeting.won else other],
		[other if meeting.won else own, meeting.score, meeting.event.display_name] + record,
		OWN + 300
	)
	article.player = season.player if meeting.won else rival.player


static func fit_again(season: Season) -> void:
	_write(season, FIT_AGAIN, [season.player.full_name()], [], OWN).player = season.player


static func trained_together(season: Season, plan: WeekPlan) -> void:
	var names: Array = [season.player.full_name(), plan.partner.full_name()]
	var article: NewsArticle = _write(season, TOGETHER, names, [plan.skill.display_name], RANKING)
	article.player = plan.partner


static func hired(season: Season, member: StaffMember) -> void:
	var names: Array = [member.full_name, season.player.full_name()]
	var role: String = StaffMember.ROLE_NAMES[member.role]
	_write(season, HIRED, names, [role], RANKING).player = season.player


static func left_unpaid(season: Season, member: StaffMember) -> void:
	var article: NewsArticle = _write(
		season, UNPAID, [member.full_name], [season.player.full_name()], OWN
	)
	article.player = season.player


static func goal_reached(season: Season, deal: SponsorDeal) -> void:
	var own: String = season.player.full_name()
	var bonus: String = LedgerEntry.money_text(deal.bonus)
	_write(season, GOAL, [deal.brand, own], [bonus], RANKING).player = season.player


static func medals_won(season: Season, played: Tournament, bronze: TournamentMatch) -> void:
	var champion: PlayerData = played.champion()
	var article: NewsArticle = _write(
		season,
		MEDALS,
		[champion.full_name()],
		[played.finalist().full_name(), bronze.get_winner().full_name()],
		OWN - 20
	)
	article.player = champion
	var medals: Dictionary[PlayerData, String] = {
		champion: "Gold", played.finalist(): "Silver", bronze.get_winner(): "Bronze"
	}
	if played.player and medals.has(season.player):
		var values: Array = [medals[season.player], season.player.country]
		_write(season, OWN_MEDAL, [season.player.full_name()], values, OWN + 900).player = (
			season.player
		)


static func team_cup_won(season: Season, cup: TeamCup) -> void:
	var team: NationTeam = cup.winning_team()
	var is_own: bool = cup.player != null and cup.player in team.players
	var article: NewsArticle = _write(
		season, TEAM_CUP, [team.country], [cup.final_score()], OWN + 900 if is_own else OWN - 20
	)
	article.player = season.player if is_own else team.players[0]


## The player gets from `played` into the main draw, or gets lucky.
static func qualified(season: Season, played: Tournament, is_lucky: bool) -> void:
	var own: String = season.player.full_name()
	var event: String = played.info.display_name
	var article: NewsArticle = (
		_write(season, LUCKY_LOSER, [own], [event], OWN)
		if is_lucky
		else _write(season, QUALIFIED, [own, event], [], OWN)
	)
	article.player = season.player


static func retired(season: Season, entry: SeasonEntry, rank: int) -> void:
	var values: Array = [entry.age_in(season.number), rank]
	_write(season, RETIRED, [entry.player.full_name()], values, RANKING - rank).player = (
		entry.player
	)


static func newcomer(season: Season, entry: SeasonEntry) -> void:
	var values: Array = [entry.age_in(season.number), entry.player.country]
	_write(season, NEWCOMER, [entry.player.full_name()], values, RANKING - 50).player = (
		entry.player
	)


## What is played in the week that begins: read together with the results of the last one.
static func week_begins(season: Season) -> void:
	for index in season.events_in(season.week):
		var info: TournamentInfo = season.events()[index]
		if info.category.is_national():
			var honor: NewsArticle = _write(
				season, NATIONAL_PREVIEW, [info.display_name], [info.location], RANKING - 1
			)
			honor.event = info
			continue
		var prize: String = LedgerEntry.money_text(info.category.prize_money[0])
		var article: NewsArticle = _write(
			season,
			PREVIEW,
			[info.display_name],
			[info.location, info.category.points[0], prize],
			mini(roundi(info.category.points[0] / 10.0), RANKING - 1)
		)
		article.event = info


static func _write_run(season: Season, played: Tournament, result: SeasonResult) -> void:
	var lost: TournamentMatch = played.player_lost_match()
	var prize: int = result.info.category.prize_for(result.rounds_won)
	var article: NewsArticle = _write(
		season,
		RUN,
		[season.player.full_name(), result.info.display_name],
		[
			result.rounds_won,
			lost.get_winner().full_name(),
			lost.score,
			LedgerEntry.money_text(prize),
		],
		OWN
	)
	article.player = season.player


static func _write(
	season: Season, story: PackedStringArray, headline: Array, body: Array, weight: int
) -> NewsArticle:
	var article := NewsArticle.new()
	article.season = season.number
	# The review of the year is written after the last week.
	article.week = mini(season.week, SeasonCalendar.WEEKS)
	article.headline = story[0]
	article.headline_values = headline
	article.body = story[1]
	article.body_values = body
	article.weight = weight
	season.career.add_news(article)
	return article
