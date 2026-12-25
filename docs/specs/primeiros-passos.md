# Primeiros passos (objetivos iniciais)

Estado: implementado (bloco 173; comer e comedouro no bloco 190). Custos lidos de `data/receitas/` em 2026-12-23.

## 1. O problema

No playtest, um mundo novo não diz o que fazer, o jogador não sabe de onde vem a palha e a lista de criação assusta. A solução é uma linha de objetivo de cada vez, com o que falta e onde achar.

## 2. A sequência (11 passos)

Aparece só um passo por vez: o primeiro ainda não concluído. `{e}`, `{bolsa}` e `{montar}` são a tecla ou o botão atual do Input Map, nunca letra fixa no texto.

| # | id | Condição de conclusão (no host) | pt_BR | en | Contador |
|---|---|---|---|---|---|
| 1 | `pickaxe` | fabricou a picareta | Faça uma picareta na mochila ({bolsa}). Galho e pedra no chão, fibra nos arbustos. | Craft a pickaxe in your bag ({bolsa}). Branches and stones on the ground, fiber from bushes. | galho 3, pedra 2, fibra 2 |
| 2 | `eat` | comeu qualquer alimento (beber do cantil não conta) | Coma uma vermelhona ({bolsa}): mata um pouco a fome e a sede. | Eat a red berry ({bolsa}): it eases hunger and thirst a bit. | vermelhona 1 |
| 3 | `floor` | instalou um piso (palha ou melhor) | Faça e instale um piso de palha. Palha: {e} na grama alta. | Craft and place a thatch floor. Thatch: {e} on tall grass. | palha 8 |
| 4 | `workbench` | instalou a bancada rústica | Instale uma bancada rústica em cima do piso. | Place a rustic workbench on the floor. | madeira 8, pedra 3, fibra 4, palha 6 |
| 5 | `axe` | fabricou o machado | Faça um machado na bancada: árvores dão madeira. | Craft an axe at the workbench: trees give wood. | madeira 3, pedra 2, fibra 2 |
| 6 | `bed` | instalou saco de dormir ou cama | Faça um saco de dormir para renascer na base. | Craft a sleeping bag to respawn at your base. | palha 10, fibra 6 |
| 7 | `tame_dodo` | domou um dino (qualquer) | Desmaie um dodô com o porrete e dê vermelhonas ({e}). | Knock out a dodo with the club and feed it red berries ({e}). | porrete (receita), depois vermelhona |
| 8 | `feeder` | instalou um comedouro | Instale um comedouro com frutas: seu dino come dali ({e}). | Place a feeder with fruit: your dino eats from it ({e}). | madeira 8, fibra 4, palha 6 |
| 9 | `sleep_arrow` | fabricou flecha de sono | Faça um arco e flechas de sono (pilão: erva + carne podre). | Craft a bow and sleep arrows (mortar: herb + rotten meat). | arco, narcótico, flecha |
| 10 | `tame_mount` | domou um dino montável | Domar um Parasauro (qualquer montaria vale). | Tame a Parasaur (any mount counts). | comida de doma do Parasauro |
| 11 | `ride` | montou num dino | Faça a sela na bancada e monte ({montar}). | Craft the saddle at the workbench and ride ({montar}). | sela da montaria domada (senão a do Parasauro) |

Notas:

- **A picareta não dá palha.** A palha do jogador vem só da grama alta, com {e}, sem ferramenta (1 a cada 1,5 s); em escala, o Triceratops golpeando árvore. A ordem "picareta, depois palha" é didática, não dependência.
- Desde o bloco 179: o passo 7 pede o número do dodô mais perto, e o 9 tem um texto por elo (`STEP_ARROW_*`). Os textos atuais são os de `data/traducoes/texts.csv`.
- O contador mostra o que há na mochila ("Palha 3/8"). No passo 9 ele mostra o ingrediente do elo que falta (arco, pilão, narcótico, flecha), um elo por vez. No passo 11, o couro vem de esfolar um corpo com o machado.
- O passo 7 aceita qualquer doma e o 10 qualquer montável. O texto sugere o caminho (espécie sugerida em `suggested_mount`, no Resource), não obriga.
- **Comida e sede:** o jogador tem fome e sede, por isso o passo 2 cita as duas. O dino só tem fome (decisão do autor, 2026-12-24): o passo 8 fala só de comida. O contador do comedouro não confere se há comida dentro.
- **Ordem livre:** fazer o passo 7 antes do 4 marca o 7. A linha continua no primeiro pendente.
- **Co-op com base pronta:** fabricar qualquer item em uma bancada conclui `floor` e `workbench` (o jogador não precisa construir a sua).

### Contas do começo

| Bloco | Madeira | Pedra | Fibra | Palha | Tempo só de palha |
|---|---|---|---|---|---|
| Passos 1 e 3 a 5 | 14 | 7 | 8 | 14 | 21 s |
| Passo 6 | 0 | 0 | 6 | 10 | 15 s |
| Total | 14 | 7 | 14 | 24 | 36 s |

A receita do piso rende 2 pisos; 1 basta para a bancada. Tempo de palha = 24 x 1,5 s. O resto é caminhada, que só se mede jogando. Estimativa a confirmar: passos 1 a 6 em 5 a 10 min. O passo 8 pede mais 8 madeiras, 4 fibras e 6 palhas (comedouro) e 1 vermelhona vai no passo 2.

## 3. Recompensa

20 XP por passo, 220 no total, sem item. Para comparar: nível 1 ao 2 pede 100 XP e 2 ao 3 pede 190 (curva de `progressao-jogador.md`), e o primeiro fabrico de cada receita já paga 50. Não entra em cota por hora. Passo marcado por migração de save antigo não paga. Valor `@export` (0 desliga).

## 4. Tela e opções

- Canto superior direito, se estiver livre (conferir com o registro de atividades e as barras): no máximo 2 linhas pequenas (cerca de 14 px na base 1080p), o texto e o contador. Sem janela, seta, marcador no mundo ou som próprio.
- Ao concluir: a linha fica verde por 2 s, some, e a próxima entra após 3 s. Depois do passo 11, nada mais aparece.
- Escondida com inventário, painéis, menu ou tela de morte abertos.
- Opções: caixa "Primeiros passos" (ligada por padrão), guardada em `settings.cfg` (`UiSettings`), por computador. Desligada, o progresso continua sendo contado; religar mostra o passo atual.
- **Lista de criação:** a receita do passo atual ganha uma marca pequena. A ordem não muda, na mochila (bloco 168) nem na bancada (bloco 255).

## 5. Onde o estado mora

- **Por jogador, em quem hospeda.** Conjunto de ids concluídos, junto do `PlayerProgress` (componente próprio ou parte dele), no save do jogador (`players[nome]`, chave `first_steps`). Ids como texto, para inserir ou reordenar passos sem quebrar o save.
- Vai ao dono pela rede no mesmo caminho do estado de progresso. O cliente só mostra; nunca informa conclusão.
- Os passos (id, chave de texto, condição, contador, XP) ficam em um Resource em `data/progressao/`, não no HUD.

### O que a implementação precisa

1. Ligar nos pontos do host que já existem: `award_craft` (passos 1, 5, 9), `PlayerNeeds.ate` (2), `award_build` (3, 4, 6, 8; conferir se é chamado também para bancada e saco, não só para peças de grade), `award_tame` (7, 10) e `Rider.mounted` (11). A conclusão não pode depender do XP: cota cheia ou nível máximo não impede o passo. `award_tame` ignora dino já pago; a conclusão vem antes dessa checagem.
2. Validar `first_steps` vindo do save e da rede (lista limitada, ids desconhecidos ignorados), como o resto do progresso.
3. Contadores calculados no dono a partir da mochila que ele já recebe.
4. Chaves em `data/traducoes/texts.csv`, com as teclas lidas do Input Map (teclado e controle).
5. Testes headless: cada condição; dois jogadores com estados separados; salvar e carregar; save antigo.

## 6. Save antigo

Save de jogador sem a chave `first_steps`:

- Tem dino domado próprio ou nível 3 ou mais: marca tudo, sem XP, nada aparece.
- Senão: marca pelo que o save prova (receitas em `progress.crafted`, ferramentas e flechas na mochila, peça da grade no mundo com o nome dele; bancada, saco e cama não anotam dono, então contam se há um no mundo e o kit foi fabricado por ele) e marca também os anteriores ao mais avançado. Fabricar na bancada prova piso e bancada. Sem XP.

Save com `first_steps` mas com lista mais antiga (chave `first_steps_version` ausente = 1; atual = 2): o progresso é por id, sem índice salvo. Um passo novo (`since` no Resource) conta como feito, sem XP, se algum passo depois dele já está feito; senão fica pendente e aparece. Assim quem acabou de domar o dodô ainda vê o comedouro.

Personagem novo em mundo antigo (nome sem save) começa do passo 1.

## 7. Só jogando responde

- Se o texto pequeno no canto é notado por quem nunca jogou.
- Se o passo 9 (arco, pilão, carne podre, erva) é um salto grande demais depois do dodô. É o maior da sequência; se travar, dividir em dois passos.
- Se o Parasauro (perigo 1, decidido pelo autor como sugestão) funciona como primeira montaria.
