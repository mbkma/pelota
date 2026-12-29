## The list of the animation viewer: the general animations and those of each player, by category
## (see AnimationCatalog), with a search, a filter by category and favourites. Favourites and the
## animation picked last are kept for the next time.
## Typing in the search, the arrow keys move through what it found, Enter goes to the list and
## Escape clears the search.
class_name AnimationBrowser
extends VBoxContainer

signal animation_picked(entry: AnimationEntry)

const SAVE_PATH: String = "user://animation_viewer.cfg"
const SAVE_SECTION: String = "browser"
const TITLE_COLUMN: int = 0
const LENGTH_COLUMN: int = 1

## Categories in their order; an animation belongs to the first one that holds it, and to the last
## one if none does
@export var categories: Array[AnimationCategory] = []
@export var group_color: Color = Color(1.0, 0.714, 0.196)
@export var category_color: Color = Color(1.0, 1.0, 1.0, 0.55)
@export var length_color: Color = Color(1.0, 1.0, 1.0, 0.45)

var catalog: AnimationCatalog
var picked: AnimationEntry

## The entries listed now, in order, and their items
var _listed: Array[AnimationEntry] = []
var _items: Dictionary[AnimationEntry, TreeItem] = {}
var _favourites: Array[StringName] = []
## Names of the groups folded in the whole list; a search unfolds what it finds
var _folded: Dictionary[String, bool] = {}
var _is_filling: bool = false

@onready var _search: LineEdit = %Search
@onready var _category: OptionButton = %Category
@onready var _only_favourites: Button = %OnlyFavourites
@onready var _count: Label = %Count
@onready var _tree: Tree = %Tree


func _ready() -> void:
	_tree.set_column_expand(LENGTH_COLUMN, false)
	_tree.set_column_custom_minimum_width(LENGTH_COLUMN, 92)
	for category in categories:
		_category.add_item(category.title)
	_search.text_changed.connect(_refill.unbind(1))
	_search.gui_input.connect(_on_search_input)
	_category.item_selected.connect(_refill.unbind(1))
	_only_favourites.toggled.connect(_refill.unbind(1))
	_tree.item_selected.connect(_on_item_selected)
	_tree.item_collapsed.connect(_on_item_collapsed)
	%FoldAll.pressed.connect(_fold_all.bind(true))
	%UnfoldAll.pressed.connect(_fold_all.bind(false))


## Lists the animations of `shown` and picks the one picked last.
func open(shown: AnimationCatalog) -> void:
	catalog = shown
	var saved := ConfigFile.new()
	saved.load(SAVE_PATH)
	_favourites.assign(saved.get_value(SAVE_SECTION, "favourites", []))
	for entry in catalog.entries:
		if entry.player:
			_folded[entry.owner_name()] = true
	var last: AnimationEntry = catalog.find(saved.get_value(SAVE_SECTION, "last", &""))
	_refill()
	pick(last if last else catalog.entries[0])


## Plays `entry` and shows it in the list, unless that is filtered to others.
func pick(entry: AnimationEntry) -> void:
	picked = entry
	_show_picked()
	_save()
	animation_picked.emit(entry)


## Picks the entry `steps` further in the list as it is filtered, around its end.
func pick_next(steps: int = 1) -> void:
	if _listed.is_empty():
		return
	# From outside of the filter to its beginning
	var index: int = _listed.find(picked)
	pick(_listed[0] if index == -1 else _listed[posmod(index + steps, _listed.size())])


## Picks the same motion of the next player who has it (`steps` further).
func pick_same_motion(steps: int) -> void:
	var same: Array[AnimationEntry] = catalog.same_motion(picked)
	if same.size() > 1:
		pick(same[posmod(same.find(picked) + steps, same.size())])


func focus_search() -> void:
	_search.grab_focus()
	_search.select_all()


func is_favourite(entry: AnimationEntry) -> bool:
	return entry.animation in _favourites


func toggle_favourite() -> void:
	if is_favourite(picked):
		_favourites.erase(picked.animation)
	else:
		_favourites.append(picked.animation)
	_save()
	_refill()


func _refill() -> void:
	var category: AnimationCategory = null
	if _category.selected > 0:
		category = categories[_category.selected - 1]
	_listed = catalog.search(_search.text, category)
	if _only_favourites.button_pressed:
		_listed = _listed.filter(is_favourite)
	_count.text = (
		"%d animations" % _listed.size()
		if _listed.size() == catalog.entries.size()
		else "%d of %d animations" % [_listed.size(), catalog.entries.size()]
	)
	_is_filling = true
	_tree.clear()
	_items.clear()
	var root: TreeItem = _tree.create_item()
	var groups: Dictionary[String, TreeItem] = {}
	for entry in _listed:
		var owner_name: String = entry.owner_name()
		if not groups.has(owner_name):
			groups[owner_name] = _add_group(root, owner_name, owner_name, group_color)
		var key: String = owner_name + "/" + entry.category.title
		if not groups.has(key):
			groups[key] = _add_group(groups[owner_name], entry.category.title, key, category_color)
		_items[entry] = _add_entry(groups[key], entry)
	for owner_name in groups:
		if not owner_name.contains("/"):
			groups[owner_name].set_text(LENGTH_COLUMN, "%d   " % _count_of(owner_name))
	_is_filling = false
	_show_picked()


func _add_group(parent: TreeItem, title: String, key: String, color: Color) -> TreeItem:
	var item: TreeItem = _tree.create_item(parent)
	item.set_text(TITLE_COLUMN, title)
	item.set_custom_color(TITLE_COLUMN, color)
	item.set_custom_color(LENGTH_COLUMN, length_color)
	item.set_text_alignment(LENGTH_COLUMN, HORIZONTAL_ALIGNMENT_RIGHT)
	item.set_metadata(TITLE_COLUMN, key)
	for column in _tree.columns:
		item.set_selectable(column, false)
	item.collapsed = _folded.get(key, false) and not _is_filtered()
	return item


func _add_entry(parent: TreeItem, entry: AnimationEntry) -> TreeItem:
	var item: TreeItem = _tree.create_item(parent)
	item.set_text(TITLE_COLUMN, ("★ " if is_favourite(entry) else "") + entry.title())
	item.set_tooltip_text(TITLE_COLUMN, entry.animation)
	item.set_text(LENGTH_COLUMN, "%.2f s   " % entry.length)
	item.set_text_alignment(LENGTH_COLUMN, HORIZONTAL_ALIGNMENT_RIGHT)
	item.set_custom_color(LENGTH_COLUMN, length_color)
	item.set_metadata(TITLE_COLUMN, entry)
	return item


func _count_of(owner_name: String) -> int:
	return (
		_listed
		. filter(func(entry: AnimationEntry) -> bool: return entry.owner_name() == owner_name)
		. size()
	)


func _is_filtered() -> bool:
	return not _search.text.is_empty() or _category.selected > 0 or _only_favourites.button_pressed


## Selects the picked entry in the list, unfolding its groups.
func _show_picked() -> void:
	var item: TreeItem = _items.get(picked)
	if item == null:
		_tree.deselect_all()
		return
	_is_filling = true
	item.uncollapse_tree()
	item.select(TITLE_COLUMN)
	_tree.scroll_to_item(item, true)
	_is_filling = false


func _fold_all(folded: bool) -> void:
	for group: TreeItem in _tree.get_root().get_children():
		group.collapsed = folded


func _on_item_selected() -> void:
	if _is_filling:
		return
	var entry: AnimationEntry = _tree.get_selected().get_metadata(TITLE_COLUMN)
	if entry != picked:
		pick(entry)


func _on_item_collapsed(item: TreeItem) -> void:
	if not _is_filling and not _is_filtered():
		_folded[item.get_metadata(TITLE_COLUMN)] = item.collapsed


func _on_search_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_down", true):
		pick_next(1)
	elif event.is_action_pressed(&"ui_up", true):
		pick_next(-1)
	elif event.is_action_pressed(&"ui_text_submit"):
		if picked not in _listed:
			pick_next()
		_tree.grab_focus()
	elif event.is_action_pressed(&"ui_cancel"):
		_search.clear()
		_refill()
		_tree.grab_focus()
	else:
		return
	_search.accept_event()


func _save() -> void:
	var saved := ConfigFile.new()
	saved.set_value(SAVE_SECTION, "favourites", _favourites)
	saved.set_value(SAVE_SECTION, "last", picked.animation if picked else &"")
	saved.save(SAVE_PATH)
