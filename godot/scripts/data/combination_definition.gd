extends Resource
## Ricetta comune per combinazioni simmetriche, modificabile nell'Inspector.
## Le ricette preparano sequenze; le regole narrative particolari appartengono allo script combo dell’episodio.
@export var ingredients: Array[String] = []
@export var consumed: Array[String] = []
@export var results: Array[String] = []
const Step = preload("res://scripts/actions/action_step.gd")
const Row = preload("res://scripts/actions/action_row.gd")
const Sequence = preload("res://scripts/actions/action_sequence.gd")
## Una sequenza opzionale descrive la risposta narrativa; consumi e risultati precedono le sue righe.
@export var sequence: Sequence
@export var response_key := "common.cannot_combine"

## Compatibilità per chiamanti sincroni di ricette semplici. Il gioco usa prepare() e il runner.
## Le ricette narrative non sono eseguibili da questa API, perché richiedono il coordinatore.
func apply(state) -> String:
	if sequence != null:
		return "common.cannot_use"
	for item in ingredients:
		if not state.has_item(item):
			return "common.cannot_use"
	for item in consumed:
		state.remove_item(item)
	for item in results:
		state.add_item(item)
	return response_key

## Pianifica senza mutazioni: il runner applica consumi e risultati e rivaluta gli ingredienti.
func prepare(state) -> Array[Row]:
	var available := func() -> bool:
		for item in ingredients:
			if not state.has_item(item):
				return false
		return true
	var effects: Array[Step] = []
	for item in consumed:
		effects.append(Step.leave_obj(item))
	for item in results:
		effects.append(Step.add_obj(item))
	var rows: Array[Row] = []
	if sequence != null and not sequence.rows.is_empty():
		rows.append(Row.of(effects, available, false))
		rows.append_array(sequence.rows)
	else:
		effects.append(Step.say("player", response_key))
		rows.append(Row.of(effects, available, false))
	return rows
