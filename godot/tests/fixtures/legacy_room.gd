extends "res://scripts/world/room.gd"
## Ambiente tecnico non registrato nel gioco: prova contratti generali senza portare stanze legacy.
var movement_allowed := true
var bounds := Vector2(40, 250)
var entries_seen: Array[Dictionary] = []
var pulses := 0
var tween_pulses := 0

## Timer e tween appartengono alla stanza e devono fermarsi e riprendere con il menu.
func _ready() -> void:
	super._ready()
	$AmbientTimer.timeout.connect(func(): pulses += 1)
	var cycle := create_tween().set_loops()
	cycle.tween_callback(func(): tween_pulses += 1)
	cycle.tween_interval(0.04)

## Il ripristino ricostruisce solo la scena; gli effetti di ingresso sono già nel salvataggio.
func on_enter(state: State, entry: String, restoring: bool) -> Array[Row]:
	entries_seen.append({"entry": entry, "restoring": restoring})
	if restoring:
		return []
	return [row([change_data("test", "visits", state.get_data("test", "visits") + 1)], false)]

## I limiti possono dipendere dai progressi; la fixture li controlla esplicitamente.
func walk_bounds(_state: State) -> Vector2:
	return bounds

## Una modalità immobile conserva esame e interazione.
func can_walk(_state: State) -> bool:
	return movement_allowed

## Il bersaglio lontano si usa dal bordo raggiungibile, senza tentare di attraversare la barriera.
func approach_x(_state: State, _hotspot: Hotspot, _actor, _examining: bool, _item_id: String) -> float:
	return 160.0

## Un attraversamento può avviare una sequenza narrativa una sola volta.
func on_walk(state: State, previous: float, current: float) -> Array[Row]:
	if previous < 180 and current >= 180 and state.get_data("test", "crossings") == 0:
		return [row([change_data("test", "crossings", 1)], false)]
	return []
