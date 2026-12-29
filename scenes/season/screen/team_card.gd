## Who works for the player, by role.
class_name TeamCard
extends PanelContainer

signal team_requested

@onready var _rows: GridContainer = %Rows


func _ready() -> void:
	(%TeamButton as Button).pressed.connect(team_requested.emit)


func show_season(season: Season) -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var staff: Dictionary[int, StaffMember] = season.career.staff
	for role: StaffMember.Role in StaffMember.ROLE_NAMES:
		_add_text(tr(StaffMember.ROLE_NAMES[role]), &"MutedLabel")
		_add_text(staff[role].full_name if staff.has(role) else "–", &"BoldLabel")


func _add_text(text: String, type: StringName) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = type
	label.add_theme_font_size_override(&"font_size", 17)
	_rows.add_child(label)
