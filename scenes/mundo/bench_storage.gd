class_name BenchStorage
extends StorageBox
## Inventário próprio de uma bancada de receitas: os mesmos lugares, pedidos, save e réplica das
## caixas (StorageBox), aberto junto das receitas (BenchPanel). É filho da bancada, sem área de
## interação (o [E] é o da bancada); a réplica sai do nó da bancada, para já vir no nascimento.

## A tela das bancadas deste computador ouve este grupo (`open_for_bench`).
const BENCH_PANEL_GROUP: StringName = &"bench_panels"


func can_store(item: ItemData) -> bool:
	return StorageChest.accepts(item)


func get_text_prefix() -> String:
	return "BENCH"


func open_here() -> void:
	get_tree().call_group(BENCH_PANEL_GROUP, "open_for_bench", get_parent())


## Só quem hospeda: guarda o que couber (o produto de uma receita) e devolve quantos entraram.
func deposit(item: ItemData, amount: int) -> int:
	if not multiplayer.is_server():
		return 0
	var accepted := _get_stacks().add(item, amount)
	if accepted > 0:
		_sync()
	return accepted


## Só quem hospeda: gasta até `amount` unidades (ingredientes) e devolve quantas saíram.
func consume(item: ItemData, amount: int) -> int:
	if not multiplayer.is_server():
		return 0
	var taken := 0
	for portion: Array in _get_stacks().take(item, amount):
		taken += int(portion[0])
	if taken > 0:
		_sync()
	return taken
