extends Marker3D
## Cria uma caixa nova sempre que o jogador aperta a ação "spawn_box".
##
## Lições 3 e 4: instanciar cenas (PackedScene) e ler o Input Map.

## A cena que será copiada a cada spawn. Arraste falling_box.tscn aqui no Inspetor.
@export var box_scene: PackedScene
## Sorteio horizontal da posição, para as caixas não caírem todas no mesmo ponto.
@export var spread: float = 1.5


func _unhandled_input(event: InputEvent) -> void:
	# _unhandled_input só recebe o que a interface (botões, menus) não usou.
	# Perguntamos pela AÇÃO, não pela tecla: quem decide a tecla é o Input Map.
	if event.is_action_pressed("spawn_box"):
		spawn_box()


func spawn_box() -> void:
	if box_scene == null:
		push_warning("BoxSpawner sem box_scene: arraste falling_box.tscn no Inspetor.")
		return
	var box := box_scene.instantiate() as Node3D
	# add_sibling coloca a caixa ao lado do spawner (como filha do laboratório).
	# Se ela fosse filha do spawner, andaria junto quando o spawner se movesse.
	add_sibling(box)
	box.global_position = global_position + Vector3(
		randf_range(-spread, spread), 0.0, randf_range(-spread, spread)
	)
