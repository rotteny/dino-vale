class_name FuelEntry
extends Resource
## Um combustível: qual item e quantos segundos de fogo cada unidade dá. Só vive na FuelTable.

@export var item: ItemData
@export var seconds: float = 60.0
## Terminando de queimar, a unidade deixa 1 carvão vegetal (madeira e tábua). Veja FireBox.
@export var gives_charcoal: bool = false
