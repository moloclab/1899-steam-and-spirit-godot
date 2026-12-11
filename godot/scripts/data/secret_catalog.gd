extends RefCounted
## Obiettivi opzionali per episodio: gli ID restano stabili anche cambiando le interazioni.
## penny_2 e penny_3 sono riservati; le rispettive interazioni devono ancora essere definite.
const EPISODES := {
	"ep01": {
		"secrets": ["penny_1", "penny_2", "penny_3"],
		"title_key": "ep01.achievement.pennies"
	}
}

## Un ID valido appartiene esclusivamente all'episodio dichiarato.
static func accepts(episode: String, secret_id: String) -> bool:
	return secret_id in EPISODES.get(episode, {}).get("secrets", [])

## Gli episodi senza obiettivi non mostrano un contatore.
static func total(episode: String) -> int:
	return EPISODES.get(episode, {}).get("secrets", []).size()

## Valida tutto il blocco prima di consegnarlo al caricamento della partita.
static func normalize(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {"valid": false}
	var result := {}
	for episode in value:
		if not episode is String or not EPISODES.has(episode) or not value[episode] is Array:
			return {"valid": false}
		var ids: Array[String] = []
		for secret_id in value[episode]:
			if not secret_id is String or not accepts(episode, secret_id) or secret_id in ids:
				return {"valid": false}
			ids.append(secret_id)
		result[episode] = ids
	return {"valid": true, "data": result}
