class_name SexIcon
extends RefCounted
## Símbolo e cor de cada sexo, iguais em toda a interface.

const MALE_TEXTURE: Texture2D = preload("res://assets/ui/sex_male.svg")
const FEMALE_TEXTURE: Texture2D = preload("res://assets/ui/sex_female.svg")
const MALE_COLOR: Color = Color(0.35, 0.65, 1.0)
const FEMALE_COLOR: Color = Color(1.0, 0.45, 0.75)


static func get_texture(sex: DinoGenes.Sex) -> Texture2D:
	return MALE_TEXTURE if sex == DinoGenes.Sex.MALE else FEMALE_TEXTURE


static func get_color(sex: DinoGenes.Sex) -> Color:
	return MALE_COLOR if sex == DinoGenes.Sex.MALE else FEMALE_COLOR
