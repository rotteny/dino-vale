# Convenções de código — Dino Vale

Baseadas no guia de estilo oficial da Godot, com algumas escolhas do projeto.

## Idioma

- **Código em inglês** (nomes de classes, variáveis, funções, sinais, arquivos): combina com a API da Godot e com os tutoriais.
- **Comentários, documentação e textos de commit em português.**
- Textos que o jogador vê ficam fora do código (arquivos de tradução), para no futuro ter português e inglês.

## Nomes

| O quê | Padrão | Exemplo |
| --- | --- | --- |
| Arquivos e pastas | snake_case | `dino_tamer.gd`, `scenes/dinos/` |
| Classes (`class_name`) | PascalCase | `class_name DinoSpecies` |
| Nós na árvore da cena | PascalCase | `Player`, `CameraPivot` |
| Funções e variáveis | snake_case | `func feed(amount: int)` |
| Membros privados | prefixo `_` | `var _bond_level := 0` |
| Constantes e enums | CONSTANT_CASE / PascalCase | `const MAX_HERD := 20`, `enum Diet { HERBIVORE, CARNIVORE }` |
| Sinais | verbo no passado | `signal tamed(by_player)`, `signal starved` |

## Regras

1. **Tipagem sempre:** `var health: int = 100`, `func attack(target: Dino) -> void`. Use `:=` quando o tipo for óbvio.
2. **Uma cena, um script, mesmo nome:** `scenes/dinos/triceratops.tscn` + `triceratops.gd`.
3. **Dados não ficam no código:** atributos de espécies, receitas e dietas vão em Resources (`.tres`) dentro de `data/`.
4. **Comunicação entre nós:** para baixo chama função; para cima emite sinal. Evite `get_parent()` encadeado.
5. **`@export` para o que se ajusta no editor** (velocidade, alcance, dano), em vez de números soltos no código.
6. **`_physics_process` para movimento e física; `_process` só para o que é visual.**
7. **Funções curtas, um propósito cada.** Se precisar de comentário para explicar o bloco, ele provavelmente vira uma função.
8. **Multiplayer em mente desde já:** estado importante do jogo (vida, inventário, vínculo) em um lugar só, nunca duplicado em vários nós.

## Ordem dentro de um script

1. `class_name` e `extends`
2. Comentário de documentação (`##`)
3. Sinais
4. Enums e constantes
5. Variáveis `@export`
6. Variáveis públicas, depois privadas
7. Variáveis `@onready`
8. Funções da engine (`_ready`, `_process`, `_physics_process`, `_input`)
9. Funções públicas, depois privadas

## Commits

Mensagens curtas, em português, no imperativo: `Adiciona câmera em terceira pessoa`, `Corrige colisão do Triceratops`.
