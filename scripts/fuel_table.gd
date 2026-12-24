class_name FuelTable
extends Resource
## A tabela de combustível de todas as fontes de calor que queimam (fogueira, panela e forja).
## Existe uma só: data/clima/combustiveis.tres. Máquina nova que queime usa o FireBox, que a lê.

@export var entries: Array[FuelEntry] = []


## O combustível deste item, ou null se ele não queima.
func find(item: ItemData) -> FuelEntry:
	for entry in entries:
		if entry != null and entry.item != null and entry.item == item:
			return entry
	return null
