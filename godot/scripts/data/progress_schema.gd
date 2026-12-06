extends RefCounted
## Ogni enigma dichiara qui valori iniziali e tipi accettati nei salvataggi.
## Le chiavi stabili appartengono a un ambito, evitando una lista di variabili globali per tutto EP01.
const SCOPES := {
	"ep01_cabin": {
		"sink_stage": {"default": 0, "min": 0, "max": 2},
		"door_unlocked": {"default": false},
		# Il comodino usa la stessa chiave, ma conserva uno stato di apertura indipendente.
		"nightstand_opened": {"default": false}
	}
}

## Traduce gli stati usati nelle sequenze nelle chiavi e nei valori dei salvataggi.
const OBJECT_STATUSES := {
	"ep01_cabin": {
		"sink": {"key": "sink_stage", "values": {"key_hidden": 0, "key_revealed": 1, "key_retrieved": 2}},
		"door": {"key": "door_unlocked", "values": {"locked": false, "unlocked": true}},
		"como": {"key": "nightstand_opened", "values": {"closed": false, "opened": true}}
	}
}

## Un oggetto o uno stato sconosciuto non produce un cambio di progresso.
static func resolve_object_status(scope: String, object_id: String, object_status: String) -> Dictionary:
	var objects: Dictionary = OBJECT_STATUSES.get(scope, {})
	var rule: Dictionary = objects.get(object_id, {})
	if rule.is_empty() or not rule.values.has(object_status):
		return {}
	return {"key": rule.key, "value": rule.values[object_status]}

## Crea dizionari indipendenti per ogni partita, senza modificare lo schema condiviso.
static func defaults() -> Dictionary:
	var result := {}
	for scope in SCOPES:
		result[scope] = {}
		for key in SCOPES[scope]:
			result[scope][key] = SCOPES[scope][key].default
	return result

## JSON rappresenta i numeri come float: accettiamo interi matematici nel relativo intervallo.
static func accepts(scope: String, key: String, value: Variant) -> bool:
	if not SCOPES.has(scope) or not SCOPES[scope].has(key):
		return false
	var rule: Dictionary = SCOPES[scope][key]
	if rule.default is bool:
		return value is bool
	return (value is int or value is float) and is_finite(float(value)) \
		and value == floor(value) and value >= rule.min and value <= rule.max

## Valida anche chiavi sconosciute; gli ambiti assenti ricevono invece i valori iniziali.
## Questo consente di aggiungere enigmi senza invalidare i salvataggi della stessa versione.
static func normalize(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var result := defaults()
	for scope in data:
		if not scope is String or not SCOPES.has(scope) or not data[scope] is Dictionary:
			return {}
		for key in data[scope]:
			if not key is String or not accepts(scope, key, data[scope][key]):
				return {}
			result[scope][key] = data[scope][key] if data[scope][key] is bool else int(data[scope][key])
	return result
