# Spec: selas de combate e de carga (SHIRO, 2026-12-24, bloco 210)

Base lida no código do bloco 207: `dino_bag.gd`, `Dino.request_saddle`, `data/selas/`, `data/receitas/saddle_*`, `data/especies/`, `data/coleta/`. Complementa `sela.md` e `pilhas.md`. **Status: implementada no bloco 218 (2026-12-24), com decisões do autor que substituem as seções 1, 3, 4, 5 e 7 onde divergem; ver `docs/decisoes.md`. O visual de carga (bloco C) entrou provisório.**

## 0. Decisões do autor (2026-12-24)

- "Pensei em deixar 4 espaços e aumentar para 48 quando colocar selas de carga. Assim ficaria sela de combate e sela de carga."
- "O jogador troca de sela para atividades diferentes." A troca é parte normal do jogo: rápida, pela tela do dino, com a sela no inventário, sem ir à base.

Leitura adotada para "48": é o teto (Bronto); cada espécie tem o seu máximo (pergunta 1).

## 1. Os dois tipos

Um dino usa **uma** sela por vez. As duas permitem montar (sem isso a de carga não serviria: a coleta no golpe é montada).

| | Combate (a atual) | Carga (nova) |
|---|---|---|
| Níveis | 1, 2, 3 | **um só** |
| Redução de dano | 10 / 20 / 30% | **0%** |
| Slots da bolsa | 4 | máximo da espécie |
| Peso da bolsa | o da espécie | **x1,25** |
| Montar e golpe de coleta | sim | sim |

- **Sem armadura:** é o que dá custo à escolha. Com 10% na de carga, quem coleta perto de perigo pouco perderia em nunca trocar. Se jogando parecer punitivo, faixa 0 a 10%; acima disso ela encosta na de combate nível 1 e a troca deixa de existir.
- **Um nível:** três níveis seriam mais 2 itens, 2 receitas e 2 ícones por espécie, para um número (slots) que o autor quer alto de uma vez. O campo fica no dado caso se queira níveis depois.
- **Peso sobe 25%:** recomendado. Faixa 1,0 a 1,5 (dado, por sela). Abaixo de 1,25 a sela não muda nada para o Nychus e quase nada no Stego com madeira; acima de 1,5 os pontos de Carga perdem importância (10 pontos dão +30 a 65%).

### Quanto a sela de carga rende (um material só, 0 pontos de Carga, kg na bolsa)

| Espécie, material | 4 slots | Só slots | Slots e peso x1,25 |
|---|---|---|---|
| Nychus, carne | 35 | 35 (+0%) | 43 (+25%) |
| Parasauro, fibra | 80 | 300 (+275%) | 375 (+369%) |
| Carno, carne | 200 | 320 (+60%) | 400 (+100%) |
| Carno, couro | 320 | 320 (+0%) | 400 (+25%) |
| Trike, palha | 80 | 550 (+588%) | 600 (+650%, para no slot) |
| Trike, fruta | 40 | 300 (+650%) | 300 (+650%, para no slot) |
| Stego, madeira | 400 | 500 (+25%) | 625 (+56%) |
| Anky, minério | 400 | 600 (+50%) | 750 (+88%) |
| Anky, sílex | 160 | 600 (+275%) | 750 (+369%) |

Leitura: material leve e variedade pedem a sela de carga; um material pesado sozinho ainda vale levar com a de combate (menos viagens contra 30% de dano). Há escolha. Atenção: as quatro frutas enchem os 4 slots e deixam a palha ou a madeira de fora.

## 2. Troca de sela

- **Tela do dino (E):** um espaço "Sela" mostra a atual (tipo, proteção, slots) e lista as selas daquela espécie no inventário. Um clique troca; "Tirar" deixa sem sela.
- A troca é **um pedido só**, instantâneo e atômico: a nova sai do inventário e a antiga ocupa o lugar dela. Nunca falha por falta de slot no jogador.
- Regras de hoje mantidas: só o dono, perto, a pé ("Desmonte primeiro"), adulto, acordado, sem ter apanhado nos últimos 5 s. Em posto de trabalho: trocar é permitido se a bolsa couber; tirar continua recusado.
- **Tecla J:** igual a hoje (põe ou tira). Sem sela e com as duas no inventário, põe a de combate de maior nível.
- Levar a outra sela é barato de propósito: 1 slot do jogador e o peso dela.

### Carga para combate (ou tirar) com mais de 4 pilhas

**Recomendo recusar com aviso:** "Bolsa com 11 pilhas: deixe 4 para trocar a sela." Nada se move.

- Antes de contar, o host junta pilhas parciais do mesmo item (nas perecíveis vale o menor tempo, regra de `pilhas.md`).
- **Sacolinha:** não recomendo. Um clique errado põe até 44 pilhas no chão, e o jogo já decidiu que sela e coleta não jogam item no chão.
- **Excedente na bolsa:** proibido aqui. Seria encher com a sela de carga e lutar com a de combate levando tudo.
- **Peso não recusa:** se depois da troca passar de 80% o dino não corre, a 100% não anda (regra de hoje). O aviso diz isso.

Atrito esperado: para trocar cheio é preciso descarregar no baú ou na própria mochila. Só jogando se sabe se irrita.

## 3. Dinos sem sela de carga

| Dino | Slots | Peso | Alforje? |
|---|---|---|---|
| Comp | 4 | 6 kg | não: o peso enche antes (6 kg = 60 frutas, 1 slot) |
| Citipati | **4** (a tabela antiga dava 8) | 30 kg | não: 4 slots de fruta são 40 kg, acima dos 30; e a função dele é o ovo |
| Dodô | 0 | sem bolsa | não |

**Recomendo não criar alforje:** seria uma terceira linha de itens sem resolver limite nenhum. Para o Citipati se perde só variedade.

Montáveis **sem sela** também ficam com 4.

## 4. Slots, receitas e destrave

Ingredientes só com itens que existem (não há corda). O couro é o que separa a de carga da sela rústica de combate.

| Espécie | Slots cheios | Peso com a sela | Receita | Estação | Nível do jogador | Peso do item |
|---|---|---|---|---|---|---|
| Nychus | 8 | 43,75 kg | 6 madeira, 10 fibra, 2 couro | bancada rústica | 6 | 3 kg |
| Parasauro | 20 | 375 kg | 6 madeira, 14 fibra, 8 palha, 3 couro | bancada rústica | 6 | 4 kg |
| Trike | 30 | 687 kg | 8 tábua, 12 fibra, 8 palha, 4 couro | bancada rústica | 6 | 6 kg |
| Stego | 30 | 625 kg | 9 tábua, 14 fibra, 10 palha, 4 couro | bancada rústica | 6 | 7 kg |
| Carno | 20 | 400 kg | 14 madeira, 14 fibra, 6 couro | bancada rústica | 6 | 7 kg |
| Anky | 30 | 750 kg | 10 tábua, 14 fibra, 8 palha, 6 couro | bancada de carpinteiro | 10 | 8 kg |
| Therizino (quando domável) | 20 | 375 kg | 12 tábua, 20 fibra, 10 palha, 8 couro | bancada de carpinteiro | 14 | 7 kg |
| Rex (quando domável) | 24 | 562 kg | 20 tábua, 20 fibra, 10 couro curtido, 6 lingote | mesa de ferreiro | 18 | 14 kg |
| Bronto (quando domável) | 48 | 1500 kg | 40 tábua, 40 fibra, 16 couro curtido, 8 lingote | mesa de ferreiro | 18 | 20 kg |

- A sela de combate nível 1 continua sem nível mínimo (Anky: 10): é a primeira sela; a de carga vem depois.
- Couro: Nychus e dodô dão 2 por carcaça, então 4 couros são 2 caçadas.
- O item mais pesado de fabricar (Bronto) pede 49 kg de material, abaixo dos 60 kg de carga base.
- Nomes: "Sela de carga de Trike"; as atuais passam a "Sela de combate de ..." (rústica, de couro, reforçada no texto do nível).
- Therizino, Rex e Bronto ainda não têm sela nenhuma no jogo: as linhas deles ficam prontas e não entram agora. Até lá a bolsa deles não abre (não são domados).

## 5. Dados e rede

- `ItemData.saddle_kind` (combate | carga); `saddle_level` segue para a de combate, a de carga é nível 1.
- `SaddleData`: além dos níveis de combate, a sela de carga (item, `weight_multiplier` 1.25).
- `DinoSpecies.bag_slots` = slots com a sela de carga; `base_bag_slots` = 4, `@export`, configurável por servidor.
- `Dino.saddle_kind` replicado no `StateSync` e salvo. Só o host troca; o pedido leva o id do item, validado (espécie, posse, distância, pilhas).
- Desenho: a de carga precisa de visual próprio (mesma sela com fardos) para se ver de longe qual está no dino. Trabalho do `YATORA`; pode entrar com o mesmo modelo e outro ícone.

## 6. Migração

- Dino com `saddle_level` > 0 e sem `saddle_kind` (lido com `.get`): **sela de combate do mesmo nível**.
- Itens de sela no inventário e nos baús: são selas de combate (ids não mudam).
- Bolsa com mais de 4 pilhas sem sela de carga: **carrega tudo como excedente**. Pode tirar, gastar e completar pilha parcial; não abre slot novo enquanto ocupar 4 ou mais. Nada é apagado nem cai no chão.
- Com excedente herdado, trocar combate por combate de outro nível é permitido (os slots não diminuem); colocar a de carga também.
- `DinoBag.load_save_data` hoje corta pelo peso: não pode cortar por slot, e o peso tem de ser conferido **depois** de a sela ser carregada (senão o x1,25 perde itens).
- Morte: a sela em uso e o conteúdo entram no saque do corpo, como hoje.

## 7. Perguntas ao autor

1. **"48" é o teto, com a tabela por espécie (Nychus 8 ... Bronto 48), ou toda sela de carga dá 48?** Recomendo a tabela: 48 no Nychus de 35 kg não muda nada.
2. **Peso x1,25 com a sela de carga?** Recomendo sim.
3. **Sela de carga sem armadura?** Recomendo sim (0%).
4. **Um nível só?** Recomendo sim.
5. **Mais de 4 pilhas: recusar a troca ou cair numa sacolinha?** Recomendo recusar com aviso.
6. **Citipati e Comp ficam com 4, sem alforje?** Recomendo sim.
7. **Destrave no nível 6 com couro?** Recomendo sim.

As perguntas de pilhas ainda sem resposta estão em `pilhas.md`, seção 6.

## 8. Blocos de implementação (`SORA`)

**A. Dois tipos e troca** (depois do bloco de pilhas e slots)
1. Save antigo: dino selado abre com sela de combate do mesmo nível, sem perder item da bolsa.
2. Sem sela ou com a de combate: 4 slots; com a de carga: `bag_slots` e peso x1,25.
3. Troca pela tela do dino em um pedido; jogador com 30/30 slots consegue trocar.
4. Carga para combate (ou tirar) com 5+ pilhas: recusa, aviso com a contagem, nada muda; com 4 ou menos, funciona.
5. As duas montam; dano de 100: carga recebe 100, combate 1 recebe 90.
6. Recusas de hoje valem para trocar (montado, não dono, 5 s após golpe).
7. Pedido forjado (sela de outra espécie, item que o jogador não tem) é descartado.
8. Co-op: convidado vê o tipo, os slots e a capacidade certos.

**B. Receitas e itens** (6 espécies de hoje)
1. Seis selas de carga no catálogo, com estação, nível, materiais e peso da seção 4.
2. Abaixo do nível a receita não cria; a dica de primeiros passos continua apontando a de combate.
3. Ícone e nome distinguem combate de carga.

**C. Visual de carga** (`YATORA`, depois `SORA`): os dois tipos se distinguem no dino a 20 m.

## 9. Calculado e a validar jogando

**Calculado:** capacidades por material, o que enche primeiro, peso das receitas.
**Só jogando:** se a troca acontece de fato (ou se o jogador deixa uma sempre), se a recusa com bolsa cheia irrita, se 4 slots apertam demais antes do nível 6, se o couro trava quem não caça.
