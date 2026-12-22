class_name FridgePanel
extends StoragePanel
## Painel da geladeira (StoragePanel).


func get_panel_group() -> StringName:
	return Fridge.PANEL_GROUP


func get_fridge() -> Fridge:
	return _box as Fridge
