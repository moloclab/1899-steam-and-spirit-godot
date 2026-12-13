extends RefCounted
## Indicizza stanze ed episodi e legge le definizioni dalle rispettive scene.
const Definition = preload("res://scripts/data/episode_definition.gd")
const Definitions = preload("res://scripts/data/scene_definitions.gd")
## Le modalità aggiunte dal porting associano un ID persistente a una scena Character.
static var PLAYER_MODES: Dictionary[String, String] = {"diver": "res://scenes/characters/diver.tscn", "normal": "res://scenes/characters/churchill.tscn"}
const DEFAULT_EPISODE := "ep01"
const COMMON_DICTIONARY := "res://assets/dictionaries/common/dictionary.json"
const EPISODES := {
	"ep01": "res://scenes/episodes/ep01/ep01.tscn"
}
const ROOM_SCENES := {
	"ep01_cabin": "res://scenes/rooms/ep01_cabin.tscn",
	"ep01_corridor": "res://scenes/rooms/ep01_corridor.tscn",
	"ep01_barracks": "res://scenes/rooms/ep01_barracks.tscn",
	"ep01_bathroom": "res://scenes/rooms/ep01_bathroom.tscn",
	"ep01_study": "res://scenes/rooms/ep01_study.tscn",
	"ep01_lower_deck": "res://scenes/rooms/ep01_lower_deck.tscn",
	"ep01_laboratory": "res://scenes/rooms/ep01_laboratory.tscn",
	"ep01_kitchen": "res://scenes/rooms/ep01_kitchen.tscn",
	"ep01_bridge": "res://scenes/rooms/ep01_bridge.tscn",
	"ep01_finale": "res://scenes/rooms/ep01_finale.tscn"
}
static var _episodes: Dictionary = {}

static var _rooms: Dictionary = {}
static var ROOMS: Dictionary:
	get:
		if _rooms.is_empty():
			for id in ROOM_SCENES:
				_rooms[id] = Definitions.property(ROOM_SCENES[id], "definition")
		return _rooms

## Restituisce null per un ID sconosciuto, prima di tentare caricamenti o transizioni.
static func get_room(room_id: String):
	return ROOMS.get(room_id)

static func get_episode(episode_id: String) -> Definition:
	if not EPISODES.has(episode_id):
		return null
	if _episodes.has(episode_id):
		return _episodes[episode_id]
	var definition = Definitions.property(EPISODES[episode_id], "definition")
	if not definition is Definition or definition.episode_id != episode_id:
		push_error("Definizione episodio non valida: " + episode_id)
		return null
	_episodes[episode_id] = definition
	return definition
