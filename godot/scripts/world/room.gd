extends Node2D
## La stanza conserva i riferimenti ai propri hotspot, inclusi quelli in contenitori annidati.
const Definition = preload("res://scripts/data/room_definition.gd")
const State = preload("res://scripts/game_state.gd")
const Step = preload("res://scripts/actions/action_step.gd")
const Row = preload("res://scripts/actions/action_row.gd")
const ItemDefinition = preload("res://scripts/data/item_definition.gd")
## Metadati usati da ingressi, movimento e catalogo delle stanze.
@export var definition: Definition
## Le definizioni inventario appartengono alla stanza di origine, anche quando non è caricata.
@export var inventory_definitions: Array[ItemDefinition] = []
## Gli hotspot sono definiti nella scena e raccolti al caricamento; cambia soltanto la visibilità.
var _cached_hotspots: Array[Node2D] = []

## Raggruppa azioni simultanee; il requisito viene letto soltanto quando la riga parte.
## Con confirm false la riga avanza da sola, conservando comunque le attese bloccanti.
func row(steps: Array[Step], confirm: bool = true, condition: Callable = Callable()) -> Row:
	return Row.of(steps, condition, confirm)

## Accoda una battuta con il soggetto esplicito prima della chiave del testo.
func say(subject: String, key: String) -> Step:
	return Step.say(subject, key)

## Accoda una posa con soggetto esplicito; soltanto le animazioni finite possono richiedere l'attesa.
func sprite_to(subject: String, animation: String, wait: bool = false) -> Step:
	return Step.animate(subject, animation, wait)

## Accoda il cammino del soggetto esplicito fino al bordo o al centro di un hotspot.
func walk_to(subject: String, hotspot: String, center: bool = false) -> Step:
	return Step.walk_to(subject, hotspot, center)

## Rimuove un oggetto dall'inventario soltanto quando viene eseguita la riga.
func leave_obj(item: String) -> Step:
	return Step.leave_obj(item)

## Aggiunge un oggetto all'inventario soltanto quando viene eseguita la riga.
func add_obj(item: String) -> Step:
	return Step.add_obj(item)

## Una scoperta opzionale aggiorna il contatore senza diventare un oggetto utilizzabile.
func collect_secret(episode: String, secret_id: String) -> Step:
	return Step.collect_secret(episode, secret_id)

## Cambia stanza durante l'esecuzione; il passaggio deve occupare una riga propria.
func change_room(room_id: String, entry_id: String = "default") -> Step:
	return Step.change_room(room_id, entry_id)

## Cambia un progresso soltanto quando viene eseguita la riga, usando lo schema dello stato.
func change_status(scope: String, object_id: String, object_status: String) -> Step:
	return Step.change_status(scope, object_id, object_status)

## Le battute iniziali usano lo stesso motore delle interazioni; la stanza può aggiungere pose.
func introduction(keys: Array[String]) -> Array[Row]:
	var rows: Array[Row] = []
	for key in keys:
		rows.append(row([say("player", key)]))
	return rows

## Delega l'esame all'hotspot; le stanze possono specializzare le descrizioni narrative.
func examine(state: State, hotspot_id: String) -> Array[Row]:
	var hotspot := find_hotspot(hotspot_id)
	return hotspot.examine(state) if hotspot != null else []

## Delega le interazioni comuni all'hotspot, compreso l'eventuale uso di un oggetto.
func interact(state: State, hotspot_id: String, item_id: String = "") -> Array[Row]:
	var hotspot := find_hotspot(hotspot_id)
	return hotspot.interact(state, item_id) if hotspot != null else []

## La ricerca esclude anche gli oggetti nascosti da un antenato o già rimossi.
func find_hotspot(hotspot_id: String) -> Hotspot:
	for hotspot in hotspots():
		if hotspot.hotspot_id == hotspot_id:
			return hotspot
	return null

## Ripristina anche gli oggetti nascosti, poi le sottoclassi aggiornano le proprie varianti.
func sync_from_state(state: State) -> void:
	for hotspot in hotspots(false):
		hotspot.sync_from_state(state)

## Registra una sola volta anche gli hotspot in contenitori, verificando gli ID della stanza.
func _ready() -> void:
	var ids := {}
	for node in find_children("*", "", true, false):
		if node is Hotspot:
			if node.hotspot_id.is_empty() or ids.has(node.hotspot_id) or node.hotspot_id == "player":
				push_error("ID hotspot vuoto o duplicato in %s: %s" % [definition.room_id, node.hotspot_id])
			ids[node.hotspot_id] = true
			_cached_hotspots.append(node)
		elif node is SceneSubject:
			if node.subject_id.is_empty() or ids.has(node.subject_id) or node.subject_id == "player":
				push_error("ID soggetto vuoto o duplicato in %s: %s" % [definition.room_id, node.subject_id])
			ids[node.subject_id] = true

## La lista resta stabile; visibilità e validità vengono rivalutate a ogni richiesta.
func hotspots(visible_only: bool = true) -> Array[Node2D]:
	var result: Array[Node2D] = []
	for hotspot in _cached_hotspots:
		if is_instance_valid(hotspot) and not hotspot.is_queued_for_deletion() \
			and is_ancestor_of(hotspot) and (not visible_only or hotspot.is_visible_in_tree()):
			result.append(hotspot)
	return result

## Prepara eventi d'ingresso dopo la sincronizzazione; il ripristino non ripete gli effetti narrativi.
func on_enter(_state: State, _entry_id: String, _restoring: bool) -> Array[Row]:
	return []

## Le stanze possono restringere la corsia in base agli enigmi senza modificare il motore.
func walk_bounds(_state: State) -> Vector2:
	return Vector2(definition.walk_margin, definition.width - definition.walk_margin)

## Blocca il movimento libero e l'avvicinamento, lasciando possibili esame e interazione.
func can_walk(_state: State) -> bool:
	return true

## Offre una posizione alternativa per bersagli remoti o dietro una barriera.
func approach_x(_state: State, hotspot: Hotspot, actor, _examining: bool, _item_id: String) -> float:
	return actor.approach_position(hotspot)

## Gli eventi attraversati durante il cammino libero restano regole narrative della stanza.
func on_walk(_state: State, _previous_x: float, _current_x: float) -> Array[Row]:
	return []

## Le sequenze risolvono anche soggetti nascosti; la selezionabilità resta responsabilità degli hotspot.
func find_subject(subject_id: String) -> Node2D:
	for node in hotspots(false):
		if node.hotspot_id == subject_id:
			return node
	for node in find_children("*", "Node2D", true, false):
		if node is SceneSubject and node.subject_id == subject_id:
			return node
	return null

## Comandi comuni: la stanza prepara dati, il runner applica gli effetti durante la sequenza.
func move_to(subject: String, destination: Vector2, seconds: float = 0.0) -> Step:
	return Step.move_to(subject, destination, seconds)

## Guarda in una direzione senza avviare un nuovo cammino.
func face_to(subject: String, left: bool) -> Step:
	return Step.face_to(subject, left)

## Mostra un soggetto già presente nella scena, compresi quelli non selezionabili.
func show_obj(subject: String, visible_now: bool = true) -> Step:
	return Step.visibility(subject, visible_now)

## Aggiorna un dato tipizzato soltanto all'esecuzione della riga.
func change_data(scope: String, key: String, value: Variant) -> Step:
	return Step.change_data(scope, key, value)

## Gli indicatori durano fino alla prossima interazione e ignorano il mouse.
func show_hotspots() -> void:
	clear_hotspots()
	for hotspot in hotspots():
		var marker := Polygon2D.new()
		marker.name = "HotspotHint"
		marker.set_meta("hotspot_hint", true)
		marker.position = hotspot.hit_size / 2.0
		marker.polygon = PackedVector2Array([Vector2(0, -4), Vector2(4, 0), Vector2(0, 4), Vector2(-4, 0)])
		marker.color = Color("e5bf73")
		marker.z_index = 10
		hotspot.add_child(marker)

## Rimuove immediatamente gli indizi senza alterare hotspot o grafica degli oggetti.
func clear_hotspots() -> void:
	for node in find_children("*", "Polygon2D", true, false):
		if node.has_meta("hotspot_hint"):
			node.get_parent().remove_child(node)
			node.queue_free()
