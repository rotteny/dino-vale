#!/usr/bin/env node
// Cliente do BotBridge (sem dependências).
//   node tools/bot/bot.js <porta> '<json>'         um comando
//   node tools/bot/bot.js <porta> arquivo.jsonl    comandos em sequência, uma resposta por linha
"use strict";
const fs = require("fs");
const net = require("net");

const TIMEOUT_MS = 180000;

const [port, input] = process.argv.slice(2);
if (!port || !input) {
  console.error("uso: node bot.js <porta> '<json>' | <porta> <arquivo.jsonl>");
  process.exit(2);
}

function readCommands(source) {
  const text = source.trim().startsWith("{") ? source : fs.readFileSync(source, "utf8");
  return text
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => line && !line.startsWith("//"))
    .map((line, index) => ({ id: index + 1, ...JSON.parse(line) }));
}

const commands = readCommands(input);
const socket = net.connect(Number(port), "127.0.0.1");
let buffer = "";
let next = 0;
let failed = false;

function finish(code) {
  socket.end();
  process.exitCode = code;
}

function sendNext() {
  if (next >= commands.length) {
    finish(failed ? 1 : 0);
    return;
  }
  socket.write(JSON.stringify(commands[next++]) + "\n");
}

socket.setEncoding("utf8");
socket.setTimeout(TIMEOUT_MS, () => {
  console.error("sem resposta do jogo");
  socket.destroy();
  process.exitCode = 2;
});
socket.on("connect", sendNext);
socket.on("data", (chunk) => {
  buffer += chunk;
  let end;
  while ((end = buffer.indexOf("\n")) >= 0) {
    const line = buffer.slice(0, end);
    buffer = buffer.slice(end + 1);
    console.log(line);
    if (!JSON.parse(line).ok) failed = true;
    sendNext();
  }
});
socket.on("error", (error) => {
  console.error("conexão: " + error.message);
  process.exitCode = 2;
});
socket.on("close", () => {
  if (next < commands.length && !process.exitCode) process.exitCode = 2;
});
