extends Node3D
## Cena-laboratório do Bloco 1. Junta todas as peças do estudo.
##
## Fluxo: Espaço -> BoxSpawner cria caixa -> caixa cai na DropZone ->
## DropZone emite box_entered -> o laboratório registra no LabStats ->
## LabStats emite boxes_changed -> a LabHud atualiza o texto.

@onready var _drop_zone: DropZone = $DropZone


func _ready() -> void:
	LabStats.reset()
	_drop_zone.box_entered.connect(_on_drop_zone_box_entered)


func _on_drop_zone_box_entered(_box: FallingBox) -> void:
	LabStats.register_box()
