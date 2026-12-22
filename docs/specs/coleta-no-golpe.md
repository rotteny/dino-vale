# Spec: Coleta no golpe (SHIRO, 2026-12-21)

(P) = proposta a testar jogando. Contas sobre valores lidos do código e dos dados em 2026-12-21. Implementação é do `SORA`. Nenhum código nem dado foi alterado por esta spec.

## 1. Regras do autor (fixas) e premissa

1. Dino nenhum coleta por conta própria. O jogador monta e ataca. **Todo golpe de dino que acerta um recurso dele coleta**, mesmo desmontado e por acidente, no meio de uma luta. Só dinos especiais coletam no automático (Therizino com fibra, futuro).
2. Todo carnívoro que golpeia carcaça tira carne, couro e quitina (quitina só de animal com casco ou carapaça; nenhum existe ainda).
3. Trike: palha de árvore + frutas de arbusto. Stego: madeira de árvore + frutas. Parasauro: frutas e fibra de arbusto. Futuros: Anquilossauro (metal de veio, sílex de rocha, frutas), Doedicurus (pedra de rocha, frutas).
4. Palha do jogador vem só da grama alta, à mão. Picareta na árvore deixa de dar palha. Machado na árvore = madeira. Rocha: machado = sílex, picareta = pedra.
5. Serraria converte madeira em tábua; nenhum dino corta madeira nela. Tábua serve a fundação, parede, telhado, cerca, porta, portão, escada, coluna, escadaria, algumas armas e selas.
6. Parasauro continua alertando, cuidando e alimentando filhotes com a bolsa, mas não colhe mais sozinho.
7. **Premissa:** o material vai para a **carga do dino**. Só dino **domado** coleta; golpe de selvagem não coleta nem gasta reserva.

## 2. Dados lidos (resumo)

- Golpe do dino: `Dino._strike_area()` só varre `beings` vivos; recurso e carcaça nunca entram. `strikes_behind` (Stego): acerta `facing < 0,7071`, ou seja, tudo fora do cone de 45° da frente (270°). Os outros: `facing >= 0,5` (cone de 60° de cada lado). Altura máx. 2 m.
- Mão: machado 10 golpes/madeira, picareta 10 golpes/pedra, 0,7 a 0,8 s por golpe; com Vigor ~**1,2 s por golpe** (recursos-esgotam). Madeira 5/min, pedra 5/min. Picareta na árvore: 3 golpes/palha (sai).
- `ResourceNode`: árvore 36 pontos (madeira custa 3, palha 1), rocha 8, renasce 240 s e 480 s, `consume(item, from, by)` já aceita `by` (o dino chama igual ao jogador). Árvore e rocha já se esgotam.
- Bolsa (`DinoBag`): só Parasauro (`bag_capacity` 20 kg, +5% por ponto de Carga, itens: 3 frutas + carne). Pesos: madeira 0,5, pedra 1,0 (padrão), palha/fibra/fruta 0,1, carne 0,5. Mochila do jogador 30 kg fixos (`Inventory.max_weight`).
- Espécies hoje: Força/recarga de golpe: Comp 3 / 1,5 s; Nychus 12 / 0,8 s; Parasauro 10 / 1,8 s; Stego 20 / 1,8 s; Trike 25 / 1,5 s. Só Parasauro tem bolsa; só Comp e Trike têm `work_kind` (galinheiro e serraria).
- Mapa de teste: 16 árvores, 11 rochas, 12 arbustos, **12 galhos e 18 pedras soltos**, 0 grama alta. 3 Stegos, 4 Parasauros, 3 Trikes, 2 Nychus, 4 Comps.
- Cadeia hoje: bancada 8 madeira, 3 pedra, 4 fibra, 6 palha; piso 8 palha; machado 3 madeira, 2 pedra, 2 fibra (na bancada); picareta 3/2/2 (na mão). Sem picareta na árvore, a **palha só vem da grama** (seção 5): sem ela o mundo trava.

## 3. O golpe que coleta

### 3.1 Regra (frases testáveis)
1. Quando o golpe de um dino **domado** vivo acerta um recurso que a espécie coleta, cada acerto rende `unidades = Força x k x (1 + Aptidão)`, com resto fracionário guardado no dino por recurso (não vai ao save; perde-se menos de 1 unidade ao recarregar).
2. `Força` é o dano real do golpe: `_strength` com **todos os bônus do dino** (casal hoje; vínculo e outros quando existirem), o mesmo valor usado no combate (decisão do autor, 2026-12-21). `k` vem do dado da regra (tabela 3.2). `Aptidão` = 2% por ponto, teto +20% (10 pontos). É o primeiro uso de Aptidão; o efeito antigo em `work_seconds` (atributos-por-especie 10.4) vale só para o galinheiro e o Therizino.
3. O item entra na **carga do dino** (seção 4) e só depois cai da reserva do recurso (`ResourceNode.consume`, mesma ordem do jogador). Carga sem espaço: o recurso **não** gasta reserva.
4. Recurso que a espécie não coleta é ignorado (Stego na rocha: nada acontece, sem gasto, sem som de coleta).
5. Alcance: centro do dino até o centro do recurso `<= attack_range + raio do recurso` (árvore 0,6 x escala, rocha 1,0, grama 0,5, arbusto 0,5, carcaça `get_extent`), dentro do arco da espécie e a até 2 m de altura. Dado novo `ResourceNode.hit_radius`.
6. Vários recursos no mesmo golpe: pega até **3 alvos** válidos (os mais perto) e a potência do golpe é **dividida igualmente** entre eles. Sem bônus por agrupar: o total por golpe é o mesmo de 1 alvo; o ganho é só não precisar mirar com precisão.
7. Quem golpeia desmontado (seguindo o dono, em luta) coleta igual. Dino de outro jogador também coleta para a própria carga.
8. Selvagem, filhote, dormindo, em nocaute: não coleta.

**Fatores da quantidade (decisão do autor, 2026-12-21; valem para todo coletor: madeira, palha, pedra, metal, sílex, carne e couro):**

| Fator | Efeito |
|---|---|
| Dano do dino (Força: base da espécie, nível, pontos) | mais unidades por golpe |
| Bônus do dino (casal; vínculo no futuro) | multiplicam o dano, na luta **e** na coleta |
| Aptidão | +2% por ponto, até +20% |
| Espécie e recurso (`k`) | quanto aquele dino rende naquele recurso |
| Bônus de espécie (`yield_mult`, padrão 1,0; carcaça e arbusto 5, Carnotauro 6,25 na carcaça, bloco 110) | mais unidades da **mesma** reserva |
| Carga livre | cheia, não coleta |
| Reserva do recurso | teto do que aquela fonte dá até renascer |

Força e Aptidão mudam a quantidade por golpe e por minuto; só `yield_mult` muda o total tirado da mesma fonte.

### 3.2 Regras de coleta por espécie (dados, `GatherRule` em `data/coleta/*.tres`, lista na espécie)

> **Atualização 2026-12-22 (bloco 70):** os valores de `k` e de unidades fixas abaixo são os originais. Os atuais estão em `data/coleta/*.tres` e a tabela medida em `docs/decisoes.md`.

| Espécie | Fonte | Item | k (unid. por Força) | Observação |
|---|---|---|---|---|
| Stego | árvore | madeira | **0,03** | custo 3 pontos |
| Stego, Trike, Parasauro | arbusto | fruta | fixo **1 por golpe** | não depende de Força |
| Parasauro | arbusto | fibra | fixo 1 por golpe | alterna com a fruta |
| Trike | árvore | palha | **0,12** | custo 1 ponto |
| Carnívoros (Comp, Nychus) | carcaça | carne, couro, quitina | 0,10 | seção 6 |
| Anquilossauro (futuro, P) | rocha / veio | sílex / metal | 0,04 / 0,02 | sílex = pedra em ritmo |
| Doedicurus (futuro, P) | rocha | pedra | 0,04 | |

### 3.3 Rendimento contra a mão (calculado)

Golpes úteis por minuto `S = 60 / recarga x 0,75` (os 25% perdidos são reposicionar; P). Mão: madeira 5/min, pedra 5/min, palha da grama 28/min (seção 5).

| Dino, recurso | Unid./golpe | Golpes/min | Unid./min | Mão | Vezes |
|---|---|---|---|---|---|
| Stego nível 1 (F 20), madeira | 0,60 | 25 | 15,0 | 5 | **3,0** |
| Stego nível 30, F 29,4 (3 pts), Apt 3 pts (+6%) | 0,935 | 25 | 23,4 | 5 | **4,7** |
| Stego extremo: F 33 (6 pts), Apt 10 pts (+20%) | 1,19 | 25 | 29,7 | 5 | 5,9 |
| Trike nível 1 (F 25), palha | 3,00 | 30 | 90 | 28 | **3,2** |
| Trike nível 30, F 36 (3 pts), Apt +6% | 4,58 | 30 | 137 | 28 | **4,9** |
| Parasauro, fruta e fibra | 1 | 25 | 25 | arbusto: 6 unid. em ~2 s | ver 8.3 |
| Doedicurus/Anquilo F 22, pedra (P) | 0,88 | 25 | 22 | 5 | 4,4 |
| Anquilo F 22, metal (P; mão 20 golpes/unid. = 2,5/min) | 0,44 | 25 | 11 | 2,5 | 4,4 |

Faixa do alvo (3 a 5 vezes) vale do nível 1 ao nível 30 típico. O extremo (nível 30 com muitos pontos dos dois atributos) passa de 5 e é aceito: é investimento do jogador. Faixa segura de `k`: madeira 0,025 a 0,035, palha 0,10 a 0,14; abaixo, o dino perde para a mão; acima de 0,04 a árvore some em menos de 30 s.

### 3.4 Árvore de 36 pontos (golpes até acabar)

| Quem | Pontos/golpe | Golpes | Tempo | Rende |
|---|---|---|---|---|
| Machado | 0,3 (1 unid. por 10 golpes) | 120 | 144 s | 12 madeira |
| Stego nível 1 | 1,8 | 20 | 48 s (25/min) | 12 madeira |
| Stego nível 30 típico | 2,8 | 13 | 31 s | 12 madeira |
| Trike nível 1 | 3,0 | 12 | 24 s | 36 palha |
| Trike nível 30 típico | 4,6 | 8 | 16 s | 36 palha |

Sobra de 1 a 2 pontos rende uma unidade final (regra já existente). Stego e Trike dividem as árvores: 1 Stego + 1 Trike seguidos gastam ~1,9 pt/s contra 2,4 pt/s do mapa (16 x 36 / 240); **cabem os dois, mas só enquanto o jogador monta**, o que é a intenção.

### 3.5 Golpe de cauda do Stego: como mirar montado
- A cauda pega tudo fora do cone frontal de 45°: **atrás e dos lados**. Para colher: parar ao lado da árvore ou de costas para ela (alcance 3,5 m + 0,6) e atacar. Não é preciso virar a câmera; o dino não vira sozinho montado.
- **Ajuda de mira (nova):** montado, todo recurso coletável pela espécie dentro do alcance ganha contorno: **verde** se está no arco do golpe, **amarelo** se está dentro do alcance mas fora do arco. Dica fixa: `NOTICE_MOUNTED_TAIL` passa a dizer "A cauda acerta atrás e dos lados: encoste a árvore na lateral".
- O leque vermelho (`strike_warning`) segue só para o aviso de ataque; não é mira.
- Trike e Parasauro golpeiam à frente: mirar de frente, como o jogador de machado.

## 4. Carga do dino (a bolsa vira isto)

`DinoBag` vira a carga de **toda espécie com `bag_capacity` > 0** (nome de classe fica; texto muda de "Bolsa" para "Carga"). Mesma fórmula atual: `capacidade = base x (1 + 0,05 x pontos de Carga)`, em kg, só host.

| Espécie | Base (kg) | Com 6 pts | Aceita | Cheia em (golpe contínuo) |
|---|---|---|---|---|
| Comp | 3 | 3,9 | carne, couro, quitina | ~5 itens |
| Nychus | 10 | 13 | carne, couro, quitina | ~14 itens |
| Parasauro | **20 (igual)** | 26 | frutas, fibra, carne crua (alimentar filhote) | 20 kg de fruta = 200 unid. |
| Stego | 80 | 104 | madeira, frutas | 160 madeira = **10,7 min** a 15/min |
| Trike | 70 | 91 | palha, frutas | 700 palha = 7,8 min a 90/min |
| Doedicurus, Anquilo (P) | 80 | | pedra / sílex, metal, frutas | |

- **Aceita** = itens das regras de coleta da espécie + `bag_items` (Parasauro mantém o que já tem). O jogador só põe ali o que a espécie aceita: a carga é a mochila daquele dino, não baú universal (`NOTICE_BAG_WRONG_ITEM` passa a "Este dino só carrega o que colhe").
- Valor de 70 a 80 kg = 2,3 a 2,7 mochilas: o dino cheio obriga a voltar e descarregar (decisão: coletar mais ou voltar). Faixa segura 50 a 120 kg: abaixo de 40 o dino enche em 5 min e vira chatice; acima de 150 nunca enche.
- **Cheia:** o golpe não coleta, o recurso não gasta reserva, nenhum item é perdido; aviso ao cavaleiro uma vez a cada 4 s (`NOTICE_CARGO_FULL`). Entrou só parte: coleta só o que coube.
- **Sem sobrecarga:** teto duro, velocidade e Vigor do dino não mudam com o peso (CLAUDE.md: velocidade fixa por espécie).
- **Painel [B]:** abre para todo dino adulto com carga do dono, a até 4 m (regra atual de `DinoBag.check_access`; hoje `dino_interaction.gd` só abre se `bag != null`, o que passa a valer para todos). Mesmo painel `dino_bag_panel`: Pôr 1 / Pôr tudo / Tirar 1 / Tirar tudo, título "Carga: {dino}" e barra kg. Filhote: "Só o adulto carrega".
- **HUD montado:** linha "Carga 34,5 / 80 kg" junto do Vigor do dino (replicada ao cavaleiro, no máximo 2 vezes por segundo).
- **Dino morto:** carga **preservada**, sai junto do saque (`harvest` já faz `drain_to`); o que não couber na mochila fica no corpo e o corpo só some com carne, couro, sela e carga vazios (seção 6).
- **Parasauro hoje:** a bolsa existente é este sistema; conteúdo salvo permanece. `Forager` fica no código para o Therizino, mas o Parasauro passa a `gathers_fruit = false`. `Caretaker` continua tirando frutas e carne da carga para o filhote.

## 5. Grama alta e a cadeia do zero

| Item | Valor | Conta |
|---|---|---|
| Fonte | `ResourceNode` novo, grupo `grass`, reserva **4 palha**, custo 1, `hit_radius` 0,5 | |
| Colheita à mão | [E] = 1 palha, recarga **1,5 s** entre colheitas, sem ferramenta, sem Vigor | tufo em 4,5 s + 2 s para andar = 6,5 s por 4 palha = **37/min no pico, ~28/min real** |
| Volta | **180 s** (`regrow_seconds`) | 1,33 palha/min por tufo; sustentar 28/min pede 21 tufos |
| Quantidade | **32 tufos** em 8 grupos de 4 (raio 3 m); 2 grupos a menos de 15 m do `SpawnPoint` | 128 palha por ciclo |
| Bloqueio | só **fundação** (margem 0,5 m); objeto, caixa e dino não bloqueiam | regra 2 do esgotamento |
| Trike | **não** colhe grama (só árvore, regra do autor) | |

- Mão 28/min x 3,2 a 4,9 = 90 a 137/min do Trike (3.3). Abrigo mínimo (48 palha): 12 tufos, ~1,7 min à mão ou 32 s do Trike; abrigo 4x4 (90): 23 tufos, ~3,2 min à mão.
- **Cadeia do zero (mundo novo, sem Stego nem Trike):** galhos soltos 12 -> 18; pedras 18; arbustos dão fibra; grama dá palha. Bancada 8 galhos + 3 pedras + 4 fibras + 6 palha; piso 8 palha; machado 3 galhos + 2 pedras + 2 fibras (na bancada). **Galhos até o machado: 11.** Com 12 soltos a folga é 1 (e 2 jogadores a gastam); por isso **+6 galhos (18)** no mapa de teste. Depois do machado, madeira vem da árvore. Palha total 14 = 4 tufos. A picareta (3/2/2) deixa de ser necessária no caminho; serve só para pedra e metal.
- Mundo novo não trava se: 18 galhos, 32 tufos, árvores renascendo. **Falha possível:** piso sobre todo tufo próximo (fundação bloqueia). Mitigação: 2 dos 8 grupos ficam a mais de 25 m do ponto inicial.

## 6. Carcaça

### 6.1 Reserva por espécie morta (P)

| Espécie | Carne (atual) | Couro (novo) | Quitina | Peso total (carne 0,5 + couro 0,8) |
|---|---|---|---|---|
| Comp | 2 | 1 | 0 | 1,8 kg |
| Nychus | 2 | 2 | 0 | 2,6 kg |
| Parasauro | 5 | 3 | 0 | 4,9 kg |
| Stego | 6 | 4 | 0 | 6,2 kg |
| Trike | 8 | 6 | 0 | 8,8 kg |

Dados novos na espécie: `hide_item`, `hide_amount`, `chitin_item`, `chitin_amount` (0 para todos). Item novo `hide` (couro) 0,8 kg. Quitina: campo existe, item só quando houver espécie com casco.

### 6.2 Quem coleta e como

| Quem | Como | Rende | Tempo |
|---|---|---|---|
| Carnívoro domado | golpe acerta a carcaça (3.1) | `Força x 0,10` unidades por golpe, tirando sempre do tipo que tem **mais sobrando** (carne e couro saem juntos) | Nychus F 12: 1,2/golpe x 56 golpes/min; carcaça de Trike (14 unid.) em ~13 s. Comp F 3: 0,3/golpe, 14 unid. em ~94 s |
| Jogador, [E] à mão | carne **toda de uma vez** (como hoje), sela e carga (como hoje) | carne | instantâneo |
| Jogador, [E] com machado na mão | idem mais **couro e quitina** | tudo | instantâneo |
| Jogador, golpe de machado | **1 couro a cada 3 golpes** (esfolar) | couro | 3,6 s por couro |
| Herbívoro, selvagem, dino do jogador não carnívoro | não coletam | | |

- Carga do carnívoro cheia: o golpe não tira nada. Carnívoro selvagem nunca tira.
- **Quem golpeia por acidente:** carnívoro domado em luta, perto de carcaça. Não há ordem de "comer": é o acaso da luta, como pediu o autor.
- **Sela e carga do morto** nunca saem por golpe de dino, só pelo [E] do **dono** (regra atual de `_take_saddle_loot` e `drain_to`).
- **Carcaça do próprio dino domado:** mesma tabela de carne e couro. Um carnívoro seu pode "comer" a carne do seu Stego morto por acidente; sela e carga ficam.
- **Apodrecer:** 600 s depois da morte (relógio só no host, salvo como `rot_left`). Selvagem: o corpo inteiro some, o timer de reposição começa. **Domado:** só **carne e couro** somem; o corpo fica enquanto houver sela ou carga (CLAUDE.md: só o loot do corpo pode ser recuperado). Aviso "A carcaça apodreceu" a quem estiver a 10 m. Cabe neste bloco: um `Timer` por corpo e uma chave no save.
- Grupo novo `carcasses` e `Dino` morto passa a ser alvo válido do golpe (hoje é só colisão de chão).

## 7. Serraria e tábua

| Item | Valor | Conta |
|---|---|---|
| Item novo | `plank` (tábua), 0,6 kg | 2 madeira = 1,0 kg; a tábua pesa menos que o insumo |
| Conversão | **2 madeira -> 1 tábua**, **4 s por tábua** | árvore 12 madeira = 6 tábuas = 24 s de serra |
| Entrada / saída | entrada até 40 madeira, saída até 20 tábuas | lote cheio de 20 tábuas = 80 s |
| Quem abastece e opera | **o jogador**: [E] abre painel (madeira da mochila para a entrada, tábua para a mochila). Máquina trabalha sozinha enquanto o mundo está aberto, sem combustível | steampunk leve, é máquina de processar, não de coletar: não substitui animal |
| Dino | nenhum corta nem leva madeira à serraria | regra 5 |
| Fila | sempre a entrada inteira, em ordem; saída cheia pausa | |
| Kit | o mesmo `kit_sawmill` (12 galhos, 6 pedras, 4 fibras, na bancada) | |

Referência de consumo (peças de madeira, bloco 6): parede de 4 tábuas = 8 madeira = 2/3 de árvore = 32 s de Stego nível 1; fundação de 6 tábuas = 1 árvore = 48 s. (P: dimensiona o bloco 6.)

### Migração de saves antigos
1. **Serraria já instalada** (hoje `WorkStation` `sawmill`): na carga vira a nova serraria na mesma posição. Madeira guardada (`stored`) vai para a entrada (até 40); o **excesso vira pickups ao lado**, nada se perde. Palha de subproduto (`bonus_stored`) vira pickup ao lado (a nova não tem subproduto).
2. **Trike designado à serraria:** liberado no load (volta a seguir o dono), com log "Triceratops liberado da serraria: agora colhe palha ao golpe". Checagem explícita no load, não por acaso (`work_kind` do Trike passa a vazio).
3. **Madeira e palha no inventário:** inalteradas. `kit_sawmill` no inventário continua válido.
4. Galinheiro (`WorkStation` `henhouse`) não muda.

## 8. Sílex, arbusto, galinheiro, Therizino

### 8.1 Sílex
- Item novo `flint`, 0,4 kg, **certeza** (sem sorte). Machado na rocha: 10 golpes -> 1 sílex (mesmo ritmo da pedra: 5/min). Picareta na rocha: 10 golpes -> 1 pedra (como hoje). A rocha de 8 pontos tem uma reserva só: 1 ponto por pedra ou sílex, quem tira mais cedo escolhe.
- Uso neste bloco: nenhum fora o futuro pilão (fósforo = pedra + sílex). Item entra para o Anquilossauro não nascer sem destino; **se o autor preferir, entra junto com o pilão**.
- Dino: só o Anquilo (futuro). Stego, Trike e Parasauro não tocam rocha.

### 8.2 Arbusto golpeado por dino

> **Bloco 77 (2026-12-22), substitui o primeiro item abaixo e a regra "1 por golpe" de 3.2:** um golpe esvazia o arbusto (tudo o que a espécie coleta, de uma vez, com folhas voando); o que a carga não comporta fica nele. **Carcaça (substitui `Força x 0,10` de 6.2):** cada golpe tira poder x 1/60 do corpo cheio, no máximo 1/3 (no mínimo 3 golpes). Ver `docs/decisoes.md`.

- Cada acerto tira **1 unidade**: Stego, Trike só fruta; Parasauro fruta e fibra alternando. Arbusto de 6 unidades (3 + 3) dá 3 frutas a Stego/Trike e 6 ao Parasauro (6 golpes = 14 s).
- Recuperação existente intacta: sem frutas o arbusto conta 120 s; a fibra que o dino não leva fica para o jogador; zerado, some e volta pela rotina atual.
- **Ressalva:** à mão o arbusto é instantâneo (6 unidades em ~2 s). O dino é mais lento aqui; o ganho é carregar na carga e coletar em luta, não velocidade. Fora do alvo 3 a 5 vezes de propósito.

### 8.3 Galinheiro e Therizino
- Galinheiro do Comp **continua**: `work_kind` `henhouse`, `work_seconds` 30; é produção de ovo, não coleta, e o Comp segue sem montaria.
- Therizino (futuro): único com coleta automática (`auto_gather`, fibra), reaproveitando `Forager`. A regra de 1 função por espécie fica: Therizino = automático de fibra; Parasauro = montaria + alerta + filhote; Stego/Trike = montaria de coleta.

## 9. Co-op e save

### 9.1 Casos de borda
| Caso | Regra |
|---|---|
| Quem calcula | Só o host: golpe, rendimento, carga, reserva. Cliente manda só o pedido de ataque (`strike`) |
| Dois dinos no mesmo golpe final | Host em ordem; o segundo bate numa fonte `FALLING` e perde só a contagem |
| Dino do jogador A coleta recurso que o jogador B bate | Quem zerar leva; o outro tenta de novo |
| Dono desconecta | Dino fica onde está e deixa de coletar (sem ataque); carga preservada e salva |
| Dino morre com a carga cheia | Carga sai no saque; excesso fica no corpo |
| Golpe com dois alvos, um acabando | A potência dividida continua; unidade parcial vai ao outro |
| Luta perto de recurso de outro jogador | Coleta; é a regra do autor |
| Montado sem espaço na carga | Golpe bate, sem coleta e sem gasto; aviso a cada 4 s |
| Fundação instalada sobre grama | Fonte permanece (regra do esgotamento); o tufo só não renasce se `GONE` |
| Dino selvagem atacando domado perto de árvore | Selvagem não coleta (premissa 7) |

### 9.2 Save (chaves novas, tolerantes a ausência)
- Dino: `bag` já existe (itens e quantidades); passa a existir em todas as espécies com carga. Ausente = vazia. Estado `FORAGE` salvo vira `STAY`.
- Carcaça: `hide_left`, `rot_left`. Ausente = cheia da tabela e 600 s.
- `resources` (já planejado): grama entra por nome do nó (`Grass1`...), `{state, reserve, time}`; ausente = cheia.
- `SaveGame.VERSION` não muda: só campos aditivos com `.get`.

## 10. Textos (`data/traducoes/texts.csv`, pt-BR / en)

| Chave | pt-BR | en |
|---|---|---|
| ITEM_FLINT | Sílex | Flint |
| ITEM_HIDE | Couro | Hide |
| ITEM_CHITIN | Quitina | Chitin |
| ITEM_PLANK | Tábua | Plank |
| PROMPT_PICK_GRASS | [E] Colher palha | [E] Gather thatch |
| PROMPT_CARCASS | [E] Pegar da carcaça ({items}) | [E] Take from carcass ({items}) |
| NOTICE_CARGO_FULL | A carga de {dino} está cheia | {dino}'s cargo is full |
| HUD_CARGO | Carga {current} / {max} kg | Cargo {current} / {max} kg |
| BAG_TITLE (muda) | Carga: {dino} | Cargo: {dino} |
| NOTICE_BAG_WRONG_ITEM (muda) | Este dino só carrega o que colhe | This dino only carries what it gathers |
| NOTICE_MOUNTED_TAIL (muda) | A cauda acerta atrás e dos lados: encoste a árvore na lateral | The tail hits behind and to the sides: keep the tree at your side |
| NOTICE_CARCASS_ROTTEN | A carcaça apodreceu | The carcass has rotted |
| SAWMILL_TITLE | Serraria | Sawmill |
| PROMPT_SAWMILL | [E] Serraria ({wood} madeira, {planks} tábuas) | [E] Sawmill ({wood} wood, {planks} planks) |
| NOTICE_SAWMILL_FULL | A serraria está cheia | The sawmill is full |
| LOG_TRIKE_FREED | Triceratops liberado da serraria: agora colhe palha ao golpe | Triceratops freed from the sawmill: it now gathers thatch by striking |

## 11. Critérios de teste

1. Stego nível 1 domado, montado: 10 golpes de cauda em 1 árvore sem ajuda -> carga ganha ~6 madeira (6 +- 1).
2. Árvore de 36 pontos: Stego nível 1 a derruba em 20 golpes (+-2) e rende 12 madeira; machado em 120 golpes.
3. Dois golpes com árvore de lado e árvore na frente: só a de lado recebe (Stego); a da frente fica verde/amarela conforme o arco.
4. Duas árvores atrás ao mesmo tempo: cada uma recebe metade; o total de madeira por golpe é igual ao de 1 árvore.
5. Trike nível 1: 12 golpes na árvore -> 36 palha na carga; a árvore tomba.
6. Stego tentando rocha: nenhum item, nenhuma reserva gasta.
7. Selvagem golpeando a árvore (briga entre selvagens): reserva e carga intactas.
8. Stego domado **desmontado** em luta bate numa árvore por acidente: coleta.
9. Carga cheia (80 kg): golpe não coleta, reserva da árvore não muda, aviso 1 vez a cada 4 s; sair e voltar não perde nada.
10. Parasauro: carga 20 kg igual ao save antigo; não colhe sozinho em "ficar" (nenhum item sobe parado 2 min); filhote ainda é alimentado da carga.
11. [B] abre a carga de Stego, Trike, Nychus e Comp (dono, adulto, a 4 m); outro jogador recebe "Esta carga não é sua"; filhote recebe "Só o adulto carrega".
12. Dino morre com 30 kg de madeira: [E] do dono leva carne, sela e carga até a mochila encher; o resto fica; corpo some só vazio.
13. Carnívoro domado (Nychus) golpeia carcaça de Trike: 14 unidades (8 carne + 6 couro) em ~13 s, carga de 10 kg para em 8 unidades; Nychus **selvagem** não tira nada.
14. Carcaça selvagem some aos 600 s; carcaça de dino domado perde carne e couro aos 600 s, mas mantém sela e carga.
15. [E] à mão na carcaça leva a carne; couro só com machado (3 golpes por couro).
16. Mundo novo, sem dinos: do spawn à bancada e ao machado usando só 18 galhos, grama, arbustos e pedras soltas; 32 tufos; 4 tufos bastam para 14 palha.
17. Picareta na árvore: nenhuma palha. Machado na rocha: 10 golpes -> 1 sílex.
18. Fundação sobre grama: não renasce; sem fundação, volta em 180 s.
19. Serraria: 20 madeira -> 10 tábuas em 40 s sozinha; saída cheia pausa; painel move itens; kit antigo ainda instala.
20. Save antigo com serraria cheia (60 madeira, 5 palha de subproduto) e Trike designado: serraria nova com 40 madeira, 20 madeira e 5 palha como pickups, Trike livre, log mostrado; nada perdido.
21. Co-op: cliente monta Stego e golpeia; host mostra a madeira na carga e o HUD do cliente mostra o peso; desconectar e voltar preserva a carga.
22. pt-BR e en sem chave faltando.

## 12. Blocos de implementação (em ordem)

| Bloco | Entrega | Jogável sozinho? |
|---|---|---|
| **1. Golpe coleta e vai para a carga** | `GatherRule`, golpe do dino acha recurso, rendimento (3.1 a 3.3), `DinoBag` em toda espécie, painel [B], HUD de carga, contorno de mira do Stego, Parasauro sem `Forager`, arbusto por golpe. Serraria do Trike **segue como hoje** até o bloco 5 | **Sim:** montar o Stego e colher madeira na carga |
| 2. Grama alta e palha à mão | `grass`, 32 tufos, +6 galhos, picareta sem palha na árvore, cadeia do zero testada | Sim |
| 3. Sílex | item, machado na rocha | Sim (pouco uso até o pilão) |
| 4. Carcaça | couro, reserva, carnívoro golpeia, [E] à mão e machado, 600 s | Sim |
| 5. Serraria e tábua | nova serraria, tábua, migração de saves, Trike sai do posto | Sim |
| 6. Peças de madeira (esboço) | fundação, parede, telhado, cerca, porta, portão, escada, coluna, escadaria, armas e selas com tábua; níveis de construção (madeira: qualquer dino); só dimensionar depois da tábua rodando | Depende de 5 |

## 13. O que é conta, o que só se sabe jogando

**Calculado:** rendimento por espécie (3.3), golpes até a árvore acabar (3.4), carga e tempo para encher (4), tufos e palha da cadeia (5), galhos até o machado (11 contra 12 soltos), conversão da serraria (7), reserva de carcaça (6.1), migração de saves.

**Só jogando:** (a) os 75% de golpes úteis do Stego, pelo tempo de reposicionar a cauda; (b) se montar e bater árvore 20 vezes é prazer ou repetição, e se 3x já basta; (c) 1,5 s por palha na grama (enjoa ou rende?); (d) 80 kg de carga: dá a decisão "voltar" ou é só chatice; (e) se o contorno verde/amarelo basta para mirar a cauda; (f) se a divisão de potência em 3 alvos some a sensação de "acertei duas árvores"; (g) 600 s de apodrecer; (h) sílex sem uso até o pilão.

## 14. Perguntas só do autor

1. **Couro à mão:** sem machado o jogador leva só carne, e o couro exige machado (3 golpes por couro). Recomendo **sim**: dá função ao machado e ao carnívoro, que tira couro sem ferramenta.
2. **Serraria:** o jogador opera, sem combustível, 2 madeira = 1 tábua, 4 s cada, entrada de 40. Recomendo **sim**: sem combustível mantém o bloco pequeno; combustível pode vir com o vapor da Fase 4.
3. **Carcaça do dino domado:** aos 600 s some só a carne e o couro, e sela e carga ficam. Recomendo **sim**: respeita "só o loot do corpo pode ser recuperado" sem premiar deixar o corpo parado para sempre.

## Resumo para o `SORA`
Dados novos: `GatherRule`, `hide_item` e `hide_amount` por espécie, `hit_radius` no `ResourceNode`, `plank`, `flint`, `hide`, `chitin`. Código novo: coleta em `Dino._strike_area()`, `DinoBag` geral, painel [B] geral, grama (`ResourceNode`), serraria nova, `rot_left`. Retirar: picareta-palha, `Forager` do Parasauro, Trike da serraria (bloco 5).
