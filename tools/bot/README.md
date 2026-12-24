# API para a IA jogar (BotBridge)

Só existe em build de depuração (editor ou binário debug) e só liga com `--bot-port`. Escuta apenas em `127.0.0.1`.

## Abrir o jogo

```
godot --path . -- --bot-port=8765
```

Os argumentos depois de `--` são do jogo. Dá para somar `--host`, `--join=...` e `--name=...`.
Com janela, o jogo prende o mouse como para um jogador.

## Mandar comandos

```
node tools/bot/bot.js 8765 '{"cmd":"state"}'
node tools/bot/bot.js 8765 passeio.jsonl
```

Exemplo de `passeio.jsonl` (no PowerShell, prefira o arquivo ao JSON na linha de comando, por causa das aspas):

```
{"cmd":"ui"}
{"cmd":"tap","action":"ui_cancel"}
{"cmd":"click_ui","path":"/root/MainMenu/..."}
{"cmd":"click_ui","text":"Jogar"}
{"cmd":"wait","seconds":3}
{"cmd":"look","yaw":90,"pitch":-10}
{"cmd":"move","x":0,"y":1,"seconds":2,"sprint":true}
{"cmd":"tap","action":"jump"}
{"cmd":"state"}
```

Cada linha é um pedido; a resposta é `{"id":N,"ok":true,"result":{...}}` ou `{"id":N,"ok":false,"error":"..."}`.
Um comando só responde quando termina, e o próximo espera.

## Comandos

| cmd | campos | o que faz |
| --- | --- | --- |
| `actions` | | lista as ações do InputMap |
| `press` / `release` | `action`, `strength` | aperta e mantém / solta |
| `tap` | `action` | toque curto |
| `hold` | `action`, `seconds` | segura pelo tempo e solta |
| `move` | `x` (direita), `y` (frente), `seconds`, `sprint` | anda |
| `look` | `yaw` (direita +), `pitch` (cima +), em graus | gira a câmera (também posicionando construção; recusado com menu aberto ou morto) |
| `wait` | `seconds` ou `frames` | espera |
| `state` | `radius`, `limit` | jogador, inventário e o que há perto (`bearing` = quanto girar no `look`) |
| `ui` | | cena, painéis abertos, botões e textos visíveis |
| `click_ui` | `text` ou `path` | foca o botão e aperta `ui_accept` |
| `screenshot` | `path` absoluto `.png` | só com janela |
| `quit` | | salva e fecha o jogo |

## Limites

- Cada ação é injetada sozinha: uma tecla que no teclado vale por duas ações (ex.: Esc) precisa das duas.
- Posicionamento do ponteiro do mouse (arrastar, clicar em um ponto) não existe: as telas são usadas como num controle.
- Se o cliente desconectar, tudo que estava apertado é solto.
