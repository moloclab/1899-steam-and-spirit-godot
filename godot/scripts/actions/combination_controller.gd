extends Node
## Base delle scene combo: le regole narrative particolari si scrivono nello script dell'episodio.
const Recipe = preload("res://scripts/data/combination_definition.gd")
const Items = preload("res://scripts/data/item_catalog.gd")
const Row = preload("res://scripts/actions/action_row.gd")
const Step = preload("res://scripts/actions/action_step.gd")
@export var combination_definitions: Array[Recipe] = []

## La partita contiene stanza, progressi e inventario; nessuna dipendenza da UI o nodi della stanza.
func actions(state, first: String, second: String) -> Array[Row]:
	if first == second or not state.has_item(first) or not state.has_item(second):
		return [Row.of([Step.say("player", "common.cannot_use")], Callable(), false)]
	var recipe = Items.combination(first, second)
	if recipe == null:
		return [Row.of([Step.say("player", "common.cannot_combine")], Callable(), false)]
	return recipe.prepare(state)
