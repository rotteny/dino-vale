class_name OreVein
extends Node3D
## Rocha com veios de minério, só visual: escolhe a cor do metal e aplica ao material da pedra.
##
## Ainda não existe minério no jogo (nem item, nem coleta). Quando existir, esta cena entra como o
## "Visual" de uma fonte de recurso (ResourceNode), no lugar da malha de rocha comum.

enum Ore { IRON, COPPER }

## Cor clara de cada metal (ferro avermelhado e cobre alaranjado com um tom de azinhavre).
const ORE_COLORS: Dictionary = {
	Ore.IRON: Color(0.72, 0.56, 0.5),
	Ore.COPPER: Color(0.88, 0.58, 0.34),
}

@export var ore: Ore = Ore.IRON
## Fração da pedra coberta de minério.
@export_range(0.0, 1.0) var amount: float = 0.3

@onready var _mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	apply_ore()


## Aplica o metal escolhido a uma cópia do material (as outras pedras não mudam de cor).
func apply_ore() -> void:
	var material := _mesh.material_override.duplicate() as ShaderMaterial
	material.set_shader_parameter("ore_color", ORE_COLORS[ore])
	material.set_shader_parameter("ore_amount", amount)
	_mesh.material_override = material
