class_name StructureDamage
extends RefCounted
## Dano de dino selvagem em construção (docs/decisoes.md, bloco 109). Só regra: quem pode ferir o
## quê, quanto, qual peça barra o caminho e o que cai junto. Quem hospeda é quem chama.
##
## Domado nunca fere construção, de ninguém. Dano por golpe = poder do golpe do dino
## (`Dino.get_strike_power`) x fator do material. Nada aqui varre todas as peças: o caminho é
## visto por raios curtos e a queda em cadeia olha só a vizinhança no índice da grade.

## Fator por material (`Structure.tier`): palha, madeira, pedra. Metal (3 em diante) não leva dano.
const FACTORS: Array[float] = [1.0, 0.5, 0.25]

## Peças sólidas: barram o caminho e protegem do golpe. Escada e teto não protegem, mas também
## são golpeados (`_is_stairs_in_the_way` e `_find_roof`).
const TARGET_KINDS: Array[StringName] = [&"floor", &"wall", &"door", &"fence", &"gate", &"gate_giant", &"column"]

## De quanto em quanto tempo quem persegue confere o caminho, em segundos.
const SCAN_SECONDS: float = 0.25
## Quantos obstáculos que não contam (escada, degrau baixo) um raio atravessa antes de desistir.
const MAX_SKIPS: int = 3
## Altura do raio de "tem parede no meio?", acima dos pés de quem está mais alto. Baixo o bastante
## para a cabeça de um gigante não passar por cima, alto o bastante para a fundação sob os pés do
## alvo não contar.
const COVER_HEIGHT: float = 0.8
## Ataques a até ALERT_BASE_RADIUS de um já avisado são a mesma base: um aviso só a cada
## ALERT_SECONDS. Outra base pode avisar antes, mas nunca a menos de ALERT_GAP_SECONDS.
const ALERT_SECONDS: float = 30.0
const ALERT_BASE_RADIUS: float = 30.0
const ALERT_GAP_SECONDS: float = 5.0
## Face de escada com normal mais "em pé" que isto é lado ou costas, e não a rampa.
const STAIR_SIDE_NORMAL_Y: float = 0.3
## De quanto em quanto o caminho é amostrado à procura de um teto baixo, em metros.
const ROOF_STEP: float = 0.25


## Este dino fere este material? Domado nunca; pedra só quem é marcado na espécie.
static func can_damage(dino: Dino, tier: int) -> bool:
	if dino.taming.is_tamed() or tier < 0 or tier >= FACTORS.size():
		return false
	return tier < StructureRules.TIER_STONE or dino.species.breaks_stone


static func get_damage(dino: Dino, tier: int) -> float:
	return dino.get_strike_power() * FACTORS[tier] if can_damage(dino, tier) else 0.0


## A distância (do centro do dino até a face da peça) de onde o golpe alcança. Um bicho comprido
## encosta o focinho antes de o centro chegar ao alcance do golpe.
static func get_reach(dino: Dino) -> float:
	return maxf(dino.species.attack_range, dino.species.body_length * 0.5 * dino.get_growth_scale() + 0.6)


## A peça que barra a linha reta até o alvo e que este dino sabe ferir: {"piece", "point"}, ou
## vazio. Móvel sólido (bancada, baú...) só conta se não há peça e o alvo não está ao alcance.
static func find_obstacle(dino: Dino, target: Node3D, target_reach: float) -> Dictionary:
	if dino.taming.is_tamed():
		return {}
	var found := _find_piece(dino, target, target_reach)
	return found if not found.is_empty() else _find_furniture(dino, target, target_reach)


## A peça da grade no caminho. Raios no meio e nas laterais do corpo, em três alturas. Parede, porta, cerca, portão e
## coluna vêm primeiro; fundação, escada e teto só contam se o alvo não está ao alcance. Um teto
## mais perto que a parede vence: é nele que o corpo esbarra antes.
static func _find_piece(dino: Dino, target: Node3D, target_reach: float) -> Dictionary:
	if StructureRules.build_index(dino.get_tree()).count == 0:
		return {}
	var offset := target.global_position - dino.global_position
	var height_gap := absf(offset.y)
	offset.y = 0.0
	var distance := offset.length()
	# Alvo bem em cima (ou embaixo): vale a frente do dino.
	var direction := offset / distance if distance >= 0.01 else -dino.global_basis.z
	var length := minf(distance, get_reach(dino) + dino.look_ahead)
	var side := direction.cross(Vector3.UP) * dino.species.body_radius * dino.get_growth_scale() * 0.8
	var tall := dino.get_standing_height()
	var space := dino.get_world_3d().direct_space_state
	var target_out_of_reach := distance > target_reach or height_gap > Dino.STRIKE_HEIGHT
	var best := {}
	var fallback := {}
	# Com o alvo já ao alcance, só o que está entre os dois conta (a parede ao lado, não).
	var laterals: Array[Vector3] = [Vector3.ZERO]
	if target_out_of_reach:
		laterals.append_array([side, -side])
	for height: float in [Dino.LOW_RAY_HEIGHT, tall * 0.5, tall * 0.9]:
		for lateral: Vector3 in laterals:
			var from := dino.global_position + lateral + Vector3.UP * height
			var query := PhysicsRayQueryParameters3D.create(
					from, from + direction * length, StructureRules.STRUCTURE_LAYER)
			var excluded: Array[RID] = []
			for i in MAX_SKIPS:
				query.exclude = excluded
				var hit := space.intersect_ray(query)
				if hit.is_empty():
					break
				var piece := hit.collider as Structure
				if piece == null:
					break
				var is_stairs := StructureRules.is_stairs(piece.kind)
				if is_stairs and can_damage(dino, piece.tier) \
						and _is_stairs_in_the_way(dino, piece as WoodStairs, hit.position, hit.normal):
					_keep_nearest(fallback, piece, hit.position, from.distance_to(hit.position))
				# Escada e o degrau que dá para subir não barram: o raio segue.
				if not piece.kind in TARGET_KINDS or (piece.is_foundation() and
						StructureRules.surface_of(piece) - dino.global_position.y <= Dino.PROFILE_MAX_RISE):
					excluded.append(hit.rid)
					continue
				if can_damage(dino, piece.tier):
					var slot := fallback if piece.is_foundation() else best
					_keep_nearest(slot, piece, hit.position, from.distance_to(hit.position))
				break
	if not target_out_of_reach:
		return best
	var side_full := direction.cross(Vector3.UP) * dino.species.body_radius * dino.get_growth_scale()
	var roof := _find_roof(dino, direction, length, side_full, height_gap > Dino.STRIKE_HEIGHT)
	if not roof.is_empty():
		if not best.is_empty() and float(roof["distance"]) < float(best["distance"]) - ROOF_STEP:
			return roof
		_keep_nearest(fallback, roof["piece"], roof["point"], roof["distance"])
	return best if not best.is_empty() else fallback


static func _find_furniture(dino: Dino, target: Node3D, target_reach: float) -> Dictionary:
	if dino.get_tree().get_first_node_in_group(Durability.GROUP) == null:
		return {}
	var offset := target.global_position - dino.global_position
	var height_gap := absf(offset.y)
	offset.y = 0.0
	var distance := offset.length()
	if distance < 0.01 or (distance <= target_reach and height_gap <= Dino.STRIKE_HEIGHT):
		return {}
	var direction := offset / distance
	var length := minf(distance, get_reach(dino) + dino.look_ahead)
	var from := dino.global_position + Vector3.UP * Dino.LOW_RAY_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * length, Durability.LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := dino.get_world_3d().direct_space_state.intersect_ray(query)
	var furniture := hit.get("collider") as Durability
	if furniture == null or not furniture.is_solid or not can_damage(dino, furniture.tier):
		return {}
	return {"piece": furniture, "point": hit["position"], "distance": from.distance_to(hit["position"])}


static func _keep_nearest(slot: Dictionary, piece: Structure, point: Vector3, distance: float) -> void:
	if slot.is_empty() or distance < float(slot["distance"]):
		slot.assign({"piece": piece, "point": point, "distance": distance})


## A rampa e o pé da escada se sobem; o lado e as costas, mais altos que um degrau, barram.
static func _is_stairs_in_the_way(dino: Dino, stairs: WoodStairs, point: Vector3, normal: Vector3) -> bool:
	if stairs == null or absf(normal.y) >= STAIR_SIDE_NORMAL_Y:
		return false
	var from_mouth := StructureRules.CELL / 2.0 - stairs.to_local(point).z
	var surface := stairs.rise * clampf(from_mouth / (StructureRules.CELL * stairs.run), 0.0, 1.0)
	return stairs.global_position.y + surface - dino.global_position.y > Dino.PROFILE_MAX_RISE


## O primeiro teto no caminho que o dino alcança: a face de baixo mais baixa que a altura dele
## (a mesma conta que o impede de passar, `StructureRules.has_headroom`). Dino baixo passa por
## baixo e não alcança. Quem já está sob um teto baixo só o golpeia se o alvo está em cima.
## Só consulta o índice pelas células do caminho.
static func _find_roof(
	dino: Dino, direction: Vector3, length: float, side: Vector3, is_target_above: bool
) -> Dictionary:
	var index := StructureRules.build_index(dino.get_tree())
	if index.roofs.is_empty():
		return {}
	var origin := dino.global_position
	var tall := dino.get_standing_height()
	if not is_target_above and StructureRules.is_under_low_roof(dino.get_tree(), origin, tall):
		return {}
	for i in ceili(length / ROOF_STEP) + 1:
		var along := minf(i * ROOF_STEP, length)
		for lateral: Vector3 in [Vector3.ZERO, side, -side]:
			var spot := origin + direction * along + lateral
			for level in index.top_level + 1:
				var roof: Structure = index.roofs.get(
						StructureRules.cell_key(StructureRules.cell_of(spot), level))
				if roof == null or not can_damage(dino, roof.tier):
					continue
				var underside := roof.base_y + StructureRules.WALL_HEIGHT
				if underside - origin.y > StructureRules.DECK_UNDERFOOT and underside - origin.y < tall:
					return {"piece": roof, "point": Vector3(spot.x, underside, spot.z), "distance": along}
	return {}


## A primeira peça sólida (parede, porta ou portão fechado, cerca, coluna, fundação) entre um
## atacante e o alvo do golpe: {"piece", "point"}, ou vazio. Um raio só, na horizontal. Vale para
## dino e para jogador; porta aberta não tem caixa na folha e o raio passa.
static func find_blocker(attacker: Node3D, target: Node3D) -> Dictionary:
	if StructureRules.build_index(attacker.get_tree()).count == 0:
		return {}
	var from := attacker.global_position
	var to := target.global_position
	from.y = maxf(from.y, to.y) + COVER_HEIGHT
	to.y = from.y
	var query := PhysicsRayQueryParameters3D.create(from, to, StructureRules.STRUCTURE_LAYER)
	var space := attacker.get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	# Escada e rampa não protegem: o raio atravessa. Cada volta tira um corpo, então termina.
	for i in MAX_SKIPS + 1:
		query.exclude = excluded
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return {}
		var piece := hit.collider as Structure
		if piece != null and piece.kind in TARGET_KINDS:
			return {"piece": piece, "point": hit.position}
		excluded.append(hit.rid)
	return {}


## Há parede (ou outra peça sólida) entre os dois? Vale para golpe, coleta e esfola.
static func is_covered(from: Node3D, target: Node3D) -> bool:
	return not find_blocker(from, target).is_empty()


## Um golpe na peça (só quem hospeda). Devolve o dano aplicado; a peça sem vida cai pelo mundo.
static func strike(dino: Dino, piece: Structure, point: Vector3) -> float:
	var damage := get_damage(dino, piece.tier)
	if damage <= 0.0 or not dino.multiplayer.is_server() or piece.health <= 0.0:
		return 0.0
	HitEffects.report_chips(dino, point, damage, piece.tier)
	piece.mark_damaged()
	_warn_owner(piece, piece.built_by, piece.get_kit())
	piece.health = maxf(piece.health - damage, 0.0)
	if piece.health <= 0.0:
		var world := dino.get_tree().get_first_node_in_group(Network.WORLD_GROUP)
		if world != null and world.has_method("destroy_structure"):
			world.destroy_structure(piece)
	return damage


## Um golpe no móvel (só quem hospeda). Devolve o dano aplicado; sem vida, o mundo o quebra.
static func strike_furniture(dino: Dino, furniture: Durability, point: Vector3) -> float:
	var damage := get_damage(dino, furniture.tier)
	if damage <= 0.0 or not dino.multiplayer.is_server() or furniture.health <= 0.0:
		return 0.0
	HitEffects.report_chips(dino, point, damage, furniture.tier)
	_warn_owner(furniture, furniture.built_by, furniture.get_kit())
	furniture.apply_damage(damage)
	return damage


## Aviso discreto a quem instalou a peça, se estiver na partida: diz qual peça, o rumo e a
## distância dele até ela. Ataques à mesma base se juntam (veja ALERT_SECONDS). O relógio é o da
## física (tempo de jogo) e fica no próprio jogador, só em quem hospeda.
static func _warn_owner(piece: Node3D, built_by: String, kit: ItemData) -> void:
	if built_by.is_empty():
		return
	var now := Engine.get_physics_frames()
	var rate := Engine.physics_ticks_per_second
	var at := piece.global_position
	for player: Player in piece.get_tree().get_nodes_in_group(Player.PLAYERS_GROUP):
		if player.player_name != built_by or now < player.next_base_alert_frame:
			continue
		var warned := player.warned_bases
		for spot: Vector3 in warned.keys():
			if now >= warned[spot]:
				warned.erase(spot)
		if warned.keys().any(func(spot: Vector3) -> bool: return spot.distance_to(at) <= ALERT_BASE_RADIUS):
			continue
		warned[at] = now + int(ALERT_SECONDS * rate)
		player.next_base_alert_frame = now + int(ALERT_GAP_SECONDS * rate)
		player.send_activity(&"warn", "LOG_BASE_ATTACKED", _describe(piece, kit, player))


## "chave do kit|ângulo|distância": quem lê monta a frase no seu idioma e pelo seu olhar.
static func _describe(piece: Node3D, kit: ItemData, player: Player) -> String:
	if kit == null:
		return ""
	var offset := piece.global_position - player.global_position
	offset.y = 0.0
	return "%s|%d|%d" % [kit.name_key,
			AlertRules.get_bearing(player.global_position, piece.global_position),
			AlertRules.round_distance(offset.length())]
