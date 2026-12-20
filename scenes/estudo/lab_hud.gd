extends CanvasLayer
## Interface simples que mostra o contador de caixas.
##
## Lição 5: a interface não conta nada sozinha. Ela só escuta o estado central
## (LabStats) e mostra o que ele diz.
##
## Observação: no jogo de verdade, textos que o jogador vê vão para arquivos de
## tradução (convenção do projeto). Aqui fica direto no código por ser estudo.

# O % busca um nó marcado como "nome único na cena", não importa onde ele esteja.
@onready var _counter_label: Label = %CounterLabel


func _ready() -> void:
	LabStats.boxes_changed.connect(_on_boxes_changed)
	_on_boxes_changed(LabStats.get_boxes_in_zone())


func _on_boxes_changed(total: int) -> void:
	_counter_label.text = "Caixas na zona: %d" % total
