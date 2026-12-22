class_name CropData
extends Resource
## Uma cultura da horta (data/horta/*.tres): a semente, o que se colhe e o ritmo.

## Identificador estável (vai no save e na rede).
@export var id: StringName = &""
@export var seed_item: ItemData
@export var produce_item: ItemData
## Segundos até amadurecer com água. Sem água leva o dobro (GardenConfig.dry_growth_factor).
@export var grow_seconds: float = 600.0
## Unidades colhidas por safra, sem adubo.
@export var yield_amount: int = 2
## Além da semente garantida, a chance de vir uma extra.
@export_range(0.0, 1.0) var extra_seed_chance: float = 0.25
## Pomar (laranja): se maior que 0, a árvore fica; `grow_seconds` é o tempo para formar (com a 1ª
## safra) e depois vem uma safra a cada tantos segundos. Não devolve semente garantida.
@export var cycle_seconds: float = 0.0


func is_orchard() -> bool:
	return cycle_seconds > 0.0
