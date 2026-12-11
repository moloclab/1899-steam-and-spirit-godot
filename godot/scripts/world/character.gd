extends AnimatedSprite2D
## Personaggio riutilizzabile: movimento e animazioni non dipendono da UI o inventario.
@export var character_id := "player"
## Chiave del nome usata per ancorare le battute a questo personaggio.
@export var speaker_key := ""
@export var speed := 115.0
## Riferimento del centro logico; la sagoma della posa ferma puo avere larghezza e offset diversi.
@export var half_width := 22.0
@export var height := 100.0
@export var idle_animation := "idle"
## Varianti animate scelte casualmente al ritorno in idle; condividono sagoma e offset della posa base.
@export var idle_variants: Array[String] = []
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
	# Anche le sequenze che richiedono la posa base scelgono una variante dal primo fotogramma.
	if String(animation) == idle_animation and not idle_variants.is_empty():
		var selected: String = idle_variants.pick_random()
		if selected != idle_animation and sprite_frames.has_animation(selected):
			play(selected)
			return
	offset = animation_offsets.get(String(animation), Vector2.ZERO)

## Posiziona il personaggio usando centro orizzontale e quota dei piedi, comuni alle stanze.
func place(center_x: float, floor_y: float) -> void:
	current_x = center_x
	target_x = center_x
	position = Vector2(roundf(center_x) - half_width, floor_y - height)
	idle()

## L'arrivo viene verificato anche dal coordinatore e dalle sequenze di azioni.
func has_arrived() -> bool:
	return absf(target_x - current_x) <= 0.1

## Calcola l'arrivo al bordo usando la posa ferma, indipendentemente dal fotogramma di cammino.
## Restituisce una coordinata logica nella stanza; le pose narrative centrate conservano il loro asse.
func approach_position(hotspot: Hotspot, center: bool = false) -> float:
	var room := hotspot.get_parent()
	while room != null and not room.has_method("hotspots"):
		room = room.get_parent()
	var logical_x: float = room.to_local(to_global(Vector2(half_width, 0))).x
	if center:
		return hotspot.approach_position(logical_x, half_width, true)
	# Senza una posa ferma configurata resta valida la sagoma logica del personaggio.
	var left := 0.0
	var right := half_width * 2.0
	if sprite_frames != null and sprite_frames.has_animation(idle_animation) and sprite_frames.get_frame_count(idle_animation) > 0:
		var texture := sprite_frames.get_frame_texture(idle_animation, 0)
		if texture != null:
			var width := float(texture.get_width())
			var idle_offset: Vector2 = animation_offsets.get(idle_animation, Vector2.ZERO)
			left = idle_offset.x - (width / 2.0 if centered else 0.0)
			right = left + width
	# Trasforma anche la sagoma: la scala del personaggio non coincide necessariamente con quella della stanza.
	var edge_a: float = room.to_local(to_global(Vector2(left, 0))).x
	var edge_b: float = room.to_local(to_global(Vector2(right, 0))).x
	var visual_x := (edge_a + edge_b) / 2.0
	var visual_half_width := absf(edge_b - edge_a) / 2.0
	return hotspot.approach_position(visual_x, visual_half_width) - (visual_x - logical_x)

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
		# Gli aggiornamenti a personaggio fermo proseguono la variante senza riselezionarla o riavviarla.
		play(animation if String(animation) in idle_variants else StringName(idle_animation))

## Annulla un percorso senza conservare una destinazione appartenente alla scena precedente.
func stop_walking() -> void:
	target_x = current_x
	idle()
