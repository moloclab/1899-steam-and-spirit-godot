extends RefCounted
## Ogni clic avvia una riga della matrice, con tutte le sue azioni nello stesso frame.
## Come in EP01, la conclusione di una riga bloccante avvia automaticamente la successiva.
signal row_started
signal line_requested(text_key: String, speaker: String)
signal state_changed
signal waiting_changed(waiting: bool)
signal finished(cancelled: bool)
signal screen_requested(title_key: String, body_key: String, texture: Texture2D, return_to_menu: bool)
const Step = preload("res://scripts/actions/action_step.gd")
const Row = preload("res://scripts/actions/action_row.gd")
const State = preload("res://scripts/game_state.gd")
const Character = preload("res://scripts/world/character.gd")
const Rooms = preload("res://scripts/world/room_manager.gd")
var busy := false
var waiting_for_confirmation := false
var _rows: Array[Row] = []
var _index := 0
var _entry_inserted := false
## Ogni azione bloccante ha il proprio attore o timer, separato dalle risorse di configurazione.
var _pending: Array[Dictionary] = []
var _state: State
var _rooms: Rooms

## Copia righe e colonne senza modificare le risorse condivise dalle stanze.
func start(rows: Array[Row], state: State, rooms: Rooms) -> void:
	cancel()
	_rows.clear()
	for row in rows:
		_rows.append(Row.of(row.actions, row.condition, row.wait_for_confirmation) if row != null else null)
	_state = state
	_rooms = rooms
	_index = 0
	_entry_inserted = false
	busy = true
	_next()

## Aggiorna tutte le colonne attive e avanza solo quando sono terminate tutte.
func tick(delta: float) -> void:
	if not busy or waiting_for_confirmation:
		return
	for task in _pending.duplicate():
		var complete := false
		match task.kind:
			Step.Kind.WAIT:
				task.remaining -= delta
				complete = task.remaining <= 0
			Step.Kind.WALK, Step.Kind.ANIMATE, Step.Kind.MOVE, Step.Kind.FADE:
				if not is_instance_valid(task.actor) or task.actor.is_queued_for_deletion():
					cancel()
					return
				if task.kind == Step.Kind.WALK:
					complete = task.actor.advance(delta)
				elif task.kind == Step.Kind.MOVE:
					task.elapsed = minf(task.duration, task.elapsed + delta)
					task.actor.position = task.origin.lerp(task.destination, task.elapsed / task.duration)
					_sync_position(task.actor)
					complete = task.elapsed >= task.duration
				elif task.kind == Step.Kind.FADE:
					task.elapsed = minf(task.duration, task.elapsed + delta)
					task.actor.modulate.a = lerpf(task.origin, task.destination, task.elapsed / task.duration)
					complete = task.elapsed >= task.duration
				else:
					complete = not task.actor.is_playing()
		if complete:
			_pending.erase(task)
	if _pending.is_empty():
		_next()

## I clic durante cammini o attese vengono ignorati e non sono accodati.
func advance_dialogue() -> void:
	if busy and waiting_for_confirmation:
		waiting_for_confirmation = false
		waiting_changed.emit(false)
		_next()

## Ferma tutti i personaggi bloccanti, preservando gli effetti già applicati.
func cancel() -> void:
	if not busy:
		return
	for task in _pending:
		if task.has("actor") and is_instance_valid(task.actor):
			if task.kind == Step.Kind.WALK:
				task.actor.stop_walking()
			elif task.kind == Step.Kind.ANIMATE:
				task.actor.pause()
	_rooms.shake(0.0, 0.0)
	_finish(true)

## Valida tutta la riga prima degli effetti; uno stesso attore non può camminare e animarsi due volte.
func _validate(row: Row) -> bool:
	if row == null:
		return false
	var movements := {}
	var animations := {}
	var fades := {}
	var inventory := _state.inventory.duplicate()
	var collected := _state.collected.duplicate()
	for step in row.actions:
		if step == null:
			return false
		match step.kind:
			Step.Kind.SAY:
				var speaker := _rooms.subject(step.subject_id)
				if speaker == null or speaker.speaker_key.is_empty():
					return false
			Step.Kind.WALK, Step.Kind.MOVE:
				var actor := _rooms.character(step.subject_id) if step.kind == Step.Kind.WALK else _rooms.subject(step.subject_id)
				if actor == null or movements.has(actor):
					return false
				movements[actor] = step.kind
				if step.kind == Step.Kind.WALK:
					if not is_finite(step.target_x) or (not step.target_hotspot_id.is_empty() and _rooms.find_hotspot(step.target_hotspot_id) == null):
						return false
				elif not step.destination.is_finite() or not is_finite(step.seconds) or step.seconds < 0:
					return false
			Step.Kind.ANIMATE:
				var visual := _rooms.animation_target(step.subject_id)
				if visual == null or animations.has(visual):
					return false
				animations[visual] = true
				if visual is AnimatedSprite2D:
					if not visual.sprite_frames.has_animation(step.animation_name) or (step.wait_for_completion and visual.sprite_frames.get_animation_loop(step.animation_name)):
						return false
				elif visual is AnimationPlayer:
					if not visual.has_animation(step.animation_name) or (step.wait_for_completion and visual.get_animation(step.animation_name).loop_mode != Animation.LOOP_NONE):
						return false
				else:
					return false
			Step.Kind.FADE:
				var node := _rooms.subject(step.subject_id)
				if node == null or fades.has(node) or not is_finite(step.opacity) or step.opacity < 0 or step.opacity > 1 or not is_finite(step.seconds) or step.seconds < 0:
					return false
				fades[node] = true
			Step.Kind.FACE:
				var visual := _rooms.facing_target(step.subject_id)
				if not (visual is Sprite2D or visual is AnimatedSprite2D):
					return false
			Step.Kind.WAIT, Step.Kind.SHAKE:
				if not is_finite(step.seconds) or step.seconds < 0 or not is_finite(step.shake_force) or step.shake_force < 0:
					return false
			Step.Kind.HIDE, Step.Kind.SHOW:
				if _rooms.subject(step.subject_id) == null:
					return false
			Step.Kind.EMIT:
				var emitter := _rooms.particle_target(step.subject_id)
				if not (emitter is CPUParticles2D or emitter is GPUParticles2D):
					return false
			Step.Kind.LEAVE:
				if not step.item_id in inventory:
					return false
				inventory.erase(step.item_id)
			Step.Kind.ADD:
				if not State.Items.has_item(step.item_id) or step.item_id in inventory:
					return false
				if State.Items.ITEMS[step.item_id].collectible:
					if step.item_id in collected:
						return false
					collected.append(step.item_id)
				inventory.append(step.item_id)
			Step.Kind.CHANGE_STATUS:
				if not State.Progress.accepts(step.progress_scope, step.progress_object_id, step.progress_object_status):
					return false
			Step.Kind.COLLECT_SECRET:
				# Un ID sconosciuto invalida la riga intera prima di qualsiasi mutazione.
				if not State.Secrets.accepts(step.secret_episode, step.secret_id) or step.secret_episode != _state.episode_id:
					return false
			Step.Kind.CHANGE_DATA:
				if not State.Progress.accepts_data(step.data_scope, step.data_key, step.data_value, _state.data_schema):
					return false
			Step.Kind.PLAYER_MODE:
				# Sostituire il protagonista invalida riferimenti ad azioni simultanee: usa una riga dedicata.
				if row.actions.size() != 1 or not State.WorldCatalog.PLAYER_MODES.has(step.mode_id):
					return false
			Step.Kind.MUSIC:
				var episode = State.WorldCatalog.get_episode(_state.episode_id)
				if not step.music_id.is_empty() and not episode.music_tracks.has(step.music_id):
					return false
			Step.Kind.CAMERA:
				if not is_finite(step.target_x):
					return false
			Step.Kind.SCREEN:
				if row.actions.size() != 1 or not row.wait_for_confirmation:
					return false
			Step.Kind.CHANGE_ROOM:
				var room = State.WorldCatalog.get_room(step.destination_room)
				if row.actions.size() != 1 or room == null or not room.entries.has(step.destination_entry):
					return false
			_:
				return false
	# Camminare cambia automaticamente posa; un'animazione dello stesso attore è incompatibile.
	for actor in movements:
		if movements[actor] == Step.Kind.WALK and animations.has(actor):
			return false
	return true

## Avvia tutte le colonne prima di notificare UI e scena; le righe bloccanti finite avanzano da sole.
func _next() -> void:
	while busy:
		if _index >= _rows.size():
			_finish(false)
			return
		var row := _rows[_index]
		_index += 1
		if not _validate(row):
			cancel()
			return
		row_started.emit()
		# Una condizione scaduta esclude tutta la riga, comprese posa e battuta di successo.
		if not row.condition.is_null():
			if not row.condition.is_valid():
				cancel()
				return
			if not row.condition.call():
				line_requested.emit("common.cannot_use", "common.speaker.churchill")
				_finish(false)
				return
		var blocking := false
		var has_speech := false
		var changed := false
		var lines: Array[Dictionary] = []
		var previous_room := _state.room
		for step in row.actions:
			match step.kind:
				Step.Kind.SAY:
					lines.append({"key": step.text_key, "speaker": _rooms.subject(step.subject_id).speaker_key})
					has_speech = true
				Step.Kind.WAIT:
					blocking = true
					if step.seconds > 0:
						_pending.append({"kind": step.kind, "remaining": step.seconds})
				Step.Kind.WALK:
					var actor := _rooms.character(step.subject_id)
					var target_x := step.target_x
					if not step.target_hotspot_id.is_empty():
						var target := _rooms.find_hotspot(step.target_hotspot_id)
						# Usa la stessa sagoma della richiesta diretta, anche nei cammini narrativi al bordo.
						target_x = actor.approach_position(target, step.center_on_hotspot)
					var room_x: float = _rooms.walk_x(_state, target_x)
					var global_target: Vector2 = _rooms.current_room.to_global(Vector2(room_x, 0))
					actor.target_x = actor.get_parent().to_local(global_target).x
					actor.advance(0)
					_pending.append({"kind": step.kind, "actor": actor})
					blocking = true
				Step.Kind.ANIMATE:
					var actor := _rooms.animation_target(step.subject_id)
					actor.play(step.animation_name)
					if step.wait_for_completion:
						_pending.append({"kind": step.kind, "actor": actor})
						blocking = true
				Step.Kind.MOVE:
					var node := _rooms.subject(step.subject_id)
					if step.seconds > 0:
						_pending.append({"kind": step.kind, "actor": node, "origin": node.position, "destination": step.destination, "elapsed": 0.0, "duration": step.seconds})
					else:
						node.position = step.destination
						_sync_position(node)
					blocking = true
				Step.Kind.FADE:
					var node := _rooms.subject(step.subject_id)
					if step.seconds > 0:
						_pending.append({"kind": step.kind, "actor": node, "origin": node.modulate.a, "destination": step.opacity, "elapsed": 0.0, "duration": step.seconds})
					else:
						node.modulate.a = step.opacity
					blocking = true
				Step.Kind.FACE:
					_rooms.facing_target(step.subject_id).flip_h = step.facing_left
				Step.Kind.HIDE, Step.Kind.SHOW:
					_rooms.subject(step.subject_id).visible = step.kind == Step.Kind.SHOW and step.enabled
				Step.Kind.EMIT:
					_rooms.particle_target(step.subject_id).emitting = step.enabled
				Step.Kind.CHANGE_DATA:
					_state.set_data(step.data_scope, step.data_key, step.data_value)
					changed = true
				Step.Kind.PLAYER_MODE:
					if not _rooms.set_player_mode(_state, step.mode_id):
						cancel()
						return
					changed = true
				Step.Kind.MUSIC:
					_state.music_track = step.music_id
					_state.music_silent = not step.enabled
					changed = true
				Step.Kind.CAMERA:
					_rooms.set_camera(step.target_x, step.camera_follow_player)
				Step.Kind.SHAKE:
					_rooms.shake(step.shake_force, step.seconds)
				Step.Kind.SCREEN:
					screen_requested.emit(step.screen_title_key, step.screen_body_key, step.screen_texture, step.return_to_menu)
					has_speech = true
				Step.Kind.LEAVE:
					_state.remove_item(step.item_id)
					changed = true
				Step.Kind.ADD:
					_state.add_item(step.item_id)
					changed = true
				Step.Kind.CHANGE_STATUS:
					if _state.set_status(step.progress_scope, step.progress_object_id, step.progress_object_status):
						changed = true
				Step.Kind.COLLECT_SECRET:
					# Il ritrovamento ripetuto è innocuo e non incrementa nuovamente il totale.
					if _state.collect_secret(step.secret_episode, step.secret_id):
						changed = true
				Step.Kind.CHANGE_ROOM:
					if not _state.enter_room(step.destination_room, step.destination_entry):
						cancel()
						return
					changed = true
		# Sincronizza una volta sola, quando tutti gli effetti della riga sono applicati.
		if changed:
			state_changed.emit()
		if _entry_inserted:
			blocking = true
			_entry_inserted = false
		if previous_room != _state.room and not _pending.is_empty():
			cancel()
			return
		for line in lines:
			line_requested.emit(line.key, line.speaker)
		if not _pending.is_empty():
			return
		if blocking or row.actions.is_empty() or not row.wait_for_confirmation:
			continue
		if _index < _rows.size() or has_speech:
			waiting_for_confirmation = true
			waiting_changed.emit(true)
		else:
			_finish(false)
		return

## Libera i dati di esecuzione prima di notificare la conclusione.
func _finish(cancelled: bool) -> void:
	busy = false
	waiting_for_confirmation = false
	_pending.clear()
	_rows.clear()
	_state = null
	_rooms = null
	waiting_changed.emit(false)
	finished.emit(cancelled)

## Inserisce eventi d'ingresso dopo la transizione corrente e prima delle righe successive.
func queue_next(rows: Array[Row]) -> void:
	_entry_inserted = not rows.is_empty()
	for offset in range(rows.size()):
		var source := rows[offset]
		_rows.insert(_index + offset, Row.of(source.actions, source.condition, source.wait_for_confirmation) if source != null else null)

## MOVE aggiorna anche le coordinate logiche del personaggio, evitando scatti al prossimo cammino.
func _sync_position(node: Node2D) -> void:
	if node is Character:
		node.current_x = node.position.x + node.half_width
		node.target_x = node.current_x
		if node == _rooms.actor:
			_state.player_x = node.current_x
			_state.player_y = node.position.y + node.height
