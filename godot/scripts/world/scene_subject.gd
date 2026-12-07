extends Node2D
class_name SceneSubject
## Soggetto scenico nominato, indipendente dagli hotspot selezionabili.
## Visual può essere AnimatedSprite2D; AnimationPlayer anima proprietà, pose e scenografia.
@export var subject_id := ""
@export var speaker_key := ""
## Punto della battuta nelle coordinate del soggetto, indipendente dall’ingombro cliccabile.
@export var speech_anchor := Vector2.ZERO
