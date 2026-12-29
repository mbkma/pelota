## Somebody to hire: how much better they make things, their wage, and a button to hire them or let
## them go.
class_name StaffCard
extends PanelContainer

signal hire_requested(member: StaffMember)
signal leave_requested(member: StaffMember)

var _member: StaffMember
var _is_hired: bool = false

@onready var _flag: CountryFlag = %Flag
@onready var _name_label: Label = %NameLabel
@onready var _strength_label: Label = %StrengthLabel
@onready var _wage_label: Label = %WageLabel
@onready var _character_label: Label = %CharacterLabel
@onready var _hire_button: Button = %HireButton


func _ready() -> void:
	_hire_button.pressed.connect(_on_hire_button_pressed)


func setup(member: StaffMember) -> void:
	_member = member
	_flag.country_code = member.country_code
	_name_label.text = member.full_name
	_strength_label.text = "+%d%%" % roundi(member.strength * 100.0)
	var parts: PackedStringArray = []
	if member.personality:
		parts.append(tr(member.personality.display_name))
		_character_label.tooltip_text = tr(member.personality.description)
	if member.specialty:
		parts.append(tr("Best at: %s") % tr(member.specialty.display_name))
	_character_label.text = "  ·  ".join(parts)
	_wage_label.text = tr("%s a week") % LedgerEntry.money_text(member.wage)


func show_career(career: Career, rank: int) -> void:
	_is_hired = career.staff.get(_member.role) == _member
	theme_type_variation = &"DrawCardOwn" if _is_hired else &"DrawCard"
	var refusal: String = "" if _is_hired else career.hire_refusal(_member, rank)
	_hire_button.disabled = not refusal.is_empty()
	if _is_hired:
		_hire_button.text = tr("Let Go")
	else:
		_hire_button.text = tr("Hire") if refusal.is_empty() else refusal


func _on_hire_button_pressed() -> void:
	if _is_hired:
		leave_requested.emit(_member)
	else:
		hire_requested.emit(_member)
