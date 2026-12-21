# Spec: Construções de palha (SHIRO, 2026-12-21)

Tudo que não é regra do autor está marcado (P) = proposta a testar jogando. Contas sobre valores lidos do código/dados em 2026-12-21.

## 1. Regras do autor (fixas, não mudadas aqui)
Piso, parede, porta e teto; grade de 2 m; giro de 90°; parede e porta exigem piso vizinho; cascata de apoio fica para depois; criar gera kit e instalar é outra ação; vida, `tier`, `tier` (o material; sem `hardness` nem fórmula de dano); só golpe corpo a corpo de dino selvagem que persegue e fica bloqueado 1 s fere; projétil não fere; domado nunca fere; reparo com [E], 1 palha = 15% da vida; destruída devolve 40% dos ingredientes; palha rende 1 a cada 3 golpes de picareta e é gasta em volume.

## 2. Dados lidos (base das contas)
- Carga base 30 kg (`Inventory.max_weight`). Pesos: palha 0,1; fibra 0,1; madeira 0,5; picareta e machado 2,0 cada.
- Picareta: cooldown 0,7 s, Vigor 8 por golpe; Vigor 100, regen 20/s só após 1 s sem gastar. Machado: 10 golpes por madeira.
- Jogador: cápsula 1,8 m de altura, raio 0,35 m (vão mínimo 0,7 m); pulo 1,1 m.
- Golpe de dino = `strength x multiplicador` (`dino.gd`): Compy 3 (selvagem foge, nunca revida), Deino 12 (cooldown 0,8 s, hit 0,3 s), Trike 25 (cooldown 1,5 s, padrão). Vida: Compy 30, Deino 80, Trike 200. `body_radius`: 0,14 / 0,45 / 1,1 m; `body_length`: 0,6 / 2,0 / 5,0 m.
- Criar é instantâneo (sem tempo na receita); `RecipeData.result_amount` já existe (várias peças por criação sem código novo).

## 3. Peças, receitas e pesos
Dimensão: célula 2 x 2 m, centros em coordenadas ímpares (bordas em múltiplos de 2). Piso (fundação) 2 x 2 m de planta, com 0,1 m de espessura visível no topo e um corpo de palha e estacas que desce até enterrar no ponto mais baixo do chão da célula (profundidade variável). Parede 2 m de largura x 2,4 m de altura x 0,2 m, sobre a borda. Porta ocupa uma borda, vão livre 1,2 x 2,0 m. Teto 2 x 2 x 0,2 m, face inferior a 2,4 m do topo do piso.

| Peça | Receita (por criação) | Rende | Por peça | Peso do kit (por peça) |
|---|---|---|---|---|
| Piso de palha | 8 palha | 2 | 4 palha | 0,4 kg |
| Parede de palha | 12 palha + 2 madeira | 2 | 6 palha + 1 madeira | 1,1 kg |
| Porta de palha | 6 palha + 2 madeira + 2 fibra | 1 | idem | 1,8 kg |
| Teto de palha | 10 palha + 2 madeira | 2 | 5 palha + 1 madeira | 1,0 kg |

- Peso do kit = soma dos ingredientes (não inflado, ao contrário dos kits atuais): criar não muda o peso carregado e o limite de 30 kg não pune quem fabrica.
- Por que rende 2: abrigo grande custa 9 cliques de criar em vez de 16; a receita fica ímpar na porta (só 1 por abrigo).
- Madeira é "poste" (galho do chão à mão serve; machado não é obrigatório). Fibra só na porta (dobradiça).
- **Onde criar: na mão (Tab), sem bancada (P), todas as peças.** Motivo: o abrigo é o primeiro marco, antes da bancada. A picareta também sai na mão (antes exigia bancada rústica, que exige piso, que exige palha, que exige picareta: impasse); o machado segue na bancada.

### Custo de um abrigo 2 x 2 células (4 x 4 m) fechado com porta
Peças: 4 pisos, 7 paredes + 1 porta (perímetro de 8 bordas), 4 tetos. Pelo rendimento par: 2 criações de piso, 4 de parede (8 paredes, sobra 1), 1 de porta, 2 de teto = 9 criações.

| Material | Conta | Total |
|---|---|---|
| Palha | 16 + 48 + 6 + 20 | 90 |
| Madeira | 0 + 8 + 2 + 4 | 14 |
| Fibra | 2 | 2 |
| Peso | 90x0,1 + 14x0,5 + 2x0,1 | 16,2 kg |

- Carga: com picareta e machado (4 kg) restam 26 kg livres; 16,2 kg cabe de uma vez (folga 9,8 kg; com arco 1,5 kg, folga 8,3). Sem viagem de volta.
- Tempo de coleta, sem Vigor limitando: palha 90 x 2,1 s (3 golpes x 0,7) = 189 s; madeira 14 x 8 s (10 golpes x 0,8) = 112 s; fibra ~2 x 4 s = 8 s; total 309 s = 5,2 min.
- Com Vigor (12 golpes = 96 Vigor em 8,4 s, depois 1 s de espera + ~4,8 s de recuperação = ~1,2 s por golpe): palha 90 x 3 golpes x 1,2 = 324 s; madeira (machado, mesmo ritmo) 14 x 10 x 1,2 = 168 s; total ~8,3 min de golpes. Com deslocamento (x1,3 a 1,5): **10 a 12 min** (estimativa; o gasto de Vigor do machado não foi lido, assumi igual à picareta).
- Abrigo mínimo de 1 célula (1 piso, 3 paredes, 1 porta, 1 teto; criações pares dão 2 pisos, 4 paredes, 2 tetos, com sobra): 48 palha, 8 madeira, 2 fibra = 58 unidades, ~4,5 min de golpes com Vigor e ~6 min com deslocamento. É a porta de entrada do sistema.
- Palha por tempo: para comparar, a sela do Trike custa 30 unidades em 4 a 6 min. O abrigo 4x4 é 3,3x maior em unidades (99). É o "volume" decidido; valor a testar: se 10 a 12 min cansa, reduzir palha por peça em até 30% (faixa segura: palha por peça 3 a 6 no piso, 4 a 8 na parede; abaixo disso o abrigo vira trivial e o reparo, mais caro que refazer, deixa de fazer sentido).

## 4. Vida e golpes (etapa B)
Só peças que bloqueiam o passo horizontal são alvo: **parede e porta**. Piso e teto não bloqueiam dino (piso é chão; teto está a 2,4 m) e nunca recebem golpe de dino hoje; têm vida só por uniformidade com `Structure` (e para cascata/explosão futuras). `tier` 0 (palha). **Resistência por material (regra do autor, substitui `golpe - hardness`):** palha (pouca vida) e madeira (mais vida) sofrem dano de qualquer dino; pedra só de dinos grandes (Rex, mamute e semelhantes); metal de nenhum. Na etapa A só ficam vida e `tier`; o corte por porte do dino é da etapa B.

| Peça | Vida (P) | Compy (3) | Deino (12) | Trike (25) |
|---|---|---|---|---|
| Piso | 40 | não é alvo | não é alvo | não é alvo |
| Parede | 80 | 27 golpes (nunca ataca) | 7 golpes (5,8 s) | 4 golpes (5,5 s) |
| Porta | 50 | 17 golpes (nunca ataca) | 5 golpes (4,2 s) | 2 golpes (2,5 s) |
| Teto | 40 | não é alvo | não é alvo | não é alvo |

- Golpes = teto de vida/golpe. Tempo = 1 s de bloqueio + (golpes - 1) x cooldown (piso do ciclo; a animação alonga um pouco). Deino parede: 1 + 6x0,8 = 5,8 s. Trike parede: 1 + 3x1,5 = 5,5 s. Trike porta: 1 + 1x1,5 = 2,5 s.
- Palha atrasa uns 4 a 6 s e não segura ninguém: é o esperado para o tier 0. A segurança real vem do 1º tier de madeira.
- Trike selvagem só fere se provocado (herbívoro; só persegue quem o ataca).
- Reparo: [E], 1 palha = +15% da vida máxima (parede +12, porta +7,5), recusado a 100%. **Cooldown de reparo por jogador 1,0 s (P, faixa 0,8 a 2 s):** sozinho, 1 palha/s repara 12 de vida/s contra Deino 15/s e Trike 16,7/s: o reparo atrasa e não vence; em 2 jogadores (24/s) vence. Sem cooldown, 1 jogador seguraria qualquer ataque (estratégia degenerada).
- Reparar 100% de zero custa ~6,7 palha, igual ou acima de uma parede nova (6 palha). Reparo só compensa para dano parcial; é consequência da regra de 15%, não mudada.
- Destruída devolve 40% dos ingredientes arredondado ao inteiro mais próximo, como pickups no chão (não no inventário): piso 2 palha; parede 2 palha; porta 2 palha, 1 madeira, 1 fibra; teto 2 palha.

## 5. Encaixe (validação única, no host; a prévia do cliente usa a mesma função)
Uma função `StructureRules.check(kind, cell/edge, yaw)` devolve vazio (ok) ou a chave da recusa. O `Builder` atual gira 15° e mira livre; para peças de palha o item do kit marca `grid_piece` e o `Builder` passa a: mirar a célula/borda sob o ponto de mira, girar em passos de 90° e pintar a prévia no ponto encaixado.

Comuns: distância até o jogador no host <= `MAX_REQUEST_DISTANCE` (7 m); limite de peças por mundo `max_structure_pieces = 600` (P, @export; 600 StaticBody simples é leve na Godot, mas medir); o host gasta o kit só se a validação passar; dois pedidos na mesma borda/célula: vence o primeiro.

1. **Piso (fundação com altura):** célula sem piso. Terreno: raios nos 4 cantos e no centro (só a camada "world"). Primeiro piso: o topo fica `rise` acima do ponto MAIS ALTO da célula, escolhido na roda do mouse de 0,2 a 1,8 m em passos de 0,1 (padrão 0,5; a última escolha vale para a próxima peça da sessão); o corpo desce até 0,3 m abaixo do ponto mais baixo; recusa se (maior - menor) > 1,0 m ("O chão da célula tem mais de 1 m de desnível"). Piso com vizinho (4 lados): copia a cota do topo do vizinho (a roda não altera); válido se o chão da célula ficar entre 0,1 m e 2,8 m abaixo do topo (senão "chão alto demais" ou "baixo demais"); dois vizinhos com cotas diferentes: recusado. O host valida `rise` (finito, de 0,2 a 1,8) e recalcula tudo; a profundidade vai no pedido de nascimento, no save e no `StateSync`. Quem estava no chão da célula (pickup, saco) sobe para o topo; jogador, dino, árvore e pedra na parte enterrada barram. Parede, porta, teto, bancada e cama apoiam no topo. Acesso: 0,5 m não se sobe andando; o jogador sobe pulando até 1,1 m; acima disso a rampa da porta é o único acesso.
2. **Parede:** borda mais próxima da mira; livre (nenhuma parede ou porta); piso em pelo menos um dos dois lados. Giro de 90° troca para a outra borda do canto (desambiguação). Herda a cota do piso.
3. **Porta:** mesmas regras da parede, sem restrição extra. Giro de 90° inverte o lado da dobradiça. Uma porta por borda.
4. **Teto:** célula com piso e, em pelo menos 2 das 4 bordas, parede ou porta (aberta ou fechada). Na face inferior a 2,4 m do piso. Exige 2 apoios, então sala 3x3 precisa de paredes internas (limitação aceita; ver decisões do autor).
5. **Corpos:** a caixa da peça (encolhida 5 cm) não pode conter jogador nem dino. Vale também para o piso (quem está na célula sai antes).
6. **Fogo:** fogueira e panela (têm fogo) não instalam sobre piso: "Fogo não pode ficar sobre palha". Comedouro, galinheiro, bancada, serraria e saco de dormir instalam sobre o piso usando o topo dele como chão.
7. **Arbusto:** recusa se há arbusto vivo na caixa da peça; o arbusto colhido some e renasce em 120 s, mas não renasce a menos de 1,5 m do centro de uma peça (regra atual, `Bush.BLOCK_RADIUS`; as peças entram no grupo `structures`).

Textos de recusa (chaves `NOTICE_STRUCT_*`):
| Motivo | Texto |
|---|---|
| Parede/porta sem piso | "Precisa de piso ao lado" |
| Terreno inclinado | "Terreno muito inclinado" |
| Cota diferente do vizinho | "Os pisos precisam estar no mesmo nível" |
| Borda/célula ocupada | "Já tem uma peça aí" |
| Teto sem piso | "O teto precisa de piso" |
| Teto sem 2 paredes | "O teto precisa de 2 paredes na célula" |
| Corpo no lugar | "Tem alguém no lugar" |
| Arbusto | "Colha o arbusto antes" |
| Fogo sobre piso | "Fogo não pode ficar sobre palha" |
| Limite do mundo | "Limite de construções do mundo" |
| Longe | "Longe demais" |
| Sem chão | "Sem chão aqui" (já existe, `NOTICE_NO_SPACE`) |

## 6. Porta
- Altura da parede 2,4 m: jogador 1,8 m + pulo 1,1 m (pés a 1,1 m) não passa por cima; teto a 2,4 m deixa 0,6 m de folga sobre a cabeça. Vão 1,2 x 2,0 m: jogador (0,7 m) passa com folga.
- Dinos (largura = 2 x `body_radius`, folga de 0,1 m): Compy 0,28 passa; Deino 0,90 passa; Trike 2,2 não passa nem cabe na célula (1 célula = 2 m; o corpo tem 5 m). Altura dos modelos não está no dado: medir a AABB do modelo x `model_scale` do Deino para confirmar que passa em 2,0 m (fica em aberto).
- Estado `open` (bool), sincronizado e salvo. Aberta: sem colisão. Fechada: colisão da peça. Alterna instantâneo com [E] (sem animação na etapa A; se vier animação, a colisão só liga no fim).
- Qualquer jogador abre e fecha. Dino selvagem nunca abre (é parede para ele); dino domado também não abre: só segue pela porta aberta.
- Fechar com corpo no vão: recusado, "Tem alguém na porta" (consulta de forma no host, vão 1,2 x 2,0 m).

## 7. Co-op (P: padrão aberto, configurável)
- Todos os jogadores instalam, abrem, reparam e desmontam em qualquer peça, como a bancada hoje (sem dono). A peça guarda `built_by` (nome do jogador, no save) só para exibir "Feito por X" e para a opção de servidor `structure_edit_policy` (`all` padrão | `owner`): com `owner`, só quem construiu desmonta; peça de dono offline continua desmontável só por ele, mas abrir porta e reparar seguem livres (servidor público decide).
- **Desmonte [X] (segurar 1 s):** peça com vida cheia volta como o kit (100%); peça ferida devolve 40% dos ingredientes, como destruída (se devolvesse o kit, "desmontar e reinstalar" seria reparo grátis). Recusado se o resultado deixa algo sem apoio: piso com parede, porta, teto ou kit sobre ele ("Retire o que está sobre o piso"); parede ou porta que deixa um teto com menos de 2 apoios ("Retire o teto antes"). É uma verificação de desmonte, não a cascata decidida pelo autor.
- Dono offline: nada muda; as peças persistem no save do mundo e dinos selvagens as ferem normalmente (sem proteção de ausente; o jogo é co-op sem PvP).
- Rede: o host decide tudo; cliente só pede (RPC como `_request_build`). O pedido de instalar hoje não devolve o motivo da recusa: o host precisa responder ao autor do pedido com a chave de texto. `MultiplayerSpawner` de estruturas atual serve (posição + yaw bastam; célula e borda vêm da posição). `health` e `open` replicados.
- Save: cada peça no save do mundo com `get_save_data()` = `{health, open, built_by}`; a grade é reconstruída das peças do grupo ao carregar. (O suposto defeito de `state`/`save` não existe: `_load_world` converte `state` em `save`; conferido em teste.)

## 8. Função do abrigo (sem inventar clima)
O GDD exige função. Hoje o abrigo dá só:
1. Barreira física que atrasa o predador por 4 a 6 s (parede e porta de palha, tier 0) e deixa passar jogador, Compy e Deino pelo vão.
2. Chão (piso) e teto, ou seja, o "lugar" onde ficam saco de dormir, bancada, comedouro e galinheiro sem ficar soltos no mato.
3. Marcação de "sala fechada" (célula com piso, 2+ paredes e teto) como gancho de dado para o conforto (GDD: bônus de conforto, um efeito por vez). Sem efeito nesta etapa.
Honestidade: teto e piso não têm efeito de jogo hoje. Se o autor quiser cortar do escopo, o teto é o candidato (não bloqueia dino, não protege de clima que não existe). Pergunta em aberto abaixo.

## 9. Casos de borda
- Jogador ou dino na área ao instalar: recusado (regra 5), kit não gasto.
- Porta fechando em alguém: recusado (seção 6). Não há esmagamento.
- Dino domado trancado: dino selvagem preso quebra a porta/parede pela regra do bloqueio; dino domado não fere e fica encostado até o jogador abrir a porta. Domado trancado sem comida perde vida e morre (regra: morte permanente), por isso o aviso: ao fechar a porta com dino domado do jogador dentro da célula, "Seu dino está lá dentro" (aviso, não recusa). Não há pathfinding: dino que segue encosta na parede.
- Dino herbívoro selvagem pacífico dentro de abrigo fechado fica lá (não persegue, não fere): raro e aceito.
- Peça órfã após destruição (cascata fica para depois): teto sem 2 apoios, kit sem piso e parede sem piso ficam no lugar. É dívida conhecida, não bug.
- Parede sobre dino que nasce depois (filhote que eclode dentro): sem tratamento; o filhote nasce no ponto do ovo.
- Dois jogadores instalam a mesma borda: o segundo recebe "Já tem uma peça aí" e não perde o kit.
- Peça instalada sobre o terreno com kit já ali: pela regra 5 e `_is_clear`, o kit conta como obstáculo.

## 10. Conflitos com regras e código existentes
1. `Builder`: gira em passos de 15°, mira livre e `_is_clear` usa esfera 0,5 m só em world+dino (jogador atravessa). Peças usam grade e 90°; a consulta de corpos precisa incluir a camada do jogador.
2. Camadas: `WORLD_MASK = 1` serve de raio de chão. Peças em layer 1 viram "chão" do raio (piso vira terreno, parede e teto atrapalham). Proposta: camada 5 (valor 16) "construção"; máscaras do jogador (11), dino e `OBSTACLE_MASK` (9) ganham 16; o raio de chão do piso ignora peças. Para kits sobre piso, o raio deve enxergar o piso (por isso kit usa 1+16 e piso usa só 1).
3. `Bush.clear_around` remove arbustos em silêncio ao instalar; a regra 7 recusa em vez disso. Mudar o fluxo (peças não chamam `clear_around`).
4. "Decoração sempre tem função": teto e piso só têm função de base (seção 8). Risco de ferir a regra.
5. [E] já faz seguir/ficar/trabalhar e acabou de ganhar abrir porta e reparar. Proposta: toque em [E] = abrir/fechar a porta e reparar nas demais peças; na porta ferida, segurar [E] por 0,6 s repara. Desmontar em [X] (verificado livre no Input Map).
6. Peso dos kits: os atuais são inflados (fogueira 3 kg para ingredientes ~7); os de palha seguem soma. Inconsistência a registrar em `docs/decisoes.md`.
7. Nada contra "máquinas nunca substituem dino": peças não produzem nada.

## 11. Etapas
**Etapa A (peças, encaixe, porta, save, rede).** Receitas e 4 kits (`data/receitas/`, `data/itens/kit_thatch_*.tres`); cenas das 4 peças com `Structure` (só vida e dados); `StructureRules`; grade; `Builder` com snap e 90°; porta com `open`; camada nova; `built_by`; save/load; limite por mundo; textos; desmonte [X]; prévia de peça. Sem dano e sem reparo (vida cheia e imortal).
**Etapa B (dano, reparo, destruição).** `Structure.take_damage` com `tier` (material); bloqueio de 1 s no `dino.gd` para selvagem em CHASE; golpe contra parede/porta; [E] reparar com cooldown 1 s; destruição com 40% de devolução como pickups; desmonte de peça ferida; textos.

## 12. Critérios de teste
Etapa A:
1. Criar 1 piso na mão com 8 palha: ganha 2 kits de 0,4 kg; peso do inventário confere.
2. Abrigo 4x4 completo (90 palha, 14 madeira, 2 fibra): 9 criações, peso 16,2 kg, cabe com 26 kg livres.
3. Parede sem piso nos dois lados: "Precisa de piso ao lado"; com piso em um lado: instala.
4. Duas paredes na mesma borda: segunda recusada "Já tem uma peça aí", kit mantido.
5. Giro de 90° mantém a peça na grade; piso instalado em 4 células vizinhas fica sem fresta (face a face).
6. Teto com 1 parede na célula: recusado; com 2 (inclusive canto): instala; com porta contando como apoio.
7. Teto sem piso na célula: "O teto precisa de piso".
8. Jogador de pé na célula: piso e parede recusados, "Tem alguém no lugar"; dino domado idem.
9. Porta fechada: jogador não passa; aberta: passa (1,2 m); Trike nunca passa; Compy e Deino passam (medir altura).
10. Fechar a porta com jogador no vão: recusado, "Tem alguém na porta".
11. Fogueira sobre piso recusada; saco de dormir, bancada e comedouro instalados sobre piso ficam na cota do piso.
12. Arbusto na célula: "Colha o arbusto antes"; arbusto colhido não renasce a menos de 1,5 m.
13. Co-op (2 instâncias): peça instalada por A aparece para B na mesma posição; B abre a porta e A vê; instalar na mesma borda ao mesmo tempo gera uma só peça.
14. Salvar e carregar: peças, porta aberta/fechada e `built_by` voltam; `max_structure_pieces` recusa a peça 601.
15. Desmonte [X] de peça inteira devolve o kit; piso que sustenta parede ou porta: recusado (itens sobre ele quebram, com aviso); parede com teto dependente: "Retire o teto antes".
16. Desnível de 0, 0,5 e 1,0 m na célula instala (topo 0,5 m acima do ponto mais alto); de 1,2 m: recusado; alturas 0,2, 0,5, 1,1 e 1,8 m instalam; pedido forjado de 5 m, NaN, negativo ou infinito: recusado sem gastar kit; vizinho copia a cota; chão alto ou baixo demais para o vizinho: recusado; host, cliente e quem entra depois veem a mesma cota e profundidade; a rampa da porta externa sobe andando (até 30 graus), some com piso do lado de fora e volta ao retirá-lo.
Etapa B:
17. Deino selvagem perseguindo contra parede: 1 s sem avanço, primeiro golpe em 1 s, parede cai em ~5,8 s (7 golpes); porta em ~4,2 s (5 golpes).
18. Trike provocado: 4 golpes na parede, 2 na porta; Trike pastando não fere nada.
19. Compy selvagem nunca fere; flecha contra parede não tira vida; dino domado nunca fere.
20. Reparo: [E] com palha = +15% da vida, cooldown 1 s por jogador; a 100% recusa "Já está inteira"; sem palha "Falta palha"; 2 jogadores vencem um Deino, 1 só não.
21. Destruída: parede solta 2 palha; porta 2 palha, 1 madeira, 1 fibra, no chão como pickups.
22. Peça ferida desmontada não devolve o kit, só 40%.
23. Teto órfão após destruir parede continua no lugar (dívida conhecida).
24. Dono offline: peça segue no mundo, selvagem a fere; `structure_edit_policy = owner` impede desmonte de outro jogador.

## 13. Só o autor decide
1. Tecla do reparo e da porta (toque em [E] + segurar na porta ferida) e [X] para desmontar.
2. Co-op aberto (todos desmontam) ou só dono; dono offline.
3. Recusar instalação sobre arbusto ou deixar sumir em silêncio como hoje.
4. Função do abrigo: aceitar "só barreira e base" ou criar conforto já; e se o teto fica na etapa A.
5. Teto com 2 apoios (limita salas) ou 1 apoio mais teto vizinho.
6. Fogueira e panela sobre piso de palha (recusa proposta).
7. (Substituída pela regra de resistência por material: palha e madeira, qualquer dino; pedra, só dinos grandes; metal, nenhum.)
8. Vão da porta de 1,2 m: deixa Deino selvagem entrar com a porta aberta; se o autor quer só dino pequeno, 0,9 m barraria o Deino (0,9 + folga).
9. Quanto custa o primeiro abrigo: 10 a 12 min parece muito ou pouco.
10. Peso inflado dos kits antigos: manter ou normalizar.

## 14. Calculado x precisa jogar
Calculado: custos, pesos, golpes e tempos por dano e cooldown, vãos de porta contra `body_radius`, carga de 16,2 kg. Precisa jogar: os 10 a 12 min (sensação e Vigor do machado), o ritmo de reparo contra ataque, se Deino de 0,9 m realmente atravessa o vão com a colisão atual, se 600 peças pesam, a altura real dos modelos, e o conforto da prévia em grade com giro de 90°.

## Decisões do autor (2026-12-21, valem sobre o texto acima)

- Co-op: todos os jogadores abrem a porta, reparam e desmontam. A opção de servidor para restringir ao dono fica para depois.
- Vão da porta de 1,2 m: Comp e Nychus passam, Trike não.
- Instalar sobre arbusto: o arbusto some e não renasce ali, como nas construções de hoje (não recusa).

## Decisões do autor e regras de implementação (etapa A, 2026-12-21)

Prevalecem sobre o texto acima.

- Todas as peças já na etapa A, teto incluso, com as receitas e pesos desta spec, criadas na mão.
- Teto: precisa de apoio em pelo menos 1 borda com parede ou porta, ou de 1 teto vizinho já apoiado; não exige piso na célula.
- [E] abre e fecha a porta (vão de 1,2 m: o Nychus passa, o Trike não). Desmontar: segurar [X] por 1 s; a peça volta inteira como kit; recusado se a peça sustenta outra (parede/porta sobre piso, teto sobre parede/porta) ou se o inventário não comporta.
- Co-op: todos abrem, reparam e desmontam.
- "Fundação" = o piso (só o de palha por enquanto). A bancada rústica só instala sobre fundação (`requires_foundation` no kit); saco de dormir, fogueira, panela, comedouro, serraria e galinheiro seguem livres no chão (fogueira e panela continuam proibidas sobre piso de palha). Bancada antiga no chão continua onde está e funcionando.
- Piso removido ou destruído: os itens instalados sobre ele quebram (somem com efeito simples, sem devolver kit); o conteúdo (comida do comedouro etc.) cai como pickup. Desmontar piso não é recusado por causa dos itens; o aviso do [X] diz que eles vão quebrar. Segue recusado se o piso sustenta parede ou porta. Uma função única no host (`World.break_items_on`), reaproveitada na etapa B.
- Arbusto: só a fundação impede o renascimento; outras construções não interferem. Instalar sobre um arbusto o faz sumir; se há um objeto exatamente no lugar, ele espera.
- Resistência por material (peças: fundação, parede, porta, teto): palha e madeira sofrem dano de qualquer dino; pedra só de dinos grandes (Rex, mamute); metal de nenhum. Substitui `golpe - hardness`. Etapa A: só vida e `tier`; sem `hardness`, sem dano.
- Abrigo = barreira contra dinos; sem conforto nem clima.
- **Fundação com altura (pedido do autor):** ver o item "Piso" das regras de encaixe. Números nomeados em `StructureRules` (`RISE_MIN/MAX/STEP/DEFAULT`, `MAX_SLOPE`, `BURY`, `GROUND_BELOW_MIN/MAX`).
- **Rampa da porta:** a porta numa borda externa (só um lado com piso) ganha uma rampa até o chão do lado de fora, parte da porta (sem peça nem custo), comprimento = queda / tan(30 graus) (3,1 m a 1,8 m de altura). Se não há espaço, a rampa fica mais curta (e mais íngreme) ou não aparece, e o aviso no log diz qual. Piso instalado do lado de fora a esconde; retirado, ela volta. A colisão da rampa é da camada "structure"; o terreno e o raio de chão ignoram a rampa; o raio de caminho do dino também.
- **Instalar:** Q e E giram qualquer item (a roda deixou de girar); a roda ajusta a altura só do primeiro piso (nas outras peças fica sem função; o zoom virá no próximo bloco). Enquanto instala, E e Q não disparam interagir nem outra ação; ao terminar, a tecla ainda pressionada também não.
