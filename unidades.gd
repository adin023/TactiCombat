class_name Unidades
extends Node2D

Signal Battle_Over(Victoria)
var grupos: Array['Grupo Jugador', 'Grupo Rival']
# Called when the node enters the scene tree for the first time.
func init() -> void:
	for child in get_child():
		child.init
		all_groups.append(child)
		child.attack.connect(_process_attack)
		child.turn_complete.connect(_on_turn_complete)
	
	battle.get_active_units_callable = get_active_units


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
