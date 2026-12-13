extends RefCounted
## Carica una stanza alla volta e applica camera e configurazione senza regole specifiche della cabina.
const WorldCatalog = preload("res://scripts/data/world_catalog.gd")
const Room = preload("res://scripts/world/room.gd")
const Character = preload("res://scripts/world/character.gd")
const SceneSubjectScript = preload("res://scripts/world/scene_subject.gd")
var current_room: Room
var actor: Character
var _paused_speeds: Dictionary = {}
var _paused := false
var _previous_process_mode := Node.PROCESS_MODE_INHERIT
var _camera_x := 0.0
var _follow_player := true
var _shake_remaining := 0.0
var _shake_force := 0.0
var _shake_offset := Vector2.ZERO

## Il caricamento resta sincrono. La vecchia scena viene sostituita solo dopo aver preparato la nuova.
func load_room(state, host: Control) -> bool:
	var definition = WorldCatalog.get_room(state.room)
	if definition == null:
		return false
	var scene: PackedScene = load(definition.scene_path)
	if scene == null:
		return false
	var room = scene.instantiate()
	if not room is Room or room.definition != definition:
		room.free()
		push_error("Definizione incoerente nella scena: " + definition.scene_path)
		return false
	var player_scene: PackedScene = load(WorldCatalog.PLAYER_MODES.get(state.player_mode, ""))
	var next_actor = player_scene.instantiate() if player_scene != null else null
	if not next_actor is Character:
		if next_actor != null:
			next_actor.free()
		room.free()
		return false
	if is_instance_valid(current_room):
		current_room.get_parent().remove_child(current_room)
		current_room.queue_free()
	_paused_speeds.clear()
	_paused = false
	_follow_player = true
	_shake_remaining = 0.0
	_shake_offset = Vector2.ZERO
	current_room = room
	current_room.scale = Vector2.ONE * definition.visual_scale
	host.add_child(current_room)
	actor = next_actor
	current_room.add_child(actor)
	state.player_x = definition.clamp_x(state.player_x)
	actor.character_id = "player"
	actor.place(state.player_x, state.player_y)
	# Applica il verso dell'ingresso, oppure quello ripristinato dal salvataggio, prima degli eventi.
	actor.flip_h = state.player_flip_h
	# La patina appartiene alla stanza: ne segue scala e scorrimento sopra al personaggio.
	var grime := TextureRect.new()
	grime.name = "WorldGrime"
	grime.position.y = definition.camera_top
	grime.texture = preload("res://assets/graphics/ui/hover.png")
	grime.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grime.stretch_mode = TextureRect.STRETCH_SCALE
	# Copre tutta la larghezza del fondale mantenendo l'altezza visibile del pannello.
	grime.size = Vector2(definition.width, host.size.y / definition.visual_scale)
	grime.z_index = 2
	# Il velo lascia passare clic e touch al contenitore della stanza.
	grime.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grime_material := CanvasItemMaterial.new()
	grime_material.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	grime.material = grime_material
	current_room.add_child(grime)
	position_world(host.size.x)
	return true

## Una stanza stretta viene centrata; una larga segue il personaggio entro i bordi del fondale.
func position_world(view_width: float) -> void:
	var definition: Resource = current_room.definition
	var scaled_width: float = definition.width * definition.visual_scale
	var offset: float = (view_width - scaled_width) / 2.0
	if scaled_width > view_width:
		offset = clampf(view_width / 2.0 - (actor.current_x if _follow_player else _camera_x) * definition.visual_scale, view_width - scaled_width, 0)
	# Anche durante lo scorrimento la stanza resta allineata ai pixel dello schermo.
	current_room.position = Vector2(roundf(offset), -roundf(definition.camera_top * definition.visual_scale)) + _shake_offset

## Cerca nuovamente il bersaglio all'arrivo: un oggetto nascosto o rimosso non può agire.
func find_hotspot(hotspot_id: String) -> Hotspot:
	# La ricerca appartiene alla stanza, che mantiene la cache e controlla la visibilità corrente.
	return current_room.find_hotspot(hotspot_id)

## Gli attori della stanza possono partecipare alle sequenze usando un ID indipendente dal nodo.
func character(character_id: String) -> Character:
	if character_id == "player":
		return actor
	for node in current_room.find_children("*", "AnimatedSprite2D", true, false):
		if node is Character and node.character_id == character_id:
			return node
	return null

## Risolve il soggetto di un'azione nella stanza corrente senza conservare nodi differiti.
func subject(subject_id: String) -> Node2D:
	var person := character(subject_id)
	if person != null:
		return person
	return current_room.find_subject(subject_id)

## Risolve lo speaker nella stanza corrente senza conservare nodi dopo una transizione.
func speech_target(speaker_key: String) -> Node2D:
	if actor.speaker_key == speaker_key:
		return actor
	for node in current_room.find_children("*", "AnimatedSprite2D", true, false):
		if node is Character and node.speaker_key == speaker_key:
			return node
	for hotspot in current_room.hotspots():
		if hotspot.speaker_key == speaker_key:
			return hotspot
	for node in current_room.find_children("*", "Node2D", true, false):
		if node is SceneSubjectScript and node.speaker_key == speaker_key:
			return node
	return null

## Il menu sospende anche le animazioni: un'azione non termina mentre la sequenza è in pausa.
func pause_animations(paused: bool) -> void:
	if _paused == paused:
		return
	_paused = paused
	if paused:
		_previous_process_mode = current_room.process_mode
		current_room.process_mode = Node.PROCESS_MODE_DISABLED
		for node in current_room.find_children("*", "", true, false):
			if node is AnimatedSprite2D or node is AnimationPlayer or node is CPUParticles2D or node is GPUParticles2D:
				_paused_speeds[node] = node.speed_scale
				node.speed_scale = 0.0
	else:
		current_room.process_mode = _previous_process_mode
		for node in _paused_speeds:
			if is_instance_valid(node):
				node.speed_scale = _paused_speeds[node]
		_paused_speeds.clear()

## Gli oggetti scenici possono usare SpriteFrames oppure una timeline AnimationPlayer.
func animation_target(subject_id: String) -> Node:
	var node := subject(subject_id)
	if node is AnimatedSprite2D:
		return node
	if node == null:
		return null
	var timeline := node.get_node_or_null("AnimationPlayer")
	return timeline if timeline is AnimationPlayer else node.get_node_or_null("Visual")

## Risolve lo sprite orientabile separatamente dalla timeline delle proprietà.
func facing_target(subject_id: String) -> Node:
	var node := subject(subject_id)
	if node is AnimatedSprite2D or node is Sprite2D:
		return node
	return node.get_node_or_null("Visual") if node != null else null

## La nuova modalità mantiene il punto dei piedi anche se cambia la dimensione dello sprite.
func set_player_mode(state, mode: String) -> bool:
	if not WorldCatalog.PLAYER_MODES.has(mode):
		return false
	if state.player_mode == mode:
		return true
	var scene: PackedScene = load(WorldCatalog.PLAYER_MODES[mode])
	if scene == null:
		return false
	var replacement = scene.instantiate()
	if not replacement is Character:
		replacement.free()
		return false
	var center := actor.current_x
	var feet := actor.position.y + actor.height
	var facing := actor.flip_h
	actor.get_parent().remove_child(actor)
	actor.queue_free()
	actor = replacement
	current_room.add_child(actor)
	actor.character_id = "player"
	actor.place(center, feet)
	actor.flip_h = facing
	state.player_mode = mode
	return true

## I limiti dinamici appartengono alla stanza e vengono rivalutati a ogni richiesta.
func walk_x(state, x: float) -> float:
	var bounds: Vector2 = current_room.walk_bounds(state)
	return clampf(x, bounds.x, bounds.y)

## La camera cinematica resta indipendente dal punto in cui si trova il giocatore.
func set_camera(x: float, follow_player: bool) -> void:
	_camera_x = x
	_follow_player = follow_player

## Lo scuotimento aggiunge un offset alla camera senza distruggere lo scorrimento esistente.
func shake(force: float, seconds: float) -> void:
	_shake_force = force
	_shake_remaining = seconds
	_shake_offset = Vector2.ZERO

## Aggiornamento runtime chiamato solo fuori dalla pausa; le scene gestiscono i propri timer e tween.
func tick(delta: float) -> void:
	_shake_remaining = maxf(0.0, _shake_remaining - delta)
	_shake_offset = Vector2(randf_range(-_shake_force, _shake_force), randf_range(-_shake_force, _shake_force)).round() if _shake_remaining > 0 else Vector2.ZERO

## Ogni soggetto scenico può contenere un emettitore nativo nel figlio Particles.
func particle_target(subject_id: String) -> Node:
	var node := subject(subject_id)
	return node.get_node_or_null("Particles") if node != null else null
