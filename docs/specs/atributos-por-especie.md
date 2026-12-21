# Atributos por espécie (Comp, Nychus, Trike, Stego) e função de coleta

> **Atualização 2026-12-21:** a seção 10 (coleta em postos) foi substituída por `docs/specs/coleta-no-golpe.md`: o dino coleta no golpe, e fibra não é mais do Stego nem do Trike.

Regra do autor (2026-12-21): cada dino tem base de progressão própria, conforme espécie e tamanho. Vale para Vida, Vigor, Força, Carga e Aptidão. Todo valor é provisório e vem de conta; "precisa jogar" está marcado. Spec de design: nenhum código ou dado foi alterado.

## 1. Situação hoje (lido no código)

- `Dino._apply_genes` (`scenes/dinos/dino.gd`): Vida = `max_health * (1 + health_per_level*(nível-1) + health_per_point*pontos_vida)`; Força igual com `strength_*`; Vigor = `max_stamina * (1 + stamina_per_point*pontos_vigor)`.
- Ritmos iguais para todos: 0,02 / 0,05 (Vida), 0,01 / 0,05 (Força), 0,10 (Vigor). Só as bases mudam: Vida 30 / 80 / 200, Força 3 / 12 / 25. A diferença absoluta por ponto já existe (+1,5 / +4 / +10 de Vida); o **ritmo** é que é único.
- `max_stamina` não está em nenhum `.tres` (150 para todos). `max_torpor` do Trike também não (100 é o padrão e coincide). Torpor 20 / 50 / 100, +7% por nível. `max_food` 100 e `food_seconds` 2400 iguais.
- **Vigor do dino só é gasto montado** (`dino.gd` ~817) e só o Trike é montável: Vigor dos outros não tem efeito hoje.
- **Carga e Aptidão não têm efeito nenhum** (só existem em `DinoGenes.Attribute`, nome e placa). Como cada nível sorteia 1 entre 5 atributos, **40% dos pontos de todo dino caem em atributos mortos**: o maior problema desta área. A seção 10 dá a Aptidão seu primeiro uso.
- Referências: soco 10, machado 14, picareta 12, flecha 18, flecha de sono 25 de torpor, recarga do arco 1,0 s.

## 2. Mudança proposta (só o que a regra pede)

Mantém: bases de Vida e Força, torpor, Força por nível (0,01), Vigor 0,10 por ponto, comida. Muda o ritmo de Vida e Força por papel e explicita Vigor.

| Espécie (porte) | Atributo | Base | Ganho/nível | Ganho/ponto | Motivo |
|---|---|---|---|---|---|
| Comp (pequeno) | Vida | 30 (igual) | 0,02 | 0,05 | Frágil; +1,5 por ponto basta |
| | Força | 3 | 0,01 | 0,05 | Mordida de ave de quintal |
| | Vigor | **80** (era 150) | - | 0,10 | Leve; sem efeito hoje |
| | Torpor | 20 | 0,07 | - | 1 flecha de sono |
| Nychus (médio) | Vida | 80 | 0,02 | 0,05 | Igual (já bom) |
| | Força | 12 | 0,01 | **0,08** (era 0,05) | Predador: ponto vale +0,96 em vez de +0,6 |
| | Vigor | **120** | - | 0,10 | Corredor |
| | Torpor | 50 | 0,07 | - | 2 flechas |
| Trike (grande) | Vida | 200 | **0,025** (era 0,02) | **0,06** (era 0,05) | Tanque; +12 por ponto |
| | Força | 25 | 0,01 | 0,05 | Defesa: mantém |
| | Vigor | **200** (era 150) | - | 0,10 | Montaria: corrida 150/15 = 10 s vira 13,3 s |
| | Torpor | 100 (explícito) | 0,07 | - | 4 flechas |
| Stego (grande) | Vida | 120 | 0,02 | 0,05 | Menos massa que o Trike |
| | Força | 20 | 0,01 | 0,06 | Cauda forte, só para defesa |
| | Vigor | 160 | - | 0,10 | Sem efeito se não montar |
| | Torpor | 80 | 0,07 | - | 4 flechas |

Comida (`max_food`, `food_seconds`) fica igual por ora. Revisar na Fase 3 (rações): porte grande deve gastar mais por minuto, mas ainda não há ração para medir.

Faixa segura da Vida do Trike: 0,02 a 0,03 por nível e 0,05 a 0,07 por ponto (acima, nível 30 com 10 pontos passa de 25 flechas e o tanque vira muro).

## 3. Valores resultantes (antes -> depois)

Nível 1 só existe com 0 pontos; nível 10 comporta até 9 pontos, por isso 3 e 10 pontos só aparecem onde cabem. Pontos em Vida (V) e Força (F) iguais. Flechas = flechas de 18 para matar.

| Espécie | Nível, pontos | Vida antes -> depois | Força antes -> depois | Flechas antes -> depois |
|---|---|---|---|---|
| Comp | 1, 0 | 30 -> 30 | 3,0 -> 3,0 | 2 -> 2 |
| | 10, 0 | 35 -> 35 | 3,3 -> 3,3 | 2 -> 2 |
| | 10, 3 | 40 -> 40 | 3,7 -> 3,7 | 3 -> 3 |
| | 30, 0 | 47 -> 47 | 3,9 -> 3,9 | 3 -> 3 |
| | 30, 3 | 52 -> 52 | 4,3 -> 4,3 | 3 -> 3 |
| | 30, 10 | 62 -> 62 | 5,4 -> 5,4 | 4 -> 4 |
| Nychus | 1, 0 | 80 -> 80 | 12,0 -> 12,0 | 5 -> 5 |
| | 10, 0 | 94 -> 94 | 13,1 -> 13,1 | 6 -> 6 |
| | 10, 3 | 106 -> 106 | 14,9 -> 16,0 | 6 -> 6 |
| | 30, 0 | 126 -> 126 | 15,5 -> 15,5 | 8 -> 8 |
| | 30, 3 | 138 -> 138 | 17,3 -> 18,4 | 8 -> 8 |
| | 30, 10 | 166 -> 166 | 21,5 -> 25,1 | 10 -> 10 |
| Trike | 1, 0 | 200 -> 200 | 25,0 -> 25,0 | 12 -> 12 |
| | 10, 0 | 236 -> 245 | 27,3 -> 27,3 | 14 -> 14 |
| | 10, 3 | 266 -> 281 | 31,0 -> 31,0 | 15 -> 16 |
| | 30, 0 | 316 -> 345 | 32,2 -> 32,2 | 18 -> 20 |
| | 30, 3 | 346 -> 381 | 36,0 -> 36,0 | 20 -> 22 |
| | 30, 10 | 416 -> 465 | 44,8 -> 44,8 | 24 -> 26 |
| Stego (novo) | 1, 0 | 120 | 20,0 | 7 |
| | 10, 0 | 142 | 21,8 | 8 |
| | 10, 3 | 160 | 25,4 | 9 |
| | 30, 0 | 190 | 25,8 | 11 |
| | 30, 3 | 208 | 29,4 | 12 |
| | 30, 10 | 250 | 37,8 | 14 |

Nível 30 com 10 pontos em Vida e em Força soma 20 dos 29 pontos: caso extremo (média sorteada ~6 por atributo).

Vigor montado (custo 15/s igual): Trike 0 pontos 200/15 = 13,3 s (antes 10 s); 10 pontos 26,7 s (antes 20 s).

Torpor (nível 30 = x3,03): Comp 61 (3 flechas de sono), Nychus 152 (7), Stego 242 (10), Trike 303 (13). Dormindo cai 1/s: Trike nível 30 dorme até ~5 min. Tempo real de doma **precisa jogar**.

## 4. Efeitos em combate e sistemas

- **Golpes para matar**: tabela acima. Nychus (Força 12, recarga 0,8 s) contra Trike nível 1 com sela (x0,90) e casal (x0,90): 12 x 0,81 = 9,7 por golpe, 21 golpes, ~17 s. Contra Trike nível 30 com 10 pontos (465): 48 golpes, ~38 s (antes 43).
- **Sela (até 30%) e casal (10%)** multiplicam o dano (0,90 x 0,90 = 0,81, bloco 25); nada muda neles. Casal: Nychus nível 30 com 10 pontos de Força, 25,1 -> 27,6.
- **Dano às construções** (palha e madeira: qualquer dino; pedra: porte do Rex para cima e mamute; metal: ninguém): não derive de Força. Use bandeira por espécie, ex. `structure_tier` (0 nenhum, 1 palha e madeira, 2 pedra). Comp, Nychus, Trike, Stego = 1. O Stego com Força 37,8 passaria o Trike em número; só a bandeira garante a regra do autor.
- **Corrida montada**: só o Trike monta; `run_speed` 6 e `ride_speed` 4,5 são padrões do código, nunca definidos no `.tres`: confirmar ou fixar.

### Carga: não criar campo morto

Recomendo **não criar `carry_*`** em `DinoSpecies` agora; o campo nasce no bloco que o usa. Os pontos de Carga continuam sorteados (herança e mutação dependem deles; tirar mudaria os saves e a conta nível = 1 + soma). Enquanto isso, painel mostra "-" no valor. Intenção para depois (só registro): Carga = kg que o dino leva (pequeno 5, médio 20, grande 100 a 150, gigante 300+; +5% por ponto). **Aptidão ganha uso agora** (seção 10).

## 5. Regra por porte (espécies futuras)

| Porte | Vida base | Vida nível / ponto | Força base | Força ponto | Vigor base | Torpor base |
|---|---|---|---|---|---|---|
| Pequeno | 20-40 | 0,02 / 0,05 | 2-5 | 0,05 | 60-100 | 15-30 |
| Médio | 60-100 | 0,02 / 0,05 | 8-15 | 0,05 (predador 0,08) | 110-140 | 40-60 |
| Grande | 120-250 | 0,02-0,025 / 0,05-0,06 | 18-30 | 0,05-0,06 | 160-220 | 80-120 |
| Gigante | 400-900 | 0,03 / 0,06 | 50-100 | 0,05 | 250-350 | 200-350 |

- Gigante é extrapolação sem espécie: **precisa jogar** antes de usar.
- Critério de porte: flechas de sono no nível 1 (1, 2, 4, 4).
- Vida alta por nível e ponto = tanque (Trike); Força alta por ponto = predador; nunca os dois.
- Sempre preencher Vida, Força, Vigor e Torpor explicitamente no `.tres`.

## 6. Como evitar valor padrão esquecido

O Godot não grava no `.tres` o que é igual ao padrão, então o arquivo não mostra. Teste em `tests/` (carrega `data/especies/*.tres` e compara com `DinoSpecies.new()`):
- Falha se `max_health`, `strength`, `max_stamina` ou `max_torpor` for igual ao padrão, exceto lista permitida no teste, com motivo (hoje: Trike `max_torpor` = 100).
- Falha se duas espécies de portes diferentes tiverem mesma Vida base ou Força base; falha se a Vida base não crescer pequeno < médio < grande.
- Falha se `structure_tier` e `work_kind` (quando a espécie trabalha) estiverem sem definir (usar -1 / vazio como "não definido").

## 7. Dinos já salvos

`_apply_genes` enche a barra. Ao mudar o ritmo, um dino salvo com 50% de vida não pode voltar com 100%. Regra: guardar `fração = vida / max` antes de recalcular; depois vida = fração x novo máximo (também Vigor). Aplicar os genes e **depois** a fração no load. Trike nível 30 com 10 pontos: máximo 416 -> 465, mesma porcentagem. Save sem campo novo usa o padrão; nada quebra.

## 8. Textos e HUD

- Painel do dino: Vida, Força e Vigor em valor absoluto já calculado (confirmar); Carga "-" até existir; Aptidão mostra o valor da seção 10.
- Placa: nada muda.
- Chaves novas em `data/traducoes/texts.csv` (pt_BR e en): `SPECIES_STEGOSAURUS` (apelido "Stego"), nome do posto de palha e prompts de trabalho (`PROMPT_WORK` já é neutro). Aviso de migração da seção 11.

## 9. Estegossauro (Stego) - ficha

Modelo: Quaternius CC0 do mesmo pacote, **ainda não está no repositório**. Importar em `assets/` e registrar em `CREDITS.md` (autor, origem, licença, uso) na importação. `model_scale` e `animation_prefix` conferir no editor (alvo: `body_length` 5,5, `body_radius` 1,0).

| Item | Valor | Motivo |
|---|---|---|
| Porte | Grande, um pouco menor que o Trike | Silhueta própria |
| Vida / Força / Vigor / Torpor | 120 / 20 / 160 / 80 | Seção 2 |
| Velocidades | andar 1,3; correr 5,0; montado (se houver) 3,5 | Mais lento que o Trike (6,0) |
| Dieta | herbívoro; mesmas comidas do Trike (itens existentes) | Sem item novo |
| Comida | `max_food` 100, `food_seconds` 2400, `taming_food_amount` 6 (Trike 5) | |
| Temperamento | herbívoro que se defende: não ataca nem persegue; reage a quem o feriu; luta até morrer; foge só com torpor >= 70% (regra existente) | |
| Golpe de cauda | só para defesa. `attack_range` 3,5; acerta tudo fora do cone frontal de 90 graus (atrás e lados), medido do centro do corpo; `attack_hit_time` 0,45; `attack_cooldown` 1,8; dano = Força | Quem ataca de frente leva menos. **Precisa jogar** o arco e o giro |
| Grupo | `herd_radius` 12; 3 no mapa de teste | Quantidade final é do autor |
| Doma | torpor 80 (4 flechas de sono no nível 1), 6 comidas | |
| Crescimento e ovo | `egg_color` (0,70, 0,72, 0,55); gestação, cooldowns e crescimento nos padrões | |
| Corpo | `meat_amount` 6 (Trike 8); sem couro nem placas (não existem; não inventar agora) | |
| Estruturas | fere palha e madeira, **não fere pedra** (`structure_tier` 1) | Regra do autor |
| Montável | **Recomendo não nesta fase** (o Trike é a montaria). Se quiserem: sela nível 1 `saddle_stegosaurus`, 12 madeira, 10 fibra, 10 palha, 5 pedra, 7 kg, redução 10%, bancada rústica (todos itens existentes); `seat_offset` conferir no modelo, as placas atrapalham a sela | |
| Função | **coletor de madeira** (decisão do autor, seção 10) | |

## 10. Coleta: Stego madeira, Trike palha (pedido do autor 2026-12-21)

Hoje: serraria (`kind` sawmill, `needs_tree`, produto madeira, subproduto palha 1 a cada 3 madeiras), Trike com `work_seconds` 4 (15 madeiras/min), capacidade 100. Palha à mão: picareta, 1 palha a cada 3 golpes; madeira à mão: machado, 10 golpes; ambas da **mesma árvore** (a grama alta foi descartada).

### 10.1 Postos e dados

- **Serraria passa ao Stego**: `DinoSpecies.work_kind = &"sawmill"`, `work_seconds` 4,0. O Trike perde `sawmill`.
- **Posto de palha (novo)**: mesma `WorkStation`, outra cena e outro dado: `kind` `&"thatchery"`, `product` palha, `needs_tree` true, `capacity` 100, sem subproduto de palha. Trike: `work_kind = &"thatchery"`, `work_seconds` 3,0. Custo do kit: 10 galhos, 4 pedras, 4 fibras (mais barato que a serraria, que é 12 galhos, 6 pedras, 4 fibras; os dois são da era 1). Tecla de instalar: pelo kit, sem tecla própria nova.
- Só o código novo: dados, cena e kit; `WorkStation` não muda de lógica, só ganha a lista de subprodutos abaixo.
- **Fibra e fruta (secundário)**: trocar `bonus_product` por lista `bonus_products` que alterna; a cada `bonus_every` = 4 unidades do produto principal sai 1 item, alternando fibra e fruta (a fruta cicla entre as 3 existentes). Os dois postos usam isso. Sai do posto, não consome o arbusto (simples, sem tocar `bush.gd`).
- **Subproduto palha da serraria: o Stego não herda.** Concordo com o autor: cada um com a sua função. A serraria passa a dar fibra e fruta; a palha só vem do Trike e da picareta.

### 10.2 Rendimento por minuto (calculado)

| Fonte | Madeira/min | Palha/min | Fibra+fruta/min |
|---|---|---|---|
| Mão, sem limite de Vigor | 7,5 (8 s) | 28,6 (2,1 s) | ver abaixo |
| Mão, com Vigor (spec de palha) | 5,0 (12 s) | 16,7 (3,6 s) | |
| Stego (4 s) | **15** (x2 a x3 a mão) | 0 | 3,75 (1,9 fibra + 1,9 fruta) |
| Trike (3 s) | 0 | **20** (x0,7 a x1,2 a mão) | 5,0 (2,5 + 2,5) |

- Arbusto à mão: 3 fibras + 3 frutas a cada 120 s (`regrow_seconds`) = 3 itens/min por arbusto, sempre limitado pelo arbusto. O secundário de um posto equivale a ~1,3 a 1,7 arbustos: **menor que o principal por fator 4** e não esgota arbusto.
- Palha do Trike fica perto do ritmo da mão com Vigor (a palha é volume e o jogador a coleta rápido): o ganho do posto é o jogador livre, mais de um Trike, e 100 unidades guardadas. Um abrigo mínimo (48 palha) leva 2,4 min de um Trike; o 4x4 (90) leva 4,5 min. **Precisa jogar**; se ficar lento, `work_seconds` do Trike pode ir a 2,5 s (faixa segura 2,0 a 4,0; abaixo de 2,0 a palha vira trivial e o reparo deixa de pesar).
- Madeira: o abrigo mínimo pede 8 madeira, 6 min a mão (spec de palha); o Stego entrega 8 em 32 s.

### 10.3 Mesma árvore, mesmo raio, esgotamento

A spec de esgotamento (`recursos-esgotam.md`) ainda não existe; estas regras ficam compatíveis com qualquer reserva por árvore em **golpes**:
1. A árvore tem uma reserva só, em golpes. Madeira custa 10 golpes, palha 3 golpes, seja do jogador, do Stego ou do Trike: o dino não gasta menos do que a mão por unidade.
2. Ritmo de gasto: Stego 15 madeiras/min x 10 = 150 golpes/min; Trike 20 palhas/min x 3 = 60 golpes/min. Uma árvore de R madeiras (R x 10 golpes) dura 4R s para o Stego. **O valor de R e do raio de renascimento é da outra spec**; a regra aqui é só que o número de árvores no raio de 20 m do posto (`WORK_RADIUS`) deve cobrir ~2 a 3 visitas antes de esgotar tudo, caso contrário o posto fica parado ("sem árvore perto", mensagem na etiqueta).
3. Um dino por árvore: o dino "reserva" a árvore (campo `claimed_by`, só no host). O segundo vai à próxima mais perto, sem sobrepor animação nem gasto. Stego e Trike no mesmo raio se dividem as árvores; nada trava.
4. Esgotada, a árvore é saltada na busca (o posto escolhe a mais perto **com reserva**); sem nenhuma, o dino fica parado até a renascença. Renascença longe de construção é regra da outra spec; o posto conta como construção.
5. Se palha e madeira forem de reservas separadas na outra spec, a regra 1 não vale; escolha o autor. Recomendação: reserva única (uma árvore golpeada de dois jeitos não pode render dois recursos inteiros).

### 10.4 Aptidão acelera a coleta

Sim, e é o primeiro uso de Aptidão: `work_seconds_efetivo = work_seconds x (1 - aptitude_per_point x pontos)`, `aptitude_per_point` 0,03 e teto de -40% (14 pontos). Campo novo em `DinoSpecies`: `aptitude_per_point` (nasce com o uso; é o único campo de Aptidão). Efeito: Stego com 6 pontos (média nível 30): 4 x 0,82 = 3,3 s, 18,3 madeiras/min; 14 ou mais pontos: 2,4 s, 25/min. Trike: 3,0 -> 2,46 s com 6 pontos; teto 1,8 s. Comp usa o mesmo (`work_seconds` 30, teto 18 s). Faixa segura de `aptitude_per_point`: 0,02 a 0,04; teto 30% a 50%.

### 10.5 Trike de save antigo na serraria

Caminho sem perda: **liberar, não apagar**.
1. O Trike é tirado do posto no carregamento (volta a seguir o dono), com aviso no log: "Triceratops liberado da serraria: agora trabalha com palha".
2. A serraria instalada continua com a madeira que já guarda; o jogador a retira normalmente; ela espera o Stego.
3. Nenhum item perdido; o kit de palha não é dado de graça (o jogador cria o posto de palha, custo baixo).
4. Se a serraria guardava palha de subproduto (`bonus_stored`), ela é mantida e retirável.
5. Comportamento do dino (`WorkStation.find_nearest` por `kind`): Trike com `work_kind` novo não casa com `sawmill`; a liberação precisa ser feita no load por checagem, não por acaso.

### 10.6 Stego acessível cedo

Madeira é recurso inicial: o jogador a corta à mão (10 golpes), então o Stego não pode estar fora do alcance. Caminho: arco (5 galhos + 3 fibras) + bancada rústica (6 palha, 8 madeira, 3 pedra, 4 fibras) + flechas de sono (galho + erva) + 4 flechas para torpor 80 (nível 1) + 6 comidas. Estimativa à mão: ~12 a 15 min até domar, mais serraria (12 galhos, 6 pedras, 4 fibras, ~3 min). **Precisa jogar**.
- Bando de 3 Stegos perto do ponto inicial (raio a decidir no mapa), com **nível selvagem limitado a 1 a 10 perto do início** (torpor até 136: 6 flechas), se o spawner permitir faixa por zona; senão, aceitar níveis 1 a 30 (até 10 flechas no nível 30).
- Não depender de couro nem de item novo para a sela ou o posto.

### 10.7 Sobreposição com o Therizinosaurus

O Therizino (colheita e fibra) sobrepõe a fibra e a fruta secundárias do Stego e do Trike. Recomendo (sem decidir): o Therizino fica com fibra e fruta como **produto principal** (>= 4x o secundário dos dois, ou seja >= 15 por minuto) e Stego e Trike mantêm o secundário baixo (3,75 e 5 por minuto), assim ninguém precisa dos três.

## 11. Decisões do autor (com recomendação)

1. Stego montável? Não nesta fase.
2. Quantos Stegos no mapa de teste. 3.
3. Subir a Vida do Trike (0,025 / 0,06)? Sim; reverter é trocar dois números.
4. Aptidão acelera coleta, -3% por ponto, teto -40%? Sim; é o único uso de Aptidão por enquanto. Carga continua sem campo.
5. Palha e madeira na mesma reserva da árvore (10.3, item 5)? Reserva única.
6. Subproduto da serraria vira fibra e fruta (Stego não herda palha)? Sim.
7. Palha do Trike a 3 s: aceitar ou 2,5 s se o teste achar lento. Começar em 3 s.
8. Comida por porte: adiar para a Fase 3.

## 12. Critérios de teste

1. Os quatro `.tres` carregam; cada um tem Vida, Força, Vigor e Torpor diferentes do padrão, salvo a lista permitida (Trike torpor).
2. Vida base: Comp < Nychus < Stego < Trike; Força base idem.
3. Mesmo nível e pontos: Trike com 3 pontos em Vida tem mais Vida que Nychus com 3 pontos, e o ganho por ponto é maior (+12 contra +4).
4. Nível 30, 10 pontos em Vida: Comp 62, Nychus 166, Stego 250, Trike 465 (tolerância 1).
5. Nível 30, 10 pontos em Força: Comp 5,4, Nychus 25,1, Stego 37,8, Trike 44,8.
6. Trike montado sem pontos corre 13,3 s (+-0,5); com 10 pontos de Vigor, 26,7 s.
7. Flechas para matar no nível 1: 2, 5, 7, 12 (Comp, Nychus, Stego, Trike). Flechas de sono: 1, 2, 4, 4 (Comp com 20 de torpor dorme com 1 flecha de 25).
8. Save antigo: dino com 50% de vida carrega com 50% do novo máximo; sem campo novo, sem erro.
9. Casal: dano x1,10 e recebido x0,90; com sela 0,81.
10. Stego, Trike, Nychus e Comp ferem palha e madeira, nunca pedra, em qualquer nível e pontos (inclusive Stego nível 30 com 10 pontos de Força).
11. Cauda: acerta alvo atrás e nos lados até 3,5 m; não acerta no cone frontal de 90 graus; recarga 1,8 s; sem agressão o Stego não ataca nem persegue.
12. Serraria com Stego: 1 madeira a cada 4,0 s (+-0,2 s) com 0 pontos de Aptidão; 3,3 s com 6 pontos; piso 2,4 s com 14 ou mais; fibra e fruta alternadas a cada 4 madeiras.
13. Posto de palha com Trike: 1 palha a cada 3,0 s; sem subproduto de palha; serraria sem subproduto de palha.
14. Trike não aceita serraria; Stego não aceita posto de palha (`kind`).
15. Stego e Trike no mesmo raio de 20 m: nunca golpeiam a mesma árvore ao mesmo tempo; sem árvore com reserva, o posto para e avisa.
16. Árvore golpeada por palha e madeira gasta a mesma reserva (10 golpes por madeira, 3 por palha), à mão e por dino.
17. Save antigo com Trike na serraria: Trike liberado com aviso, madeira e palha guardadas intactas, nenhum item perdido.
18. Teste de dados (seção 6) falha se um `.tres` novo deixar Vida, Força, Vigor, Torpor ou `work_kind` no padrão sem lista permitida.
19. Dois clientes: Vida, atributos e estoque dos postos sincronizam (4 Stegos: 3 selvagens e 1 domado).
20. `SPECIES_STEGOSAURUS` e o texto do posto de palha existem em pt_BR e en.

## 13. Calculado e a jogar

- **Calculado**: tabelas de valores, flechas, golpes, Vigor montado, torpor, rendimentos por minuto.
- **Precisa jogar**: Trike resistente demais?; Vigor 80/120/160 (hoje sem efeito fora o Trike); conforto do arco da cauda; tempo real de doma; 40% de pontos mortos até a Aptidão e Carga existirem (Carga segue morta); palha do Trike em 3 s; número de árvores no raio dos postos versus esgotamento; acesso rápido ao Stego; função do Stego na manada versus Therizino.

Run result: N/A (spec de design; nada executado no jogo).

## Fechamento (2026-12-21, vale sobre o texto acima)

- **Ritmo de Vida próprio em todas as espécies**, como o autor pediu (a tabela acima só mudava o do Trike). Ganho por nível / por ponto: Comp 0,015 / 0,04; Nychus 0,02 / 0,05; Stego 0,0225 / 0,055; Trike 0,025 / 0,06.
- **Vida base do Stego: 160** (era 120): pelo porte, fica bem mais perto do Trike que do Nychus. Refazer as contas de golpes e flechas dele ao implementar.
- **Fibra e fruta gastam arbusto:** Stego e Trike colhem de arbustos reais no raio do posto, com o rendimento da seção 10. Sem arbusto disponível, só sai o recurso principal. Um subproduto do nada contrariaria a regra de recursos que se esgotam.
- **Palha só da árvore**; a reserva por árvore é a de `recursos-esgotam.md` (36 pontos: 3 por madeira, 1 por palha), e não a de 10 e 3 golpes.
- Demais recomendações aceitas para começar: Stego sem montaria nesta fase, 3 no mapa de teste, Aptidão -3% por ponto com teto de 40%, palha a cada 3 s, comida por porte adiada, Carga sem efeito por enquanto.

## Atualização do bloco 27 (2026-12-21, vale sobre o Fechamento)

- **O Stego é montável.** Regra do autor: todo dino com tamanho suficiente pode ser montado; o Comp não, o Nychus segue sem montaria até o autor decidir. Isso anula "Stego sem montaria nesta fase" (seção 9, linha Montável, e decisão 1 da seção 11). A montaria é dado da espécie (`is_rideable` e `saddle`); o código não lista ids.
- **Sela do Stego:** nível 1, redução de 10%, 7 kg, 12 madeira, 10 fibra, 10 palha, 5 pedra, bancada rústica. Exigida para montar (sem sela, "Precisa de sela").
- **Assento:** à frente das placas, na base do pescoço (entre os ossos Hips e Shoulders, `saddle_offset` (0, 0,25, -0,9)). `ride_speed` 3,5.
- **Golpe montado:** a cauda atinge atrás e dos lados, nunca à frente; a dica ao montar diz isso (`NOTICE_MOUNTED_TAIL`).
- **Valores implementados** (ritmo de Vida por nível / por ponto): Comp 30, 0,015 / 0,04; Nychus 80, 0,02 / 0,05; Stego 160, 0,0225 / 0,055; Trike 200, 0,025 / 0,06. Força base 3 / 12 / 20 / 25, ganho por ponto 0,05 / 0,08 / 0,06 / 0,05. Vigor 80 / 120 / 160 / 200. Torpor 20 / 50 / 80 / 100.
- **Golpe de cauda:** impacto em 0,55 s (não 0,45 s), para casar com o instante em que a cauda cruza a retaguarda na animação do modelo; recarga 1,8 s; alcance 3,5 m do centro; o Stego vira as costas ao alvo antes de golpear. Aviso no chão: leque vermelho.
- **Save:** `health_fraction` e `stamina_fraction`; save antigo converte pelo ritmo antigo (0,02 / 0,05).
- **Ficou para outro bloco:** serraria passar ao Stego, posto de palha, frutas e fibras por dino, Aptidão acelerando a coleta e `structure_tier` (a verificação de dados ainda não confere `structure_tier` e `work_kind`, porque os campos não existem).
