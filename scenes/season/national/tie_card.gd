## Two countries that meet in a TeamCup: the matches they have won, and their singles.
class_name TieCard
extends PanelContainer

@onready var _flags: Array[CountryFlag] = [%UpperFlag, %LowerFlag]
@onready var _names: Array[Label] = [%UpperNameLabel, %LowerNameLabel]
@onready var _scores: Array[Label] = [%UpperScoreLabel, %LowerScoreLabel]
@onready var _singles: Array[Node] = %Singles.get_children()


func show_tie(cup: TeamCup, round_index: int, tie: int) -> void:
	var teams: Array[NationTeam] = cup.tie_teams(round_index, tie)
	var won: Vector2i = cup.tie_score(round_index, tie)
	var winner: NationTeam = cup.tie_winner(round_index, tie) if teams else null
	var is_own: bool = false
	for i in 2:
		_flags[i].visible = not teams.is_empty()
		_names[i].text = tr(teams[i].country) if teams else tr("To be decided")
		_scores[i].text = str(won[i]) if teams else ""
		_names[i].modulate.a = 1.0 if not winner or teams[i] == winner else 0.6
		if teams:
			_flags[i].country_code = teams[i].country_code
			is_own = is_own or cup.player in teams[i].players
	theme_type_variation = &"DrawCardOwn" if is_own else &"DrawCard"
	var matches: Array[TournamentMatch] = cup.tie_matches(round_index, tie)
	for i in _singles.size():
		var label: Label = _singles[i]
		label.text = _single_text(matches[i]) if i < matches.size() else ""
		label.theme_type_variation = (
			&"BoldLabel"
			if i < matches.size() and matches[i].has_player(cup.player)
			else &"MutedLabel"
		)


static func _single_text(single: TournamentMatch) -> String:
	if single.is_played():
		return (
			TranslationServer.translate("%s beats %s %s")
			% [single.get_winner().short_name(), single.get_loser().short_name(), single.score]
		)
	return (
		TranslationServer.translate("%s against %s")
		% [single.players[0].short_name(), single.players[1].short_name()]
	)
