class_name MapZone
extends Marker3D
## Marcador de uma zona no mundo (grupo `zonas`): leva os dados dela, para quem precisar
## achar a zona pela cena (teste, interface, ferramentas).

const GROUP: StringName = &"zonas"

var data: ZoneData


func _enter_tree() -> void:
	add_to_group(GROUP)
