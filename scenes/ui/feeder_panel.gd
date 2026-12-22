class_name FeederPanel
extends StoragePanel
## Painel do comedouro (StoragePanel): o jogador escolhe o que vai para o cocho e quanto.


func get_panel_group() -> StringName:
	return Feeder.PANEL_GROUP


func get_step_amounts() -> Array[int]:
	return [1, 10, StorageBox.MAX_REQUEST_AMOUNT]
