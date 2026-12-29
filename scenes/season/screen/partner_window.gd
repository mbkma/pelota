## Invites another player of the tour to a training week. They accept or refuse by how the user's
## player is ranked against them (see Career.acceptance).
@tool
class_name PartnerWindow
extends OverlaidWindow

## Somebody said yes: the week is planned
signal accepted
## Somebody said no
signal refused

## Players above the own rank at which the list opens
const RANKS_ABOVE: int = 8

@export var row_scene: PackedScene

var _season: Season
var _week: int = 1
var _skill: Skill

@onready var _answer_label: Label = %AnswerLabel
@onready var _list: VBoxContainer = %List
@onready var _scroll: ScrollContainer = %Scroll


func open(season: Season, week: int, skill: Skill) -> void:
	_season = season
	_week = week
	_skill = skill
	_answer_label.text = (
		tr("Who shall train with you? The number is how good they are: %s.")
		% tr(skill.display_name)
	)
	show()
	_show_players()


func _show_players() -> void:
	for row in _list.get_children():
		_list.remove_child(row)
		row.queue_free()
	var order: Array[SeasonEntry] = _season.ranking()
	var own_index: int = order.find(_season.own_entry())
	var focused: PartnerRow = null
	for i in order.size():
		var player: PlayerData = order[i].player
		if player == _season.player:
			continue
		var row: PartnerRow = row_scene.instantiate()
		_list.add_child(row)
		row.show_partner(
			player,
			i + 1,
			_skill,
			Invitations.refusal(_season, player, _week, order),
			Invitations.acceptance(_season, player, order)
		)
		row.picked.connect(_on_partner_picked.bind(row))
		if i <= maxi(own_index - RANKS_ABOVE, 0) or not focused:
			focused = row
	# After the rows have their places
	await get_tree().process_frame
	await get_tree().process_frame
	if visible and is_instance_valid(focused):
		focused.focus()
		_scroll.scroll_vertical = int(focused.position.y)


func _on_partner_picked(partner: PlayerData, row: PartnerRow) -> void:
	if Invitations.invite(_season, partner, _skill, _week):
		accepted.emit()
		close()
		return
	var is_better: bool = _season.rank_of(partner) < _season.rank_of(_season.player)
	_answer_label.text = (
		(
			tr('%s: "Sorry, I train with players of my own level."')
			if is_better
			else tr('%s: "Sorry, I have other plans."')
		)
		% partner.full_name()
	)
	row.set_refusal(Invitations.refusal(_season, partner, _week, _season.ranking()))
	refused.emit()
