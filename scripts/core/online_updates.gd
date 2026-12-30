## What the game gets from the internet, once per start: the current ATP ranking (see WorldRanking)
## and whether there is a newer version of the game. Nothing about the player is sent. The options
## turn it off; then, and without a connection, the game keeps the last ranking it got. This is the
## only place where the game goes online by itself.
extends Node

## A newer version of the game was found (see new_version)
signal new_version_found

const SECTION: StringName = AppSettings.GAME_SECTION
const INTERNET_ACCESS_KEY: StringName = &"InternetAccess"

@export var ranking_url: String
## Tells the latest release of the game
@export var release_url: String
## Where the player downloads it
@export var download_page: String

## The version of the game there is to download, "" if this one is the latest or it is not known
var new_version: String = ""
var _is_started: bool = false

@onready var _ranking_request: HTTPRequest = $RankingRequest
@onready var _release_request: HTTPRequest = $ReleaseRequest


## Brings the game up to date; only the first call does something. The main menu calls it, so the
## tests and scenes run on their own stay offline and have the ranking the game comes with.
func start() -> void:
	if _is_started:
		return
	_is_started = true
	WorldRanking.apply(WorldRanking.load_saved(), GlobalGameData.get_players())
	if is_internet_allowed():
		_request()


func is_internet_allowed() -> bool:
	return PlayerConfig.get_config(SECTION, INTERNET_ACCESS_KEY, true)


## Turning it off also ends what is under way, turning it on brings the game up to date.
func set_internet_allowed(allowed: bool) -> void:
	PlayerConfig.set_config(SECTION, INTERNET_ACCESS_KEY, allowed)
	_ranking_request.cancel_request()
	_release_request.cancel_request()
	if allowed:
		_request()


func open_download_page() -> void:
	OS.shell_open(download_page)


func _request() -> void:
	_ranking_request.request(ranking_url)
	_release_request.request(release_url)


func _on_ranking_request_completed(
	result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray
) -> void:
	if not _is_success(result, response_code):
		return
	var ranking: Dictionary[String, int] = WorldRanking.parse(body.get_string_from_utf8())
	if ranking.is_empty():
		return
	WorldRanking.save(ranking)
	WorldRanking.apply(ranking, GlobalGameData.get_players())


func _on_release_request_completed(
	result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray
) -> void:
	var json := JSON.new()
	if (
		not _is_success(result, response_code)
		or json.parse(body.get_string_from_utf8()) != OK
		or not json.data is Dictionary
	):
		return
	var latest: String = str(json.data.get("tag_name", "")).trim_prefix("v")
	if GameVersion.is_newer(latest, GameVersion.current()):
		new_version = latest
		new_version_found.emit()


static func _is_success(result: int, response_code: int) -> bool:
	return result == HTTPRequest.RESULT_SUCCESS and response_code == HTTPClient.RESPONSE_OK
