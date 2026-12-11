extends RefCounted
## Stato persistente indipendente dalle scene e dal formato dei salvataggi.
const Items = preload("res://scripts/data/item_catalog.gd")
const WorldCatalog = preload("res://scripts/data/world_catalog.gd")
const Progress = preload("res://scripts/data/progress_schema.gd")
const Secrets = preload("res://scripts/data/secret_catalog.gd")

## Le scoperte appartengono alla partita e non occupano slot nell'inventario.
var secrets: Dictionary = {}

## collected registra la raccolta definitiva; un oggetto consumato non riappare nella stanza.
var inventory: Array[String] = []
var collected: Array[String] = []
var progress: Dictionary = Progress.defaults()
## Dati degli enigmi separati dagli stati nominati; lo schema resta condiviso e immutabile.
var data_schema: Dictionary = Progress.DATA
var puzzle_data: Dictionary = {}
## Modalità persistente; le scene ammesse sono definite dal catalogo del mondo.
var player_mode := "normal"
## La lingua della partita viene sincronizzata dal servizio testi e ripristinata dal salvataggio.
var language := "it"
## ID del brano dell’episodio; vuoto seleziona il sottofondo predefinito.
var music_track := ""
var music_silent := false
## L'ingresso è contesto runtime, ricostruito alla transizione e non serializzato.
var entry_id := "default"
var room := ""
var player_x := 0.0
var player_y := 0.0
## Il verso iniziale viene dall'ingresso; durante la partita segue il personaggio effettivo.
var player_flip_h := false
var episode_id: String:
	get:
		var definition = WorldCatalog.get_room(room)
		return definition.episode_id if definition != null else ""

## La posizione iniziale appartiene all'ingresso della stanza configurata nell'episodio.
func _init(starting_episode: String = WorldCatalog.DEFAULT_EPISODE, puzzle_schema: Dictionary = Progress.DATA) -> void:
	data_schema = puzzle_schema.duplicate(true)
	puzzle_data = Progress.data_defaults(data_schema)
	var episode = WorldCatalog.get_episode(starting_episode)
	if episode == null:
		push_error("Episodio iniziale sconosciuto: " + starting_episode)
		return
	var definition = WorldCatalog.get_room(episode.initial_room)
	if definition == null or definition.episode_id != starting_episode:
		push_error("Stanza iniziale non valida per l'episodio: " + starting_episode)
		return
	enter_room(episode.initial_room, episode.initial_entry)

## Legge lo stato nominato dell'oggetto. Un oggetto sconosciuto restituisce una stringa vuota.
func get_status(scope: String, object_id: String) -> String:
	var objects: Dictionary = progress.get(scope, {})
	return objects.get(object_id, "")

## Modifica immediatamente lo stato nominato, se è previsto per l'oggetto.
func set_status(scope: String, object_id: String, object_status: String) -> bool:
	if not Progress.accepts(scope, object_id, object_status):
		push_error("Stato oggetto non valido: %s.%s → %s" % [scope, object_id, object_status])
		return false
	progress[scope][object_id] = object_status
	return true

## Tutte le aggiunte passano dal catalogo: nessun ID sconosciuto entra nell'inventario.
## Per i raccoglibili registra anche la raccolta definitiva e ne impedisce la ripetizione.
func add_item(item: String) -> bool:
	if not Items.has_item(item) or has_item(item):
		return false
	if Items.ITEMS[item].collectible:
		if item in collected:
			return false
		collected.append(item)
	inventory.append(item)
	return true

## Rimuove soltanto il possesso attuale, preservando la memoria della raccolta.
func remove_item(item: String) -> void:
	inventory.erase(item)

## Espone il controllo del possesso senza richiedere l'accesso diretto alla lista.
func has_item(item: String) -> bool:
	return item in inventory

## La ricetta decide consumi, risultati e risposta; gli ingredienti devono essere posseduti.
func combine(first: String, second: String) -> String:
	if first == second or not has_item(first) or not has_item(second):
		return "common.cannot_use"
	var recipe = Items.combination(first, second)
	return recipe.apply(self) if recipe != null else "common.cannot_combine"

## Gli ingressi hanno nomi stabili: le uscite non devono conoscere coordinate di altre stanze.
func enter_room(room_id: String, entry_id: String) -> bool:
	var definition = WorldCatalog.get_room(room_id)
	if definition == null or not definition.entries.has(entry_id):
		push_error("Ingresso sconosciuto: %s/%s" % [room_id, entry_id])
		return false
	if episode_id != definition.episode_id:
		music_track = ""
		music_silent = false
	room = room_id
	self.entry_id = entry_id
	var entry: Dictionary = definition.entries[entry_id]
	player_x = definition.clamp_x(entry.x)
	player_y = definition.entry_heights.get(entry_id, definition.floor_y)
	player_flip_h = entry.get("flip_h", false)
	return true

## Legge un dato dichiarato; un campo sconosciuto restituisce null.
func get_data(scope: String, key: String) -> Variant:
	return puzzle_data.get(scope, {}).get(key)

## Anche le scritture runtime usano la validazione condivisa con i salvataggi.
func set_data(scope: String, key: String, value: Variant) -> bool:
	if not Progress.accepts_data(scope, key, value, data_schema):
		return false
	if data_schema[scope][key].type == "int":
		value = int(value)
	elif data_schema[scope][key].type == "float":
		value = float(value)
	puzzle_data[scope][key] = value
	return true

## Registra una scoperta valida una sola volta; il contatore deriva dagli ID, non da incrementi liberi.
func collect_secret(episode: String, secret_id: String) -> bool:
	if not Secrets.accepts(episode, secret_id) or has_secret(episode, secret_id):
		return false
	if not secrets.has(episode):
		secrets[episode] = []
	secrets[episode].append(secret_id)
	return true

## Permette alle interazioni di riconoscere una scoperta già raccolta.
func has_secret(episode: String, secret_id: String) -> bool:
	return secret_id in secrets.get(episode, [])

## Conta soltanto le scoperte dell'episodio richiesto.
func secret_count(episode: String) -> int:
	return secrets.get(episode, []).size()
