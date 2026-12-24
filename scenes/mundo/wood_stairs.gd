class_name WoodStairs
extends Structure
## Escada (1 célula de largura) e escadaria (2 de largura) de madeira ou pedra: uma rampa lisa na colisão,
## com degraus só no desenho. A origem é o centro da célula do pé, na altura do pé; ela sobe no
## sentido -Z local, `run` células, até `rise` metros.
##
## `run`, `rise` e o andar de chegada vêm do pedido calculado pelo host (ou do save) e nascem
## iguais em todos os computadores.

## Quanto a rampa desce abaixo do pé (fica enterrada ou dentro do teto de baixo).
const BURY: float = 0.3

## Largura em células (dado da cena: 1 na escada, 2 na escadaria).
@export var width_cells: int = 1

## Percurso em células (1 ou 2), quanto sobe e o andar do piso onde o topo encosta.
var run: int = 1
var rise: float = StructureRules.STAIR_SHORT_MAX
var landing_level: int = 0

## Malhas já montadas, por material, largura, percurso e altura (recursos que ninguém altera).
static var _meshes: Dictionary[String, ArrayMesh] = {}
const MAX_CACHED: int = 128


func _ready() -> void:
	super._ready()
	_refresh_body()


## Forma vinda do pedido ou do save: dado não confiável, só o que tem o tipo e a faixa certos.
func apply_shape(data: Dictionary) -> void:
	var saved_run: Variant = data.get("run", run)
	if (saved_run is int or saved_run is float) and is_finite(float(saved_run)):
		run = int(clampf(float(saved_run), 2.0 if width_cells > 1 else 1.0, 2.0))
	var saved_rise: Variant = data.get("rise", rise)
	if (saved_rise is int or saved_rise is float) and is_finite(float(saved_rise)):
		rise = clampf(float(saved_rise), StructureRules.STAIR_SHORT_MIN, StructureRules.STAIR_LONG_MAX)
	var saved_landing: Variant = data.get("landing", level)
	if (saved_landing is int or saved_landing is float) and is_finite(float(saved_landing)):
		landing_level = int(clampf(float(saved_landing), float(level), float(level + 1)))


func get_save_data() -> Dictionary:
	var data := super.get_save_data()
	data["run"] = run
	data["rise"] = rise
	data["landing"] = landing_level
	return data


static func make_mesh(width: int, run_cells: int, height: float, material_tier: int) -> ArrayMesh:
	var key := "%d_%d_%d_%.2f" % [material_tier, width, run_cells, height]
	if not _meshes.has(key):
		if _meshes.size() >= MAX_CACHED:
			_meshes.clear()
		var mesh := StonePieceMesh.create(material_tier)
		mesh.width_cells = width
		mesh.run_cells = run_cells
		mesh.rise = height
		mesh.part = WoodPieceMesh.Part.STAIRS
		_meshes[key] = mesh
	return _meshes[key]


## A rampa: uma cunha cheia da boca (altura 0) ao topo (altura `rise`).
func make_shape() -> ConvexPolygonShape3D:
	var mouth := StructureRules.CELL / 2.0
	var top_z := mouth - StructureRules.CELL * run
	var left := -StructureRules.CELL / 2.0
	var right := left + StructureRules.CELL * width_cells
	var points := PackedVector3Array()
	for x in [left, right]:
		points.append(Vector3(x, 0.0, mouth))
		points.append(Vector3(x, -BURY, mouth))
		points.append(Vector3(x, rise, top_z))
		points.append(Vector3(x, -BURY, top_z))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape


func _refresh_body() -> void:
	set_piece_mesh(make_mesh(width_cells, run, rise, tier))
	($CollisionShape3D as CollisionShape3D).shape = make_shape()
