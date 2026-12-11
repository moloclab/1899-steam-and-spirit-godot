extends RefCounted
## Conserva soltanto gli achievement completati, indipendentemente dal salvataggio della partita.
const Catalog = preload("res://scripts/data/secret_catalog.gd")
const PROFILE_PATH := "user://achievements.json"
var unlocked: Array[String] = []
var path: String

## Il percorso esplicito permette ai test di usare un profilo separato da quello del giocatore.
func _init(profile_path: String = PROFILE_PATH) -> void:
	path = profile_path

## Un profilo non valido non sostituisce gli achievement già presenti in memoria.
func load_profile() -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var parser := JSON.new()
	var error := parser.parse(file.get_as_text())
	file.close()
	if error != OK or not parser.data is Dictionary:
		return ERR_FILE_CORRUPT
	var data: Dictionary = parser.data
	if data.get("version") != 1 or not data.get("unlocked") is Array:
		return ERR_FILE_CORRUPT
	var loaded: Array[String] = []
	for episode in data.unlocked:
		if not episode is String or not Catalog.EPISODES.has(episode) or episode in loaded:
			return ERR_FILE_CORRUPT
		loaded.append(episode)
	unlocked = loaded
	return OK

## Registra un traguardo una sola volta, sostituendo il file solo dopo una scrittura riuscita.
func unlock(episode: String) -> Error:
	if not Catalog.EPISODES.has(episode):
		return ERR_INVALID_PARAMETER
	# Rilegge il profilo per conservare altri sblocchi e non sovrascrivere un file corrotto.
	var load_error := load_profile()
	if load_error not in [OK, ERR_FILE_NOT_FOUND]:
		return load_error
	if episode in unlocked:
		return OK
	var updated := unlocked.duplicate()
	updated.append(episode)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version": 1, "unlocked": updated}, "\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path))
	if error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return error
	unlocked.assign(updated)
	return OK
