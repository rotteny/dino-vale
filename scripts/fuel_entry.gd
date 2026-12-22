class_name FuelEntry
extends Resource
## Um combustível da fogueira: qual item e quantos segundos de fogo ele acrescenta.

@export var item: ItemData
@export var seconds: float = 60.0
## Cada unidade posta conta para o carvão vegetal (a madeira, não a palha). Veja Campfire.
@export var gives_charcoal: bool = false
