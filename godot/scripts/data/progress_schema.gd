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

## Dati degli enigmi dichiarati per ambito e campo. Le stanze future aggiungeranno qui i propri schemi.
## Ogni campo dichiara type, default e, per i numeri, min/max; enum limita le stringhe quando presente.
const DATA := {
	"ep01_corridor": {
		"case_open": {"type": "bool", "default": false},
		"cut": {"type": "bool", "default": false},
		"helmet_taken": {"type": "bool", "default": false}
	},
	"ep01_barracks": {
		"talked": {"type": "bool", "default": false},
		"won": {"type": "bool", "default": false},
		"lost": {"type": "bool", "default": false},
		"dropped": {"type": "bool", "default": false},
		"unlocked": {"type": "bool", "default": false},
		"mirror": {"type": "bool", "default": false},
		"vent": {"type": "bool", "default": false}
	},
	"ep01_study": {
		"open": {"type": "bool", "default": false},
		"x": {"type": "int", "default": 548, "min": 508, "max": 676},
		"y": {"type": "int", "default": 64, "min": 44, "max": 120}
	},
	"ep01_laboratory": {
		"delivered": {"type": "bool", "default": false},
		"searching": {"type": "bool", "default": false},
		"helmet": {"type": "bool", "default": false},
		"boots": {"type": "bool", "default": false},
		"suit": {"type": "bool", "default": false},
		"water1": {"type": "int", "default": 8, "min": 0, "max": 27},
		"water2": {"type": "int", "default": 3, "min": 0, "max": 27},
		"water3": {"type": "int", "default": 15, "min": 0, "max": 27},
		"water4": {"type": "int", "default": 1, "min": 0, "max": 27},
		"water5": {"type": "int", "default": 0, "min": 0, "max": 27}
	},
	"ep01_kitchen": {
		"broken": {"type": "bool", "default": false},
		"recipe": {"type": "bool", "default": false},
		"bitumen": {"type": "bool", "default": false},
		"suit": {"type": "bool", "default": false},
		"finished": {"type": "bool", "default": false}
	},
	"ep01_bridge": {
		"talked": {"type": "bool", "default": false},
		"distracted": {"type": "bool", "default": false},
		"page": {"type": "bool", "default": false},
		"warned": {"type": "bool", "default": false}
	}
}

## Ogni partita riceve valori iniziali indipendenti dalle risorse condivise.
static func data_defaults(schema: Dictionary = DATA) -> Dictionary:
	var result := {}
	for scope in schema:
		result[scope] = {}
		for key in schema[scope]:
			result[scope][key] = schema[scope][key].default
	return result

## JSON decodifica numeri come float: per gli interi escludiamo frazioni, valori infiniti e booleani.
static func accepts_data(scope: String, key: String, value: Variant, schema: Dictionary = DATA) -> bool:
	if not schema.has(scope) or not schema[scope].has(key):
		return false
	var spec: Dictionary = schema[scope][key]
	match spec.type:
		"int", "float":
			if not (value is int or value is float) or not is_finite(float(value)):
				return false
			if spec.type == "int" and float(value) != floorf(float(value)):
				return false
			return value >= spec.min and value <= spec.max
		"bool":
			return value is bool
		"string":
			return value is String and value.length() <= spec.get("max_length", 256) and (not spec.has("enum") or value in spec.enum)
	return false

## I campi assenti ricevono il default; ID, tipi o valori sconosciuti invalidano tutto il blocco.
## Il risultato esplicito distingue un blocco valido vuoto da un errore.
static func normalize_data(data: Variant, schema: Dictionary = DATA) -> Dictionary:
	if not data is Dictionary:
		return {"valid": false}
	var result := data_defaults(schema)
	for scope in data:
		if not scope is String or not schema.has(scope) or not data[scope] is Dictionary:
			return {"valid": false}
		for key in data[scope]:
			var value: Variant = data[scope][key]
			if not key is String or not accepts_data(scope, key, value, schema):
				return {"valid": false}
			if schema[scope][key].type == "int":
				value = int(value)
			elif schema[scope][key].type == "float":
				value = float(value)
			result[scope][key] = value
	return {"valid": true, "data": result}
