extends AnimatedSprite2D
## Personaggio riutilizzabile: movimento e animazioni non dipendono da UI o inventario.
@export var character_id := "player"
## Chiave del nome usata per ancorare le battute a questo personaggio.
@export var speaker_key := ""
@export var speed := 115.0
@export var half_width := 22.0
@export var height := 100.0
@export var idle_animation := "idle"
## Sceglie un fotogramma casuale entrando nella posa ferma, configurata con velocita zero.
@export var random_idle_frame := false
@export var walk_animation := "walk"
## Sposta solo la grafica delle pose configurate, senza cambiare la quota dei piedi.
@export var animation_offsets: Dictionary[String, Vector2] = {}
var current_x := 0.0
var target_x := 0.0

## I personaggi collocati nell'editor iniziano dalla propria posizione; il giocatore viene poi posizionato all'ingresso.
func _ready() -> void:
	current_x = position.x + half_width
	target_x = current_x
	animation_changed.connect(_update_animation_offset)
	_update_animation_offset()

## Ripristina l'offset neutro passando a un'animazione senza spostamento dedicato.
func _update_animation_offset() -> void:
	offset = animation_offsets.get(String(animation), Vector2.ZERO)
	# Vale anche per le pose avviate direttamente dalle sequenze narrative.
	if random_idle_frame and String(animation) == idle_animation:
		frame = randi_range(0, sprite_frames.get_frame_count(animation) - 1)

## Posiziona il personaggio usando centro orizzontale e quota dei piedi, comuni alle stanze.
func place(center_x: float, floor_y: float) -> void:
	current_x = center_x
	target_x = center_x
	position = Vector2(roundf(center_x) - half_width, floor_y - height)
	idle()

## L'arrivo viene verificato anche dal coordinatore e dalle sequenze di azioni.
func has_arrived() -> bool:
	return absf(target_x - current_x) <= 0.1

## Restituisce l'arrivo dopo lo spostamento, senza superare la destinazione.
func advance(delta: float) -> bool:
	var distance := target_x - current_x
	if absf(distance) > 0.1:
		current_x = move_toward(current_x, target_x, speed * delta)
		position.x = roundf(current_x) - half_width
		flip_h = distance < 0
		if sprite_frames.has_animation(walk_animation):
			play(walk_animation)
	else:
		idle()
	# L'ultima frazione di cammino può già avviare un dialogo nello stesso frame: fermiamo subito la camminata.
	if has_arrived():
		idle()
	return has_arrived()

## Un personaggio con una sola animazione, come il marinaio, può mantenere il proprio autoplay.
func idle() -> void:
	if sprite_frames != null and sprite_frames.has_animation(idle_animation):
		play(idle_animation)

## Annulla un percorso senza conservare una destinazione appartenente alla scena precedente.
func stop_walking() -> void:
	target_x = current_x
	idle()
