# Parasaur, Rex e Bronto: entrada dos três dinos do pacote Quaternius (SHIRO, 2026-12-21)

Spec de design: nenhum código ou dado foi alterado. (P) = proposta a testar jogando. Contas sobre valores lidos do código em 2026-12-21. Implementação é do `SORA`. Complementa `atributos-por-especie.md` (regra por porte e Fechamento), `recursos-esgotam.md` (reposição) e `sela.md`.

## 0. Regras do autor que valem aqui

- Parasaurolophus: **alerta** de animais selvagens próximos (principal), **cuidar de filhotes** (secundária) e **montaria rápida de iniciante** (confirmada). Fase início.
- Tyrannosaurus: combate pesado, linha de frente contra chefes e grandes predadores. Fase final.
- Todo dino pode ser montaria se tiver tamanho suficiente; Comp não tem. Rex, Bronto e Parasaur são montáveis quando domados, cada um com sela própria (até 30%).
- Atributos com base e ritmo próprios por espécie e tamanho; Carga ainda sem efeito.
- Fere pedra: só porte do Rex para cima (Rex, Bronto) e mamute; ninguém fere metal; todos ferem palha e madeira; Parasaur não fere pedra.
- Dino nasce a 50 m ou mais de fundação; placa só se lê a até 5 m; morte de dino é permanente.

## 1. Nomes, modelos e recomendação do Bronto

| Espécie | Nome curto | Modelo | Observação |
|---|---|---|---|
| Parasaurolophus | **Parasaur** | pacote Quaternius, **ainda não está no repositório** (só `apatosaurus`, `trex`, `triceratops`, `velociraptor` em `assets/models/dinos/`) | Baixar, importar e registrar em `CREDITS.md` (autor, origem, CC0, uso). Confirmar o prefixo das animações (padrão do pacote: `Armature|Parasaurolophus_`) |
| Tyrannosaurus rex | **Rex** | `trex.fbx` (já no repo, 12,3 m medido no `ScaleModel`) | Nome curto igual ao popular |
| Brontosaurus | **Bronto** | `apatosaurus.fbx` (22 m medido) | Modelo é um Apatosaurus; o jogo o chama Brontosaurus |

"Para" sozinho foi evitado: confunde com a preposição em frases ("selar Para", "alimentar o Para"). Nenhum dos três se confunde com Comp, Trike, Nychus, Therizino, Stego (iniciais e tamanhos diferentes; "Rex" tem 3 letras e cabe na placa).

**Recomendação (decisão 1):** o Bronto **assume a função de carga pesada que o GDD dá ao Brachiosaurus** ("carrega muito peso, base móvel em expedições longas", final de jogo). Motivos: é o modelo que existe; mesma ecologia (herbívoro de pescoço longo, gigante); o GDD usa o Brachiosaurus também no moinho (`recursos.md`: gira o moinho, -50% de peso de madeira e pedra), e tudo isso passa ao Bronto. Sem Brachiosaurus no jogo, não haveria duas espécies disputando a mesma função. O texto do GDD é do autor: só ele troca o nome.

## 2. Tamanho de cada um e "tamanho suficiente" para montar

Medidas do jogo (m). `body_length` e `body_radius` são a cápsula do corpo (tronco), sem pescoço e cauda.

| Espécie | Comprimento total | Altura do dorso | `body_length` | `body_radius` | Porte |
|---|---|---|---|---|---|
| Parasaur | ~9,5 (conferir no modelo; real ~9,5) | ~2,6 | 5,5 | 0,85 | Grande leve |
| Rex | 12,3 (medido) | 3,9 (medido) | 7,5 | 1,3 | Gigante predador |
| Bronto | 22,0 (medido) | 4,5 (medido) | 11,0 | 2,0 (corpo); pegada de física 2,4 (ver 7.2) | Gigante tanque |

`model_scale` de cada um: usar a mesma escala que o `ScaleModel` já calculou para Rex e Bronto (`target_length_m` 12,3 e 22,0); o do Parasaur sai de comprimento alvo 9,5, conferido no editor.

**Critério de "tamanho suficiente" (dado por espécie):** `body_length >= DinoSpecies.RIDE_MIN_BODY_LENGTH`, constante 3,0 m. Cabe ao `is_rideable` (continua sendo o dado; a regra só impede dado errado).

| Espécie | `body_length` | Pode ser montaria? |
|---|---|---|
| Comp | 0,6 | não |
| Nychus | 2,0 | **abaixo de 3,0: ficaria de fora** (decisão do autor; incluí-lo exigiria baixar a constante para 2,0, o que não afeta nenhum outro) |
| Trike | 5,0 | sim |
| Stego | 5,5 | sim (a spec de atributos dizia "não nesta fase"; a regra nova prevalece, a decisão de fase fica com o autor) |
| Parasaur | 5,5 | sim |
| Rex | 7,5 | sim |
| Bronto | 11,0 | sim |
| Therizino | a definir | pela mesma conta |

> **Revisão de 2026-12-23 (pedido do autor):** o Nychus é montável, mesmo abaixo do corte de 3,0 m. Ele é a exceção por id (`RIDE_EXCEPTIONS` em `tests/species_check.gd`); o corte continua em 3,0 m, e o Comp e o Citipati seguem sem montaria. Ver `docs/decisoes.md`.

Teste de dados: falha se `is_rideable` e `body_length < 3,0`, ou se `is_rideable` e `saddle == null`.

## 3. Atributos (base, por nível, por ponto)

Fórmula do código (`_apply_genes`): valor = base x (1 + por_nível x (nível - 1) + por_ponto x pontos). Níveis: 1 com 0 pontos; 10 com 2 pontos; 30 com 6 pontos (a média sorteada é (nível - 1) / 5 por atributo). Caso extremo é indicado à parte.

| Espécie | Atributo | Base | Por nível | Por ponto | Nível 1 | Nível 10 (2 pt) | Nível 30 (6 pt) |
|---|---|---|---|---|---|---|---|
| Parasaur | Vida | 110 | 0,0175 | 0,045 | 110 | 137 | 196 |
| | Força | 10 | 0,01 | 0,05 | 10,0 | 11,9 | 15,9 |
| | Vigor | 180 | - | 0,12 | 180 | 223 | 310 |
| | Torpor | 70 | 0,07 | - | 70 | 114 | 212 |
| Rex | Vida | 500 | 0,02 | 0,05 | 500 | 640 | 940 |
| | Força | 40 | 0,01 | **0,08** | 40,0 | 50,0 | 70,8 |
| | Vigor | 300 | - | 0,10 | 300 | 360 | 480 |
| | Torpor | 240 | 0,07 | - | 240 | 391 | 727 |
| Bronto | Vida | 900 | **0,03** | **0,06** | 900 | 1251 | 2007 |
| | Força | 36 | 0,01 | 0,05 | 36,0 | 42,8 | 57,2 |
| | Vigor | 350 | - | 0,10 | 350 | 420 | 560 |
| | Torpor | 300 | 0,07 | - | 300 | 489 | 909 |

- Contas de conferência: Parasaur Vida n10 = 110 x (1 + 0,0175 x 9 + 0,045 x 2) = 137,2; n30 = 110 x (1 + 0,5075 + 0,27) = 195,5. Rex Força n30 com 10 pontos (extremo) = 40 x (1 + 0,29 + 0,8) = 83,6. Bronto Vida n30 = 900 x (1 + 0,87 + 0,36) = 2007. Torpor n10 = base x 1,63; n30 = base x 3,03.
- **Rex: nunca mata um jogador de 100 de Vida com uma mordida**, mesmo no extremo (83,6). Nível 1 mata em 3 mordidas (120); nível 10 e 30, em 2. Isso é a ameaça sem ser injusta.
- Rex = predador (Força por ponto 0,08, como o Nychus; Vida com ritmo comum). Bronto = tanque (Vida por nível e por ponto altos; Força comum). Nunca os dois no mesmo dino (regra de `atributos-por-especie`).
- Parasaur: Vigor por ponto 0,12 (montaria), Vida e Força de ritmo leve. Valor extremo de Vigor, 10 pontos: 180 x 2,2 = 396.
- **Exceções à tabela de porte:** Rex Força base 40 fica abaixo da faixa "Gigante 50 a 100" (para o jogador de 100 de Vida sobreviver a uma mordida de nível alto); o Bronto fica na faixa de Vida (400 a 900) no teto. Atualizar a linha "Gigante" de `atributos-por-especie` quando aprovado.
- Ordem entre espécies (testável): Vida base Comp 30 < Nychus 80 < Parasaur 110 < Stego 160 < Trike 200 < Rex 500 < Bronto 900. Força base: Comp 3 < Parasaur 10 < Nychus 12 < Stego 20 < Trike 25 < Bronto 36 < Rex 40.
- **Carga:** sem campo, sem efeito (regra mantida). **Aptidão do Parasaur** vale para o alerta (seção 6.4) e para o raio do cuidado (sem uso por ora).
- Flechas de sono (25 de torpor, nível 1): Parasaur 3, Rex 10, Bronto 12. Flechas de dano (18): Parasaur 7, Rex 28, Bronto 50.

## 4. Velocidades

Jogador: andar 4,0; correr 7,0; custo de correr 15 de Vigor/s com 100 de Vigor = **6,7 s de corrida (47 m)**, regenera 20/s após 1 s e só volta a correr com 25: média de ~6,25 m/s num trecho longo. Trike: 4,5 montado, 6,0 correndo.

| Espécie | Andar | Correr (selvagem) | Montado sem correr | Montado correndo | Vigor montado (nível 1) | Alcance correndo |
|---|---|---|---|---|---|---|
| Parasaur | 1,6 | **8,5** | 5,0 | 8,5 | 180 / 15 = **12,0 s** (n30, 6 pt: 20,7 s) | 102 m |
| Rex | 2,0 | **6,0** | 3,5 | 6,0 | 300 / 15 = 20,0 s | 120 m |
| Bronto | 1,2 | **4,0** | 2,2 | 4,0 | 350 / 15 = 23,3 s | 93 m |
| (ref.) Trike | 1,5 | 6,0 | 4,5 | 6,0 | 200 / 15 = 13,3 s | 80 m |

- Parasaur montado corre **21% mais que o jogador** (8,5 contra 7,0), anda 25% mais (5,0 contra 4,0) e cobre 102 m sem parar (jogador 47 m), 42% mais que o Trike (6,0). É o que "montaria rápida de iniciante" quer, e também é a única forma de fugir do Rex com folga (6,0).
- **Rex 6,0 contra jogador a pé:** o jogador em ciclos de corrida e pausa faz ~6,25: ganha pouco (0,25 m/s). A fuga a pé funciona porque o Rex **desiste** (seção 8.3), não porque é mais rápido; com distância inicial de 15 m ou mais ele nunca alcança em 20 s. Em linha reta contra um Trike montado (6,0) há empate.
- Bronto montado a 4,0 é mais lento que o jogador correndo (7,0) e igual ao andar: a função dele é carregar, não viajar rápido.

## 5. Estruturas, estados de alvo e novos campos de dado

Campos novos em `DinoSpecies` (todos com padrão que preserva as espécies atuais):

| Campo | Padrão | Parasaur | Rex | Bronto | Uso |
|---|---|---|---|---|---|
| `structure_tier` | (spec atributos) | 1 | **2** | **2** | fere palha e madeira (1) ou também pedra (2); metal ninguém |
| `alert_level` | 0 | 1 (leve) | 2 (alarme) | 2 | o que dispara no alerta do Parasaur (seção 6); Comp 1, Trike 1, Stego 1, Nychus 2 |
| `strike_arc` | 0,5 (120 graus frontal) | 0,5 | 0,5 | **-1 (360 graus)** | cosseno mínimo do golpe; o Stego usa a mesma ideia (cauda) |
| `prey_min_health` / `prey_max_health` | 0 / 0 (sem limite) | - | 70 / 700 | - | só caçador: a vida máxima da presa. Nychus passa a 0 / 450 |
| `leash_radius` | 0 (sem coleira) | 0 | 65 | 0 | selvagem não passa deste raio do ponto de origem |
| `tameable` | true | true | **false nesta fase** | **false nesta fase** | `false`: flecha de sono dorme, mas o dino não vira domado |
| `footprint_radius` | 0 (usa cápsula deitada) | 0 | 0 | 2,4 | física em pé, seção 7.2 |
| `avoid_foundation_radius` | 0 | 0 | 0 | 30 | selvagem gigante não anda a menos disto de fundação |
| `wild_target`, `respawn_seconds`, `spawn_zone` | por espécie | 4, 900 | 1, 1800 | 2, 2400 | reposição, seção 10 |
| `wild_level_min` / `max` | 1 / 30 | 1 / 10 | 15 / 30 | 10 / 30 | nível do selvagem por zona |

Efeitos de `structure_tier`: ainda **não há dano a estruturas** (a etapa B das construções de palha define vida e `tier`). Até lá os três só colidem com peças e nenhum dino as ataca. Quando houver: Rex e Bronto selvagens **não atacam construção por conta própria** (só seres vivos); ferem a construção só quando ela é alvo da briga (ex.: dino domado de ataque ordenado). Para ataques deliberados a base, é decisão do autor (13.7).

## 6. Parasaur: alerta, cuidado de filhotes e montaria

### 6.1 Ficha

| Item | Valor |
|---|---|
| Dieta | herbívoro; mesmas comidas do Trike (itens existentes) |
| Temperamento | herbívoro de bando; revida fraco ao ser atacado (como o Trike); foge só com torpor >= 70% e **foge de predador** (6.3) |
| Percepção (alerta) | raio 40 m (6.4) |
| Golpe | coice frontal: `attack_range` 3,5; `attack_hit_time` 0,4; `attack_cooldown` 1,8; dano = Força (10 a 16); área frontal 120 graus |
| Bando | `herd_radius` 20; 4 no mapa (6.7) |
| Doma | torpor 70: **3 flechas de sono** no nível 1 (Trike 4); 4 comidas (`taming_food_amount`; Trike 5); tempo real a jogar; risco: coice de 10 e o bando que entra na briga |
| Corpo | carne 5 (Trike 8, Stego 6); sem couro (não existe) |
| Ovo | `egg_color` (0,55, 0,68, 0,62); gestação, cooldowns e crescimento nos padrões |
| Estruturas | `structure_tier` 1 |
| Montaria | sim, 6.5 |

### 6.2 Funções (função única, três usos coerentes)

Alerta (principal), cuidar de filhotes (secundária) e montaria (confirmada). São três usos de um dino leve e sensível; a ordem `STAY` na base vira "sentinela e creche", e `FOLLOW` com sela vira montaria. Nada disso exige posto de trabalho: o Parasaur **não tem `work_kind`**.

### 6.3 Alerta: quem dispara, para quem, o que se vê e ouve

> **Modo vigilante (regra do autor, 2026-12-22):** o Parasauro só detecta dinos com o modo vigilante ligado. Tudo nesta seção, na 6.4 e na 6.7 sobre o alerta vale **somente com o modo ligado**. O dono liga e desliga na tela do dino. Desligado é o padrão (inclusive para Parasauros já domados em saves antigos): não detecta, não avisa, não toca a trompa e não ganha XP de alerta. A placa mostra "Modo vigilante" em texto pequeno quando ligado. Selvagem não alerta o jogador. O cuidado de filhotes e a montaria não dependem do modo.

**Quem dispara:** todo selvagem (não domado, não filhote? ver abaixo) que entra no raio, com `alert_level` > 0. Domados, o próprio Parasaur e dinos de outro dono nunca disparam. O host varre a cada 1 s, só Parasaurs domados, adultos, vivos e acordados.

**Dois níveis (dado `alert_level`):**

| Nível | Quem | Aviso |
|---|---|---|
| 1, aviso leve | herbívoros e pequenos: Comp, Trike, Stego, Parasaur selvagem | texto pequeno no log de atividades + 1 nota suave; sem tela cheia |
| 2, alarme | carnívoros caçadores (Nychus, Rex) e gigantes (Bronto) | texto vermelho no centro da tela por 4 s + seta na borda + trompa do Parasaur |

**Contra o ruído constante** (Comp e Trike pastando perto não podem apitar o tempo todo):
1. **Uma vez por animal na entrada**; ele só dispara de novo se **sair do raio e voltar** depois de 60 s (leve) ou 30 s (alarme).
2. **Fusão do leve:** avisos leves dentro de 10 s viram um só ("Movimento à direita"), no máximo 1 a cada 15 s por jogador. Bando de Triceratops = 1 aviso, não 3.
3. **Alarme não é fundido com leve:** o alarme interrompe e silencia o leve por 10 s. No máximo 1 alarme a cada 5 s por jogador.
4. **Escalada do alarme:** um segundo aviso "Está chegando!" quando o mesmo animal cruza **metade** do raio (20 m); depois, mais nada daquele animal enquanto estiver no raio.
5. **Vários Parasaurs não somam:** o controle é por animal e por jogador no host, não por Parasaur. Três Parasaurs perto da base dão um aviso por animal, não três.
6. Selvagem em repouso depois de matar ou dormindo (nocauteado) não dispara. Comp muito perto do jogador (a menos de 8 m, ele já o vê) não dispara leve.

**O que o jogador vê e ouve, sem quebrar a regra da placa (nome, sexo e nível só a até 5 m):**
- **Nunca mostra espécie, sexo nem nível.** Mostra **classe, direção relativa à câmera e distância arredondada a 10 m**: "Algo se move à direita" (leve); "PERIGO: predador à frente, a ~40 m" ou "Animal gigante atrás, a ~50 m" (alarme). A classe vem do `alert_level` e do porte (gigante = `body_length` >= 8), não do nome.
- Direções: oito setores relativos ao olhar (frente, frente-direita, direita, ..., esquerda).
- Som: leve = nota curta e baixa (2D, sem direção); alarme = **trompa do Parasaur** (tipo ressonante, característico da espécie), 3D, ouvida a até 70 m por qualquer jogador (inclusive quem não tem Parasaur domado).
- Seta de borda de tela por 6 s apontando o lado; some sozinha.

**Para quem:** o dono do Parasaur e todo jogador a até 60 m dele (co-op: o aviso de quem monta e dos amigos por perto). Fora de 60 m, ninguém recebe. Montado, o alerta **continua valendo ao redor do Parasaur** e o aviso vai ao cavaleiro (que está a menos de 60 m por definição).

### 6.4 Raio e Aptidão

Raio de alerta = **40 m x (1 + 0,03 x pontos de Aptidão)**, teto +40% (56 m, 14 pontos). Nível 1, 0 pontos: 40 m; nível 30, 6 pontos: 47 m. Primeiro uso real de Aptidão fora do trabalho (coerente com a seção 10.4 de `atributos-por-especie`: -3% por ponto, teto 40%). Faixa segura do raio base: 30 a 60 m (abaixo de 30 o aviso chega junto do predador; acima de 60 ele apita em tudo e passa do alcance de 60 m de quem recebe).
Comparação: Nychus enxerga 14 m; o alarme do Parasaur dá **26 m de antecedência** (40 - 14), ~4 s de corrida do Nychus (6,5 m/s). Rex enxerga 30 m: **10 m de antecedência** só (1,6 s). Por isso o raio do Parasaur é maior que o do Rex, mas **o Rex também é percebido por outros sinais** (8.2).

### 6.5 Selvagem

- O selvagem **não avisa o jogador com texto nem seta**, só **trompa** (som 3D até 70 m) ao ver um alarme-nível 2 a 40 m. É o sinal ambiente: o jogador aprende que trompa = perigo por perto.
- **Fuga do bando:** ao ver um caçador selvagem (alarme nível 2 e `State.CHASE`) a menos de 30 m, todo o bando (`herd_radius` 20) foge, correndo 8,5 até 45 m do caçador (`forget_distance`). Reaproveita `FLEE` com `_target` = caçador.
- Selvagem filhote: não dispara alerta (não aparece no mapa de início).

### 6.6 Cuidar de filhotes: o que existe hoje e o efeito proposto

**Hoje (lido no código):** estágios por `growth_age`: filhote 0 a 600 s, jovem 600 a 1800 s, adulto 1800 s (constantes `JUVENILE_SECONDS`, `ADULT_SECONDS`); só dino domado cresce (`_process_growth`, +1 s por segundo). Filhote com 35% do tamanho; golpe do jovem vale metade, filhote não ataca nem trabalha. Fome do filhote x2 (`BABY_HUNGER_MULT`), **não come do comedouro**: só na mão do dono (`request_hand_feed`). O recém-nascido nasce de barriga cheia (`food = max_food`, `_adopt_newborn`). Ovo choca na fogueira (fonte de calor a 6 m), 5 min de choco e 15 de estrago (sugestão não aprovada).

**Conta:** a fome do filhote é `2 x max_food / 2400 s` = 0,083/s: em 600 s perde 50 de 100. **Ele nunca passa fome no estágio filhote**; o jovem já come do comedouro. Logo "ser alimentado do comedouro" e "gastar menos comida" não têm efeito mensurável hoje: **não escolhi esses**.

**Efeito proposto (único): "Cuidado" acelera o crescimento.** Enquanto houver um Parasaur domado, adulto, vivo, acordado, **não montado**, a até **15 m** de um filhote ou jovem **de qualquer espécie** (do mesmo dono), o `growth_age` desse filhote soma **1,5 s por segundo** em vez de 1,0.
- Conta: 1800 s / 1,5 = **1200 s (20 min) até adulto**, contra 30 min: economiza 10 min; filhote 600 s -> 400 s.
- **Teto e não soma:** o efeito é binário (x1,5). Dois Parasaurs perto dão x1,5, não x2,25. Cada Parasaur cuida de **no máximo 6** filhotes (os 6 mais perto dele); um sétimo cresce no ritmo normal. O host escolhe o cuidador mais perto; o filhote guarda `caretaker_id` só em memória.
- Faixa segura do multiplicador: 1,25 a 2,0 (abaixo de 1,25 ninguém percebe; acima de 2,0 a criação vira "máquina" e tira o peso da fome).
- Aptidão **não** altera o cuidado (já altera o alerta).
- Segundo efeito possível (não recomendado agora): o Parasaur alimenta na mão (sem o dono): inútil pela conta acima enquanto o recém-nascido nasce cheio; vale reavaliar se a Fase 3 passar a nascer com 50%.
- Vale para o ovo? Não: só para o dino já nascido (o choco é da fogueira e da futura chocadeira).

### 6.7 Montado ou longe da base

- **Montado:** o **alerta continua** ao redor do Parasaur e avisa o cavaleiro (e quem está a até 60 m). O **cuidado fica desligado** (ele sai da base): os filhotes voltam ao ritmo normal e o crescimento acumulado não se perde.
- **Longe da base (STAY longe, ou FOLLOW sem montar):** alerta ligado onde ele estiver; cuidado só vale para quem estiver a 15 m dele. Viajar com ele deixa os filhotes da base sem o efeito (decisão do autor, 13.3).
- **Trabalhando:** o Parasaur não trabalha em posto.
- **Dormindo (nocauteado) ou morto:** nada funciona; morte é permanente.

### 6.8 Sela do Parasaur (nível 1)

| Item | Valor |
|---|---|
| Item | `saddle_parasaurolophus` (nível 1, "Sela rústica"), estação `rustic_workbench` |
| Receita | **4 madeira, 10 fibra, 6 palha** (20 unidades; sem pedra) |
| Peso | 4 kg (Trike 6 kg) |
| Redução | 10% (teto de 30% por `SaddleData.MAX_REDUCTION`) |
| Por que é mais barata e diferente da do Trike | Trike: 10 madeira, 8 fibra, 8 palha, 4 pedra (30 unidades). Parasaur é leve: mais corda (fibra), pouca madeira, sem pedra |
| Tempo de coleta à mão | madeira 4 x 8 s = 32 s; fibra 10 x ~4 s = 40 s; palha 6 x 2,1 s = 13 s: **~85 s** de golpes contra ~156 s do Trike; com deslocamento, 3 a 4 min |
| Assento (P) | `seat_offset` ~ (0, 2,4, -0,2); `saddle_offset` e `saddle_seat_offset` conferir no modelo (ossos `Hips`/`Shoulders` do pacote) |
| Níveis 2 e 3 | iguais ao Trike: couro curtido + corda, depois lingote de ferro (ainda não existem) |

Fibra vem de arbustos (12 no mapa atual; 3 fibras a cada 120 s por arbusto): 10 fibras pedem ~4 arbustos; é o gargalo. Se faltar fibra, trocar 2 fibras por 2 palhas; ver 13.8.

## 7. Rex

### 7.1 Ficha

| Item | Valor |
|---|---|
| Dieta | carnívoro; mesma carne dos carnívoros (sem item novo) |
| Temperamento | **caçador solitário territorial**: patrulha, caça o que vê, não vive em bando, não persegue além da coleira |
| Percepção | `sight_range` 30 m; `forget_distance` 45 m; interesse no alvo 15 a 25 s |
| Presas | seres com Vida máxima entre 70 e 700: **jogador, Nychus, Parasaur, Stego, Trike** e domados deles; ignora Comp (<70) e Bronto (>700) |
| Mordida | `attack_range` 5,0 (do centro); `attack_hit_time` 0,6 (a mordida demora a cair: dá tempo de se afastar); `attack_cooldown` 2,2; dano = Força; área frontal 120 graus (acerta quem está junto no cone, ex. dois dinos lado a lado) |
| Descanso | `hunt_rest` 120 s depois de matar uma presa |
| Coleira | `leash_radius` 65 m do ponto de origem; `wander_radius` 40 |
| Doma | **não nesta fase** (`tameable` false); flecha de sono funciona: dorme com 10 flechas (nível 1), foge com 70% de torpor (168 = 7 flechas) em vez de revidar (regra existente) |
| Corpo | carne 14; sem couro nem dente (não existem) |
| Ovo e crescimento | sem ovo selvagem nesta fase; `egg_color` (0,62, 0,55, 0,40) pronto no dado; gestação, cooldowns e crescimento nos padrões; tempos próprios na Fase 3 |
| Estruturas | `structure_tier` 2 |
| Montaria (quando domado) | sim, 7.4 |

### 7.2 Física

Cápsula deitada (`body_length` 7,5, `body_radius` 1,3) como nos outros dinos; no Vale do Rex (savana aberta) não trava. Só o Bronto precisa de pegada própria (8.2).

### 7.3 Ameaça sem tornar o início injogável

Onde vive: **Vale do Rex**, canto nordeste do mapa de 400 m (seção 9), a 177 m do ponto inicial; `leash_radius` 65 mantém o Rex a no mínimo **112 m** do centro; a base fica nos primeiros 60 m, então ele nunca chega a menos de **52 m** de uma fundação construída no limite da Z0 (>= 50 m, regra do autor). Com 1 Rex só (casal não: um Rex solitário).

Como o jogador percebe que ele está perto:
1. **Parasaur** (6.3): alarme "predador ... a ~40 m" (o Rex, a 30 m de visão, só dá 10 m de antecedência: o sinal é para o jogador saber que há algo, não para escapar na hora).
2. **Rugido** (som 3D, alcance 120 m) a cada 25 a 40 s quando patrulha: o jogador ouve o Rex muito antes de ver. YATORA.
3. **Tremor de câmera** leve nos passos a até 25 m (sem perda de controle).
4. **Bandos fugindo**: herbívoros em fuga a 8,5 (Parasaur) e Trike em pânico ao ver o Rex (regra de fuga do bando do 6.5).
5. Placa só a 5 m (regra mantida): o Rex **não** aparece em placa antes disso.

Persegue até a base? **Não.** A coleira de 65 m o faz **desistir** e voltar a andar para casa (modo `WANDER` ao ponto de origem) quando passa disso, **a menos que o alvo esteja a menos de 10 m** (nunca larga um jogador agarrado). Como a base fica a mais de 52 m do limite da coleira, ele não alcança a base. O abrigo fechado: paredes de palha bloqueiam (colisão de estrutura); sem dano a estruturas ainda, o jogador fechado numa casa fica seguro (muda quando a etapa B existir; 13.7).

Como se foge:
1. **Distância:** o jogador corre 7,0 contra 6,0 do Rex; o ciclo corrida e pausa (6,7 s e 2,3 s) dá ~6,25 de média: empate técnico, mas o Rex **desiste em 15 a 25 s** sem outra presa à vista (regra existente `interest_seconds` + `_give_up_chase`). Com 15 m ou mais de vantagem não alcança.
2. **Obstáculos:** árvores (o Rex contorna pelo `_find_clear_direction`) e rochas.
3. **Isca:** o Rex caça o mais perto; herbívoros perto do caminho o distraem.
4. **Montaria:** Parasaur montado corre 8,5 e sai da visão em segundos.
5. **Flecha de sono:** 7 flechas fazem ele fugir (kitar com Parasaur: 8,5 contra 6,0, 25 de torpor por flecha, torpor cai 1/s; 70% de 240 = 168).
6. **Coleira:** sair do vale basta.
7. Se pegar: 3 mordidas em nível 1, 2 em nível 10 ou mais. O jogador respawna (morte de dino domado é permanente; a de jogador não é regra deste doc).

Nível por zona: **15 a 30** (selvagem de alto nível é a ameaça; nível 1 só para o jogador iniciante não se deparar com um Rex com 500 de Vida e Força 40 sem preparo).

### 7.4 Sela do Rex (para quando for domável)

| Item | Valor |
|---|---|
| Item | `saddle_tyrannosaurus` (nível 1, "Sela rústica"), bancada rústica |
| Receita | **12 madeira, 12 fibra, 10 pedra** (34 unidades, todas existentes) |
| Peso | 8 kg; redução 10% |
| Níveis 2 e 3 (20% e 30%) | **faltam materiais:** couro curtido (`tanned_hide`: precisa de carcaça com `hide` e da bancada de carpinteiro, que depende da serraria) e corda (`rope`, da fibra na bancada de carpinteiro); nível 3 também `iron_ingot` (minério do Ankylosaurus + forja). Nenhum existe hoje; não há substituto, o nível fica fora do jogo até existir |
| Assento | `seat_offset` ~ (0, 3,6, -0,3); conferir no modelo; dorso mais inclinado que o do Trike, `SADDLE_TILT` 0,6 serve |
| Montado | andar 3,5; correr 6,0; Vigor 300: 20 s |

## 8. Bronto

### 8.1 Ficha

| Item | Valor |
|---|---|
| Dieta | herbívoro; mesmas comidas dos outros herbívoros (frutas existentes); `taming_food_amount` 10 (futuro) |
| Temperamento | herbívoro pacífico; **nunca ataca primeiro**; só reage a quem o feriu; desiste de quem para de atacar (`calm_seconds` 8) |
| Percepção | sem caça (`sight_range` 0); reação só ao dano |
| Defesa: pisada | `attack_range` 7,0 do centro; `attack_hit_time` 1,0 (animação anunciada); `attack_cooldown` 4,0; dano = Força (36 a 57); **360 graus** (`strike_arc` -1): fere todos num raio de 7 m, inclusive a quem estiver junto às patas |
| Doma | não nesta fase (`tameable` false); torpor 300: 12 flechas de sono no nível 1 |
| Bando | `herd_radius` 40; 2 no mapa (casal) |
| Corpo | carne 20 (a carcaça de 22 m rende muito; apodrece em 600 s de `recursos-esgotam`); corpo caído limitado a `body_length` (11 m) de comprimento, 0,9 de altura (pulável) |
| Ovo e crescimento | sem ovo nesta fase; `egg_color` (0,62, 0,66, 0,50); crescimento nos padrões |
| Estruturas | `structure_tier` 2 |
| Montaria (quando domado) | sim, 8.4 |

### 8.2 Como se move sem travar e sem atravessar base e árvores

**Problema:** cápsula deitada de 11 m vira uma "vassoura" de ~11 m de varredura; em floresta ou ao lado de parede ela se prende no giro (`move_and_slide`) e nunca alinha.

**Regra:** o corpo físico do Bronto é uma **cápsula em pé** (`footprint_radius` 2,4 m, altura 5 m, no centro do tronco). Gira sem varredura. O pescoço e a cauda são só visual e podem atravessar galhos; o corpo (tronco) não passa por árvores, rochas e peças.
- Atravessar a **base**: não pode. Selvagem gigante tem `avoid_foundation_radius` 30 m: o destino de passeio nunca cai a menos de 30 m de uma fundação; se há fundação a menos de 30 m, o próximo passeio é para longe dela (afastamento suave). Como nasce a >= 50 m, o caso só aparece quando o jogador constrói depois perto dele.
- Árvores: a **Z2 (planície do Bronto)** é a clareira sem árvores e rochas num raio de 45 m do ponto de origem; `wander_radius` 40.
- Se aperta (sem caminho livre em 4 s), `_find_clear_direction` já testa desvios de até 180 graus; adicionar: ele **fica parado** em vez de empurrar.
- **Atenção (SORA):** a flecha e o golpe medem o corpo pela colisão. Com a cápsula em pé o traseiro e o pescoço ficam fora: acrescentar um `Area3D` com a cápsula deitada (11 m) na camada de dino **sem máscara**, só para flecha e golpe. Conferir como a flecha detecta o corpo hoje antes de decidir.
- Corpo caído usa a caixa deitada (seção do `_fit_shape_to_body`), com comprimento <= 11 m.

### 8.3 Pisa e fere?

**Pisada ativa, sim; dano por encostar, não.**
- Encostar no Bronto não fere (sem dano passivo, sem esmagar quem passa debaixo; evita mortes sem aviso e sem custo).
- Golpe de pisada 360 graus, 1,0 s de animação antes do impacto, 4,0 s de recarga, só depois de ser ferido: 36 de Força no nível 1 (jogador de 100 sobrevive a 2), 57 no nível 30.
- `structure_tier` 2 só vale quando existir dano a estruturas (seção 5); hoje a pisada fere apenas seres vivos.

### 8.4 Sela do Bronto (para quando for domável)

| Item | Valor |
|---|---|
| Item | `saddle_brontosaurus` (nível 1, "Sela rústica"; é uma plataforma de cestaria) |
| Receita | **20 madeira, 10 fibra, 14 palha, 6 pedra** (50 unidades, todas existentes) |
| Peso | 12 kg; redução 10% |
| Níveis 2 e 3 | **faltam** couro curtido, corda e lingote de ferro (como o Rex) |
| Assento | `seat_offset` ~ (0, 5,2, 0), no dorso a 4,5 m; câmera mais afastada ao montar (P) |
| Montado | andar 2,2; correr 4,0; Vigor 350: 23 s; **um** cavaleiro nesta fase |
| Carga/base móvel (GDD Brachiosaurus) | depende de Carga ter efeito: sem campo hoje. Intenção (registro): Carga 300+ kg (gigante), moinho, -50% de peso em madeira e pedra |

## 9. Mapa de teste: tamanho e zonas

**Hoje:** 80 x 80 m (-40 a +40). **Não serve.** A regra de 50 m cobre, com uma fundação central, quase tudo menos os 4 cantos; o Rex com coleira de 65 m e o Bronto de 22 m não cabem; reposição travaria o tempo todo.

**Proposta: 400 x 400 m (-200 a +200)**, 160 000 m² (25x o atual). Uma fundação bloqueia π x 50² = 7 854 m² = **4,9%** do mapa (hoje, num mapa de 6 400 m², bloqueia quase tudo). Atravessar o mapa: 400 m a 7,0 = 57 s correndo; 100 s andando; Parasaur 47 s. A jogar: se ainda parece grande demais para o teste; o mapa é só um prédio de teste do continente.

Zonas (círculos de reposição; coordenadas em metros, centro do mapa = ponto inicial; marcador `Marker3D` no grupo `zonas`, com nome, centro, raio, espécies e níveis):

| Zona | Centro, raio | Distância ao centro | Conteúdo | Níveis |
|---|---|---|---|---|
| Z0 Clareira inicial | (0, 0), 60 | 0 | tudo que existe hoje (16 árvores, 11 rochas, 12 arbustos), 4 Comp, 3 Trike, 2 Nychus; região de construção esperada | 1 a 10 |
| Z1 Campina | (-75, 45), 40 | 87 | **4 Parasaurs** (bando) | 1 a 10 |
| Z1b Campina leste | (80, -70), 40 | 106 | 3 Stegos (do bloco do Stego) | 1 a 10 |
| Z2 Planície do Bronto | (-140, 60), 50 | 152 | 2 Brontos; **sem árvores nem rochas num raio de 45 m** | 10 a 30 |
| Z3 Vale do Rex | (125, -125), 65 | 177 | 1 Rex | 15 a 30 |
| resto | - | - | recursos extras, sem dinos | - |

- **Folgas conferidas:** Z3 começa a 177 - 65 = 112 m do centro; uma base no limite da Z0 (60 m) fica a 52 m dele: acima de 50. Z2 começa a 152 - 50 = 102 m; base a 60 m fica a 42 m: o spawn rejeita pontos a menos de 50 m da fundação (regra existente), então o Bronto nasce mais para dentro.
- Recursos extras: manter a densidade da Z0 pela metade na Campina (cerca de 32 árvores, 22 rochas, 24 arbustos) para o Stego e o Trike terem postos. Fora da Z2.
- **Custo:** o chão é uma caixa; sem navmesh (movimento por `move_and_slide`); o que pesa é o número de nós: ~24 dinos e ~100 árvores. Medir FPS e a câmera (`far` >= 300).
- A reposição só procura **dentro da zona** da espécie (`spawn_zone`): sem isso o Rex renasceria a 50 m da base. Zona vazia por causa de fundação: a vaga espera (regra existente, retenta a cada 60 s).

## 10. Quantidade, nível e reposição

| Espécie | Qtde no mapa | Nível selvagem | Zona | `wild_target` | `respawn_seconds` |
|---|---|---|---|---|---|
| Parasaur | 4 (casal + 2) | 1 a 10 | Z1 | 4 | 900 |
| Rex | 1 | 15 a 30 | Z3 | 1 | 1800 |
| Bronto | 2 (casal) | 10 a 30 | Z2 | 2 | 2400 |

Mantém a razão de `recursos-esgotam` (porte maior demora mais): Compy 300, Nychus 600, Stego 900, Trike 1200, Parasaur 900, Rex 1800, Bronto 2400. Nasce adulto, no sexo em falta, a >= 50 m de fundação e >= 40 m de jogador, dentro da zona. Carcaça de Rex some em 600 s e só então começa o tempo. Selvagem domado abre vaga (Parasaur sim; Rex e Bronto não são domáveis agora). Domado morto: sem vaga.

## 11. Quem ataca quem

| Atacante | Alvos que caça (selvagem, `State.CHASE`) | Reage a quem o fere |
|---|---|---|
| Rex | jogador, Nychus, Parasaur, Stego, Trike e domados deles (Vida máx 70 a 700); ignora Comp e Bronto | sim |
| Nychus | Vida máx até 450: jogador, Comp, Parasaur, Stego, Trike de nível baixo; **não** Rex nem Bronto | sim |
| Comp, Parasaur, Stego, Trike, Bronto | ninguém primeiro | revidam (Trike, Stego, Parasaur, Bronto); Comp foge |
| Domados (do jogador) | só os alvos que ele manda | seguem as regras existentes |

- Mudança de comportamento atual: o Nychus passa a ignorar bichos de mais de 450 de Vida (Trike de nível alto). Sem isso, um Nychus atacaria o Rex ou o Bronto. Fica por 450 para manter a caça ao Trike nos níveis até ~25.
- Rex caça a **montaria quando o jogador está montado** (regra existente: o alvo é a montaria).
- Rex x Trike em bando (`herd_radius` 15): **decisão do autor (2026-12-22): o Rex vence um bando de 3 Trikes; são precisos 5 para vencê-lo.** Substitui a previsão anterior desta spec (3 Trikes vencendo). Nenhum número mudou.

## 12. Blocos de implementação, do mais simples ao mais pesado

1. **Mapa e zonas** (sem espécies novas): mapa 400 m, marcadores de zona, `spawn_zone`/`wild_level_*` no spawner. Valida a base de tudo. Testes 22 a 24.
2. **Parasaur selvagem e domável + sela + montaria** (quase só dados, reaproveita o Trike): pacote baixado, `.tres`, sela, textos, `RIDE_MIN_BODY_LENGTH`. Testes 1 a 8.
3. **Alerta** do Parasaur (host varre, RPC de aviso, UI, trompa). Testes 9 a 14.
4. **Cuidado de filhotes** (um multiplicador em `_process_growth`). Testes 15 a 17.
5. **Bronto selvagem** (pegada em pé, pisada 360, `avoid_foundation_radius`, hurtbox). Testes 18 a 21.
6. **Rex selvagem** (`leash_radius`, `prey_*`, rugido, tremor, fuga do bando). Testes 25 a 31.
7. **Doma, sela e montaria do Rex e do Bronto** (`tameable` true): fica **depois da Fase 3** (13.1); a ficha, a sela e o assento já estão neste doc.

## 13. Decisões que só o autor toma (com recomendação)

1. **Rex e Bronto domáveis nesta fase?** Recomendo **não**: o Rex domado trivializa o meio de jogo (função de fim de jogo) e o Bronto não tem Carga para fazer a função dele. Ficam selvagens agora; o dado `tameable` fecha a porta e a montaria já está planejada. Alternativa: Rex domável só com nível mínimo de nocaute (torpor 727 no 30 = 30 flechas) para ser quase impossível.
2. **Bronto assume o papel do Brachiosaurus?** Recomendo **sim** (seção 1).
3. **Cuidado: viajar com o Parasaur deixa os filhotes da base sem efeito**, recomendado como pedido (6.7). Alternativa: ele guarda o crescimento acumulado (já guarda).
4. **Mapa de 400 x 400 m e zonas** (seção 9): recomendo sim. Alternativa: 240 x 240 com coleira 40 m e Rex a 110 m (cabe, mas a reposição e a base ficam apertadas).
5. **Nychus montável?** (o `body_length` 2,0 cai abaixo do 3,0). Sem recomendação: é uma escolha sobre quanto o jogador cavalga um predador médio.
6. **Stego passa a montável** pela regra nova (a spec dele dizia "não nesta fase"). Recomendo seguir a regra e dar a ele uma sela barata em outro bloco, não agora.
7. **Rex ataca construções?** Recomendo que **selvagem não ataque construções** por conta própria (só seres vivos) até a etapa B das construções definir vida e `tier`; depois, só quando o jogador estiver dentro e a construção for de palha ou madeira.
8. **Fibra da sela do Parasaur (10) pode apertar** (3 fibras por arbusto a cada 120 s). Recomendo manter 10 e ver em jogo; a troca é 8 fibra + 8 palha.
9. **Nychus com `prey_max_health` 450** (muda o que ele caça hoje): recomendo sim.
10. **Parasaur na Z1 a 87 m do centro** (início de jogo): recomendo sim, mas com o alarme ligado só depois de domado.

## 14. Textos (pt-BR e en, `texts.csv`)

Nomes: `SPECIES_PARASAUROLOPHUS` "Parasaur", `SPECIES_TYRANNOSAURUS` "Rex", `SPECIES_BRONTOSAURUS` "Bronto" (conferir o `SCALE_BRONTOSAURUS` existente). Itens: `ITEM_SADDLE_PARASAUROLOPHUS` "Sela de Parasaur", `ITEM_SADDLE_TYRANNOSAURUS` "Sela de Rex", `ITEM_SADDLE_BRONTOSAURUS` "Sela de Bronto"; `RECIPE_*` idem. Aviso: `NOTICE_TAME_NOT_YET` "Este animal ainda não pode ser domado" / "This animal can't be tamed yet".
Alerta: `ALERT_LIGHT` "Algo se move {dir}"; `ALERT_PREDATOR` "PERIGO: predador {dir}, a ~{m} m"; `ALERT_GIANT` "Animal gigante {dir}, a ~{m} m"; `ALERT_CLOSE` "Está chegando!"; direções `DIR_FRONT`, `DIR_FRONT_RIGHT`, `DIR_RIGHT`, `DIR_BACK_RIGHT`, `DIR_BACK`, `DIR_BACK_LEFT`, `DIR_LEFT`, `DIR_FRONT_LEFT`. Nenhum texto de alerta traz nome da espécie. Cuidado: `INV_EFFECT_CARE` no painel do Parasaur: "Cuida de filhotes por perto: crescem mais rápido". Descrição da função no painel do Parasaur: "Alerta: avisa de animais selvagens a até {m} m".

## 15. Save e rede

- **Save:** nada de estado novo por dino (alerta e cuidado são recalculados); `growth_age` já é salvo. Espécie nova: `species.id` estável (`parasaurolophus`, `tyrannosaurus`, `brontosaurus`). `saddle_level` já salvo. `_home` e a coleira recomeçam ao carregar (o Rex volta a patrulhar de onde ficou; se ficou fora da coleira, volta a pé). Save antigo sem os três: nenhum erro (a reposição de `recursos-esgotam` não cria vaga para espécie sem selvagem no save; a primeira carga no mapa novo coloca os nós das zonas).
- **Rede (host é autoridade):** a varredura do alerta, a escolha do cuidador e a coleira rodam só no host. O aviso vai por RPC ao jogador certo: `alert(level, setor, distância_arredondada)` (sem espécie, nem posição absoluta). A trompa e o rugido são sons 3D disparados no host e replicados como evento (som no cliente). Vida, atributos e `saddle_level` seguem o `StateSync` existente.
- **Co-op:** o aviso vai ao dono e a quem estiver a 60 m do Parasaur; dois jogadores perto do mesmo Parasaur recebem os dois, cada um com o seu controle de fusão e intervalo.

## 16. Critérios de teste (numerados)

1. Os três `.tres` carregam; Vida, Força, Vigor e Torpor diferentes do padrão e da lista permitida; Vida base na ordem da seção 3; Força base na ordem da seção 3.
2. Nível 30, 6 pontos em cada atributo: Parasaur Vida 196, Força 15,9, Vigor 310; Rex 940, 70,8, 480; Bronto 2007, 57,2, 560 (tolerância 1).
3. Rex nível 30 com 10 pontos em Força: 83,6; nunca >= 100.
4. Torpor nível 1: Parasaur 3 flechas, Rex 10, Bronto 12.
5. `is_rideable` verdadeiro exige `body_length >= 3,0` e `saddle` definido (teste de dados).
6. Parasaur selado, montado e correndo: 8,5 m/s por 12 s (+-0,5 s) com 0 pontos de Vigor; sem correr 5,0.
7. Sela do Parasaur na bancada rústica custa 4 madeira, 10 fibra, 6 palha; redução 10%; não serve em outra espécie.
8. Rex e Bronto: a sela existe como dado; `tameable` falso: a doma não conclui e o aviso aparece.
9. Alerta: um Comp selvagem entrando no raio dispara 1 aviso leve; ficar dentro não repete; sair e voltar em menos de 60 s não repete.
10. Alerta: 3 Trikes selvagens a menos de 10 s entre si: 1 só aviso leve; dois Parasaurs perto: nenhum aviso duplicado.
11. Alerta: um Nychus selvagem a 40 m dispara alarme (texto vermelho, trompa, seta) com classe "predador" e direção certa; nome, sexo e nível não aparecem.
12. Alarme "Está chegando!" uma vez a 20 m, nenhuma outra do mesmo animal.
13. Parasaur montado: o alerta chega ao cavaleiro; com 4 s de montado o cuidado desliga.
14. Aptidão: 14 pontos = 56 m; 0 pontos = 40 m; domado nocauteado, jovem ou morto: sem alerta.
15. Cuidado: filhote a 15 m de um Parasaur adulto cresce 1,5x (de 600 s a 400 s no estágio filhote); com dois Parasaurs: ainda 1,5x.
16. Cuidado: 7 filhotes a 15 m de um Parasaur: 6 com 1,5x, 1 com 1,0x.
17. Cuidado: Parasaur montado, dormindo ou fora dos 15 m: crescimento normal; filhote de outra espécie também é cuidado.
18. Bronto não trava: em 10 min de passeio na Z2 não fica parado por mais de 5 s; nunca a menos de 30 m de uma fundação construída a 40 m dele (ele se afasta).
19. Pisada: acerta um jogador a 6 m na frente e a 6 m atrás (360), não a 8 m; recarga 4,0 s; sem ferida prévia o Bronto não ataca; encostar não fere.
20. Bronto nunca persegue além de 8 s sem ser ferido; flecha pega no pescoço e no traseiro (hurtbox).
21. Bronto e Rex ferem palha e madeira e **pedra** (`structure_tier` 2); Parasaur fere palha e madeira, não pedra; ninguém fere metal.
22. Mapa 400 m: o spawner coloca cada espécie só dentro da sua zona, a >= 50 m de fundação e >= 40 m de jogador.
23. Fundação no centro da Z1: o Parasaur não renasce ali; demolir, em até 60 s ele nasce.
24. Z3 a 112 m do centro: uma fundação no limite da Z0 (60 m) fica a >= 50 m do alcance do Rex.
25. Rex: vê o jogador a 30 m e persegue; solta a perseguição em 15 a 25 s sem outra presa; passando de 65 m da origem volta andando (exceto com o alvo a menos de 10 m).
26. Rex: mordida demora 0,6 s e tem recarga de 2,2 s; nível 1 mata um jogador de 100 em 3 mordidas.
27. Rex ignora Comp e Bronto, caça Trike, Stego, Parasaur e Nychus; o Nychus não ataca Rex nem Bronto.
28. Rex com 7 flechas de sono (nível 1) em 7 s: foge em vez de revidar.
29. Parasaur montado escapa do Rex: a 10 m de distância, em 10 s o Rex está a mais de 25 m.
30. Rugido do Rex audível a 120 m; tremor a 25 m; placa só a 5 m.
31. Reposição do Rex: morto e coletado, 1800 s depois nasce 1 Rex na Z3 (nível 15 a 30).
32. Salvar e carregar com os três vivos: mesmo nível, Vida, `saddle_level` e estado; save antigo carrega sem erro.
33. Dois clientes: aviso do Parasaur chega a cada um; trompa ouvida por quem está a 70 m; Vida e atributos sincronizados.
34. Textos existem em pt-BR e en; nenhum alerta traz o nome da espécie.

## 17. Calculado e a jogar

- **Calculado:** atributos, flechas, mordidas, velocidades e alcances, Vigor montado, tempos de coleta das selas, folgas das zonas, ritmo do cuidado, antecedência do alerta (26 m contra o Nychus, 10 m contra o Rex), cobertura do círculo de 50 m (4,9%).
- **Precisa jogar:** se o Rex a 6,0 é fugível sem virar certeza; se 112 m de coleira dão o susto sem frustrar; se o mapa de 400 m cansa; o desempenho com ~100 árvores e 24 dinos; se o Bronto trava mesmo com a pegada em pé; se o alerta incomoda (intervalos 60 s e 30 s) ou fica mudo demais; se o cuidado x1,5 é percebido; o tempo real de doma do Parasaur (3 flechas) e de coleta de 10 fibras; hurtbox do Bronto.

Run result: N/A (spec de design; nada executado no jogo).

## Fechamento (2026-12-21, vale sobre o texto acima)

- Aceitos para começar: mapa de 400 x 400 m com zonas, reposição por zona, alerta em dois níveis, cuidado de filhotes 1,5x, nomes Parasaur, Rex e Bronto, e a ordem dos blocos 1 a 6.
- A sela do Stego **não** é adiada: entra no bloco 27, por decisão do autor de que todo dino com tamanho suficiente é montável.
- **Em aberto com o autor:** domar Rex e Bronto já nesta fase ou só depois da fase 3; Bronto assumir a carga pesada no lugar do Brachiosaurus no GDD; Nychus montável ou não.

### Bronto: decisão do autor (2026-12-21, vale sobre todo o resto)

- Função: **carga pesada**, no lugar do Brachiosaurus.
- Muita vida, **muito lento** e **dano baixo**. Vida 900 mantida. Força base cai de 36 para **12** (abaixo do Stego, 20, e do Trike, 25), 0,01 por nível e 0,05 por ponto. Correr cai de 4,0 para **3,0 m/s**; andar 1,2.
- **Não fere pedra**, apesar do porte. Fere palha e madeira. Hoje só Rex e mamute ferem pedra.
- A pisada continua só como defesa: afasta quem o feriu, com o dano baixo acima.
- Refazer as contas de alcance, golpes e montaria ao implementar.

### Decisões finais do autor (2026-12-21): nada mais em aberto

- Nychus **não** é montável. Vale o corte de 3,0 m de `body_length`.
- Doma e montaria do Rex e do Bronto só **depois da fase 3**. Até lá, os dois são apenas selvagens: flecha de sono não abre doma neles.
- O inventário de carga do Bronto entra junto com a doma dele.
