# Spec: Peças de madeira (SHIRO, 2026-12-21)

(P) = proposta minha, a testar jogando. Contas sobre valores lidos do código e dos dados em 2026-12-21. Implementação é do `SORA`. Nenhum código nem dado foi alterado por esta spec. É o "bloco 6" da spec `coleta-no-golpe`.

## 1. Regras do autor (fixas) e dados lidos

Tábua faz fundação, parede, telhado (teto), cerca, porta, portão, escada, coluna, escadaria, algumas armas e selas. 2 madeiras = 1 tábua na serraria, 4 s. Stego nível 1 derruba uma árvore (12 madeiras) em ~48 s. Palha: qualquer dino fere; madeira: mais vida, qualquer dino ainda fere; pedra: só Rex e mamute; metal: nenhum; só selvagem fere. Só fundação impede renascer de recurso e dino; bancada e cama só sobre fundação e quebram com ela. Fundação elevada (roda do mouse até 1,8 m; Q e E giram). Metal virá da forja. Decoração tem função.

Lido no código e nos dados:
- Grade de 2 m; parede 2,0 x 2,4 x 0,2 m; teto a 2,4 m do topo do piso; porta com vão 1,2 x 2,0 m; piso com 0,1 m visível e corpo enterrado (`StructureRules`). Vida da palha: piso 40, parede 80, porta 50, teto 40. `Structure` já tem `tier` (0 = palha) e `kit_id`; o kit pesa a soma dos ingredientes.
- Kit da palha é criado **na mão**; bancada rústica exige fundação (`requires_foundation`). Peça da grade: `grid_piece` no kit; `Index` guarda piso e teto por célula e parede/porta por borda (uma peça por borda).
- Dinos (largura = 2 x `body_radius` x escala de crescimento; adulto = 1,0): Comp 0,28; Nychus 0,90; Parasauro 1,44; Stego 2,00; Trike 2,20 m. Comprimento total do autor: Trike 7,3, Parasauro 7,5, Stego 6,9 m. **Altura dos modelos não está no dado**: medir a AABB.
- Dino sobe degrau de até 0,42 m a cada 0,4 m (`PROFILE_MAX_RISE`, ~46 graus): **escada inclinada a 33 graus é caminho livre para dino**, se nada impedir.
- Jogador: 1,8 m de altura, pulo 1,1 m, sobe até 45 graus. Não achei dano de queda no código.
- Saco de dormir **já é ponto de renascer** (`SleepingBag`, `bound_name` por jogador, 1 vaga). A cama não existe. A tela de morte com escolha ainda não existe (`_on_player_died` renasce na hora).
- Tábua: item `plank`, 0,6 kg. Serraria nova pronta (bloco 5). Couro (`hide`) existe, mas fica reservado para sela nível 2 e armadura: não entra aqui.
- Dano em construção **não existe** (etapa B da palha). Esta spec define só os números de madeira; a ativação depende dela (seção 11).
- **Dino domado nunca causa dano em estrutura ou construção** (de nenhum jogador), montado ou não; só dino selvagem fere (autor, 2026-12-21). Vale para o golpe de coleta e para o modo defensor.

## 2. Peças, medidas, custo e onde se fabrica

Todas as peças nascem **na bancada rústica** (P): palha na mão, madeira na bancada. Cadeia: abrigo de palha, bancada (sobre a fundação de palha), serraria, madeira. Peso do kit = soma dos ingredientes (regra da palha). Tábua = 0,6 kg.

| Peça | Medida (grade de 2 m) | Receita por peça | Rende por criação | Kit |
|---|---|---|---|---|
| Fundação de madeira | célula 2 x 2 m, topo a `rise` 0,2 a 1,8 m, corpo enterrado | 6 tábuas | 2 | 3,6 kg |
| Parede | borda, 2,0 x 2,4 x 0,2 m | 4 tábuas | 2 | 2,4 kg |
| Porta | borda, vão 1,2 x 2,0 m (igual à palha) | 4 tábuas + 3 fibra | 1 | 2,7 kg |
| Teto (telhado) | célula, 2 x 2 x 0,2 m, a 2,4 m | 3 tábuas | 2 | 1,8 kg |
| Cerca (P) | borda, 2,0 x 1,6 x 0,15 m | 2 tábuas + 1 fibra | 2 | 1,3 kg |
| Portão (P) | 2 bordas alinhadas (4 m), vão 3,6 x 4,2 m | 8 tábuas + 4 fibra | 1 | 5,2 kg |
| Coluna (P) | canto da grade, 0,3 x 0,3 x 2,4 m | 3 tábuas + 1 pedra | 1 | 2,8 kg |
| Escada (P) | 1 célula, percurso 2 m, sobe 0,6 a 1,8 m | 5 tábuas + 2 fibra | 1 | 3,2 kg |
| Escadaria (P) | 2 células em linha (2 x 4 m), sobe 1,8 a 2,8 m | 12 tábuas + 4 fibra | 1 | 7,6 kg |
| Cama (P) | sobre fundação, 1,0 x 2,0 m | 6 tábuas + 6 fibra + 10 palha | 1 | 5,2 kg |

- Preços partem de `coleta-no-golpe` seção 7 (parede 4 tábuas, fundação 6 = 1 árvore) e do custo da palha por peça.
- Fibra (porta, cerca, portão, escadas, cama) é o gargalo conhecido (spec do equipamento); base mais curral = 17 fibra. Se doer, baixar a cama para 4 fibra (faixa 4 a 8).
- Por que a cerca é mais barata que a parede: não fecha sala, só contém. Por que a coluna leva pedra: é o único uso de pedra aqui; pedra pesa 1 kg e não deve inflar o resto.

## 3. Vida em relação à palha

Só peça que bloqueia o passo é alvo de golpe: parede, porta, cerca, portão e coluna. Fundação, teto, escadas e cama têm vida só por uniformidade (`Structure`) e para o desmonte. `tier` 1 = madeira (palha 0, pedra 2, metal 3; a tabela de qual dino fere cada tier fica em dado, não em código).

| Peça | Palha | Madeira (P) | Razão | Deino (12, 0,8 s) | Trike (25, 1,5 s) | Parasauro (10, 1,8 s) |
|---|---|---|---|---|---|---|
| Parede | 80 | 300 | 3,75x | 25 golpes, 20,2 s | 12 golpes, 17,5 s | 30 golpes, 53,2 s |
| Porta | 50 | 180 | 3,6x | 15, 12,2 s | 8, 11,5 s | 18, 31,6 s |
| Cerca | n/d | 120 | 1,5x parede de palha | 10, 8,2 s | 5, 7,0 s | 12, 20,8 s |
| Portão | n/d | 220 | | 19, 15,4 s | 9, 13,0 s | 22, 38,8 s |
| Coluna | n/d | 200 | | 17, 13,8 s | 8, 11,5 s | 20, 35,2 s |
| Fundação, teto | 40 | 150, 120 | 3,75x, 3x | não é alvo | não é alvo | não é alvo |
| Escada, escadaria, cama | n/d | 100, 160, 60 | | não é alvo | não é alvo | não é alvo |

Tempo = 1 s de bloqueio + (golpes - 1) x recarga (piso do ciclo). Palha de referência: parede 5,8 s (Deino) e 5,5 s (Trike). Madeira segura ~3,5x mais: **a madeira ganha tempo (17 a 20 s), não é muro**; só a pedra para o Deino. Cerca de madeira detém, não protege: 7 a 8 s.

**Reparo (P):** 1 tábua = +10% da vida máxima, recarga de 2,0 s por jogador (faixa 1,5 a 3 s). Parede: +30 por tábua, 15 de vida por s: empata com o Deino (15/s), perde para o Trike (16,7/s); com 2 jogadores vence. Reparar de zero custa 10 tábuas, mais que 2 paredes novas (8): só compensa para dano parcial (mesma lógica da palha). A palha segue 1 palha = 15%, recarga de 1,0 s.

**Devolução ao destruir** (40% dos ingredientes, arredondado, como pickups): fundação 2 tábuas; parede 2; porta 2 tábuas + 1 fibra; teto 1; cerca 1; portão 3 tábuas + 2 fibra; coluna 1; escada 2 tábuas + 1 fibra; escadaria 5 + 2 fibra; cama 2 + 2 fibra + 4 palha.

## 4. Quanto tempo para juntar uma base pequena

Taxas lidas: Stego nível 1 = 12 madeira em 48 s = **7,5 tábuas/min**; serraria = 15 tábuas/min (4 s cada); machado na mão = 144 s por árvore (12 madeira). Deslocamento x1,3 (estimativa da spec da palha).

**Base 2 x 2 células (4 x 4 m), igual ao abrigo de palha:** 4 fundações, 7 paredes, 1 porta, 4 tetos.
| Item | Conta | Tábuas |
|---|---|---|
| Fundações | 4 x 6 | 24 |
| Paredes | 7 x 4 | 28 |
| Porta | 1 x 4 (+3 fibra) | 4 |
| Tetos | 4 x 3 | 12 |
| Total | 136 madeira = 11,3 árvores | **68 tábuas, 3 fibra, 40,8 kg** |

- 1 Stego nível 1: 11,3 x 48 s = 9,1 min de golpes; com deslocamento **~12 min**. 2 Stegos: ~6 min. A serraria faz as 68 em 4,5 min, em paralelo: só vira gargalo com 3 ou mais Stegos.
- Só com machado: 11,3 x 144 s = 27 min. O Stego rende 3x, como no alvo da `coleta-no-golpe`.
- Palha: 10 a 12 min. A madeira custa o mesmo tempo, mas com 3,75x a vida: o primeiro marco não fica mais caro.
- **Peso:** 40,8 kg passa dos 30 kg. Com picareta e machado (4 kg), cabem 26 kg: 43 tábuas por viagem, então 2 viagens. Com a carga do dino (80 kg na spec de coleta) vai numa viagem. Criar peças não muda o peso (soma). Isto é custo real e saudável: o dino carrega o que o jogador não aguenta.
- Abrigo mínimo de 1 célula (1 fundação, 3 paredes, 1 porta, 1 teto): 6 + 12 + 4 + 3 = 25 tábuas = 4,2 árvores = ~4,3 min com deslocamento, 15 kg, 1 viagem.
- Curral 3 x 3 células (6 x 6 m): 12 bordas = 10 cercas + 1 portão = 20 + 8 = 28 tábuas, 14 fibra, 16,8 kg, ~4,9 min.
- Andar de cima sobre a base 2 x 2 (4 tetos + 8 paredes): 12 + 32 = 44 tábuas = ~7,6 min; escadaria +12 tábuas = ~2,1 min.

## 5. Melhorar palha para madeira no lugar (sem demolir) (P)

- O kit de madeira do **mesmo tipo** (fundação, parede, porta, teto) mirado numa peça de palha da mesma célula ou borda entra em modo "substituir": a prévia fica âmbar e o texto diz "Substituir por madeira". Um clique troca a peça no host.
- A peça nova **herda** posição, giro, cota e profundidade da fundação (a roda não age), `built_by` e o estado da porta (aberta ou fechada). A saída da palha segue a regra do desmonte: vida cheia devolve o kit inteiro; ferida devolve 40% dos ingredientes. Não há desconto no preço da madeira.
- Nada sobre a peça quebra: o apoio não muda (fundação continua fundação), então bancada, cama, parede e teto seguem no lugar, sem chamar `World.break_items_on`.
- Só sobe de tier. Madeira por cima de madeira, e madeira por palha, são recusados ("Já é de madeira" e "Não dá para piorar a peça"). Cerca, portão, coluna e escadas não têm versão de palha.
- Construção mista é permitida: o apoio e as regras de encaixe não olham o material.
- Fogueira e panela continuam proibidas sobre fundação (palha e madeira): "Fogo não pode ficar sobre a fundação". A forja, quando vier, pede piso de pedra.

## 6. Cerca, portão e curral pelas medidas dos dinos

Vão do portão = largura do maior dino + 0,2 m de folga, com margem para o tamanho variado (conferir o fator máximo de escala no sorteio):

| Dino | Largura | Passa na porta de 1,2 m | Passa no portão de 3,6 m |
|---|---|---|---|
| Comp, Nychus | 0,28, 0,90 | sim | sim |
| Parasauro | 1,44 | não | sim |
| Stego | 2,00 | não | sim |
| Trike | 2,20 | não | sim (folga 1,4 m: 1 por vez) |
| Rex (futuro) | sem dado | não | se passar de ~3,4 m de largura, criar o portão grande (3 bordas, vão 5,6 m) com o dado do Rex |

- **Portão** ocupa **2 bordas colineares** (4 m); vão livre 3,6 x 4,2 m. Alturas medidas no jogo (2026-12-21, do chão ao ponto mais alto): Parasauro 3,7 m, Stego 3,2 m, Trike 3,1 m, Nychus 1,6 m; 4,2 m deixa folga para o Parasauro. O Rex pedirá portão maior, depois. A altura é `const` nomeada. Abre e fecha com [E] como a porta; `open` replicado e salvo; fechar com corpo no vão é recusado. Ao pedir a peça, a borda mirada é a âncora e o giro (4 passos) escolhe para que lado cresce a segunda borda; as duas bordas precisam estar livres.
- **Cerca** ocupa 1 borda, 1,6 m de altura: barra o dino (não pula) e o jogador (pulo 1,1 m). Passa projétil? Não: colisão cheia (simples, igual à parede).
- **Cerca e portão não exigem fundação**: ficam no terreno. Terreno: raios nas pontas e no meio da borda; recusa se o desnível ao longo da borda passar de 0,5 m ("Terreno muito inclinado"); o corpo desce 0,3 m abaixo do ponto mais baixo (sem fresta). Sobre fundação ou teto, apoia no topo (serve de guarda-corpo, seção 8). Não impedem o renascer de recurso (só fundação impede).
- **Curral:** quanto cabe. O Trike ocupa 5,0 x 2,2 m de cápsula e precisa girar: 3 x 3 células (36 m²) para 1 a 2 grandes; 5 x 5 células (100 m²) para uns 6 a 8. Custo do 5 x 5: 18 cercas + 1 portão = 44 tábuas, ~7,6 min. Dentro cabe o comedouro existente (função do curral: dino com a ordem de ficar, comida e selvagem de fora).
- Aviso "Seu dino está lá dentro" (spec da palha) vale só para **porta** de sala; **portão não avisa** (prender o dino é o ponto). Dino domado sem comida dentro de curral fechado perde vida, como em qualquer lugar: o curral precisa de comedouro.
- Dezenas de dinos seguindo: o portão aberto deixa 1 grande por vez. Sem pathfinding (spec da palha), dino que segue pode empilhar na entrada: **só jogando** (critério 17).

## 7. Coluna, escada, escadaria e segundo andar (regra simples, sem física)

Não há cálculo estrutural. Há **3 regras de grade**:

1. **Sem limite de andares (autor, 2026-12-21).** Altura de andar = 2,6 m (parede 2,4 + teto 0,2). Nível 0 = térreo, 1, 2... sem teto de altura. Quem segura a torre é a regra 3 (apoio): sem parede, porta ou coluna embaixo, o teto não instala. `level` no save é um inteiro >= 0 com um limite só de sanidade (P: 64) contra dado forjado.
2. **Andar de cima = o teto do térreo é o piso dele (P).** O teto de madeira passa a ser caminhável. No nível 1 valem as mesmas peças (parede, porta, cerca, teto) e as mesmas regras de encaixe, onde "piso" passa a ser "teto do nível 0 na célula". Não há peça nova de piso de andar. Leitura nossa (P, confirmar jogando): bancada, cama, fogueira e panela valem em qualquer andar, sobre o teto que serve de piso, e quebram com ele (regra da fundação). Pisos suspensos servem a dinos (autor): plataformas altas, rampas e mirantes.
3. **Apoio do teto por distância (P).** O teto, de qualquer material, só instala se a célula está a no máximo **1 célula de um apoio**. Apoio direto: a célula tem parede ou porta numa das 4 bordas, ou coluna num dos 4 cantos. A célula vizinha de uma célula com parede ou porta também serve (1 passo); **a coluna só sustenta as 4 células que toca** (não propaga). Contas: sala de 4 x 4 células só com paredes no perímetro fecha (as 4 centrais ficam a 1 passo); 5 x 5 pede uma coluna no meio (o centro ficaria a 2 passos). Uma coluna sozinha cobre um pavilhão de 2 x 2 células. Isto corta o teto flutuante gigante que a regra da palha ("1 teto vizinho já apoiado") permite, sem simular nada. **Vale só para peças novas e para o desmonte: nada já instalado é revalidado** (save antigo intacto).

- **Coluna:** no canto da grade (coordenadas pares); exige fundação em pelo menos 1 das 4 células do canto (cota do piso mais alto; se os pisos tocados diferem de cota, recusa "Os pisos precisam estar no mesmo nível"). É alvo de golpe (bloqueia o passo).
- **Escada e escadaria:** um só tipo de peça "rampa em degraus", com 1 ou 2 células de percurso. O pé fica no chão (ou sobre fundação ou teto); o topo encosta numa fundação ou teto cuja cota esteja de 0,6 a 1,8 m (escada) ou de 1,8 a 2,8 m (escadaria) acima do pé. A inclinação sai da conta altura / percurso: 17 a 42 graus na escada, 24 a 35 na escadaria (a de 1 andar, 2,6 m em 4 m = 33 graus; sobe andando, como a rampa da porta). A colisão é uma rampa lisa com degraus só na malha (como a rampa da porta que já existe).
- **Dino sobe escada (autor, 2026-12-21):** é essencial para os dinos chegarem a lugares altos e a pisos suspensos. A colisão da escada é normal (sem camada só do jogador), e o dino sobe até ~46 graus (`PROFILE_MAX_RISE`), então 33 graus servem. Consequências a medir no bloco 7: (a) largura: Trike, Stego e Parasauro precisam de escada larga o bastante para o corpo (P: escadaria de 2 células de largura para os grandes; a de 1 célula serve jogador e dino pequeno); (b) altura: com andar de 2,6 m, dino grande (Trike 3,1 m, Stego 3,2 m, Parasauro 3,7 m) não cabe sob um teto; ele usa plataformas abertas, sem teto acima, ou paredes mais altas (pergunta futura ao autor); (c) não há peso: o teto aguenta qualquer dino.
- Queda: sem dano de queda no código, pular do andar de cima é grátis. Aceito; a cerca no nível 1 serve de guarda-corpo (função).
- Desmonte e destruição: não se desmonta um teto de nível 0 que tem peça de nível 1 em cima, nem parede ou coluna que deixaria um teto a mais de 1 passo ("Retire o teto antes"). Destruição por dino **não faz cascata** (decisão do autor): o andar de cima fica flutuando. Dívida conhecida; mais visível aqui que na palha.
- Cutaway: o teto some (corte) quando o jogador está **abaixo** dele, não quando pisa em cima. `RoofCutaway` precisa distinguir.

## 8. Cama de madeira (P)

- Função: **ponto de renascer** como o saco, e é a versão fixa dele. Diferenças, para não ser enfeite: só sobre fundação (quebra com ela, como o autor decidiu); **2 vagas** (casal ou dupla no co-op; o saco tem 1); custo 6 tábuas, 6 fibra, 10 palha contra 6 fibra e 10 palha do saco.
- Regra de renascer (para a tela de morte): o jogador escolhe "cama ou saco ou aleatório"; cada jogador tem **um ponto vinculado** (já é regra do `SleepingBag`: escolher outro solta o anterior). Cama e saco compartilham o grupo de vínculo. Sem ponto vinculado (ou destruído), renasce em local aleatório da área; é o fallback que já existe.
- Pertences na sacola do chão (decisão do autor, ainda sem spec) são independentes da cama: o jogador renasce na cama e a sacola fica onde morreu.
- Dados: reaproveita `SleepingBag` com `slots` (1 ou 2) e `bound_names` no lugar de `bound_name`; o save antigo (`{"owner": nome}`) lê como 1 nome (compatível).

## 9. Armas, selas e o que acontece com o que já existe

| Item | Hoje | Passa a ser | Conta |
|---|---|---|---|
| Sela de Trike | 10 madeira, 8 fibra, 8 palha, 4 pedra | 5 tábuas, 8 fibra, 8 palha, 4 pedra | mesmo custo bruto (10 madeira); +20 s de serra |
| Sela de Stego | 12 madeira, 10 fibra, 10 palha, 5 pedra | 6 tábuas, 10 fibra, 10 palha, 5 pedra | idem (12 madeira) |
| Sela de Parasauro | 4 madeira, 10 fibra, 6 palha | **não muda** | selas leves ficam sem serraria |
| Escudo de madeira | 8 madeira, 4 fibra | 4 tábuas, 4 fibra | idem (8 madeira); peso do item 3,0 kg igual |
| Arco, flecha, machado, picareta | madeira bruta | **não mudam** | são o primeiro tier, antes da bancada e da serraria; mover para tábua prenderia o 1o passo atrás da serraria |

- Tábua entra onde há "armação": sela grande e escudo. Nenhuma arma nova nesta spec; a armadilha de doma dos grandes (flecha e dardo tranquilizante no Rex) é o próximo cliente natural da tábua e do portão.
- Custo bruto neutro: nenhum balanceamento de sela muda. A mudança é de **ordem**: sela de Trike e Stego passam a exigir bancada, depois serraria (kit: 12 madeira, 6 pedra, 4 fibra, +~3 min)..
- **Itens e receitas atuais:** `plank` e todos os itens existentes continuam válidos; receita antiga de sela de Trike, Stego e do escudo é substituída (o item no inventário e o dino já selado não mudam). Receitas e kits de palha seguem como estão. `saddle_triceratops` e `shield_wood` continuam os mesmos ids; só o `.tres` da receita muda.

## 10. Co-op, save antigo e desmonte (devolução)

- **Co-op:** tudo no host; o cliente pede por RPC e recebe o motivo da recusa. Todos instalam, abrem, reparam e desmontam em qualquer peça (decisão do autor). `built_by` guardado. O pedido de portão leva âncora e giro; o host recalcula as duas bordas e confere. O pedido de escada leva só âncora e giro; o host calcula a altura do topo e **recusa** se fora da faixa, nunca confia no valor do cliente. O `level` (0 ou 1) é recalculado pelo host a partir do apoio.
- **Save antigo:** peças de palha, chaves `{health, built_by, open}` e kits no inventário carregam sem mudança. Peças novas só acrescentam `level` (ausente = 0) e, no portão, as duas bordas vêm da âncora e do giro. Dino que já estava selado continua selado. Serraria já migrada no bloco 5. `max_structure_pieces`: 600 pode ser curto (base 68 + curral 45 = ~115 por jogador ativo); subir o padrão para 1500 (P) e **medir**, mantendo a opção do servidor.
- **Desmonte [X] (segurar 1 s):** peça com vida cheia volta como kit (100%); ferida devolve 40% dos ingredientes (senão desmontar e reinstalar seria reparo grátis). Recusado se o inventário não comporta, se a peça sustenta outra (fundação com parede, porta, coluna ou escada; parede, porta ou coluna com teto dependente pela regra de apoio; teto de nível 0 com peça em cima). Fundação: o que está sobre ela (bancada, cama) quebra com aviso, sem devolver o kit, e o conteúdo cai como pickup (`World.break_items_on`, já decidido).
- **Substituição** (seção 5) segue a mesma tabela de devolução.

## 11. O que esta spec pede da etapa B da palha e riscos no código atual

Pedido à etapa B (que ainda não existe): `Structure.take_damage` lendo `tier` com a tabela "quem fere qual tier" em dado (0 e 1: qualquer dino selvagem; 2: só Rex e mamute, por flag na espécie; 3: ninguém); bloqueio de 1 s no `dino.gd` e golpe contra **qualquer barreira** (`is_barrier()` hoje só conhece parede e porta; cerca, portão e coluna precisam entrar); reparo por material (item e %, recusa em 100%); recarga de reparo por material; destruição com 40% de devolução; vida por peça e tier em tabela de dados, não só no `@export` da cena.

Riscos lidos no código:
1. `StructureRules.KINDS` e `Index` só sabem piso, teto (por célula) e parede e porta (por borda). Portão (2 bordas), coluna (canto), escadas (2 células) e `level` pedem estruturas novas no índice; é o maior bloco de código.
2. A camada "roof" (64) tem máscara 0 e o jogador não a enxerga: andar de cima exige o jogador andar em cima do teto. Mexe em `player.gd`, `RoofCutaway` e `_is_clear` do dino.
3. `Dino._can_walk_over` deixa dino subir ~46 graus: é o que permite ao dino usar a escada (decisão do autor). Medir largura e altura dos grandes.
4. `Builder` mira no terreno; cerca e portão sem fundação reusam a lógica de `rise` e `BURY`, mas em borda.
5. `is_foundation()` é `kind == floor`: a cama e a bancada passam a exigir `level == 0`.
6. `SleepingBag` guarda 1 nome; a cama de 2 vagas muda o save (compatível, seção 8).
7. Escala do autor (2026-12-21): bases gigantescas com centenas de dinos, como no ARK. O teto de 600 peças (`StructureRules.max_pieces`) não serve: medir o host com milhares de peças e centenas de dinos e subir o padrão até o hardware ser o limite; custo do `MultiplayerSpawner` por peça entra na medição.
8. `Bush.clear_around` é chamado ao instalar (arbusto some); cerca e portão não podem apagar arbusto nem impedir o renascer (só fundação).
9. Altura do modelo dos dinos: não está no dado; define o portão e o piso do teto de 2,4 m.

## 12. Critérios de teste

1. Criar 12 tábuas com receita na bancada: 2 fundações de madeira (3,6 kg cada); sem tábua, receita cinza; fora da bancada, não aparece.
2. Base 2 x 2 completa: 68 tábuas, 3 fibra; 2 viagens de 26 kg ou 1 com a carga do dino.
3. Substituir palha por madeira: fundação com bancada em cima continua com a bancada; porta aberta continua aberta; `built_by` mantido; parede ferida devolve 40%, inteira devolve o kit.
4. Madeira por madeira e madeira por palha: recusado com o texto certo, sem gastar kit.
5. Fogueira sobre fundação de madeira: recusada.
6. Deino selvagem contra parede de madeira: 25 golpes, ~20 s; contra a de palha, 7 golpes, ~6 s. Trike provocado: 12 golpes, ~17,5 s. Domado e projétil nunca ferem. (Depende da etapa B.)
7. Reparo na madeira: +10% por tábua, recarga 2 s; 1 jogador empata com o Deino, 2 vencem.
8. Cerca no terreno com 0,4 m de desnível ao longo da borda: instala; com 0,7 m: recusa; cerca não impede arbusto de renascer.
9. Portão: Trike (2,2 m), Stego e Parasauro passam pelo vão aberto de 3,6 m; fechado, nenhum passa; fechar com jogador ou dino no vão: recusado. Porta de 1,2 m: Trike e Parasauro não passam, Nychus passa.
10. Portão com a segunda borda ocupada: recusado ("Já tem uma peça aí"), kit mantido; giro de 90 graus troca o lado onde cresce a segunda borda.
11. Curral 3 x 3 com 2 Tricerátops dentro e portão fechado: ficam; selvagem de fora bate na cerca e a derruba em ~7 s (Trike) ou ~8 s (Deino).
12. 20 dinos seguindo atravessam o portão aberto sem travar mais de 10 s (medir; ver seção 6).
13. Teto a 2 passos de qualquer apoio: recusa "Falta apoio"; a 1 passo: instala; coluna a 1 canto: as 4 células tocadas aceitam teto, a quinta não.
14. Teto antigo de palha instalado a 3 passos de um apoio continua no lugar ao carregar o save.
15. Nível 1: parede sobre teto do nível 0 instala; nível 2: recusa. Bancada e cama no nível 1: recusa.
16. Escadaria de 4 m com topo a 2,6 m: jogador sobe andando; Trike livre e montado sobem uma escadaria larga até uma plataforma aberta; altura fora da faixa (0,5 m na escada, 3,2 m na escadaria): recusa.
17. Desmontar fundação com parede em cima, parede com teto dependente ou teto com peça em cima: recusa, sem gastar nada.
18. Cama sobre fundação: 2 jogadores vinculam; o terceiro recebe "Cama cheia"; vincular a cama solta o saco antigo do mesmo jogador; desmontar a fundação quebra a cama e o jogador renasce no fallback.
19. Save antigo (palha, serraria, dino selado, jogador vinculado a saco) carrega igual; tetos e portas não mudam.
20. Co-op (host + cliente): cliente instala portão e escadaria, host valida; pedido forjado (altura de rampa ou `level` absurdo, NaN) recusado sem gastar kit; entrar no meio da partida vê tudo igual.
21. Selas de Trike e Stego: pedem tábua e bancada; sela do Parasauro e o arco seguem iguais; sela já criada e dino selado intactos.
22. Escudo de 4 tábuas mantém 50% de bloqueio e peso de 3,0 kg.
23. Host com 5.000 peças e 200 dinos (100 seguindo, 100 parados na base): medir FPS, física, rede e tempo de save e de entrada de um cliente; nenhum teto baixo de peças.

## 13. Blocos de implementação (cada um jogável)

| # | Entrega | Jogável sozinho |
|---|---|---|
| 1 | Fundação, parede, porta e teto de madeira (cenas, kits, receitas na bancada, `tier` 1, vida em dado); sem dano | abrigo de madeira com tábua |
| 2 | Substituir palha por madeira no lugar | melhorar o abrigo sem demolir |
| 3 | Cama de madeira + `SleepingBag` de N vagas | renascer na cama (dá sentido à tela de morte) |
| 4 | Selas de Trike e Stego e escudo com tábua | cadeia serraria, sela |
| 5 | Cerca e portão (2 bordas, no terreno; alturas dos dinos já medidas) | curral |
| 6 | Coluna + regra de apoio por distância + checagem no desmonte | salões grandes sem teto flutuante |
| 7 | Escada, escadaria (também para dinos), andares sem limite (teto caminhável, `level`, cutaway) | pisos suspensos e torres |
| 8 | Dano e reparo de madeira (depende da etapa B da palha) | invasão de bicho contra madeira |

Ordem: 1 a 4 não dependem da etapa B; 5 e 6 pedem o `Index` ampliado; 7 é o mais arriscado (física do jogador e do teto) e fica por último antes do dano.

## 14. Calculado x precisa jogar

**Calculado:** custos, pesos, tempos de coleta (7,5 tábuas/min por Stego, serraria 15/min), vida e tempos de quebra, tamanhos de portão, inclinação das escadas, regra de apoio por distância, devolução de 40%.
**Precisa jogar:** (a) se ~12 min com 1 Stego e 2 viagens de peso cansam ou dão decisão; (b) se 17 a 20 s de madeira contra Deino é "ganhar tempo" ou parece fraco; (c) se o portão de 4,2 m não parece alto demais ao lado da parede; (d) se 20 dinos engarrafam no portão sem pathfinding; (e) se fibra (17 por base e curral) trava o jogador; (f) conforto de mirar fundação, borda, canto e 2 bordas com o mesmo giro; (g) se o teto caminhável e o cutaway ficam legíveis; (h) 600 a 1.000 peças no host.

## 15. Respostas do autor (2026-12-21)

1. **Dinos sobem escadas.** É essencial para acessarem locais altos e pisos suspensos (seção 7).
2. **Sim:** selas de Trike e Stego usam tábua e exigem a serraria; a do Parasauro segue sem tábua.
3. **Sem limite de altura.** O que impede torre absurda é só a regra de apoio (seção 7, regra 3).

## 16. Estado dos blocos 5 e 6 (implementado, 2026-12-21)

Feito: cerca, portão e coluna (cenas `wood_fence`, `wood_gate`, `wood_column`; receitas na bancada com os custos da seção 2: cerca 4 tábuas + 2 fibra rende 2, portão 8 + 4, coluna 3 tábuas + 1 pedra); regra de apoio do teto por distância (`SUPPORT_REACH` = 1); desmonte recusado quando deixaria teto, coluna, cerca ou portão sem apoio. Onde difere ou acrescenta ao texto acima:
- O portão fechado tem folhas de 2,4 m (como a parede); acima delas, entre os esteios de 4,4 m, só a verga a 4,2 m. Aberto, as folhas ficam sem colisão (como a porta) e giram 95 graus.
- Portão metade sobre fundação e metade no terreno é recusado ("O portão não pode ficar metade sobre a fundação"); sobre fundação as bordas precisam ter a mesma cota.
- Portão e cerca não avisam "Seu dino está lá dentro" (como a spec manda) e qualquer jogador abre e fecha, como a porta hoje (não há dono nem aliado na porta).
- O teto deixa de ser apoiado por outro teto vizinho (regra antiga da palha): só parede, porta ou coluna. Nada instalado é revalidado.
- Fica para jogar: critério 12 (20 dinos seguindo pelo portão sem travar). Sem pathfinding, um dino que chega ao portão desalinhado (mais de ~1 m do centro) pode ficar preso no canto da cerca (medido: Stego a 2,1 m do centro do vão, parado para sempre): o raio de visão do dino não considera a largura do corpo.

## 17. Dois tamanhos de portão (autor, 2026-12-22)

"Precisamos de 2 tamanhos de portões: medianos, que passam dinossauros médios como Stegos e Trikes, e gigantes, que passam qualquer tamanho de dino, como Brontos e Rex."

| Portão | Bordas | Vão (largura × altura) | Passa | Base da medida |
|---|---|---|---|---|
| **Médio** (o atual) | 2 (4 m) | 3,6 × 4,2 m | Trike 3,1, Stego 3,2, Parasauro 3,7, Carno, Nychus, Comp | alturas medidas na seção 1 |
| **Gigante** | 3 (6 m) | 5,6 × 7,0 m | qualquer dino, inclusive Bronto (corpo físico em pé: pegada 2,4 m de raio = 4,8 m, altura 5 m) e Rex (dorso 3,9 m, cabeça ~5 m), com cavaleiro | `para-rex-bronto.md`, tabela de tamanhos e 7.2 |

Proposta minha (a confirmar jogando): portão gigante custa 20 tábuas + 8 fibra + 4 pedra, vida 400, uma receita na bancada; o pescoço do Bronto é só visual e pode passar acima da verga. Paredes atuais são mais baixas que 7 m: o portão gigante fica com a verga acima delas (como portões de fortaleza); a parede alta fica para depois, se o autor quiser.

### 17.1 Estado (implementado, 2026-12-22)

Portão gigante feito como `gate_giant` (cena `wood_gate_giant`, kit `kit_wood_gate_giant`): vão 5,6 x 7,0 m, folhas de 4,0 m, verga a 7,0 m, esteios a 2,9 m do centro, 20 tábuas + 8 fibra + 4 pedra, vida 400. Mesmas regras do médio (terreno ou fundação, misto recusado, o giro escolhe o lado, [E], não fecha com corpo no vão, `open` na rede e no save, desmonte devolve 40%). Medido em teste: cápsula do Bronto (r 2,4, h 5) passa aberto com folga de 0,4 m por lado, não passa fechado nem pelo portão médio; Rex (cápsula deitada e caixa de 6,4 m de altura) passa aberto. Rex e Bronto ainda não existem como cena: valeu a cápsula do mesmo tamanho. Fica para jogar: dino real de 22 m de pescoço e o desalinhamento (a folga é de só 0,4 m por lado e não há pathfinding).

## 18. Estado do bloco 7 (implementado, 2026-12-22)

Feito: escada, escadaria, andares, teto de madeira caminhável, corte por andar, móveis sobre o teto, desmonte recusado quando deixaria algo sem apoio. Onde difere do texto acima:
- **Escada** (1 de largura, 5 tábuas + 2 fibra): sobe 0,6 a 1,8 m em 1 célula e 1,8 a 2,8 m em 2 células (o host escolhe). **Escadaria** (12 + 4): 2 de largura x 2 de percurso (4 x 4 m), 1,8 a 2,8 m.
- Do terreno direto ao andar de cima só com fundação baixa (0,2 m: sobe 2,7 m). Com fundação mais alta, a escada começa em cima da fundação.
- Fogueira vale sobre o teto que serve de piso e segue recusada na fundação (como era). Confirmar com o autor.
- Portão continua só no térreo. Cerca no andar de cima serve de guarda-corpo.
- Teto de madeira já instalado passa a ter colisão (antes não tinha): pular dentro de casa bate a cabeça.
- Dino pequeno (Comp) não sobe o degrau de 0,2 m de uma fundação (já era assim): a escada dele precisa ter o pé no terreno ou ele já estar na fundação.
- Pergunta ao autor: dino grande (Trike 3,1 m, Stego 3,2 m, Parasauro 3,7 m) e teto de 2,6 m. A cápsula física cabe, o modelo atravessa o teto.

## 19. Paredes empilhadas e altura dos dinos (autor, 2026-12-22)

Pedido do autor: "as paredes podem ser empilhadas para criar salas grandes e gigantescas para comportar grandes dinos". Não há peça nova: sem custo, receita ou save novos.

### Empilhar
- **Parede sobre parede** (ou sobre porta) e **coluna sobre coluna**, sem teto no meio, sem limite de andares. Do chão: mire na mesma borda (ou canto) e coloque de novo; a peça sobe um andar (2,6 m).
- Do chão só empilha quando a pilha abaixo está completa e é de material igual ou melhor (madeira sobre palha melhora a de baixo) e não há teto encostado naquele andar. Com teto ou piso no meio, é a regra de antes (suba um andar para construir).
- Parede e coluna de andar de cima descem 0,2 m (espessura do teto), então não sobra fresta.

### Teto de salão
- O teto vai no topo da pilha, posto do chão. Vão livre sobre o piso: 1 andar 2,3 m; 2 andares 4,9 m; 3 andares 7,5 m.
- Célula de salão: sem teto embaixo, nenhuma parede própria mais baixa (senão é casa comum) e parede ou coluna empilhada por perto.
- Vale o alcance de sempre (1 célula). Salões com mais de 4 células de largura pedem colunas empilhadas no meio.
- **Portão** sobre fundação sustenta o teto das células vizinhas nos andares acima do vão (médio: a partir do andar 1; gigante: a partir do andar 2), se o salão tem paredes empilhadas a até 3 células.
- Teto do meio (mezanino) precisa ser posto antes de empilhar o andar de cima.

### Entradas
- Trike, Stego e Parasauro (também montado): portão médio (4,2 m) num salão de 2 andares ou mais.
- Bronto e Rex: portão gigante (7,0 m) num salão de 3 andares.
- O que sobra acima do portão se fecha empilhando parede sobre as bordas dele (ver "Parede sobre o portão").
- A porta comum continua com 2 m.

### Parede sobre o portão
- Parede (madeira ou palha) sobre cada borda do portão, do chão: mire na borda e coloque. Ela vai para o primeiro andar que passa da verga (médio: andar 1; gigante: andar 2) e dali sobe como qualquer pilha. Portão no terreno não serve de apoio: só com piso de andar ao lado.
- A primeira parede sobre o portão é cortada: desce só até a face de cima da verga (vão + 0,2 m). Médio: 4,4 a 5,0 m; gigante: 7,2 a 7,6 m. Não há peça, custo nem save novos.
- O corte se ajusta sozinho quando o portão é posto ou tirado sob uma parede que já estava de pé (casa com teto).
- Porta, cerca e portão nunca podem tapar o vão; o portão é recusado sob parede que ficaria dentro dele.
- O portão com parede em cima (sem piso segurando) não sai: "Retire a parede ou coluna de cima antes".
- A prévia mostra a peça no andar de destino, já cortada, com o rótulo "Nº andar".
- Dino barrado pelo teto fica na animação de parado.
- Não coberto: coluna num canto do meio do portão, pelo teto de uma casa ao lado, ainda desce no vão.

### Altura dos dinos
- `DinoSpecies.body_height` (adulto): Comp 0,5; Nychus 1,6; Trike 3,1; Stego 3,2; Carno 3,3 (estimada); Parasauro 3,7. Filhote encolhe junto. Montado, conta a cabeça do cavaleiro (assento + 1,85 m).
- Dino (seguindo, vagando ou montado) para na borda de um teto mais baixo que ele. Quem já está embaixo pode sair. Escada não é barrada. O jogador não é afetado.

### Desmonte
- Parede ou coluna com outra em cima (sem piso naquele andar) não sai: "Retire a parede ou coluna de cima antes".
- Portão que é o único apoio de um teto alto não sai.
- Na peça empilhada no alto, a distância do desmonte conta só no plano (mire nela do chão).
