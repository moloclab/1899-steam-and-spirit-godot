extends RefCounted
## Elenca gli stati ammessi per ogni oggetto della stanza. Il primo è quello iniziale.
const SCOPES := {
	"ep01_cabin": {
		"sink": ["key_hidden", "key_revealed", "key_retrieved"],
		"door": ["locked", "unlocked"],
		"como": ["closed", "opened"]
	}
}

## Crea dizionari indipendenti per ogni partita.
static func defaults() -> Dictionary:
	var result := {}
	for scope in SCOPES:
		result[scope] = {}
		for object_id in SCOPES[scope]:
			result[scope][object_id] = SCOPES[scope][object_id][0]
	return result

## Gioco e salvataggi accettano solo gli stati nominati per l'oggetto.
static func accepts(scope: String, object_id: String, object_status: Variant) -> bool:
	if not object_status is String:
		return false
	var objects: Dictionary = SCOPES.get(scope, {})
	return object_status in objects.get(object_id, [])

## Scarta progressi non validi e assegna lo stato iniziale agli oggetti assenti.
static func normalize(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var result := defaults()
	for scope in data:
		if not scope is String or not SCOPES.has(scope) or not data[scope] is Dictionary:
			return {}
		var saved_objects: Dictionary = data[scope]
		for object_id in saved_objects:
			var object_status: Variant = saved_objects[object_id]
			if not object_id is String or not accepts(scope, object_id, object_status):
				return {}
			result[scope][object_id] = object_status
	return result
