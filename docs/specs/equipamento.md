# Spec: Equipamento do personagem (SHIRO, 2026-12-21)

Pedido do autor: "um slot para camisa, calça, botas, arma/mão direita e/ou secundário/mão esquerda como escudo". Estado: proposta, ainda não implementada. Números calculados sobre os valores reais do código (jogador: Vida 100, Vigor 100 com regeneração 20/s e corrida 15/s, carga 30 kg; golpe do dino = `species.strength`: Compsognathus 3, Deinonychus 12 com recarga 0,8 s, Triceratops 25 com recarga padrão 1,5 s).

## Conflitos com as regras do projeto
Nenhum. A proteção não é atributo que sobe de nível, não mexe em fôlego nem velocidade (por isso o escudo não reduz velocidade; ver decisão 1), não é arma de fogo nem tecnologia. Dois cuidados: (a) é um terceiro efeito "proteção", separado da sela, e tem teto próprio (`EquipmentRules`, não é `@export` por item); (b) `regras-para-depois.md` já prevê "equipamentos fortes" para o chefe, então a armadura cabe no GDD.

## 1. Modelo de dados (fonte da verdade)
- Slots: `CHEST` (camisa), `LEGS` (calça), `FEET` (botas), `RIGHT_HAND`, `OFF_HAND`.
- **Mão direita não ganha cópia.** O dono continua sendo `Hotbar.equipped_id` (já replicado pelo `StateSync`, já usado por `MeleeAttack`, `BowShooter` e pelo boneco). O painel e a barra 1 a 9 chamam o mesmo caminho (`Hotbar.use_slot`/equipar). Nada muda para a barra.
- Novo nó `Equipment` (filho do jogador, ao lado de `Hotbar`): guarda `chest`, `legs`, `feet`, `off_hand` (ids). Só ele grava esses quatro; `get_in_slot(slot)` devolve também a mão direita lendo o `Hotbar`.
- **O item continua no `Inventory`** (mesmo modelo da barra: o slot guarda só o id). Consequências: conta na carga sem código novo; sem falha de "mochila cheia" ao tirar; sem duplicação nem perda se alguém desconecta. Soltar/gastar a última unidade de um item equipado desequipa (regra igual à da barra).
- `ItemData` ganha o grupo `Equipamento`: `equip_slot` (enum NONE/CHEST/LEGS/FEET/OFF_HAND; ferramenta é MÃO DIREITA implícita por `tool_kind`), `damage_reduction` (armadura), `block_reduction` (escudo), `two_handed` (bool), `worn_tint` (Color, cor da roupa). `Kind` ganha `ARMOR` no fim do enum (não quebra valores salvos).
- Constantes (não exportadas, como `SaddleData.MAX_REDUCTION`): `ARMOR_MAX_REDUCTION = 0.40`, `TOTAL_MAX_REDUCTION = 0.60`, `BLOCK_ARC_DOT = 0.5` (±60°).

## 2. Regras das mãos
1. Mão direita: só ferramenta/arma (`tool_kind`). Mão esquerda: só item com `equip_slot = OFF_HAND` (escudo) ou vazia.
2. Machado e picareta são de uma mão: escudo + machado vale.
3. Arco é `two_handed`: equipá-lo **suspende** o escudo (fica no slot, esmaecido, sem efeito, sem desequipar). Ao tirar o arco ou trocar por item de uma mão, o escudo volta a valer. Motivo: nenhuma falha por mochila cheia, uma regra só.
4. Equipar escudo com arco na mão: aceito, nasce suspenso, aviso "Arco usa as duas mãos".
5. Montado: armadura vale; escudo não bloqueia (as mãos seguram a montaria; coerente com "montado o arco não dispara"). Camisa, calça e botas não saem.

## 3. Como equipar e tirar
- **Clique** no item da mochila seleciona; o botão do detalhe vira "Equipar" (ou "Tirar" se já equipado), mesmo botão do "Instalar".
- **Duplo clique** no item equipável: equipa/tira (já existe o gancho `_on_slot_activated`).
- **Clique direito**: menu (`PopupMenu` existente) "Equipar / Tirar".
- **Slot do equipamento**: clique tira; clique direito idem; arrastar da mochila para o slot é opcional no 1º bloco (não existe arrasto hoje; ver "Fora").
- **Barra 1 a 9**: aceita qualquer item equipável; usar o slot alterna equipar/tirar (como a ferramenta hoje). Escudo e roupa na barra: sem ícone novo, só o ícone do item.
- **Controle**: Y no item (já faz Instalar no kit) equipa; A no slot de equipamento tira; navegação por foco entre mochila e faixa.
- Equipar item de slot ocupado troca (o antigo continua na mochila, sem aviso extra).
- Distinção visual na mochila: selo "E" no canto do item equipado (mesmo estilo do selo de martelo).
- Instantâneo, sem custo de Vigor nem animação nesta etapa.

## 4. Layout no painel atual (sem apertar as três colunas)
Hoje: painel mínimo 1100x590 num viewport base de 1152x648: mochila (grade de 6 colunas x 64 px = ~404 px), detalhe 240, criar 360. Não dá para criar quarta coluna. Proposta: **faixa de equipamento dentro da coluna da mochila**, entre `BagTitle` e `SlotGrid`.
```
Mochila
[Camisa][Calça][Botas]  |  [Mão D][Mão E]      <- 5 slots de 64 px = 5*64 + 4*4 + divisória 12 = ~348 px < 404
 (ícone-fantasma cinza quando vazio: camiseta, calça, bota, mão, escudo)
[ grade da mochila 6 colunas ]
[ barra de carga ]
```
- Altura: a faixa custa ~64 + 18 de rótulo = ~84 px. Mochila hoje: título ~30 + grade (25 itens = 5 linhas x 68 = 340) + carga 26 + cabeçalho ~50 = ~450, restam ~140 de 590. Cabe com folga; se a grade passar de 6 linhas, rolar (ScrollContainer) em vez de crescer o painel. **Precisa ver no editor** (pendência visual).
- Silhueta/boneco 3D: **não** neste bloco. Os ícones-fantasma resolvem "o que é cada slot" sem SubViewport. Boneco com `PlayerAvatar` num `SubViewport` pode vir depois, em cima da mesma faixa.
- Abaixo do título "Equipamento", uma linha com o total: "Proteção 18%" (soma da armadura) e "Escudo 50% (segurar)".
- Detalhe do item: linha de efeito `INV_EFFECT_ARMOR`/`INV_EFFECT_SHIELD`, mostrando também a mudança ("Proteção 18% -> 26%") ao selecionar peça não equipada.

## 5. Visual no boneco (Peasant sempre vestida)
- **Slot vazio = a roupa Peasant original.** Ela é a roupa inicial, sem proteção; não é item. Nenhum modelo novo.
- Camisa, calça e botas equipadas: `material_override` na malha (corpo+braços / pernas / pés) com cópia do material e `albedo_color = worn_tint` (multiplica a textura). Tirar remove o override. Cores: fibra = palha clara, palha trançada = amarelo mais escuro; couro e quitina, depois, ganham as suas.
- Escudo: `BoneAttachment3D` no osso `hand_l` com `world_mesh` (mesmo padrão do `HeldTool`; escudo de madeira = disco achatado com cabo). Suspenso (arco) fica escondido.
- Risco: a textura Peasant pode não escurecer bem com tint; **validar no editor**. Plano B: peça extra pequena (faixa/cinto/ombreira) como malha presa ao osso, sem tocar na malha base.

## 6. O que cada slot faz (números)
Redução de dano aplicada só a golpe com fonte (`source != null`), como a sela; fome e outros sem fonte passam inteiros.

| Peça | Redução | Por quê |
|---|---|---|
| Camisa de fibra | 8% | tronco, maior área |
| Calça de fibra | 6% | |
| Botas de palha | 4% | |
| **Conjunto de fibra/palha** | **18%** | |
| Escudo de madeira | 50% do golpe bloqueado, só de frente, segurando | ver seção 7 |

Fatores separados (como `saddle_multiplier`): `Health.armor_multiplier` = 1 - soma da armadura, limitada a `ARMOR_MAX_REDUCTION` (40%). Escudo entra no golpe a golpe. **Dano final = base x max(armadura x escudo, 1 - 0,60).** Ou seja, nunca menos que 40% do dano: teto total de 60% de redução, nem com couro (30%) + escudo (50%) = 0,70 x 0,50 = 0,35, cortado em 0,40. A armadura de metal/quitina futura tem espaço (40% de armadura); chega ao teto só com escudo.

Golpes que o jogador (Vida 100) aguenta, golpe cheio, adulto, sem esquiva (arredonda para cima):

| Dino (dano) | Sem nada | Conjunto 18% (x0,82) | Só escudo (x0,50) | Os dois (x0,41) | Futuro 40% + escudo (cap x0,40) |
|---|---|---|---|---|---|
| Compsognathus (3) | 34 | 41 | 67 | 82 | 84 |
| Deinonychus (12; 0,8 s) | 9 (7,2 s) | 11 (8,8 s) | 17 | 21 (16,8 s) | 21 |
| Triceratops (25; 1,5 s) | 4 (6 s) | 5 (7,5 s) | 8 | 10 (15 s) | 10 |

Contas: 100 / (dano x fator), arredondado para cima (ex.: Trike 100 / (25 x 0,41) = 9,76 -> 10). Tempo = golpes x recarga (um dino só, sempre acertando). Leitura: o conjunto de fibra dá +1 a +2 golpes (+22%), sente-se pouco isolado; o escudo dobra a sobrevivência, mas custa Vigor e tem alcance só de frente. Ninguém fica imortal: o Trike mata em 10 golpes (15 s) mesmo com tudo, e o teto de 60% impede que a camada futura vire muro. Não calculei golpe de dino jovem (`JUVENILE_DAMAGE_MULT`, não lido) nem acúmulo de vários dinos: precisa jogar.

## 7. Escudo
**Recomendação: segurar para bloquear** (nova ação `block`, botão direito do mouse; gatilho esquerdo no controle; **confirmar que o botão direito está livre no Input Map**: não li o mapa inteiro). Alternativa passiva descartada: sem escolha nem custo, vira bônus fixo (50% sempre = escolha dominante).
- Segurando: bloqueia golpe com fonte vinda do arco frontal de ±60° (`dot(frente, direção até a fonte) >= 0,5`). Golpe de fora do arco ou por trás: sem efeito do escudo.
- Custo: **1,5 Vigor por ponto de dano absorvido** (absorvido = golpe x fator da armadura x 0,5) + **2 Vigor/s segurando**; a regeneração de Vigor fica pausada enquanto segura. Não corre, não ataca nem dispara segurando. Sem penalidade de velocidade (velocidade é fixa, regra do projeto).
- Contas: golpe do Trike com conjunto de fibra: 25 x 0,82 x 0,5 = 10,25 absorvido -> 15,4 Vigor. Deinonychus: 12 x 0,82 x 0,5 = 4,9 -> 7,4. Com 100 de Vigor: ~6 blocos do Trike (~9 s) ou ~13 do Deino (~10 s) antes de a guarda quebrar. Compsognathus: 0,6 absorvido -> 1,8 por golpe, 55 blocos (o escudo é folga contra bicho pequeno, como deve ser).
- Guarda quebrada (Vigor insuficiente para o custo): aquele golpe passa só com armadura, Vigor vai a 0 e o bloqueio só volta quando o Vigor passar de 25% (`recovery_fraction` já existente). Sem atordoamento.
- Montado: não bloqueia. Flechas e dano sem fonte: sem bloqueio (flecha de outro jogador entra na regra futura de PvP).
- Rede: o dono manda `set_blocking(bool)`; o host confere (escudo equipado e não suspenso, não montado, Vigor, não morto), guarda `is_blocking` replicado (1 bool, `StateSync`) e é quem aplica o fator e gasta o Vigor. Os outros veem o escudo erguido (pose de guarda: no 1º bloco, só o escudo sobe à frente do corpo por posição do `BoneAttachment3D`; sem animação nova).

## 8. Itens iniciais (só materiais que existem)
Pesos de material pelo `docs/specs/sela.md`: madeira 0,5 kg, fibra 0,1, palha 0,1, pedra 1. Tempos de coleta: madeira 8 s, palha 2,1 s, fibra ~4 s (estimativa), pedra 7 s.

| Item (id) | Receita | Estação | Peso do item | Material (kg) | Coleta | Efeito |
|---|---|---|---|---|---|---|
| Camisa de fibra (`shirt_fiber`) | 8 fibra + 3 palha | mão | 0,8 | 1,1 | 8x4 + 3x2,1 = ~38 s | -8% |
| Calça de fibra (`pants_fiber`) | 6 fibra + 2 palha | mão | 0,6 | 0,8 | 24 + 4,2 = ~28 s | -6% |
| Botas de palha (`boots_thatch`) | 4 fibra + 4 palha | mão | 0,4 | 0,8 | 16 + 8,4 = ~25 s | -4% |
| Escudo de madeira (`shield_wood`) | 8 madeira + 4 fibra | bancada rústica | 3,0 | 4,4 | 64 + 16 = 80 s | bloqueia 50% (segurar) |

- Conjunto completo: 22 fibra, 9 palha, 8 madeira; coleta bruta ~171 s (2,9 min), 5 a 8 min com deslocamento (a sela de Trike custa 4 a 6 min). Parece certo: o primeiro tier vem antes da sela e não exige bancada, salvo o escudo, que dá uso a ela.
- Fibra é o gargalo (22 de fibra contra 8 da sela e 3 do arco): Therizinosaurus ainda não existe; pode doer. Ver "precisa jogar".
- Peso: conjunto + escudo = 4,8 kg, 16% dos 30 kg de carga. Custo real que o jogador sente, e equipado conta na carga (seção 10).
- Sem durabilidade (igual à sela). Sem item que mude fôlego ou velocidade.
- Tiers futuros (só tabela de dados): couro (camisa 14%, calça 10%, botas 6% = 30%, precisa `hide`/`tanned_hide`, bancada de carpinteiro); quitina/metal depois, até `ARMOR_MAX_REDUCTION`.
- Abas de criação: reutilizar a aba de equipamento existente (`_is_equipment`); confirmar no código.

## 9. Morte e renascimento
- Hoje morrer = vida cheia e volta ao ponto de respawn, sem perder inventário (`_on_player_died`). O equipamento segue: nada se perde, tudo permanece equipado.
- Ao morrer, `is_blocking` é limpo. Ao renascer, o escudo continua equipado.
- Quando existir perda de itens na morte (futuro), o equipado tem o mesmo destino da mochila: decidir junto, não agora.

## 10. Carga
- Equipado conta na carga (continua no `Inventory`), sem bônus nem redução. Recomendação: sim. Equipar não "esconde" peso; o escudo (3 kg) tem custo real.
- Armadura não aumenta Carga nem Vigor (atributos só sobem por nível, regra do projeto).

## 11. Save, rede e save antigo
- Save do jogador: nova chave `equipment`: `{ "chest": "", "legs": "", "feet": "", "off_hand": "" }`. A mão direita continua em `hotbar.equipped`.
- Carga: lê depois do inventário e da barra (como a barra). Save antigo sem a chave = tudo vazio. Id desconhecido, peça no slot errado, item que não está no inventário ou `two_handed`+escudo (resolve como suspenso, não descarta) = o slot é descartado sem erro.
- Rede: dono pede (`request_equip(slot, id)`/`request_unequip(slot)`), host confere (item no inventário, `equip_slot` bate, vivo) e grava; replica os 4 ids por mudança (não por quadro) no `StateSync`, como `equipped_id`. Cada cliente aplica tint e escudo no `PlayerAvatar` (como `set_held_item`). `armor_multiplier` e o bloqueio são recalculados só no host (cliente não decide dano).
- Servidor dedicado: sem diferença; o host é o servidor.
- Configurável por servidor (futuro, `ServerSettings`): `ARMOR_MAX_REDUCTION`, `TOTAL_MAX_REDUCTION`. Não no 1º bloco.

## 12. Textos (chaves PT)
- `INV_EQUIP_TITLE` "Equipamento"; slots: `INV_SLOT_CHEST` "Camisa", `INV_SLOT_LEGS` "Calça", `INV_SLOT_FEET` "Botas", `INV_SLOT_RIGHT` "Mão direita", `INV_SLOT_LEFT` "Mão esquerda".
- `INV_KIND_ARMOR` "Vestimenta"; `INV_EFFECT_ARMOR` "Reduz em {percent}% o dano que você sofre."; `INV_EFFECT_SHIELD` "Segure [botão] para bloquear {percent}% dos golpes de frente. Gasta Vigor."; `INV_EQUIP_TOTAL` "Proteção {percent}%".
- Botões: `INV_EQUIP` "Equipar", `INV_UNEQUIP` "Tirar"; menu igual.
- Itens/receitas: `ITEM_SHIRT_FIBER` "Camisa de fibra", `ITEM_PANTS_FIBER` "Calça de fibra", `ITEM_BOOTS_THATCH` "Botas de palha", `ITEM_SHIELD_WOOD` "Escudo de madeira" (mais `RECIPE_*`).
- Avisos `NOTICE_EQUIP_*`: ON "{item} equipado", OFF "{item} guardado", WRONG_SLOT "Isso não se veste aí", TWO_HANDED "Arco usa as duas mãos", NOT_FOUND "Você não tem esse item", GUARD_BROKEN "Guarda quebrada", NO_STAMINA_BLOCK "Sem Vigor para bloquear".

## 13. Casos de borda
1. Duas camisas de fibra na mochila, uma equipada: a grade mostra uma pilha com selo "E"; tirar a última desequipa.
2. Soltar/consumir o item equipado sem outro igual: desequipa, aviso.
3. Equipar arco com escudo: escudo suspenso; trocar para o machado: escudo volta.
4. Escudo segurado enquanto equipa arco: bloqueio é cortado na hora.
5. Jogador morre bloqueando: estado limpo.
6. Dois dinos batem ao mesmo tempo, um de frente e um de trás: só o de frente é bloqueado; Vigor gasto só do bloqueado.
7. Vigor chega a 0 correndo: não bloqueia até 25%.
8. Montado: nada de bloqueio; armadura continua.
9. Cliente tenta equipar item que não tem ou no slot errado: host recusa com aviso.
10. Cliente que entra depois vê as peças dos outros (ids replicados no estado inicial).
11. Save antigo sem `equipment`: abre vazio, sem aviso.
12. Mudança de dado (item removido do jogo): slot descartado na carga.
13. Dano de fome em jogador: sem redução (sem fonte).
14. Jogador com bônus futuro de "conforto" (clima): efeito separado, não soma na proteção.

## 14. Critérios de teste
1. Painel: faixa de 5 slots aparece sobre a grade, sem cortar as 3 colunas, em 1152x648.
2. Criar camisa/calça/botas sem estação; escudo só perto da bancada rústica.
3. Clique, duplo clique, menu direito e botão do detalhe equipam e tiram a camisa.
4. Camisa na barra: usar o slot alterna equipar/tirar.
5. Golpe de 25 sem equipamento = 25; com conjunto (18%) = 20,5.
6. Conjunto + escudo segurando de frente: 10,25; de costas: 20,5.
7. Futuro: armadura 40% + escudo: golpe de 25 -> mínimo 10 (cap 60%).
8. Vigor: bloco do Trike gasta 15,4; regeneração pausada segurando; guarda quebra em ~6 blocos; volta após 25%.
9. Arco equipado suspende o escudo (sem efeito) e o machado o devolve.
10. Montado: escudo não bloqueia, armadura reduz.
11. Equipado conta na carga: pesa 4,8 kg com tudo; carga reflete.
12. Remover o item do inventário desequipa o slot.
13. Salvar e carregar mantém 4 slots + mão direita; save antigo carrega vazio; id inválido é descartado.
14. Morrer e renascer mantém tudo equipado e limpa bloqueio.
15. Co-op: host vê camisa/escudo do cliente; cliente vê os do host; redução só no host.
16. Cliente não consegue equipar item que não tem (host recusa).
17. Tint da camisa legível no boneco; escudo na mão esquerda aparece e some suspenso.
18. A barra 1 a 9 e `equipped_id` seguem como antes (ferramenta, arco, kit, golpe, doma).
19. Teclas existentes (E, R, C, V, T, G) intactas; `block` não conflita.

## 15. Fora do primeiro bloco
Boneco 3D no painel; arrastar e soltar; capacete/costas/acessórios; durabilidade; peças de couro/pelagem/quitina/metal; clima e roupa de frio; perda de equipamento ao morrer; animação de guarda e de parry; armas além de machado/picareta/arco; PvP e dano de flecha com bloqueio; escudo em dino; teto configurável por servidor.

## 16. Decisões do autor (com recomendação)
1. **Escudo: segurar (recomendado) ou passivo?** Segurar, botão direito/gatilho, sem penalidade de velocidade.
2. **Teto**: armadura 40% + total 60% (recomendado) ou mais baixo? Com 60% o Trike ainda precisa de 10 golpes.
3. **Equipado conta na carga**: sim (recomendado).
4. **Arco suspende o escudo** (recomendado) ou obriga a tirar?
5. **Roupa de mão sem estação** (recomendado) ou na bancada rústica?
6. **Visual**: tint na Peasant (recomendado) ou peça extra por cima.
7. **Boneco no painel**: depois (recomendado); agora só ícones-fantasma.
8. Tamanhos 8/6/4% e custo Vigor 1,5 por ponto: ajustáveis sem mudar a regra.

## 17. O que só jogando responde
- Se 18% de fibra "se sente" ou parece enfeite (o cálculo diz +1 a +2 golpes).
- Se 22 fibra é muito para o início sem Therizinosaurus.
- Se bloquear com Vigor 100 dá ~9 s de guarda contra um dino ou é curto/longo demais, e se o botão direito parece natural com o arco (mirar/disparar).
- Se o tint dá certo na textura Peasant; se a faixa cabe sem rolagem no painel de 1152x648.
- Se 4,8 kg de equipamento pesa demais nos 30 kg de carga.

## Decisões do autor (2026-12-21, valem sobre o texto acima)

- **Escudo:** só protege enquanto o botão direito está pressionado; solto, não faz nada. O esquerdo segue atacando com a mão direita.
- **Mira:** com arma de disparo na mão (hoje o arco; depois besta, rifle, pistola), o botão direito coloca a câmera em primeira pessoa, com mira no centro da tela. Segurar mira; soltar volta à terceira pessoa. Dá para atirar sem mirar, como hoje. Mirando, anda mas não corre. O boneco some só da tela do dono, a arma continua visível; os outros veem a pose de mira.
- **Botão direito, por prioridade:** instalando peça = cancela (como hoje); arma de disparo = mira; escudo na mão esquerda = ergue; senão, nada. Montado: não mira nem ergue.
- **Zoom:** a roda do mouse para frente aproxima e para trás afasta a câmera em terceira pessoa, de cerca de 2 a 10 m (padrão 5), com movimento suave; montado, o ajuste parte da distância da montaria, com limite maior. Nunca chega à primeira pessoa. A escolha fica em `UiSettings`. Ao instalar uma fundação a roda ajusta a altura dela (o giro passou para Q e E); com inventário ou chat aberto ela rola a lista. Nas demais peças a roda segue dando zoom.
- Demais recomendações da spec aceitas (tetos de 40% e 60%, equipado conta na carga e fica ao morrer, arco suspende o escudo, roupa na mão, cor na roupa Peasant).
