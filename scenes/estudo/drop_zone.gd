class_name DropZone
extends Area3D
## Área invisível que avisa quando uma caixa entra nela.
##
## Lição 5: sinais. A zona não sabe quem está interessado; ela só avisa.
## Regra do projeto: para baixo chama função, para cima emite sinal.

## Emitido quando uma FallingBox entra na área.
signal box_entered(box: FallingBox)


func _ready() -> void:
	# body_entered é um sinal que a própria Area3D já tem.
	# Conectamos ele a uma função nossa, que filtra só as caixas.
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is FallingBox:
		box_entered.emit(body)
