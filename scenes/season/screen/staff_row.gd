## A role in the team, what it is good for, and the people for it.
class_name StaffRow
extends HBoxContainer

signal hire_requested(member: StaffMember)
signal leave_requested(member: StaffMember)

@export var card_scene: PackedScene

var _role := StaffMember.Role.COACH

@onready var _trust_bar: ProgressBar = %TrustBar
@onready var _words_label: Label = %WordsLabel
@onready var _role_label: Label = %RoleLabel
@onready var _effect_label: Label = %EffectLabel
@onready var _cards: HBoxContainer = %Cards


func setup(role: StaffMember.Role, members: Array[StaffMember]) -> void:
	_role = role
	_role_label.text = tr(StaffMember.ROLE_NAMES[role])
	_effect_label.text = tr(StaffMember.ROLE_EFFECTS[role])
	for member in members:
		var card: StaffCard = card_scene.instantiate()
		_cards.add_child(card)
		card.setup(member)
		card.hire_requested.connect(hire_requested.emit)
		card.leave_requested.connect(leave_requested.emit)


func show_career(career: Career, rank: int) -> void:
	for card: StaffCard in _cards.get_children():
		card.show_career(career, rank)
	var member: StaffMember = career.staff.get(_role)
	var has_words: bool = member != null and member.personality != null
	_effect_label.visible = not has_words
	_trust_bar.visible = has_words
	_words_label.visible = has_words
	if has_words:
		var trust: float = career.trust.get(_role, career.rules.first_trust)
		_trust_bar.value = trust
		_trust_bar.self_modulate = (
			Palette.TEAL_LIGHT if trust > TeamSpirit.BAD else Palette.RED_LIGHT
		)
		_words_label.text = "“%s”" % tr(TeamSpirit.words(career, member))
