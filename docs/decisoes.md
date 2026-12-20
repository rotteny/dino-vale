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
