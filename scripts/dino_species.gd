class_name DinoSpecies
extends Resource
## Ficha de uma espécie. Todos os dinos usam a mesma cena e mudam só a ficha.

## Corpo mínimo (body_length, em metros) para o dino poder ser montaria. Exceção: o Nychus
## (RIDE_EXCEPTIONS em tests/species_check.gd).
const RIDE_MIN_BODY_LENGTH: float = 3.0

## Identificador único e estável. Será usado em saves e na rede.
@export var id: StringName
## Chave do nome em data/traducoes/texts.csv.
@export var name_key: String

@export_group("Modelo")
@export var model: PackedScene
@export var model_scale: float = 1.0
## Começo do nome das animações no modelo. O resto é Idle, Walk, Run...
@export var animation_prefix: String
## Parado, coça com a pata de trás? Sem isto, esfrega a cabeça no flanco (ScratchClip).
@export var scratches_with_foot: bool = false
## Cápsula de colisão deitada, em metros.
@export var body_radius: float = 1.0
@export var body_length: float = 4.0
## Altura da placa acima do corpo, em metros. Com valor negativo (padrão), usa
## corpo * 2 + 1,3, a altura das espécies grandes.
@export var nameplate_offset: float = -1.0
## Cor que multiplica as cores do modelo (branco = as do modelo). Serve ao modelo provisório
## de uma espécie sem arte própria, que reaproveita a malha de outra.
@export var model_tint: Color = Color.WHITE
## Chifres provisórios (DinoHorns): dois cones presos a este osso, um de cada lado. Vazio = sem
## chifres. Medidas em metros, na escala final do dino (o modelo já vem escalado).
@export var horn_bone: StringName
@export var horn_length: float = 0.25
@export var horn_radius: float = 0.08
## Onde fica a base de um chifre, a partir da origem do osso: X de lado, Y para cima e Z
## negativo para a frente, em metros no espaço do dino. O outro chifre é o espelho em X.
@export var horn_offset: Vector3 = Vector3(0.28, 0.32, -0.45)
@export var horn_color: Color = Color(0.85, 0.8, 0.68)

@export_group("Atributos")
@export var max_health: float = 100.0
## Dano de cada golpe (atributo Força).
@export var strength: float = 10.0
## Aumento garantido a cada nível, em fração do valor do nível 1.
@export var health_per_level: float = 0.02
@export var strength_per_level: float = 0.01
## Aumento extra de cada ponto sorteado no atributo.
@export var health_per_point: float = 0.05
@export var strength_per_point: float = 0.05
## Vigor, gasto ao correr montado.
@export var max_stamina: float = 150.0
@export var stamina_per_point: float = 0.1
## Velocidades fixas da espécie, em metros por segundo (GDD).
@export var walk_speed: float = 1.5
@export var run_speed: float = 6.0

@export_group("Estrelas")
## Perfil da espécie por atributo (1 = fraco, 5 = excepcional), mostrado no painel do dino.
## Escolhido à mão: não muda conta nenhuma. Ao mexer nos atributos, confira aqui.
@export_range(1, 5) var health_stars: int = 3
@export_range(1, 5) var stamina_stars: int = 3
@export_range(1, 5) var strength_stars: int = 3
@export_range(1, 5) var carry_stars: int = 3
@export_range(1, 5) var aptitude_stars: int = 3

@export_group("Comportamento")
## Com o torpor a partir desta fração, quase apagando, ele foge em vez de
## revidar. Pouca vida não faz um dino fugir.
@export_range(0.0, 1.0) var flee_torpor_fraction: float = 0.7
## Distância do centro do dino em que o golpe alcança, em metros.
@export var attack_range: float = 4.0
## Segundos entre o começo do golpe e o impacto.
@export var attack_hit_time: float = 0.35
@export var attack_cooldown: float = 1.5
## Velocidade da animação do golpe (1 = a do modelo). attack_hit_time já é o tempo final.
@export var attack_speed: float = 1.0
## Quanto da Força vale cada golpe. Compensa a cadência: golpes mais rápidos tiram menos cada
## um. Vale para o dano, a coleta (inclusive as unidades fixas), o XP de golpe e a perda de
## eficiência da doma. A Força mostrada não muda.
@export_range(0.1, 2.0, 0.01) var strike_power_scale: float = 1.0
## Avança correndo no alvo até o instante do golpe, em vez de parar para golpear. Sem
## isto, quem anda ou corre sai do alcance antes de a mordida acertar.
@export var attack_lunge: bool = false
## Golpe de cauda, só de defesa: acerta quem está fora do cone frontal de 90 graus
## (atrás e dos lados) e, para isso, o dino vira as costas ao alvo antes de golpear.
@export var strikes_behind: bool = false
## Fere construção de pedra (Structure.tier 2)? Só Rex e mamute. Palha e madeira qualquer
## selvagem fere (StructureDamage).
@export var breaks_stone: bool = false
## Acima desta distância ele desiste de perseguir ou para de fugir.
@export var forget_distance: float = 25.0
## Segundos sem apanhar de quem persegue até desistir da briga. Vale só para
## quem não caça (sight_range 0). Com 0, nunca desiste.
@export var calm_seconds: float = 10.0
## Quantos selvagens nascem juntos num bando (sorteado nesta faixa). A quantidade de bandos
## é da zona (ZoneSpawn). Bando passeia e reage a ataque junto.
@export_range(1, 16) var herd_size_min: int = 1
@export_range(1, 16) var herd_size_max: int = 1
## Espaço pessoal no grupo: distância típica entre vizinhos (centro a centro, adulto), em metros,
## no bando e entre seguidores. Cada indivíduo varia um pouco (HerdSpacing).
@export var herd_spacing: float = 3.0
## Raio do grupo: o membro só corre atrás do líder quando fica mais longe que isto.
@export var herd_radius: float = 10.0
## Distância em que caça outros seres. Com 0, nunca ataca primeiro.
@export var sight_range: float = 0.0
## Segundos sem caçar depois de matar uma presa.
@export var hunt_rest: float = 60.0
## Descansando, ainda ataca quem chega a esta distância, em metros. Só não vale nos
## primeiros hunt_rest_grace segundos, a chance de quem fugiu se afastar.
@export var rest_wake_range: float = 6.0
@export var hunt_rest_grace: float = 10.0
## Quem caça perde o interesse no alvo depois de um tempo sorteado nesta
## faixa, em segundos, e procura outro. Sem outro à vista, volta ao mesmo.
@export var interest_seconds_min: float = 12.0
@export var interest_seconds_max: float = 20.0
## Até onde ele passeia em volta do ponto de origem.
@export var wander_radius: float = 8.0
## Selvagem atacado foge em vez de revidar, e o bando foge junto (Parasaurolophus e Comp).
@export var flees_when_attacked: bool = false
## Se maior que 0, o selvagem é curioso: chega perto do jogador que está a até esta distância
## e fica rondando (Comp). Não vale para domado.
@export var curious_range: float = 0.0
## Distância em que o curioso para e encara o jogador, em metros.
@export var curious_ring: float = 3.5
## Com tantos curiosos da mesma espécie juntos perto do jogador, eles atacam. 0: nunca atacam.
@export var pack_attack_size: int = 0
## Segundos entre um chamado e outro no passeio (DinoVoice sorteia na faixa). Só som.
@export var voice_interval_min: float = 15.0
@export var voice_interval_max: float = 35.0
## Caça também outros carnívoros (dieta "carnivore"). Sem isto, o caçador só persegue quem
## não é carnívoro: o Carnotauro selvagem deixa o Nychus, o Comp e os da própria dieta em paz.
@export var hunts_carnivores: bool = false
## Cosseno mínimo entre a frente e o alvo para o golpe pegar: 0,5 é o cone frontal de 120
## graus; -1 é em volta toda (a pisada do Brontossauro). Não vale com strikes_behind.
@export_range(-1.0, 1.0) var strike_arc: float = 0.5
## Caçador selvagem só escolhe dino cuja Vida máxima está nesta faixa (0 = sem limite). Não
## vale para jogador, nem para quem o atacou, está indefeso ou gravemente ferido (PreyRules).
@export var prey_min_health: float = 0.0
@export var prey_max_health: float = 0.0
## Selvagem territorial: não passa deste raio do ponto de origem (o centro da zona do bando),
## a não ser com o alvo colado nele. 0 = sem coleira.
@export var leash_radius: float = 0.0
## Selvagem que assusta: quem é arisco (foge ao ser atacado, ou evita porte maior) foge dele
## a até esta distância, mesmo depois de ferido por ele. 0 = não assusta.
@export var menace_radius: float = 0.0
## Selvagem gigante não passeia a menos disto de uma fundação, e se afasta. 0 = não liga.
@export var avoid_foundation_radius: float = 0.0

## Territorial (Therizino): jogador a pé ou carnívoro que entra neste raio, em metros, recebe um
## aviso; quem ficar até o fim dele, apanha (TerritoryRules). Não vale para domado. 0 = sem.
@export var territorial_range: float = 0.0
## Segundos do aviso (o bramido) antes de partir para cima.
@export var territorial_warn_seconds: float = 2.0
## Caçador: ao avistar um jogador, rosna parado este tempo antes de partir (0 = parte na hora).
## Apanhar durante o aviso começa a luta na hora.
@export var hunt_warn_seconds: float = 0.0
## Fração do golpe do selvagem que pega num jogador (dá tempo de fugir de um bando).
@export var player_damage_multiplier: float = 1.0
## Carnívoros que o territorial deixa passar (o Comp).
@export var territorial_ignores: Array[StringName] = []

@export_group("Doma")
## Falso: a espécie é só selvagem. A flecha de sono ainda a derruba, mas a comida não doma.
@export var tameable: bool = true
## Torpor necessário para dormir no nível 1 e o aumento por nível, em fração.
@export var max_torpor: float = 100.0
@export var torpor_per_level: float = 0.07
## Acordado: segundos sem golpe antes de o torpor começar a cair, e quanto cai por segundo.
## Os pequenos (porrete) seguram mais: quem os persegue golpeia espaçado.
@export var torpor_hold_seconds: float = 5.0
@export var torpor_awake_decay: float = 3.0
## Dormindo: multiplica a queda do torpor (Taming.asleep_decay). Menor que 1, o desmaio dura mais.
@export var asleep_decay_scale: float = 1.0
## Dormindo: cada comida garante pelo menos estes segundos de sono a partir dela. 0 = não segura.
@export var asleep_food_hold_seconds: float = 0.0
## Golpe de porrete atordoa: por estes segundos a fuga anda a esta fração da corrida. 0 = não atordoa.
@export var club_daze_seconds: float = 0.0
@export_range(0.05, 1.0) var club_daze_speed: float = 1.0
## Comida aceita durante a doma e quantas são necessárias no nível 1.
@export var taming_food: ItemData
## Dieta da espécie ("herbivore" ou "carnivore"): decide qual ração ela aceita
## na doma. Não é derivada de diet_foods.
@export var diet: StringName
## Perigo para o jogador: 1 inofensivo, 2 baixo, 3 médio, 4 alto, 5 extremo. A zona só
## mantém espécie até o `max_danger` dela.
@export_range(1, 5) var danger: int = 1
## Doma sem nocaute: acordado, o selvagem aceita comida com [E]. Só o dodô.
@export var passive_taming: bool = false
## Comida preferida na doma (ovo de dodô para Comp e Nychus): cada uma vale favorite_food_portions
## comidas e perde favorite_food_loss de eficiência, sem vínculo. Ordem: ração, esta, comida comum.
@export var favorite_food: ItemData
@export var favorite_food_portions: float = 2.0
@export var favorite_food_loss: float = 0.015

@export_group("Trabalho")
## Posto em que a espécie trabalha ("henhouse" = ninhal; a serraria é do jogador, nenhum dino
## trabalha nela). Vazio: não trabalha.
@export var work_kind: StringName
## Segundos entre uma unidade produzida e outra.
@export var work_seconds: float = 4.0
## Só adulto trabalha (o jovem não bota ovo).
@export var work_needs_adult: bool = false
## Ganho de ritmo por ponto de Aptidão e o teto dele (0 = a Aptidão não muda o posto).
@export var work_bonus_per_point: float = 0.0
@export var work_bonus_max: float = 0.0

@export_group("Fome")
## O que o dino come no comedouro, na ordem de preferência.
@export var diet_foods: Array[ItemData] = []
@export var max_food: float = 100.0
## Segundos para a barriga cheia esvaziar.
@export var food_seconds: float = 2400.0
## Fração da vida máxima perdida por minuto sem comida.
@export var starve_per_minute: float = 0.01
@export_group("")
@export var taming_food_amount: int = 5
## Aumento da quantidade de comida por nível, em fração.
@export var food_per_level: float = 0.035
## Eficiência perdida a cada comida. Ração usa a própria perda (ItemData.effectiveness_loss).
@export var food_effectiveness_loss: float = 0.03
## Segundos entre uma comida e outra.
@export var digestion_seconds: float = 5.0
## Níveis ganhos numa doma com 100% de eficiência, em fração do nível.
@export var max_level_bonus: float = 0.5
## Distância que ele mantém do dono ao seguir, em metros.
@export var follow_distance: float = 5.0

@export_group("Corpo")
## Carne que o corpo rende.
@export var meat_item: ItemData
@export var meat_amount: int = 5
## Couro e quitina do corpo (0 = não tem). O couro é tirado à mão com o machado ou pelo golpe
## do carnívoro domado. Quitina: só o campo, o item vem com a primeira espécie de casco.
@export var hide_item: ItemData
@export var hide_amount: int = 0
@export var chitin_item: ItemData
@export var chitin_amount: int = 0
## Segundos até o selvagem morto ser reposto, contados de quando o corpo some. 0 = não repõe.
@export var respawn_seconds: float = 0.0

@export_group("Porte")
## Altura do chão ao ponto mais alto do modelo adulto, em metros. Decide se o dino passa por
## baixo de um teto (0 = o dobro de `body_radius`).
@export var body_height: float = 0.0
## Com valor maior que 0, o corpo físico é uma cápsula EM PÉ com este raio (gigante que não
## pode "varrer" o que está em volta ao virar), e a flecha usa uma área deitada à parte.
@export var footprint_radius: float = 0.0
## Ponta do pescoço, no espaço do dino (Z negativo é para a frente): estende a área que a
## flecha acerta. Vale só com footprint_radius; (0, 0, 0) = sem pescoço.
@export var neck_tip: Vector3 = Vector3.ZERO
## Que construções ele pode ferir: 1 palha e madeira, 2 também pedra. Metal, ninguém.
## (O dano a estruturas ainda não existe; é o dado que ele vai usar.)
@export_range(1, 2) var structure_tier: int = 1

@export_group("Presença")
## Com valor maior que 0, o passeio solta o rugido (som de ameaça), ouvido até esta distância.
@export var roar_range: float = 0.0
## Os passos tremem a câmera de quem está a até esta distância, em metros. 0 = não tremem.
@export var step_shake_range: float = 0.0
## Nome completo da animação de morte, quando o modelo não a traz com o animation_prefix
## (o Apatosaurus do pacote veio com "Armature|Stegosaurus_Death"). Vazio = prefixo + Death.
@export var death_animation: StringName


@export_group("Montaria")
@export var is_rideable: bool = false
## A sela da espécie. Sem ela (null), o dino não usa sela e portanto não é montado.
@export var saddle: SaddleData
## Onde a sela assenta, a partir do ponto médio entre o quadril e os ombros do
## dino, no espaço do dino (Z negativo é para a frente).
@export var saddle_offset: Vector3 = Vector3(0.0, 0.45, 0.0)
## Onde ficam os pés do jogador, a partir da origem da sela (o meio do assento).
@export var saddle_seat_offset: Vector3 = Vector3(0.0, -0.3, 0.0)
## Ossos do quadril e dos ombros no modelo: a sela fica entre eles e inclina com a coluna.
@export var saddle_rear_bone: StringName = &"Hips"
@export var saddle_front_bone: StringName = &"Shoulders"
## Material do modelo cujas peças soltas somem onde a sela assenta (placas do Stego). Vazio: nada.
@export var saddle_hides_material: StringName = &""
## Onde ficam os pés do jogador, a partir do chão no centro do dino.
## Na Godot, Z negativo é para a frente.
@export var seat_offset: Vector3 = Vector3(0.0, 2.0, 0.0)
## Velocidade montado sem correr. Correndo, ele usa run_speed.
@export var ride_speed: float = 4.5


@export_group("Casal")
## Bônus de casal: com um parceiro vivo, acordado e adulto ou jovem da mesma
## espécie e do sexo oposto por perto, o dino causa e recebe dano diferente.
## O recebido vale só para golpes (fome e torpor não mudam).
@export_range(1.0, 1.2) var pair_damage_dealt: float = 1.1
@export_range(0.8, 1.0) var pair_damage_taken: float = 0.9
## "Por perto" é o maior entre Dino.PAIR_MIN_RADIUS e body_length * este valor, em metros.
@export var pair_radius_mult: float = 3.0

@export_group("Criação")
## Distância máxima entre a fêmea e o macho para acasalar, em metros.
@export var mate_radius: float = 12.0
## Segundos que os dois ficam parados acasalando.
@export var mate_seconds: float = 10.0
## Segundos de gravidez até a fêmea botar o ovo.
@export var gestation_seconds: float = 120.0
## Segundos até poder acasalar de novo, por sexo.
@export var mate_cooldown_female: float = 1200.0
@export var mate_cooldown_male: float = 300.0
## Cor do ovo fértil da espécie.
@export var egg_color: Color = Color(0.93, 0.88, 0.75)
## Faixa ideal do ovo, em unidades de calor (ambiente somado às fontes; ver Climate): abaixo
## do mínimo é frio, acima do máximo é quente. Uma fogueira dá 100 a até 1 m e 0 a 7 m.
@export var egg_heat_min: float = 60.0
@export var egg_heat_max: float = 160.0
## Quem pega o ovo de um ninho é perseguido até se afastar isto dele, em metros.
@export var egg_guard_radius: float = 40.0
## Falso: a fêmea selvagem não faz ninho com ovo fértil.
@export var wild_nest: bool = true
## Ovo de comida que a fêmea selvagem adulta larga no chão (null = não larga), e o intervalo.
@export var ground_egg: ItemData
@export var ground_egg_seconds: float = 600.0


## Altura da placa de nome, em metros, a partir do chão.
func get_nameplate_height() -> float:
	if nameplate_offset >= 0.0:
		return nameplate_offset
	return body_radius * 2.0 + 1.3


@export_group("Cuidado de filhotes")
## Dino domado, adulto, acordado e solto (não montado) com isto ligado acelera o
## crescimento dos filhotes e jovens do dono que estão por perto (Caretaker).
@export var cares_for_young: bool = false
## Raio do cuidado, em metros, e quantos filhotes e jovens ele cuida ao mesmo tempo.
@export var care_radius: float = 15.0
@export var care_max_young: int = 6
## Quanto o crescimento acelera. Não soma entre cuidadores.
@export_range(1.0, 2.0) var care_growth_mult: float = 1.5


@export_group("Choco")
## Com mais que 0, na ordem "ficar" ele choca os ovos férteis neste raio, em metros (Brooder).
@export var brood_radius: float = 0.0
## Quantos ovos ele aquece ao mesmo tempo.
@export var brood_max_eggs: int = 3


@export_group("Carga e colheita")
## Capacidade da carga do dino (DinoBag), em kg, no nível 1, e o aumento por ponto de
## Carga, em fração. Toda espécie precisa de um valor maior que 0 (species_check): sem bolsa
## o dono não tem onde deixar comida.
@export var bag_capacity: float = 0.0
@export var bag_per_point: float = 0.05
## O que a carga aceita além do que a espécie colhe (o item de cada regra de árvore
## de gather_rules) e come (diet_foods e a ração da dieta), que entram sozinhos, e das sementes.
## O resto é recusado.
@export var bag_items: Array[ItemData] = []
## Fração do peso que a espécie tira de um item que carrega (id do item -> 0,5 = pesa a metade).
## Vale no peso da bolsa do dino (DinoBag); o que não está na lista pesa inteiro.
@export var cargo_weight_reduction: Dictionary[StringName, float] = {}
## Espaços da bolsa: sem sela (e quem não é montável), com a sela de combate e com a de carga.
## Iguais para toda espécie montável (decisão do autor); ficam aqui para o servidor ajustar.
@export var bag_slots_base: int = 4
@export var bag_slots_combat: int = 8
@export var bag_slots_cargo: int = 48
## Como o golpe do dino domado coleta (StrikeGatherer). Vazio: o golpe não coleta.
@export var gather_rules: Array[GatherRule] = []
## Solto e na ordem "ficar", colhe frutas dos arbustos até este raio (Forager) e
## alimenta os filhotes com o que tem na carga (Caretaker). Nenhuma espécie usa isso
## agora: o Forager fica para o Therizino (coleta automática, futuro).
@export var gathers_fruit: bool = false
@export var gather_radius: float = 20.0
## Fração da capacidade que as frutas colhidas podem ocupar.
@export_range(0.0, 1.0) var gather_fruit_share: float = 0.5


@export_group("Alerta")
## O que este selvagem dispara no alerta do vigia (Sentinel): 0 nada, 1 aviso leve
## (herbívoros e pequenos), 2 alarme (caçadores e gigantes).
@export_range(0, 2) var alert_level: int = 0
## Só vigia (Parasauro): raio de percepção base, em metros. Com 0, a espécie não vigia.
## Cada ponto de Aptidão soma 3%, até +40% (AlertRules.get_radius).
@export var alert_radius: float = 0.0
## Selvagem de aviso leve que chega a esta distância do jogador já foi visto por ele e
## não dispara (o Compsognathus). Com 0, sempre dispara.
@export var alert_ignore_near: float = 0.0


@export_group("Regeneração")
## Vida recuperada por segundo, como fração da Vida máxima (0,001 = 0,10%/s). Com 0, não regenera.
## Spec: docs/specs/regeneracao.md.
@export var regen_per_second: float = 0.0
## Só herbívoro selvagem: pastar. Bônus extra por segundo (fração da Vida máxima) enquanto
## dura o efeito. Com 0, a espécie não pasta.
@export var graze_bonus_per_second: float = 0.0
## Segundos parado pastando.
@export var graze_seconds: float = 20.0
## Segundos mínimos entre um pasto e o próximo.
@export var graze_cooldown: float = 90.0
## Segundos que o bônus do pasto dura depois que ele começa.
@export var graze_bonus_seconds: float = 60.0
## Só carnívoro: fração da carne cheia da vítima que ele devora para curar (mínimo 1 unidade).
## Com 0, a espécie não devora.
@export_range(0.0, 1.0) var devour_meat_fraction: float = 0.0
## Segundos parado comendo depois de devorar.
@export var devour_seconds: float = 5.0

@export_group("Presa")
## Massa da espécie em kg. Só serve para comparar porte (quem evita o que é muito maior).
@export var body_mass: float = 100.0
## Ids de espécie que este caçador selvagem nunca escolhe como presa (o Nychus não caça o Comp).
@export var never_hunts: Array[StringName] = []
## Caçador oportunista: não escolhe nem chega perto de quem tem esta vezes a sua massa ou mais,
## a menos que esse dino o tenha atacado, esteja indefeso ou gravemente ferido (PreyRules).
## Com 0, não evita ninguém.
@export var avoid_mass_ratio: float = 0.0
## Distância, em metros, em que ele se afasta de um dino que evita.
@export var avoid_distance: float = 8.0


## O que a espécie carrega por trabalho: bag_items e o item de cada regra de árvore.
func get_carry_items() -> Array[ItemData]:
	var items: Array[ItemData] = bag_items.duplicate()
	for rule in gather_rules:
		if rule != null and rule.item != null and not items.has(rule.item):
			items.append(rule.item)
	return items


func accepts_cargo(item: ItemData) -> bool:
	return item != null and (diet_foods.has(item) or is_own_ration(item) or get_carry_items().has(item))


## É a ração da dieta desta espécie? Vale no cocho e na bolsa.
func is_own_ration(item: ItemData) -> bool:
	return item != null and item.ration_diet != &"" and item.ration_diet == diet


## Alguma regra de coleta desta fonte?
func has_gather_source(source: GatherRule.Source) -> bool:
	for rule in gather_rules:
		if rule != null and rule.source == source:
			return true
	return false
