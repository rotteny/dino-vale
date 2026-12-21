# Spec: Progressão do jogador (SHIRO, 2026-12-21)

Estado: proposta, nada implementado. Valores marcados (P) são provisórios e viram `@export` em um Resource (`data/progressao/progressao.tres`), nunca constantes no código, para o host de servidor dedicado poder ajustar.

**Base lida no código:** vida máx. 100 (`Health.max_health`, `set_max`/`grow_max` já existem), vigor máx. 100 (`Stamina.max_stamina`, regen 20/s, atraso 1 s; `grow_max` também existe), `walk_speed` 4, `sprint_speed` 7, `jump_height` 1,1. Pesos já existem nos itens (`weight`): fibra/palha/fruta/erva 0,1; madeira e carne 0,5; tábua 0,6; pedra de sílex 0,4; couro 0,8; machado e picareta 2; kits de base 0,4 a 8; selas 4 a 7. Carga ainda não existe. SaveGame `VERSION = 1` aceita só campos aditivos com `.get`. A fome do jogador já está especificada em `docs/specs/fogueira-comida-pilao.md` (A2); esta spec a reaproveita e acrescenta a sede.

**Regras fixas respeitadas:** só Vida, Vigor e Carga sobem de nível; fome e sede não sobem; fôlego e velocidade fixos; dinos fazem o trabalho, então o jogador chega no máximo a ~2x o personagem inicial.

---

## 1. Experiência (XP)

Quem ganha: sempre o jogador que fez a ação, concedido **pelo host** (o cliente nunca informa XP).

| Fonte | XP | Motivo |
|---|---|---|
| Coletar à mão (fibra, palha, fruta, erva) | 2 por unidade | volume alto, valor baixo |
| Coletar com ferramenta (madeira, pedra, couro) | 5 por unidade | custa ferramenta e tempo |
| Fabricar (bancada/mão) | 4 + 2 x tier da receita | tier 1 = palha, 2 = madeira, 3 = pedra |
| 1ª vez que fabrica uma receita | +50 (uma vez por receita, por personagem) | recompensa descobrir; não repete |
| Construir peça | palha 3, madeira 6, pedra 10 | por peça posta |
| Domar | 80 + 6 x nível do dino | Rex nível 150 = 980 XP, o grande evento |
| Matar selvagem | 10 + 3 x nível do alvo | recebe quem causou >= 20% do dano (cada um recebe cheio: incentiva co-op, sem dividir) |
| Abater carcaça (esfolar) | 8 a 40 conforme o tamanho (P) | só carcaça de morte natural ou de quem matou; ver anti-abuso |
| Descobrir espécie (1º avistamento a menos de 30 m) | +40 (uma vez por espécie, por personagem) | única forma de "explorar" sem sistema novo; acaba sozinha |
| Dino do jogador coletando/matando | ver abaixo | |

**Dinos e XP (o jogador não sobe de nível parado):**
| Situação | XP ao dono |
|---|---|
| Dino coleta (coleta no golpe) com o dono a até 80 m e online | 25% do valor de coleta à mão/ferramenta |
| Dino mata selvagem, dono **montado** nele | 75% do valor de matar |
| Dino mata selvagem, dono fora da sela, a até 80 m | 25% |
| Dono longe (> 80 m) ou offline | 0 |
| **Teto passivo** (soma dos três acima) | 300 XP por hora de jogo, conta no host |

Conta: a taxa ativa esperada é ~2.000 XP/h (tabela da seção 2). O teto passivo é 15% disso: o dino ajuda, mas só jogar sobe de nível.

**Anti-abuso (tudo no host):**
| Abuso | Trava |
|---|---|
| Repetir coleta barata (spam de fibra) | cota de coleta de 600 XP por hora de jogo; acima disso, 20% |
| Fabricar a mesma receita em série | 5 vezes cheias por receita por hora; depois 10% |
| Construir e demolir peças | cota de construção de 400 XP por hora; acima, 10%; demolir não devolve nem tira XP |
| Matar o mesmo animal de novo (renasce no mesmo ponto) | XP só de selvagem fora de 20 m de base; mortes seguidas da mesma espécie na mesma hora: -10% cumulativo, piso 40% |
| Matar dino domado, de aliado ou filhote criado | 0 |
| Ressuscitar o nível da doma (domar e soltar) | doma só dá XP uma vez por dino (id do dino) |

"Hora de jogo" = 3.600 s de tempo de jogo do personagem (não do relógio do dia), janela deslizante simples: contador zera a cada 3.600 s.

---

## 2. Curva de nível

Nível máximo **50** (P). XP para ir do nível n ao n+1: `floor(50 x n^1,5 / 5) x 5 + 50`.

| Nível | XP deste nível | XP acumulado | Taxa esperada | Tempo até lá |
|---|---|---|---|---|
| 2 | 100 | 100 | 2.000/h | ~3 min |
| 5 | 450 | 1.045 | 2.000/h | ~30 min |
| 10 | 1.400 | 5.985 | 2.000/h | ~3 h |
| 20 | 4.190 | 34.470 | 2.500/h | ~14 h |
| 30 | 7.855 | 95.890 | 3.000/h (média) | ~30 h |
| 40 | 12.225 | 197.955 | 3.500/h | ~55 h |
| 50 (máx) | 17.200 | 347.085 | 4.000/h | ~95 h |

Conta da taxa inicial (1 h típica, calculada): coleta 600 (cota) + fabricar ~240 + construir ~240 + doma 1 dino nível 15 = 170 + 10 mortes de nível 8 = 340 + 10 carcaças ~150 + 5 espécies novas 200 = ~1.940. A taxa sobe com o tempo porque domas e mortes de dinos de nível alto pagam mais (doma de nível 100 = 680).
O nível 50 em ~95 h é o "teto de longo prazo" de um jogo de hobby; ninguém precisa chegar nele. **Precisa jogar para saber**: se a taxa real for metade, o nível 10 vira 6 h (aceitável); se for o dobro, ajustar o expoente 1,5 para 1,6.

Marcos: nível 10 (~3 h) = primeira escolha forte de build; nível 30 (~30 h) = personagem "pronto" para chefes.

---

## 3. Pontos e atributos

1 ponto por nível (49 pontos no total, do nível 2 ao 50). Teto de **25 pontos por atributo**: não dá para pôr tudo em um só.

| Atributo | Base | Por ponto | Máx. com 25 pts | Conta |
|---|---|---|---|---|
| Vida | 100 | +4 | 200 | 17 pts = 168 |
| Vigor | 100 | +4 | 200 | mais vigor = corre mais antes de cansar (regen 20/s fixa) |
| Carga | 60 kg | +3 kg | 135 kg | 16 pts = 108 kg |

Build equilibrado (17/16/16): Vida 168, Vigor 164, Carga 108 kg = ~1,7x a base. Build extremo (25/24/0): Vida 200, Vigor 196, Carga 60. Nunca vira super-herói: Rex e afins seguem de ordem de grandeza maior (ver `atributos-por-especie.md`). Ao subir Vida/Vigor, usar `grow_max` (o valor atual sobe junto o mesmo ganho, já implementado).

**Carga (novo).** Peso carregado = soma de `weight x quantidade` do inventário **mais** o equipamento vestido. Não conta o que está nas caixas ou no dino.

| Faixa | Efeito | Motivo |
|---|---|---|
| abaixo de 80% da Carga | normal | |
| 80% a 100% ("Pesado") | anda normal, **não corre e não pula** (autor, 2026-12-21); linha de Carga em amarelo | ainda chega em casa |
| 100% ou mais ("Sobrecarregado") | **não anda mais** (autor, 2026-12-21); pode girar a câmera, largar e transferir itens, montar; linha de Carga em vermelho | regra do autor: para destravar, largar itens ou montar num dino |

Montado: as faixas não valem para o jogador (o dino é quem anda). Pegar item acima de 100% é permitido (o jogador fica parado até aliviar). Conta de uso: 60 kg = 120 madeiras ou 8 kits de base médios; um jogador solo precisa de dino de carga, como o GDD quer. Decisão do autor (2026-12-21) substitui as faixas 100/125% propostas antes.

**Dinos (autor, 2026-12-21: "o mesmo vale para o dino"):** a carga do dino segue as mesmas faixas sobre a Carga dele: a partir de 80% não corre (nem sprint montado) e não pula; em 100% ou mais não anda, nem montado nem seguindo, até tirarem peso. Hoje a sacola do dino recusa item acima da capacidade; com esta regra ela passa a aceitar até encher o peso e o dino fica parado em 100%. Dino parado por peso não segue assobio (mostra o motivo no registro).

---

## 4. Fome e sede

**Fome:** como em `fogueira-comida-pilao.md` A2 (100 pts, cai em 60 min, a 0 perde 0,1 vida/s até a morte (autor, 2026-12-21: sem piso), carne assada 25, fruta 6, carne crua 5). Mantida sem mudança.

**Sede (nova), mesmo molde:**
| Item | Valor | Conta |
|---|---|---|
| Barra | 0 a 100, começa 80, ao renascer 60 | |
| Queda | 100 em 40 min = 2,5/min (0,0417/s) | cai mais rápido que a fome: água é o ritmo da expedição |
| A 0 ("Desidratado") | perde 0,15 vida/s, até a morte (autor, 2026-12-21: sem piso) | com fome 0 também: 0,25/s; de 100 PV a 0: 100/0,25 = 400 s (cerca de 7 min) com as duas zeradas; só sede: ~11 min; só fome: ~17 min |
| Aviso | "Com sede" aos 25, "Desidratado" em 0 | |
| Beber | 25 pontos por gole, recarga 1 s | |

**De onde vem a água:**
| Fonte | Regra |
|---|---|
| Cantil (item novo, 0,3 kg vazio, 4 goles = 100 pts, 1 kg cheio) | feito na bancada com couro 2 + fibra 4 |
| Rio ou lago do mapa | [E] na água enche o cantil (4 s) ou bebe direto (100 pts em 4 s). **Hoje não há água no mapa** (`regras-para-depois.md`); entra quando o mapa tiver |
| **Poço rústico** (peça de base, madeira) | solução até existir rio: [E] enche 1 cantil a cada 10 s, sem consumir nada; fica em base com piso. Evita sede impossível sem mapa de água |
| Frutas | repõem 8 de sede além da fome (já ajuda sem cantil) |
| Carne e outros | 0 |

Comida/água na barra 1 a 9: o cantil é usável por ela (mesmo ramo do `Hotbar.use_slot` da comida). Cantil vazio vira o mesmo item com 0 goles (um item, estado no stack).

---

## 5. Morte

| O que | Resultado |
|---|---|
| Nível, XP, pontos gastos e livres | **mantidos** |
| Pertences | vão para a sacolinha (já existe); equipamento equipado também |
| Fome e sede | voltam a 60 (valor do respawn da spec de fome) |
| Penalidade extra | nenhuma: perder os pertences e o caminho até a sacolinha já é o custo |

Motivo: nível perdido pune quem joga em grupo e desfaz horas; a perda real aqui é o equipamento.

---

## 6. Tela (coluna ao lado do inventário)

A tela de inventário (`I`) ganha uma coluna à esquerda da mochila, mesma janela. A coluna aparece também ao abrir o inventário de um dino ([E] no dino), com os atributos do dino em outra coluna (spec própria, fora daqui). Linhas, de cima para baixo, textos curtos pt-BR (`texts.csv`):

| # | Linha | Exemplo | Detalhe |
|---|---|---|---|
| 1 | Nome e nível | `Rotteny  Nível 12` | |
| 2 | Barra de XP | `1.240 / 1.800 XP` | barra fina |
| 3 | Vida | `Vida  168 / 168` | botão `+` à direita se houver pontos |
| 4 | Vigor | `Vigor  164 / 164` | botão `+` |
| 5 | Carga | `Carga  38,4 / 108 kg` | botão `+`; amarela a partir de 80%, vermelha a partir de 100% |
| 6 | Fome | `Fome  62 / 100` | sem botão |
| 7 | Sede | `Sede  40 / 100` | sem botão |
| 8 | Pontos livres | `Pontos livres: 3` | só aparece se > 0 |

Clicar `+`: gasta 1 ponto; Shift + clique gasta 5 (ou o que restar). Tooltip do `+`: "+4 de Vida" etc. Atributo no teto: `+` some e mostra "Máx.". Aviso ao subir de nível: mensagem central curta "Nível 12" e a linha 8 pisca uma vez. Barra rápida e tela limpa (memória "tela limpa"): HUD de jogo só ganha as barras finas de fome e sede, já previstas; XP e pontos só na tela de inventário.

---

## 7. Rede e save

| Dado | Dono | Regra |
|---|---|---|
| `level`, `xp`, `points_spent {health, stamina, carry}`, `free_points`, contadores de cota (coleta, receita, construção, passivo) | host | persiste por jogador no save do host |
| Pedido `request_spend_point(attr, qty)` | cliente -> host | host valida: `free_points >= qty`, atributo abaixo do teto, atributo válido; aplica e responde com o estado completo |
| XP concedido | só host | cliente nunca envia valor |
| Vida e fome/sede | host (a fome e a sede causam dano) | replicados ao dono |
| Vigor atual | cliente (já é assim) | host só valida o **máximo** derivado do nível |
| Carga atual | calculada no cliente para a UI e velocidade; **host recalcula** ao validar coleta (e o movimento: parado a partir de 100%) | impede burlar o teto duro |
| Salvar | campos novos em `players[id]` lidos com `.get(chave, padrão)` | `VERSION` continua 1; save antigo vira nível 1, 0 pontos |

Convenção: se o save antigo já tiver dino domado/construção, não retroceder XP; o jogador começa no nível 1 e sobe rápido.

---

## 8. Blocos de implementação

| # | Bloco | Critério de pronto |
|---|---|---|
| P1 | Coluna de atributos na tela de inventário, só com Vida e Vigor (dados atuais), layout lado a lado | abrir `I` mostra a coluna; Vida e Vigor batem com o HUD; fecha com Esc |
| P2 | `PlayerProgress` (nível, XP, pontos) + curva + Resource + linhas 1, 2, 8; gasto de ponto via host; `grow_max` aplica | XP manual por comando faz subir de nível; `+` aumenta Vida/Vigor; 2 instâncias mostram o mesmo no host; teto 25 funciona |
| P3 | Fontes de XP com cotas (coleta, fabricar, construir, domar, matar, carcaça, descoberta) | cada ação da tabela dá o XP certo; a 601º XP de coleta na hora cai a 20%; XP só no host |
| P4 | XP passivo dos dinos (25%/75%, teto 300/h, distância 80 m) | dino coletando dá 25%; longe ou offline 0; teto respeitado |
| P5 | Carga: peso total, linha 5, faixas 80/100%, sem correr e pular a partir de 80%, parado a partir de 100% | 85% anda sem correr nem pular; 100% não anda; largar item destrava; montado ignora |
| P6 | Fome (já especificada) + linha 6 + barra HUD | segue o critério A6 da spec de fogueira |
| P7 | Sede + cantil + poço rústico + linha 7 | sede cai em 40 min (teste acelerado `--fixed-fps 60`); cantil enche no poço; 0 de sede tira vida até o piso de 20% |
| P8 | Morte mantém nível; save/load; teste de rede com 2 instâncias | morrer não muda nível/XP; salvar e carregar mantém pontos gastos; save antigo abre |

Ordem sugerida: P1, P2, P3, P5, P6, P7, P4, P8. A coluna aparece cedo (pedido do autor) e a Carga/fome/sede entram antes do XP passivo.

---

## 9. Riscos e perguntas ao autor

Riscos: (a) calibragem do XP só se confirma jogando; (b) Carga penaliza coleta de solo cedo e pode irritar (por isso o aviso fixo e a faixa de 100 a 125%); (c) sede sem água no mapa depende do poço rústico.

| # | Pergunta | Recomendação |
|---|---|---|
| 1 | ~~Sobrecarga~~ **Respondida pelo autor (2026-12-21):** a partir de 80% não corre nem pula; em 100% não anda mais. | — |
| 2 | ~~Respec~~ **Respondida (autor, 2026-12-21):** sim, restituir pontos do jogador, mas só com receita específica (item fabricado, ex.: "Poção de memória"; receita e custo a definir no bloco da química/pilão). | — |
| 3 | ~~Fome/sede matam?~~ **Respondida (autor, 2026-12-21):** sim. Fome ou sede em 0 começam a dar dano até a morte (sem piso de 20%). Ritmo do dano: o desta spec, sem o piso. | — |
| 4 | ~~Poço~~ **Respondida (autor, 2026-12-21):** sim, poço rústico na base é a fonte de água enquanto o mapa não tem rio/lago. | — |

**O que só jogando responde:** o ritmo de XP (nível 10 em 3 h), se 600 XP/h de coleta é cota folgada ou apertada, se 60% de velocidade sobrecarregado é incômodo certo, e se 40 min de sede cria aperto ou só cansa.
