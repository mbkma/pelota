extends SceneTree
func _initialize() -> void:
	for p in ["res://scenes/ui/hud/debug_hud.tscn", "res://scenes/menus/player_select_menu/player_opponent_select_menu.tscn", "res://addons/easy_charts/control_charts/chart.tscn"]:
		var s: PackedScene = load(p)
		var n := s.instantiate() if s else null
		print("LOAD ", p, " -> ", n != null)
		if n: n.free()
	quit()
