# Spec: Recursos que se esgotam e renascimento (SHIRO, 2026-12-21)

> **Atualização 2026-12-21:** vale `docs/specs/coleta-no-golpe.md` onde houver conflito: fibra não é mais do Stego nem do Trike, a grama alta voltou (a recusa H foi revogada) e a serraria não tem mais dino.

(P) = proposta a testar jogando. Contas sobre valores lidos do código e dos dados em 2026-12-21. Implementação é do `SORA`. Números de coleta por dino ficam em `docs/specs/atributos-por-especie.md` (outra instância); aqui uso o ritmo atual do Trike como referência (1 unidade a cada 4 s) e o troco quando aquele documento fechar.

## 1. Regras do autor (fixas)
1. Árvore, pedra, minério, carcaça (e arbusto e fonte de palha) se esgotam ao coletar, somem (ou quebram com animação) e renascem depois de um tempo. **Substitui** a decisão de 2026-12-20 "árvore e rocha não se esgotam".
2. Só FUNDAÇÃO impede renascimento de recursos e de dinos. Saco de dormir, bancada, caixa e o resto não interferem. Bancada e cama só entram sobre fundação.
3. Carcaça some e, bem depois, nasce um dino selvagem novo, nunca a menos de 50 m de uma fundação. Morte de dino domado é permanente e não gera reposição.
4. **Stego coleta madeira; Trike coleta palha; ambos coletam fruta e fibra.** O Estegossauro entra como dino vivo no bloco anterior a este.

## 2. Dados lidos
- Mapa de teste: chão 80 x 80 m (-40 a +40). 16 árvores, 11 rochas, 12 arbustos; dinos: 3 Triceratops, 2 Deinonychus, 4 Compsognathus; **Stego ainda não existe** (sem `.tres`, sem modelo no repo). Mais árvores num círculo de 20 m: 8 (centro -4,-10); média 3,1.
- Machado: 10 golpes/madeira, 0,8 s, 8 Vigor. Picareta: 3 golpes/palha na árvore, 10/pedra na rocha, 0,7 s, 8 Vigor. Vigor 100, regen 20/s após 1 s: ~**1,2 s por golpe** na média (confere com 4,6 madeiras/min da decisão de 12-20).
- Posto (`WorkStation`): `work_seconds` 4 s (1 unidade/4 s = 15/min), raio de busca 20 m, o dino golpeia a fonte mais perto **dele** (`_find_work_tree`, hoje sem fim; só filtra distância). Serraria hoje: Trike, com subproduto de 1 palha a cada 3 madeiras.
- Escala da árvore 0,65 a 1,5 (copa até 2,1 m). Carne da carcaça: Compy 2, Deino 2, Trike 8; `harvest` já faz `queue_free` ao acabar carne e sela. Corpo não é salvo.
- Arbusto (padrão a copiar): 3 fibra + 3 fruta, 120 s; `_is_blocked` = fundação cobrindo o ponto (1 m + 0,5 m) ou algo físico (máscara 43), retenta a cada 1 s; salvo por nome do nó; replicado por `StateSync`.

## 3. Reserva por fonte (P)
Um script genérico `ResourceNode` (árvore, rocha, minério, grama alta) com `@export`: reserva em pontos, custo por produto, tempo de renascer, margem de bloqueio.

| Fonte | Reserva | Rende até esgotar | Golpes (mão) | Tempo à mão* | Renasce |
|---|---|---|---|---|---|
| Árvore | 36 pontos | 12 madeira (3 pts cada) **ou** 36 palha (1 pt cada) | 120 machado / 108 picareta | 2,6 min / 2,2 min | 240 s |
| Rocha | 8 pedras | 8 | 80 | 1,6 min | 480 s |
| Veio de minério (futuro) | 6 | 6 | 60 (10 por unidade, P) | 1,2 min | 900 s |
| Arbusto (já existe) | 6 unidades (3 fibra + 3 fruta) | 6 | 1 interação [E] | ~2 s | 120 s (mantém) |

*com Vigor, 1,2 s por golpe: 120 x 1,2 = 144 s; 108 x 1,2 = 130 s; 80 x 1,2 = 96 s.

- **Uma reserva só por árvore, em pontos (ver 12-A).** Madeira e palha saem da mesma reserva na razão dos golpes (10 : 3 arredondado para 3 : 1). Quem tira palha (jogador de picareta ou Trike) gasta árvore que o Stego usaria: escolha real. Tomba quando a reserva chega a 0; sobra de 1 a 2 pontos com machado ou Stego rende 1 madeira final.
- Abrigo 4x4 (90 palha + 14 madeira = 90 + 42 = 132 pontos = 3,7 árvores, ~11 min de golpes; bate com a estimativa de 10 a 12 min da spec de construções). Abrigo de 1 célula: 72 pontos = 2 árvores. As 16 árvores aguentam 4 abrigos grandes e voltam em 4 min.
- Árvore e rocha não têm vida: `tool_damage` não conta, só a reserva.
- Reserva cai quando o item **entra** (inventário ou posto), nunca no golpe.

### 3.1 Fontes de palha (Trike)
- A palha sai da **mesma árvore** (1 ponto cada) e da **grama alta** (futura, mesma `ResourceNode`: reserva 20 palha, renasce 180 s (P), sem colisão, sem bloqueio por objeto, só por fundação). A grama alta fica em grupo `thatch_sources`; a árvore entra nos dois grupos (`trees` e `thatch_sources`).
- Posto de palha (Trike): mesmo `WorkStation`, `kind = thatch`, `needs_tree = true` (campo passa a se chamar `source_group`; serraria = `trees`, palha = `thatch_sources`), produto palha, 1 por 4 s (referência).
- O Trike prefere **grama** à árvore quando houver no raio (grama é barata e renasce rápido; protege a madeira do Stego). Sem grama, usa a árvore a 1 ponto por palha.
- Conta: árvore dá 36 palhas = 144 s de Trike; 1 Trike sem parar em árvores: (N-1) x (144+5) >= 240, **N >= 2,6 = 3 árvores**. Em grama (20 palhas = 80 s + 5 s; R = 180 s): (N-1) x 85 >= 180, N >= 3,1 = **4 tufos**.
- Palha por tempo do Trike: 15/min contra 16,7/min do jogador de picareta (conta no 1,2 s/golpe); abrigo 4x4 (90 palha) = 6 min de Trike.

### 3.2 Arbusto colhido por dino (Stego e Trike)
- Posto de colheita (`kind = gather`, grupo `bushes`): o dino pega 1 unidade (fibra ou fruta, alternando) por ciclo de 4 s e entrega ao posto (capacidade 100, como os outros). Arbusto com 6 unidades = 24 s por arbusto; ao zerar, usa a rotina atual (`_regrow_time`, some e volta em 120 s). Dino só colhe arbusto `is_harvested() == false`; a reserva cai no ciclo (mesmo ponto de gasto do 3).
- Jogador e dino compartilham o mesmo arbusto; quem zerar dispara o renascer.
- Conta: Tc = 6 x 4 + 5 = 29 s; (N-1) x 29 >= 120, **N >= 5,1 = 5 arbustos** no raio de 20 m para 1 dino sem parar. Mapa de teste: 12 arbustos, média 12 x 1257 / 6400 = 2,4 no círculo: ~50%.

## 4. Transição visual
Estados: `STANDING` -> `FALLING` -> `GONE` -> `GROWING` -> `STANDING`. Host decide; replicam `state`, `reserve`, `growth` (0 a 1) e `fall_yaw` por `StateSync` (0,5 s).
- **Árvore:** no zero, colisão (world e resource) some na hora; gira 90° em torno da base por 1,5 s (ease-in), para longe de quem deu o último golpe (dino: longe do dino); 3 s caída, 1 s encolhendo até sumir. Nos últimos 60 s do tempo volta como **muda** (escala 0,15 até a sorteada, 60 s) com colisão world e sem camada resource. Os 240 s contam da queda (4 s queda + 176 s sumida + 60 s crescendo).
- **Rocha:** a 66% e 33% da reserva troca por malha rachada (P); no zero treme 0,4 s, solta 4 a 6 pedaços (1 s, sem colisão) e some. Volta crescendo (0,3 a 1, 30 s finais).
- **Grama alta:** no zero, achata (escala Y 1 para 0,2) em 0,5 s; volta crescendo nos últimos 30 s.
- Copa da árvore encolhe de 100% a 60% conforme a reserva cai (P): avisa que está acabando.
- Tombar não derruba nada nem empurra ninguém.

## 5. Renascimento e bloqueio
- Corre só no host (`_physics_process` ligado só enquanto espera, como o arbusto). Ao fim do tempo, `_is_blocked()`:
  1. **Fundação** cobrindo o ponto: centro a menos que `margem` da borda do piso. Árvore = raio da copa x escala (0,9 a 2,1 m); rocha e minério 1,0 m (P; rocha.tscn não medida); grama 0,5 m. Só `Structure.is_foundation()` conta. Retenta a cada 1 s.
  2. **Jogador ou dino** (camadas 2 e 8) numa esfera de 0,6 m no tronco: espera, retenta a cada 1 s, sem limite.
  3. Qualquer outro objeto (caixa, fogueira, saco, bancada) **não bloqueia** (regra 2): a árvore renasce encostada. Hoje o arbusto usa máscara 43 (inclui estruturas); passa a máscara 11 (world, player, dino) só se o autor confirmar (12-D).
- Piso instalado **depois**, em fonte em pé: a fonte permanece (diferente do arbusto, que some com construção a 1,5 m). A prévia já fica vermelha por causa da colisão do tronco. Piso sobre fonte `GONE`: nunca volta. Piso destruído: volta no ciclo seguinte.

## 6. Serraria (Stego) e árvores acabando
- **Trabalhador da serraria: Stego** (`work_kind = sawmill`; o Trike sai da serraria e vai ao posto de palha, 3.1). Ritmo de referência igual ao atual: 1 madeira/4 s (15/min); fecha com o `atributos-por-especie`. Subproduto de palha da serraria (1 a cada 3 madeiras): **recomendo remover** (12-B), porque palha agora é função do Trike; o campo `bonus_every = 0` desliga sem código novo.
- `_find_work_tree` (renomeado `_find_work_source`) só aceita fonte `is_harvestable()` (`STANDING`, reserva > 0) e reavalia a cada ciclo: se outro a derrubou, procura outra sem esperar.
- Sem fonte no raio de 20 m: o dino fica em `Idle` perto do posto e **varre a cada 1 s** (hoje todo quadro). O posto mostra "sem árvore por perto" (flag replicada `no_source`; `PROMPT_WORK_NO_SOURCE`).
- Posto cheio: nada é produzido e nada cai da reserva.
- **Conta de 1 Stego sem parar** (referência 1/4 s): Tc = 12 x 4 + 5 = 53 s; (N-1) x 53 >= 240, N >= 5,5 = **6 árvores** no raio de 20 m.

| Renascer R | Árvores p/ 1 trabalhador sem parar | Produção com 3 árvores (média) | Com 8 (melhor ponto) |
|---|---|---|---|
| 180 s | 5 | 36 / 233 s = 9,3/min (62%) | 100% |
| **240 s** | **6** | 36 / 293 s = **7,4/min (49%)** | 96 / 293 = 19,6/min (1,3 Stego) |
| 360 s | 9 | 36 / 413 s = 5,2/min (35%) | 13,9/min (93%) |

- Teto de madeira do mapa de teste: 16 x 12 / 293 = **39/min = 2,6 Stegos** em tempo integral; jogador à mão 4,6/min (~1,9 árvore). Como Stego e Trike dividem as árvores, 1 Stego + 1 Trike de palha em árvores sem grama consomem 0,75 + 0,25 pt/s = 1 pt/s; 16 árvores dão 36 x 16 / 293 = 1,97 pt/s: cabem dois pares. Com grama alta presente, o Trike sai da árvore e sobra mais madeira.
- Faixa segura do renascer da árvore: 180 a 360 s. Abaixo de 150 s esgotar vira enfeite; acima de 480 s o mapa de teste não sustenta 1 Stego a 50%.

## 7. Reposição de dinos selvagens
- Meta (`DinoSpecies.wild_target`, em `.tres`) e tempo (`respawn_seconds`):

| Espécie | Meta | Tempo | Motivo |
|---|---|---|---|
| Compsognathus | 4 | 300 s | pequeno, vida 30, carne 2 |
| Deinonychus | 2 | 600 s | vida 80, carne 2 |
| Estegossauro | 2 (P) | 900 s (P) | porte entre Deino e Trike; ajustar quando `atributos-por-especie` fechar vida e carne |
| Triceratops | 3 | 1200 s | vida 200, carne 8 |

  Stego precisa entrar no mapa de teste (2 nós, sugestão: um casal na zona oeste, fora do bosque de árvores) ou a meta 2 só vale após o bloco do Stego. Razão 1 : 2 : 3 : 4 por porte (grande demora mais).
- Carcaça apodrece sozinha em **600 s** (P) se ninguém coletar; ao sumir (coleta ou podridão) começa o timer da espécie. Trike morto: ~10 a 30 min até o novo.
- Conta na população: selvagem que **morre** ou é **domado** abre vaga (domar: 12-C); domado que morre não abre vaga. Vaga = `{species, remaining}` no host; pendentes + vivos nunca passam da meta. Ao zerar, o host acha ponto e cria o dino pelo `_dino_spawner` (replica e cobre quem entra depois).
- **Nível:** mesmo sorteio do começo (1 a 30). **Sexo:** o em falta entre os adultos selvagens vivos da espécie (empate: sorteio); campo opcional `sex` no dicionário do spawner. Nasce **adulto**.
- **Onde nasce:** até 40 sorteios, o 1º que cumpre: (a) dentro do mapa a 6 m ou mais da borda; (b) **a 50 m ou mais de toda fundação** (centro do piso; `respawn_foundation_radius`, padrão 50); (c) **a 40 m ou mais de todo jogador** (`respawn_player_radius`; rótulo a 5 m, Deino enxerga 14 m: ninguém vê surgir); (d) cápsula livre (raio do corpo + 0,5 m) sem árvore, rocha, estrutura ou dino; (e) sobre chão. Bando (Triceratops, `herd_radius` 15): se há outro vivo, tenta primeiro o anel de 6 a 15 m dele.
- **Mapa de teste (80 x 80):** círculo de 50 m em volta de uma fundação central cobre tudo menos os 4 cantos (~150 m² de 6400 = **2,4%**); duas fundações opostas cobrem tudo. Sem ponto válido: a vaga fica vencida, retenta a cada 60 s, sem perder vaga e sem limite; 1 linha de log no host a cada 10 tentativas ("sem ponto para {espécie}"). **No mapa de teste, quem constrói no meio para a reposição**; só o continente real resolve (12-E).
- **Bandos e casais:** reposição por anel junta o novo ao bando; se o bando morreu inteiro o 1º nasce solto e os próximos o procuram. O sexo em falta refaz o casal (bônus de casal volta quando o novo nasce perto do sobrevivente); sem reposição um casal desfeito é permanente.

## 8. Tempo, save, rede
- **Tempo:** corre só com o mundo aberto no host (12-F). Dedicado sempre aberto.
- **Save** (chaves novas, tolerantes a ausência):
  - `resources`: por nome do nó (`Tree1`, `Rock3`, `Bush5`...): `{state, reserve, time}`. Ausente (save antigo) = em pé e cheio. Bush já tem `bushes`; ele ganha só `reserve` opcional (ausente = `fiber + fruit`).
  - `wild_respawns`: lista `{species, remaining}`. Corpos selvagens no save viram vaga com `respawn_seconds`. Save antigo (sem a chave): déficit = `wild_target` - selvagens vivos, cada um com `respawn_seconds`. Espécie sem `wild_target` (Stego em save velho) não gera vaga: a meta só começa após existirem selvagens dela no save ou no mapa.
  - `FALLING` salvo vira `GONE` com o mesmo tempo. Golpes em andamento não salvam.
- **Rede:** host é autoridade de reserva, estado e vagas; cliente só recebe `state/reserve/growth/fall_yaw`. Animação de queda roda no cliente ao ver `STANDING -> FALLING`; quem entra depois vê o estado atual sem animar (`_refresh(sem_animar)` na 1ª sincronização). `GROWING` vem com `growth` replicado, não com relógio local.

## 9. Casos de borda
- **Dois jogadores no último golpe:** o host atende em ordem; quem zera recebe o item e o aviso; o outro bate numa árvore `FALLING` (sem alvo) e perde só a contagem.
- **Carga cheia:** `add_item` devolve 0: reserva e contagem de golpes **não** mudam; aviso de carga cheia existente. Entrou só parte: cai só o que entrou.
- **Árvore tomba sobre alguém:** colisão desligada no 1º quadro, sem dano nem empurrão. Alguém sob a muda ao renascer: o renascer espera.
- **Dino e jogador na mesma árvore:** quem zera leva; o outro refaz a busca (dino) ou perde a contagem (jogador).
- **Trocar alvo ou ferramenta:** zera a contagem (como hoje).
- **Rocha sob o jogador:** some; ele cai ao chão sem dano de queda adicional.
- **Fundação destruída sobre fonte `GONE`:** volta no ciclo seguinte.
- **Opções do servidor:** `respawn_foundation_radius`, `respawn_player_radius` e multiplicador de tempo de renascer (recursos e dinos).

## 10. Textos (pt-BR / en, `texts.csv`)
- `LOG_TREE_FELLED`: "A árvore tombou" / "The tree fell" (só ao dono do último golpe, via `Player.send_activity`).
- `LOG_ROCK_BROKEN`: "A pedra se partiu" / "The rock broke".
- `PROMPT_WORK_NO_SOURCE`: "{station}: nada para colher por perto, esperando renascer" / "{station}: nothing to gather nearby, waiting for regrowth".
- Postos novos (palha, colheita): `STATION_THATCH`, `STATION_GATHER` nomes; fora do escopo daqui. Sem prompt de [E] nas fontes. Tempos nunca aparecem ao jogador.

## 11. Critérios de teste
1. Machado em árvore: 120 golpes, 12 madeiras; no 12º ela tomba para longe do jogador, sem dano.
2. Picareta em árvore nova: 36 palhas esgotam; 6 madeiras + 18 palhas também esgotam (soma 36 pontos).
3. Picareta em rocha: 80 golpes, 8 pedras, racha e some; volta em 480 s.
4. Árvore volta em 240 s da queda, crescendo nos últimos 60 s; muda bloqueia a passagem e não é golpeável.
5. Piso a menos da margem do toco: a árvore não volta (esperar 600 s). Saco de dormir, bancada sobre piso distante e caixa encostados: ela volta.
6. Jogador ou dino parado no toco no fim dos 240 s: não volta; ao sair, volta em até 1 s.
7. Stego na serraria com 6 árvores no raio: produz sem pausa por 15 min (média 15/min, +/- 1). Com 3 árvores: 7 a 8/min e a mensagem "nada para colher" nas pausas.
8. Trike no posto de palha: com grama alta no raio ignora a árvore; sem grama usa árvore e 36 palhas esgotam uma árvore.
9. Dino no posto de colheita: arbusto zerado some, volta em 120 s; fruta e fibra alternam.
10. Posto cheio: nenhuma fonte perde reserva.
11. Dois clientes no último golpe: um só recebe, sem erro no log. Carga cheia: reserva e contagem não mudam.
12. Compy morto e coletado: 300 s depois nasce 1 adulto do sexo em falta, nível 1 a 30, a 40 m ou mais de todo jogador e 50 m ou mais de toda fundação. Carcaça deixada some em 600 s e a contagem começa aí. Idem Deino (600 s), Stego (900 s), Trike (1200 s).
13. Domado que morre: nenhuma vaga. Selvagem domado: abre vaga de seu tempo.
14. Fundação no centro do mapa de teste: reposição espera (log a cada 10 tentativas); demolir: o dino nasce em até 60 s.
15. Save e carregar com árvore sumida, rocha crescendo e 2 vagas: mesmo tempo restante (+/- 2 s). Save antigo carrega cheio e sem erro, sem vaga para Stego.
16. Cliente entra com árvore tombada e muda crescendo: estado certo, sem animação de queda.
17. Mundo fechado 10 min e reaberto: nada avançou.

## 12. Decisões que só o autor toma (com recomendação)
- **A. Uma reserva ou duas por árvore.** Recomendo **uma** (pontos): Stego, Trike e jogador disputam; duas reservas dobram o rendimento e tiram a escolha.
- **B. Subproduto de palha da serraria.** Recomendo **remover** (palha é do Trike agora).
- **C. Domar abre vaga de reposição?** Recomendo **sim**; sem isso o mapa esvazia.
- **D. Arbusto ignora objeto que não é fundação** (hoje a máscara inclui estruturas)? Recomendo **sim**, pela regra 2.
- **E. Regra de 50 m no mapa de 80 m:** manter 50 m como padrão (configurável) e usar ~25 m por opção no mapa de teste até existir o continente.
- **F. Mundo fechado:** recomendo **congelado**. Alternativa: compensar até 1 ciclo ao abrir.
- **G. Carcaça apodrece em 600 s?** Recomendo sim (senão a reposição trava).
- **H. Grama alta como segunda fonte de palha do Trike** (e prioridade sobre a árvore). Recomendo sim; sem ela o Trike e o Stego disputam toda árvore.

## 13. Calculado e a jogar
Calculado: reservas, tempos, sustentação (6 árvores para 1 Stego, 3 para 1 Trike em árvore, 4 tufos, 5 arbustos), cobertura do círculo de 50 m. A jogar: se 2,6 min por árvore à mão cansa; se 4 abrigos de árvores faltam madeira ou só andam; se 20 min de reposição do Trike atrapalha a doma; se a copa que encolhe avisa; se o mapa de 80 m comporta uma base real e a reposição; números do Stego aguardam `atributos-por-especie.md`.

## Fechamento (2026-12-21, vale sobre o texto acima)

- Aceitas as recomendações A, B, C, D, F e G.
- **H recusada:** a grama alta foi descartada pelo autor em 2026-12-20. O Trike colhe palha só da árvore, na mesma reserva que o Stego usa.
- **E recusada:** o autor fixou o mínimo de 50 m entre fundação e dino nascendo. Em vez de reduzir no mapa de teste, o mapa de teste cresce, para sobrar área válida.
