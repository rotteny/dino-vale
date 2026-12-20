# Bloco 1 — Fundamentos da Godot 4

Roteiro de estudo da Fase 1. Ao final você terá montado, no editor, uma **cena-laboratório**: um chão, um cubo que gira, caixas com física que caem quando você aperta Espaço e um contador na tela que soma as caixas que caíram numa área.

É um brinquedo, mas cada peça é um conceito que o Dino Vale vai usar o tempo todo:

| Peça do laboratório | Conceito | Onde vai aparecer no jogo |
| --- | --- | --- |
| Chão, luz, câmera | Nós, cenas, árvore, transformações | Todo o mundo do jogo |
| Cubo que gira | Script tipado, `_ready`, `_process`, `delta`, `@export` | Animações simples, ajustes no Inspetor |
| Caixa que cai | Corpos físicos, `_physics_process`, `class_name` | Dinos, jogador, recursos no chão |
| Gerador de caixas | Instanciar cenas (`PackedScene`) | Spawn de dinos, ovos, itens |
| Tecla Espaço | Input Map (ações, não teclas) | Controles do jogador e da montaria |
| Zona + contador | Sinais e Autoload (estado central) | Doma, inventário, vida, multiplayer |

**O laboratório já está montado e testado** em `scenes/estudo/`: scripts (`.gd`) e cenas (`.tscn`). As cenas foram geradas pela própria Godot, no mesmo formato do editor, e `lab.tscn` já é a cena principal (F5 roda direto).

Duas formas de usar este roteiro:
- **Explorar:** abra cada cena, compare a árvore e o Inspetor com o passo a passo e leia os scripts.
- **Refazer (recomendado para fixar):** crie uma cena nova com outro nome (por exemplo `lab_treino.tscn`) e monte tudo do zero seguindo os passos. Na hora de salvar, use nomes diferentes dos que já existem para não sobrescrever.

Os exercícios e o desafio final são seus de qualquer jeito.

> Os nomes do editor aparecem em português, com o nome em inglês entre parênteses, porque a tradução pode variar.

---

## Antes de começar

1. Baixe esta branch no Windows:
   ```bash
   cd C:\Projetos\dino-vale
   git fetch
   git switch bloco-1/fundamentos
   ```
2. Abra o projeto na Godot (`C:\Ferramentas\Godot_v4.8-stable_win64`).
3. No painel **Sistema de Arquivos (FileSystem)**, abra `scenes/estudo/`: os scripts estão lá.

> No topo do editor, o menu **Depurar (Debug) > Formas de Colisão Visíveis (Visible Collision Shapes)** desenha as colisões quando o jogo roda. Deixe ligado durante o bloco.

---

## Lição 1 — Nós e cenas

### Conceitos

- **Nó (Node):** a peça básica. Cada nó faz uma coisa: `MeshInstance3D` desenha um modelo, `Camera3D` é uma câmera, `DirectionalLight3D` é o sol.
- **Árvore de cena:** nós dentro de nós. O filho herda a posição do pai (mover o pai move os filhos).
- **Cena (`.tscn`):** uma árvore salva em arquivo. Uma cena pode virar peça de outra cena (isso se chama **instanciar**). O dino vai ser uma cena; o mundo vai ser uma cena que contém dinos.
- **Transformação:** posição, rotação e escala de um nó 3D, editadas no **Inspetor (Inspector)**. Na Godot, **Y é para cima** e a unidade é o metro.

### Passo a passo

1. **Cena > Nova Cena (Scene > New Scene)** → **Cena 3D (3D Scene)**. A raiz vira um `Node3D`. Renomeie para `Lab` (duplo clique no nome).
2. **Chão:** com `Lab` selecionado, clique no **+** (Adicionar Nó Filho, Add Child Node) e procure `StaticBody3D`. Renomeie para `Floor`.
   - Dentro de `Floor`, adicione um `CollisionShape3D`. No Inspetor, em **Shape**, escolha **Novo BoxShape3D (New BoxShape3D)**, clique nele e ponha **Size** = `20, 1, 20`.
   - Dentro de `Floor`, adicione um `MeshInstance3D`. Em **Mesh**, escolha **Novo BoxMesh (New BoxMesh)** e ponha **Size** = `20, 1, 20`.
   - Selecione `Floor` e, em **Transform > Position**, ponha `Y = -0.5`. Assim o topo do chão fica exatamente na altura 0.
   - *Por que dois filhos?* A forma de colisão é o que a física enxerga; a malha é o que o jogador enxerga. São coisas separadas na Godot (e às vezes diferentes de propósito: um dino detalhado pode ter uma colisão simples).
3. **Sol:** adicione um `DirectionalLight3D` como filho de `Lab`. Em **Transform > Rotation**, ponha `X = -50`, `Y = 30`. Em **Shadow (Sombra)**, ligue **Enabled**.
4. **Céu:** adicione um `WorldEnvironment`. Em **Environment**, escolha **Novo Environment**. Dentro dele: **Background > Mode = Sky**, **Sky > Novo Sky**, e no Sky, **Sky Material > Novo ProceduralSkyMaterial**.
5. **Câmera:** adicione um `Camera3D`. **Position** = `0, 8, 12`; **Rotation** `X = -30`. Para ver o que ela vê, marque a caixa **Pré-visualização (Preview)** no topo da viewport com a câmera selecionada.
6. Salve com **Ctrl+S** como `scenes/estudo/lab.tscn`.
7. Aperte **F5** (rodar o projeto). A Godot pergunta qual é a cena principal: escolha **Selecionar Atual (Select Current)**. Você deve ver o chão iluminado sob o céu.

> **F5** roda a cena principal do projeto; **F6** roda só a cena aberta no momento. Você vai usar muito o F6 para testar peças isoladas.

A árvore deve estar assim:

```
Lab (Node3D)
├── Floor (StaticBody3D)
│   ├── CollisionShape3D
│   └── MeshInstance3D
├── DirectionalLight3D
├── WorldEnvironment
└── Camera3D
```

---

## Lição 2 — Primeiro script: o cubo que gira

Abra `scenes/estudo/spinning_cube.gd` e leia com calma: os comentários explicam cada linha.

### Conceitos

- **`extends MeshInstance3D`:** o script *estende* um tipo de nó. Ele ganha tudo que um `MeshInstance3D` já sabe fazer, mais o que você escrever.
- **Tipagem:** `var _elapsed: float = 0.0` diz que a variável é sempre um número decimal. Se você errar o tipo, o editor avisa *antes* de rodar. Regra do projeto: tipagem sempre.
- **`_ready()`:** roda **uma vez**, quando o nó entra na árvore. Bom para guardar valores iniciais.
- **`_process(delta)`:** roda **todo quadro**. `delta` é quanto tempo passou desde o quadro anterior (≈ 0,016 s a 60 FPS). Multiplicar velocidades por `delta` faz o jogo andar igual em PCs rápidos e lentos.
- **`@export`:** mostra a variável no Inspetor. Você ajusta valores sem mexer no código, e cada cópia do cubo pode ter valores diferentes.
- **`##`:** comentário de documentação. Aparece quando você passa o mouse sobre a variável no Inspetor.

### Passo a passo

1. **Cena > Nova Cena** → **Outro Nó (Other Node)** → `MeshInstance3D`. Renomeie para `SpinningCube`.
2. Em **Mesh**, **Novo BoxMesh**.
3. Arraste `spinning_cube.gd` do Sistema de Arquivos para cima do nó `SpinningCube` (ou: Inspetor, campo **Script**, **Carregar**).
4. Salve como `scenes/estudo/spinning_cube.tscn` (mesmo nome do script, regra do projeto).
5. Aperte **F6**: o cubo gira e flutua. (A tela fica escura porque essa cena não tem luz nem câmera de propósito; a Godot cria uma câmera padrão.)
6. Volte para `lab.tscn`. Arraste `spinning_cube.tscn` do Sistema de Arquivos para dentro de `Lab` na árvore. Posicione em `4, 1.5, 0`.
7. Com a instância selecionada, mude **Spin Speed Degrees** no Inspetor para `360` e rode com F5.

### Exercícios

1. Faça duas cópias do cubo no laboratório (Ctrl+D), uma girando para cada lado (velocidade negativa).
2. Adicione um `@export var pulse_amount: float = 0.0` e faça o cubo "pulsar" mudando `scale` com `sin()`, como a flutuação faz com `position.y`.

---

## Lição 3 — Física e cenas instanciáveis

Leia `falling_box.gd` e `box_spawner.gd`.

### Conceitos

- **Os três corpos físicos principais:**
  - `StaticBody3D`: não se move (chão, paredes, rochas).
  - `RigidBody3D`: a física move por você (caixas, pedras rolando, um ovo caindo).
  - `CharacterBody3D`: *você* move por código, e a física só impede atravessar paredes. É o que o jogador e os dinos vão usar no Bloco 2.
- **Jolt Physics:** o motor de física que o projeto usa (já está configurado). Mais estável e rápido que o antigo.
- **`_physics_process(delta)`:** roda num ritmo fixo (60×/s), separado dos quadros desenhados. Movimento e física ficam aqui; visual fica no `_process`.
- **`class_name FallingBox`:** registra o tipo no projeto inteiro. Outro script pode perguntar `if body is FallingBox`.
- **`PackedScene` e `instantiate()`:** uma cena salva é uma "receita". `instantiate()` cria uma cópia nova e independente. É assim que o jogo vai gerar dinos selvagens.
- **`queue_free()`:** apaga o nó com segurança no fim do quadro. A caixa que cai do mapa se apaga sozinha, senão ficaria caindo para sempre e gastando processamento.

### Passo a passo

1. **Nova Cena** → **Outro Nó** → `RigidBody3D`. Renomeie para `FallingBox`.
2. Filhos: um `CollisionShape3D` com **Novo BoxShape3D**, e um `MeshInstance3D` com **Novo BoxMesh** (os dois com o tamanho padrão de 1 m).
3. Ponha o script `falling_box.gd` em `FallingBox`. Salve como `scenes/estudo/falling_box.tscn`.
4. **Teste manual:** no `lab.tscn`, arraste `falling_box.tscn` duas vezes para dentro de `Lab`, com posições `0, 5, 0` e `0.3, 7, 0`. Aperte F5: elas caem e uma tomba sobre a outra. Depois **apague essas duas** (o gerador vai criar as próximas).
5. **Gerador:** **Nova Cena** → **Outro Nó** → `Marker3D`. Renomeie para `BoxSpawner`, coloque o script `box_spawner.gd`, salve como `scenes/estudo/box_spawner.tscn`.
6. Com `BoxSpawner` selecionado, arraste `falling_box.tscn` para o campo **Box Scene** no Inspetor. Salve.
7. Instancie `box_spawner.tscn` dentro de `Lab`, na posição `0, 6, 0`.

Ainda não dá para testar: falta dizer qual tecla dispara o gerador. Isso é a lição 4.

---

## Lição 4 — Input Map: ações, não teclas

### Conceitos

O código nunca pergunta "apertou Espaço?". Ele pergunta "apertou a **ação** `spawn_box`?". Quem decide que `spawn_box` é Espaço é o **Mapa de Entrada (Input Map)** do projeto.

Por que isso importa:
- O jogador vai poder trocar as teclas nas opções sem mexer no código.
- Uma ação pode ter várias teclas ao mesmo tempo: teclado, botão do controle, clique do mouse.
- No co-op, cada jogador vai ter seu dispositivo, e as ações continuam as mesmas.

### Passo a passo

1. **Projeto > Configurações do Projeto > Mapa de Entrada (Project > Project Settings > Input Map)**.
2. A ação `spawn_box` já está lá, ligada à tecla **Espaço**. Eu registrei pela própria Godot (as linhas novas na seção `[input]` do `project.godot`) para o código já funcionar. Confira que ela aparece.
3. Aperte **F5** e aperte Espaço algumas vezes: caixas caem em pontos sorteados em volta do gerador.

### Exercícios

1. Na ação `spawn_box`, clique no **+** e adicione o **botão esquerdo do mouse**. Rode: as duas formas funcionam, sem mudar uma linha de código.
2. Crie uma ação nova chamada `reset_lab` ligada à tecla **R**. Vai ser usada no desafio final.

---

## Lição 5 — Sinais e Autoload

Leia `drop_zone.gd`, `lab_stats.gd`, `lab_hud.gd` e `lab.gd`, nessa ordem.

### Conceitos

- **Sinal (signal):** um aviso que um nó emite ("uma caixa entrou em mim"), sem saber quem está ouvindo. Quem se interessa **conecta** o sinal a uma função sua.
- **Regra do projeto:** *para baixo chama função, para cima emite sinal.* O pai pode mandar no filho (chamar funções dele). O filho só avisa, e quem decide o que fazer é o pai. Isso deixa cada peça independente e reaproveitável.
- **Autoload:** um script que a Godot cria sozinha ao abrir o jogo e que fica vivo o tempo todo, acessível de qualquer lugar pelo nome (`LabStats`). Está em **Projeto > Configurações do Projeto > Globais > Autoload (Globals > Autoload)**; eu já registrei, confira lá.
- **Estado central:** quem guarda o número de caixas é o `LabStats`, e **só ele**. A interface não conta nada, só mostra o que o `LabStats` avisa. No jogo, vida, inventário e vínculo com os dinos vão seguir esse padrão, porque é esse lugar único que o multiplayer vai sincronizar.
- **Nome único na cena (`%`):** `%CounterLabel` acha o nó marcado como único, esteja onde estiver na cena. Se você reorganizar a árvore, o código não quebra.

O caminho de uma caixa até o número na tela:

```
Espaço ─► BoxSpawner cria FallingBox
             │
             ▼
   caixa entra na DropZone ─► sinal box_entered
                                   │
                                   ▼
                Lab ouve e chama LabStats.register_box()
                                   │
                                   ▼
                  LabStats emite boxes_changed(total)
                                   │
                                   ▼
                    LabHud ouve e atualiza o texto
```

### Passo a passo

1. **Zona:** **Nova Cena** → **Outro Nó** → `Area3D`. Renomeie para `DropZone`. Filho `CollisionShape3D` com **BoxShape3D** de **Size** `6, 2, 6`. Script `drop_zone.gd`. Salve como `scenes/estudo/drop_zone.tscn`.
2. Instancie em `Lab`, posição `0, 1, 0`. **O nome tem que ficar `DropZone`**, porque o `lab.gd` procura por `$DropZone`.
3. **Interface:** **Nova Cena** → **Outro Nó** → `CanvasLayer`. Renomeie para `LabHud`. Filho `Label` renomeado para `CounterLabel`.
   - Clique com o botão direito em `CounterLabel` → **Acessar como Nome Único (Access as Unique Name)**. Aparece um **%** ao lado do nome.
   - No Inspetor do Label, em **Theme Overrides > Font Sizes**, ponha `32`. Arraste o Label um pouco para longe do canto na viewport 2D.
   - Script `lab_hud.gd` em `LabHud`. Salve como `scenes/estudo/lab_hud.tscn`.
4. Instancie `lab_hud.tscn` em `Lab`.
5. Por fim, coloque `lab.gd` no nó raiz `Lab` e salve.
6. **F5**, Espaço algumas vezes: o contador sobe a cada caixa que cai na zona.
7. Selecione a `DropZone` na árvore e abra a aba **Nó (Node)** ao lado do Inspetor: lá aparecem todos os sinais que ela tem, inclusive o seu `box_entered`.

A árvore final do laboratório:

```
Lab (Node3D)                      ← lab.gd
├── Floor (StaticBody3D)
│   ├── CollisionShape3D
│   └── MeshInstance3D
├── DirectionalLight3D
├── WorldEnvironment
├── Camera3D
├── SpinningCube                  ← instância de spinning_cube.tscn
├── BoxSpawner                    ← instância de box_spawner.tscn
├── DropZone                      ← instância de drop_zone.tscn
└── LabHud                        ← instância de lab_hud.tscn
```

---

## Desafio final

Use a ação `reset_lab` (tecla R) que você criou na lição 4:

1. Ao apertar R, o contador volta a zero. *Dica:* em `lab.gd`, crie um `_unhandled_input` igual ao do `box_spawner.gd` e chame `LabStats.reset()`.
2. **Extra:** ao apertar R, as caixas também somem. *Dica:* percorra `get_children()` e chame `queue_free()` em quem `is FallingBox`.

Repare que você não precisa mexer na interface: ela já ouve o `boxes_changed`, e o `reset()` emite esse sinal.

---

## Entregando o bloco

Quando terminar os exercícios e o desafio:

```bash
git add scenes/estudo project.godot
git commit -m "Resolve exercícios do Bloco 1"
git push
```

Eu reviso no pull request antes de juntar na `main`.

> Na primeira vez que você salvar as cenas no editor, a Godot acrescenta um `uid="uid://..."` no cabeçalho de cada `.tscn`. É normal: é um identificador que permite mover arquivos sem quebrar as referências.

## Glossário rápido

| Termo | O que é |
| --- | --- |
| Nó | Peça básica com uma função (desenhar, colidir, iluminar...) |
| Cena | Árvore de nós salva num `.tscn`, reutilizável |
| Instanciar | Usar uma cena como peça dentro de outra (ou criar cópias por código) |
| Inspetor | Painel onde se editam as propriedades do nó selecionado |
| `delta` | Segundos desde o último quadro; deixa a velocidade independente do FPS |
| `@export` | Variável editável no Inspetor |
| Sinal | Aviso emitido por um nó; outros conectam funções a ele |
| Autoload | Nó global criado pela Godot ao iniciar, acessível pelo nome |
| Input Map | Tabela de ações do projeto e as teclas/botões de cada uma |

> A pasta `scenes/estudo/` é de estudo: ela sai do projeto quando não servir mais de referência (ver `docs/decisoes.md`).
