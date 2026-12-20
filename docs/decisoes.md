# Registro de decisões técnicas

Cada decisão importante entra aqui com data e motivo, para não ser rediscutida sem necessidade.

| Data | Decisão | Motivo |
| --- | --- | --- |
| 2026-12-20 | Godot 4.8 com GDScript (sem .NET) | Engine leve, gratuita, multiplayer embutido; GDScript tem a maior quantidade de material de estudo |
| 2026-12-20 | Renderizador Mobile | Mais leve em PCs simples; o estilo low-poly não precisa dos recursos do Avançado+. Rever na era do vapor por causa do limite de luzes por objeto |
| 2026-12-20 | 3D low-poly, terceira pessoa | Montaria e escala dos dinos pedem 3D; low-poly mantém o jogo leve |
| 2026-12-20 | Projeto em C:\Projetos\dino-vale, fora do WSL e do OneDrive | Desempenho do editor e Git sem problemas de permissão ou sincronização |
| 2026-12-20 | Código em inglês, documentação em português | Consistência com a API da Godot |
| 2026-12-20 | Versionamento com Git, branch principal `main`, finais de linha LF (`.gitattributes`) e `.godot/` ignorado | Histórico das mudanças desde o início; LF evita diffs falsos entre Windows e Linux; `.godot/` é cache regenerado pela engine |
| 2026-12-20 | Pasta `scenes/estudo/` para o laboratório do Bloco 1, separada das cenas do jogo | Código de estudo não se mistura com o jogo; a pasta sai do projeto quando não servir mais de referência |
| 2026-12-20 | Estado importante centralizado em Autoload que emite sinais quando muda (padrão do `LabStats`) | Um lugar só para ler e alterar o estado, que depois será o ponto sincronizado pela rede no co-op |
| 2026-12-20 | Controles sempre por ações do Input Map, nunca por tecla direta no código | Permite trocar teclas nas opções, usar teclado e controle juntos e separar dispositivos no co-op |
| 2026-12-20 | Estado do jogador em um nó `PlayerStats` dentro da cena do Player, e não em Autoload | No co-op há até 4 jogadores, cada um com seu Vigor; o Autoload continua valendo para estado único do mundo |
| 2026-12-20 | Câmera com `SpringArm3D`; o corpo do Player não gira, só o nó `Visual` | O braço encurta ao bater em paredes, e a câmera não é arrastada quando o personagem vira |
| 2026-12-20 | Camadas de física: 1 = `world`, 2 = `player` | A câmera só desvia do cenário, nunca do próprio jogador |
| 2026-12-20 | `test_world.tscn` é a cena principal (F5); o laboratório roda com F6 | O F5 passa a abrir o jogo |
| 2026-12-20 | Itens e receitas são Resources (`ItemData` em `data/itens/`, `RecipeData` em `data/receitas/`) | Criar um item novo não exige código, só um `.tres` |
| 2026-12-20 | Inventário limitado só por peso (30 kg), sem espaços fixos | O GDD define Carga como o peso que o jogador leva; menos microgestão |
| 2026-12-20 | Tudo o que se aciona com "interact" herda de `Interactable`, na camada de física 3 (`interactable`) | O jogador não precisa conhecer cada tipo de alvo; dinos poderão usar a mesma base |
| 2026-12-20 | O `Builder` gasta os itens e emite um sinal; quem põe a construção no mundo é a cena do mundo | No co-op, quem hospeda controla o que existe no mundo |
| 2026-12-20 | Textos do jogador em `data/traducoes/texts.csv` (pt_BR e en) | Convenção do projeto: texto fora do código, com dois idiomas desde o início |
| 2026-12-20 | Uma única cena `dino.tscn` para todas as espécies; as diferenças ficam em fichas `DinoSpecies` (`data/especies/`) | Espécie nova entra com modelo e números, sem código novo |
| 2026-12-20 | IA dos dinos com máquina de estados e raios para desviar, sem malha de navegação | Simples de entender e suficiente no mapa de teste; rever quando o terreno tiver relevo e construções |
| 2026-12-20 | Nó `Health` usado pelo jogador e pelos dinos | Uma regra só de dano e morte, e um ponto só para sincronizar no co-op |
| 2026-12-20 | Camada de física 4 = `dino` | O golpe do jogador procura só dinos |
| 2026-12-20 | Pulo com gravidade maior que a real (2,0x na subida e 2,6x na queda) | Com a gravidade normal, o personagem parecia flutuar no teste do autor |
| 2026-12-20 | Doma por nocaute no nó `Taming`, separado da IA em `dino.gd` | O torpor, a comida e a eficácia ficam num lugar só, que será sincronizado no co-op |
| 2026-12-20 | Dardos fabricados com 1 galho e 1 erva sonífera (rendem 4), arremessados com a mão | O GDD pede dardos de veneno vegetal; arco e zarabatana podem vir depois |
| 2026-12-20 | Fruta crua como comida de doma do Triceratops, provisoriamente | As rações do GDD dependem de ovos e cozinha, que vêm na fase do loop de base |
| 2026-12-20 | Câmera deslocada 0,6 m para o ombro direito, com mira no centro da tela | Sem isso, o personagem cobria o alvo ao mirar |
| 2026-12-20 | Dinos selvagens de nível 1 a 30; doma perfeita dá +50% (30 vira 45) | Equivale ao 150 e ao 225 do ARK divididos por 5; números menores e cada ponto mais perceptível |
| 2026-12-20 | Cada nível sorteia 1 ponto entre Vida, Vigor, Força, Carga e Aptidão; o torpor sobe em todo nível | Dinos do mesmo nível saem diferentes, o que dá motivo para procurar e cruzar |
| 2026-12-20 | Ponto vale +15% de Vida ou +10% de Força; torpor +7% por nível | Multiplicar por 5 o ganho do ARK deixaria a sorte pesar demais; valores iniciais, a ajustar jogando |
| 2026-12-20 | Sexo e pontos em `DinoGenes`; o nível é calculado pela soma dos pontos | Será a base da herança; um macho poderá acasalar com várias fêmeas |
| 2026-12-20 | Carnívoros caçam jogadores e dinos de outras espécies, inclusive os que dormem | Proteger o dino durante a doma faz parte do desafio, como no ARK |
| 2026-12-20 | Deinonychus usa provisoriamente o modelo de Velociraptor da Quaternius | É a espécie do MVP, e o pacote não tem um modelo próprio dela |
| 2026-12-20 | Todo nível aumenta Vida (+2%) e Força (+1%); cada ponto sorteado no atributo soma mais 5% | No teste do autor, dinos de níveis diferentes apareciam com a mesma vida. Substitui os +15% e +10% só por ponto, com a mesma média no nível 30 |
| 2026-12-20 | Montado, o jogador só envia direção e corrida; quem se move é o dino (`Rider` e estado `MOUNTED`) | No co-op, quem hospeda controla os dinos e recebe só o pedido do cavaleiro |
| 2026-12-20 | Só espécies com `is_rideable` aceitam cavaleiro; o Deinonychus não | Ele tem cerca de 3,4 m com a cauda e é leve demais para levar uma pessoa |
| 2026-12-20 | `PlayerStats` virou `Stamina`, usado pelo jogador e pelos dinos | O Vigor do dino limita a corrida montada, com as mesmas regras |
| 2026-12-20 | Golpe dos dinos em área, à frente; quem é atingido revida contra quem bateu | Regra do autor. Não fere o dono, outros dinos dele nem, entre selvagens, a própria espécie |
| 2026-12-20 | Placa sobre o dino com sexo (azul ou rosa), nome, nível e barra de vida | Pedido do autor, para identificar os dinos de longe |
| 2026-12-20 | Dino só foge com 70% ou mais de torpor, nunca por pouca vida | Regra do autor: ele foge quando está perto de apagar; fora isso, luta até morrer |
| 2026-12-20 | Sem limite fixo de jogadores; quem limita é o hardware que hospeda. Substitui o "1 a 4 jogadores" | Regra do autor. No código, nada pode supor um número de jogadores; o máximo de conexões será uma configuração de quem hospeda |
| 2026-12-20 | A partida pode ser hospedada por um jogador ou por um servidor dedicado, com o mesmo código | Regra do autor; o GDD deixava o servidor dedicado fora do MVP. Quem hospeda simula o mundo e pode não ter jogador, câmera nem HUD |
| 2026-12-20 | Nenhum dino passa do nível 90 (`DinoGenes.MAX_LEVEL`); pontos excedentes são perdidos | O autor pediu um teto como o 450 do ARK; 90 é esse valor dividido por 5, a mesma escala do 30 e do 45 |
| 2026-12-20 | A placa sobre o dino mostra só sexo, nome e nível, sem barra de vida nem situação | Pedido do autor depois de ver no jogo; substitui a placa com barra. A vida da montaria continua no painel |
| 2026-12-20 | O dano aparece na pele do dino: arranhões a partir de 20% de vida perdida e cortes abertos a partir de 50%, crescendo aos poucos | Pedido do autor. Crescer aos poucos informa mais do que dois degraus fixos, já que não há barra de vida |
| 2026-12-20 | As feridas são um shader por cima do material, preso à posição de repouso da malha (`Wounds`) | Os modelos não têm UV para uma textura comum; um só shader serve para todas as espécies |
| 2026-12-20 | Quem hospeda simula o mundo; cada computador move só o próprio personagem e pede o resto (coletar, alimentar, montar, golpear, construir, arremessar) | Mesmo código para jogador hospedando e servidor dedicado. O movimento fica com o jogador para não ter atraso ao andar; o resto é conferido por quem hospeda |
| 2026-12-20 | Jogadores, dinos, itens, construções e dardos nascem por `MultiplayerSpawner`; o estado viaja por `MultiplayerSynchronizer` | É o caminho da própria Godot; quem entra no meio da partida recebe o mundo como está |
| 2026-12-20 | O dono de um dino é guardado pelo nome do jogador, e não pelo nó | Quem sai e volta com o mesmo nome continua dono. Não é proteção: qualquer um pode digitar o mesmo nome. Contas e senha ficam para depois |
| 2026-12-20 | Qualquer jogador pode montar um dino domado; só o dono dá ordens | GDD: o dino pode ser emprestado e obedece a quem monta |
| 2026-12-20 | Dinos domados não ferem jogadores nem dinos de outros jogadores | PvP fica fora do MVP (GDD); antes valia só para o dono e os dinos dele |
| 2026-12-20 | Inventário e vida do jogador pertencem a quem hospeda; o Vigor do jogador é calculado no computador dele | O Vigor anda junto com o movimento; trapaça com ele fica aceita no co-op entre amigos |
| 2026-12-20 | Cada teleporte é numerado; quem hospeda ignora posições enviadas antes do último | Achado no teste: posições atrasadas puxavam o jogador de volta, e a interação logo depois era recusada por distância |
| 2026-12-20 | Porta padrão 24545 (UDP); até 4095 conexões, o teto da ENet | Regra do autor: o limite é o hardware de quem hospeda, configurável por `--max-connections` |
| 2026-12-20 | Ao sair da partida, o inventário do jogador se perde | Ainda não existe save; entra junto com ele |
| 2026-12-20 | O corpo de um dino morto só colide com o chão | No teste do autor, o jogador arrastava o corpo de um Triceratops ao andar contra ele: a física empurrava o corpo para fora do jogador a cada passo |
| 2026-12-20 | O corpo de um dino morto vira terreno sólido: bloqueia a passagem e os dardos e dá para subir nele | Pedido do autor. A colisão vira uma caixa do tamanho do corpo deitado, medida pelos ossos, com no máximo 0,9 m de altura para o pulo do jogador (1,1 m) alcançar. Não dá para construir em cima |
| 2026-12-20 | Herbívoro desiste da briga depois de 10 s sem apanhar de quem persegue (`calm_seconds` na espécie) | Pedido do autor. Carnívoros não desistem: para eles o jogador é presa |
| 2026-12-20 | Triceratops anda em bando: quem está a até 15 m e tranquilo entra na briga para ajudar (`herd_radius`) | Pedido do autor. Dinos domados não entram; cada um desiste pela própria conta |
| 2026-12-20 | Árvores, rochas e arbustos têm tamanho e giro sorteados pela posição | Pedido do autor. A posição como semente dá o mesmo resultado em todos os computadores do co-op sem usar a rede. A escala vai nos filhos, porque a física não aceita corpo com escala |
| 2026-12-20 | Arbustos dão fibra e uma de três frutas (vermelhona, lilosa, amarola). Colhido por inteiro, o arbusto some e renasce cheio no mesmo lugar depois de 120 s; com uma construção a até 1,5 m, não renasce mais | GDD: colher sem destruir a planta. As frutas no chão viraram lilosas, que o Triceratops come na doma |
| 2026-12-20 | O mundo é salvo num arquivo JSON (`user://saves/mundo.json`), só por quem hospeda | JSON dá para abrir e entender num editor de texto, o que ajuda a aprender e a achar erros. O arquivo é gravado num temporário e depois trocado, para um fechamento no meio não estragar o save |
| 2026-12-20 | Salva a cada 5 minutos, ao sair da partida e ao fechar a janela | Num servidor dedicado fechado à força, só o salvamento automático protege; perde-se no máximo 5 minutos |
| 2026-12-20 | Jogadores são salvos pelo nome, inclusive quem saiu da partida | Quem sai e volta, na mesma sessão ou depois de reabrir o mundo, recupera lugar, vida e itens. Antes o inventário se perdia ao sair |
| 2026-12-20 | Corpos de dinos mortos e dardos em voo não são salvos | Simplifica o save; um corpo some ao recarregar o mundo |
| 2026-12-20 | "Começar um mundo novo" guarda o mundo atual como `mundo.anterior.json`, em vez de apagá-lo | Evita perder um mundo por um clique errado, sem precisar de janela de confirmação |
| 2026-12-20 | A variável de ambiente `DINO_VALE_SAVE` troca o arquivo do save | Os testes gravam num arquivo próprio e nunca mexem no mundo do jogador |
| 2026-12-20 | Só dinos domados sentem fome; os selvagens se viram sozinhos | Simular a fome de todos custaria processamento sem mudar o jogo |
| 2026-12-20 | Números provisórios da fome: barriga cheia dura 40 min; sem comida perde 1% da vida por minuto (cerca de 100 min até morrer); frutas valem 8 e carne crua 25; o dino domado começa com a barriga pela metade | O GDD deixa as taxas para o balanceamento. Todos ficam na ficha da espécie e do item, ajustáveis no editor |
| 2026-12-20 | Um só comedouro aceita qualquer comida; cada dino tira dele só o que é da sua dieta | Cumpre "comedouro da sua dieta" sem obrigar dois móveis no começo. Pode virar um por dieta quando houver mais espécies |
| 2026-12-20 | Comedouro: 8 galhos e 4 fibras, tecla G, guarda 60 itens; dinos a até 20 m comem dele, até encher a barriga | O aviso de "ficando vazio" é a contagem acima do comedouro, que fica vermelha abaixo de 25% |
| 2026-12-20 | Longe da base, o dino ainda não come | O GDD prevê comer do inventário do próprio dino em expedições; isso entra quando o dino tiver inventário |
| 2026-12-20 | O E no próprio dino passa pelas ordens seguir → ficar → trabalhar → seguir; "trabalhar" só aparece com um posto da função dele a até 30 m | Uma tecla só, e o aviso mostra a próxima ordem. Evita um menu de ordens antes de haver mais comandos |
| 2026-12-20 | Posto de trabalho é um script só (`WorkStation`), com a função (`kind`) e o produto; a serraria é o primeiro | O galinheiro e os próximos postos reusam o mesmo código, mudando só a cena e os dados |
| 2026-12-20 | Serraria: 12 galhos, 6 pedras e 4 fibras, tecla H; guarda 100 madeiras. O Triceratops golpeia a árvore mais perto do posto (até 20 m) e produz 1 madeira a cada 4 s | Números provisórios. As árvores não se esgotam por enquanto. O jogador não tem como tirar madeira sozinho: é a função do Triceratops |
| 2026-12-20 | Sem posto (destruído ou longe demais ao carregar), o dino que trabalhava passa a ficar parado | Não sai andando sozinho pelo mapa |
| 2026-12-20 | Estados novos do dino entram no fim da lista | O save guarda a ordem pelo número; mudar a posição dos antigos estragaria mundos salvos |
| 2026-12-20 | Galinheiro: 10 galhos, 8 fibras e 2 madeiras, tecla J; guarda 30 ovos. O Compsognathus domado circula num anel de 1,2 a 1,9 m em volta do posto, troca de ponto a cada 6 a 12 s e bota 1 ovo a cada 30 s (o relógio corre também enquanto anda) | Números provisórios. Cerca baixa sem colisão e casinha de palha, em primitivas cinza |
| 2026-12-20 | `WorkStation.needs_tree`: a serraria usa (o dino golpeia a árvore); o galinheiro não (o dino fica no posto). Posto cheio: o dino espera | Dois fluxos de trabalho no dino, escolhidos pelo posto e não pela espécie |
| 2026-12-20 | `skittish_range` na espécie: o selvagem foge do jogador que chega a essa distância (8 m no Compsognathus), nunca revida e só para a 1,5x essa distância. Domado, volta a agir como os outros | Bicho miúdo não se defende; também deixa a doma com dardo mais trabalhosa. Reaproveita o estado FLEE |
| 2026-12-20 | `nameplate_offset` na espécie; negativo (padrão) mantém `corpo * 2 + 1,3` | A placa ficava alta demais num bicho de 0,14 m, sem mudar as espécies grandes |
| 2026-12-20 | O ovo (`compy_egg`) ainda não estraga, não é comida e não serve em receita | Entra só como produto do posto; o uso (ração, chocadeira) vem na fase 3 |
| 2026-12-20 | Compsognathus com modelo provisório: o `velociraptor.fbx` da Quaternius, em escala 0,078 | Sem modelo próprio ainda. Vida 30, força 3, torpor 20, 2 de carne, 2 de carne para domar |
| 2026-12-20 | `PROMPT_WORK` ficou neutro: "[E] {dino}: trabalhar: {posto}" | "trabalhar na serraria" não servia para "galinheiro" (gênero) |
| 2026-12-20 | Panela (`CookingPot`): 8 pedras, 6 galhos e 4 fibras, tecla K. Com E, cozinha a primeira ração que o inventário cobre (carnívora, depois herbívora), gasta os ingredientes e 1 galho de lenha na hora, prepara por 20 s e guarda 1 lote pronto; outro E passa o lote ao inventário. Um lote por vez, sem fila | Números da `SHIRO`, provisórios. Só quem hospeda altera o estado; o estado (receita, tempo, lote) vai pela rede e entra no save. Ordem fixa em vez de alternar: o aviso já diz o que será cozinhado |
| 2026-12-20 | Rações: `ration_herbivore` (2 ovos, 2 ervas, 2 fibras) e `ration_carnivore` (2 ovos, 2 carnes, 2 fibras), 2 rações por lote | "Erva sonífera no lugar de grãos": ainda não há grãos no jogo. A ração não é obrigatória: a doma com comida comum continua igual |
| 2026-12-20 | Doma com ração: `DinoSpecies.diet` (herbivore/carnivore, escrita à mão, sem derivar de `diet_foods`) decide qual ração a espécie aceita. Cada ração avança a doma `taming_speed` (2) vezes mais, perde `effectiveness_loss` (0) de eficiência e mastiga por `digestion_seconds x digestion_factor` (0,5). Com as duas no inventário, usa a ração. Ração da dieta errada não é aceita | Dá Compsognathus 2 comidas -> 1 ração, Deinonychus 4 -> 2, Triceratops 5 -> 3, com eficiência 1,0 se ninguém bater no dino. Golpe e acordar penalizam igual |
