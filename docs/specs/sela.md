# Spec: Sela (SHIRO, 2026-12-21)

## Regras do autor (fixas)
1. Dino só é montado com sela.
2. Uma sela por espécie; cada dino usa uma só, melhorada em vez de trocada.
3. Toda sela é armadura: o dino sofre menos dano; a redução cresce com o nível e chega a no máximo 30%.
4. Cada sela tem receita própria com materiais diferentes.
5. `shell` só de inseto, exoesqueleto e tartaruga.

## Dados
- `SaddleData` (Resource, `data/selas/`): `levels: Array[SaddleLevel]`, com `SaddleLevel { name_key, item, damage_reduction }`. A espécie aponta para ela (`DinoSpecies.saddle`); sem sela no dado, o dino não é montado. A receita do nível 1 é a receita comum de criar o item. Receita e estação de melhoria (níveis 2 e 3) não existem ainda: ficam para quando couro e ferro existirem.
- Cada nível é um `ItemData` próprio (o inventário guarda só id e quantidade): `saddle_triceratops` é o nível 1, com `saddle_species` e `saddle_level` no item. Níveis diferentes nunca se juntam por serem itens diferentes.
- Dino: `saddle_level: int` (0 = sem sela), replicado (`saddle_level` no `StateSync`) e salvo.
- O teto de 30% é a constante `SaddleData.MAX_REDUCTION`, aplicada com `clampf` (decisão do autor, 2026-12-21): não é `@export` por espécie, e um dado maior que 30% é cortado.

## Níveis
| Nível | Nome | Redução | Material novo | Estação | Entra agora (bloco 24: só o nível 1) |
|---|---|---|---|---|---|
| 1 | Sela rústica | 10% | madeira, fibra, palha, pedra | bancada rústica | sim |
| 2 | Sela de couro | 20% | `tanned_hide` + `rope`, fibra | bancada de carpinteiro | não (couro ainda não existe) |
| 3 | Sela reforçada | 30% | `iron_ingot`, `tanned_hide`, `rope` | mesa de ferreiro | não |

Quitina (`shell`): fora da sela de Trike (herbívoro de pasto, sem ligação). Fica para a sela de outra espécie (ex.: sela de espécie da margem usa `shell`), o que cumpre "receitas diferentes por sela" sem forçar o Trike. Por espécie: o nível 1 de outra espécie troca a mistura (ex.: sela do Baryonyx = madeira, fibra, `shell`).
Redução em passos de 10% porque 3 níveis x 10% é legível na UI; o teto 30% fica no dado, não no código.

## Nível 1: Sela de Trike (receita)
- Estação: `rustic_workbench` (mesma regra das demais receitas de bancada; abre na aba Ferramentas).
- Custo: 10 madeira, 8 fibra, 8 palha, 4 pedra.
- Peso do item: 6 kg (igual ao kit da bancada). Peso do material na hora de criar: 5 + 0,8 + 0,8 + 4 = 10,6 kg, abaixo dos 30 kg de carga base.
- Por quê: parecida com a serraria (12 madeira, 6 pedra, 4 fibra), mas sem exigir a serraria; usa palha (já é rotina por causa da fogueira) e fibra (cordame). Total 30 unidades.

Tempo de coleta (rendimentos atuais: machado 1 madeira/10 golpes a 0,8 s = 8 s; picareta palha 1/3 golpes a 0,7 s = 2,1 s; pedra 1/10 a 0,7 s = 7 s; fibra de arbusto, sem medir, estimo 4 s por unidade incluindo trajeto):
- Madeira: 10 x 8 = 80 s (menos se juntar galhos do chão à mão)
- Palha: 8 x 2,1 = 17 s
- Pedra: 4 x 7 = 28 s
- Fibra: 8 x ~4 = ~32 s
- Golpes e coleta: ~2,6 min; com deslocamento e a ferramenta já feita, 4 a 6 min.
- Doma do primeiro Trike (nocaute, 5 frutas viram 3 rações, torpor): estimo 10 a 15 min. A sela fica pronta antes ou junto da doma; o jogador a faz enquanto o Trike dorme. Não vira muro, e a doma continua útil sem a sela (seguir, ficar, serraria).
- Precisa jogar para saber: se 4 a 6 min cansa ou parece pouco.

## Colocar e tirar: recomendação de tecla
Conflito: E já faz três coisas (seguir, ficar, trabalhar); R monta; C acasala; V alimenta filhote; T é chat. Não dar mais função ao E.
- **Nova ação `saddle`, tecla J (era G até o bloco 48; G virou o assobio de ficar)** (confirmado: G estava livre no Input Map e no código).
- Mesmo alvo de interação das outras teclas (dino domado do jogador, a até a distância de `is_near`).
- Prompt do dino, linha extra, só quando for possível: "[J] Selar" (dono, com sela da espécie no inventário e o dino sem), "[J] Tirar sela" (dono, dino com sela e fora do posto). "[R] Montar" só aparece com sela; sem sela e sem como selar, a linha é "Precisa de sela para montar".
- R num dino sem sela: aviso "Precisa de sela" (hoje monta direto; é a mudança de regra).
- Selar usa a sela do inventário: se há mais de uma de níveis diferentes, usa a de maior nível.

## Regras
1. Só o dono coloca ou tira (`owner_id`), no host.
2. Dino domado, adulto, vivo, acordado (não nocauteado). Filhote e jovem: "Ainda não aguenta sela" (jovem monta? hoje só adulto monta, então mantém).
3. Dino montado: não pode tirar ("Desmonte primeiro"). Trabalhando em posto: tirar é recusado ("Mande parar o trabalho"), sem custo; colocar é permitido e não interrompe o trabalho (sela não altera produção).
4. Em combate: permitido só se não foi atingido nos últimos 5 s (evita trocar sela no meio da luta). Padrão @export, faixa 0 a 10 s.
5. Tirar devolve ao inventário a sela no mesmo nível. Inventário cheio (peso): a ação é recusada com "Carga cheia", a sela fica no dino. Não cai no chão.
6. Colocar leva 0 s (instantâneo); sem animação nesta etapa.
7. Dino morre: a sela fica no corpo como parte do loot, recuperável no mesmo nível. Corpos não são salvos (decisão existente), então a sela some com o corpo.
8. Redução vale sempre, com ou sem cavaleiro, em qualquer estado, só no dano de HP com `source != null` (golpe). Fome (sem fonte) não é reduzida.
9. Não reduz fome nem torpor (flecha de sono não é diminuída pela sela).
10. Fator próprio (`Health.saddle_multiplier`), separado do bônus de casal futuro (que terá o seu): dano recebido = base x fator da sela x fator do casal. Nível 1: x0,90 x0,90 = 0,81. Nível 3: x0,70 x0,90 = 0,63 (-37% máximo combinado).
11. Sem durabilidade: não quebra, não gasta.
12. Melhorar (futuro, sem ação no bloco 24): com a sela em uso, na estação certa, o dono usa o item de melhoria; o fluxo será tirar, melhorar e colocar, e a melhoria gasta só os materiais do nível novo. Como cada nível é um item, a melhoria troca o item.
13. Save: `saddle_level` por dino no save do dino; saves antigos com dino montável ficam em 0 (sem sela, precisa fabricar). Aviso na primeira carga não necessário.
14. Rede: host valida tudo e devolve o motivo; cliente só pede (RPC como o `mate`).

## Textos (chaves PT)
- ITEM_SADDLE_TRICERATOPS: "Sela de Trike"; INV_EFFECT_SADDLE: "Assento e armadura do {dino}: reduz em {percent}% o dano que ele sofre..." (nomes exibidos usam o apelido "Trike").
- RECIPE_SADDLE_TRICERATOPS: "Sela de Trike"
- PROMPT_SADDLE_ON: "[J] Selar"; PROMPT_SADDLE_OFF: "[J] Tirar sela"
- Nome do nível: "Sela rústica" (1), "Sela de couro" (2), "Sela reforçada" (3); tooltip mostra "Proteção: 10%".
- Avisos (`NOTICE_SADDLE_*`): NEEDED "Precisa de sela", ON "Sela colocada", OFF "Sela guardada", NONE "Você não tem sela para este dino", WRONG_SPECIES, UNUSED, TOO_YOUNG, NOT_OWNER, NOT_NOW, TOO_FAR, DISMOUNT_FIRST, STOP_WORK, COMBAT, FULL.
- Log de atividades: "+1 Sela de Trike" ao tirar (diferença de inventário já cobre).

## Casos de borda
- Dois jogadores tentam selar o mesmo dino ao mesmo tempo: o host aplica o primeiro; o segundo recebe "Só o dono pode selar".
- Dono desconecta com dino selado: sela permanece no dino (dino é salvo).
- Espécie sem sela definida (todas menos o Trike hoje): `is_rideable` continua o dado de "pode ser montado", mas passa a exigir também `saddle != null`; sem sela no dado, nem monta.
- Dino jovem que vira adulto selado: já não aplicável (só adulto sela).
- Troca de dono (se existir): sela vai com o dino.
- Item de sela de uma espécie não serve em outra: "Esta sela não serve neste dino".
- Sela de nível 2 ou 3 com dado ainda sem receita: não aparece no jogo; o `Array` de níveis tem apenas 1 entrada ativa até couro e ferro existirem.

## Conflitos com regras existentes
- Regra "Montaria" (decisoes 2026-12-20, `Rider`): hoje R monta sem exigir nada; passa a exigir sela. Atualizar decisoes.md.
- `docs/recursos.md` linha 4 da cadeia de couro cita "sela e bolsa de carga" na bancada de carpinteiro: consistente com nível 2; falta registrar nível 1 na bancada rústica.
- Saves existentes com Trike domado ficam sem sela e não montam até criar uma: anunciar.
- Bônus de casal (bloco 25, feito): é um segundo fator (`Health.pair_multiplier`), separado de `saddle_multiplier`; os dois se multiplicam.
- Filhote não monta (já regra) e jovem: confirmar; a regra de montar hoje diz "adulto faz tudo" e jovem pode montar? Verificar no código antes de implementar a restrição de selar.

## Critérios de teste
1. Receita aparece só na bancada rústica; a menos de 4 m cria com os 4 materiais; fora do alcance fica cinza.
2. Criar com carga que estoure 30 kg: recusa ("Carga cheia").
3. R em Trike adulto domado sem sela: "Precisa de sela" e não monta.
4. G com sela no inventário: sela sai do inventário, dino ganha `saddle_level` 1, R monta.
5. Dano de 100 num Trike selado nível 1 sem parceiro: recebe 90.
6. Selado nível 1 com parceiro (casal): recebe 81.
7. Fome do dino com sela: mesma queda por segundo; flecha de sono: mesmo torpor.
8. G de tirar com o dono montado: recusa "Desmonte primeiro".
9. G de tirar em dino trabalhando na serraria: recusa e trabalho continua.
10. Tirar com inventário cheio: recusa, sela continua no dino.
11. Tirar com espaço: sela volta no nível 1 ao inventário.
12. Filhote e jovem: G recusa "Ainda não aguenta sela".
13. Outro jogador pressiona G no dino: "Só o dono pode selar".
14. Dino selado morre: loot do corpo contém a sela no mesmo nível.
15. Salvar e carregar: dino selado continua selado e monta.
16. Co-op (cliente): prompt "[J]" muda após selar; redução vale no host.
17. Atalhos E, R, C, V, T continuam como antes (sem sobreposição com G).
18. Sem cavaleiro: o dano ao Trike parado e selado continua reduzido.

## O que só jogando responde
- Se 10% pesa o suficiente para o jogador sentir; se 4 a 6 min de coleta é bom; se G é natural ou melhor segurar E; se a recusa durante combate de 5 s irrita.

## Em aberto, decisão do autor
- Quitina na sela de qual espécie (proposta: espécie da margem). Fica para quando essa espécie existir.
- Se melhoria consome a sela antiga ou só materiais novos (proposta: só materiais novos).

## Resultado do bloco 24 (implementação, 2026-12-21)
- Critério 2 (carga estourada ao criar): a sela (6 kg) pesa menos que os materiais (10,6 kg), então criar nunca estoura a carga a partir de uma mochila válida; a regra (`has_room_after_spending`) foi testada baixando o limite para 5 kg.
- Critério 6 (parceiro de casal, 81%): testado no bloco 25, com o bônus de casal pronto. Trike selado nível 1 com parceira a 4 m, golpe de 100: recebeu 81 (0,90 x 0,90); só sela: 90; só casal: 90; fome (sem fonte): 100. Verificado em headless (`Health.saddle_multiplier` x `Health.pair_multiplier`).
- Critério 9 (posto): testado forçando o estado `WORK` do dino, não com uma serraria de verdade.
- Critério 16 (co-op) e 13 foram testados em processos separados (host + cliente; servidor dedicado + dois clientes).
- Fora do escopo agora: níveis 2 e 3 (sem item, receita nem ação de melhoria), couro, quitina, metal, novas espécies.
