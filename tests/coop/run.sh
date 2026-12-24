#!/bin/bash
# Teste de co-op: um host e um cliente headless no mesmo PC. Detalhes no cabeçalho de coop.gd.
# uso: GODOT=<godot_console> bash tests/coop/run.sh <porta> [blocos separados por vírgula]
# Saves e opções vão para uma pasta temporária (COOP_TMP); nada do jogador é tocado.
G=${GODOT:-C:/Ferramentas/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe}
W=$(cd "$(dirname "$0")/../.." && (pwd -W 2>/dev/null || pwd))
PORT=${1:-24700}
T=${COOP_TMP:-$(mktemp -d)}
command -v cygpath >/dev/null && T=$(cygpath -m "$T")
T=$T/run_$PORT; rm -rf "$T"; mkdir -p "$T/h" "$T/c"
export COOP_ONLY=$2
# Encerra host e cliente em qualquer saída, inclusive se o script for interrompido: o `exec`
# abaixo faz $h e $c serem o próprio timeout, que repassa o sinal para a Godot.
h=; c=
cleanup() { kill $h $c 2>/dev/null; wait $h $c 2>/dev/null; }
trap cleanup EXIT
trap 'exit 130' INT TERM HUP
( export APPDATA=$T/h DINO_VALE_SAVE=$T/h/save.json DINO_VALE_SETTINGS=$T/h/set.cfg
  exec timeout 900 "$G" --headless --path "$W" -s tests/coop/coop.gd -- --role=host --port=$PORT > "$T/host.txt" 2>&1 ) &
h=$!
sleep 4
( export APPDATA=$T/c DINO_VALE_SAVE=$T/c/save.json DINO_VALE_SETTINGS=$T/c/set.cfg
  exec timeout 900 "$G" --headless --path "$W" -s tests/coop/coop.gd -- --role=client --port=$PORT > "$T/client.txt" 2>&1 ) &
c=$!
wait $h
# O cliente é sempre morto, e morrendo a Godot despeja vazamentos como ERROR: o julgamento usa a
# cópia do log de antes disso.
cp "$T/client.txt" "$T/client_run.txt"
kill $c 2>/dev/null; wait $c
h=; c=
grep -E "^(ok|FALHA|info|===|RESULT|TIMEOUT|NOWORLD)|SCRIPT ERROR|^ERROR|   at:" "$T/host.txt"
echo "--- client"; grep -E "ERROR|NOWORLD|   at:" "$T/client_run.txt" | sort | uniq -c | head -30
echo "--- logs em $T"
# Falha se houver FALHA, erro em qualquer um dos dois ou se não chegar ao fim. O único erro
# esperado é o host recusando o RPC que o cliente manda no jogador do host (teste de segurança).
# "resources still in use at exit" é a engine fechando, depois de o teste acabar.
ERRORS=$(grep -hE "SCRIPT ERROR|^ERROR|TIMEOUT" "$T/host.txt" "$T/client_run.txt" |
	grep -vE "RPC '_report_fall' is not allowed|resources still in use at exit")
grep -q "^RESULT .* fails=0$" "$T/host.txt" && [ -z "$ERRORS" ]
