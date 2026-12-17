# Паспорт бонуса из синего ящика. Файлы лежат в data/bonuses.
extends Resource
class_name BonusData

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var color := Color.WHITE
@export var icon: Texture2D
@export var power := 0.0
@export var duration := 0.0
