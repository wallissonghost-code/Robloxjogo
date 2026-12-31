# Pesca Proibida (nome provisório)

Jogo de pesca para Roblox: pesque no lago, venda os peixes e compre as 12 varas do Seu Tião. Quanto mais cara a vara, maior a sorte. Varas e preços ficam em `src/shared/Rods.lua`; peixes e chances, em `src/shared/Catches.lua`.

## Estrutura

- `src/server/`: código do servidor.
- `src/client/`: código do cliente.
- `src/shared/`: módulos compartilhados.
- `default.project.json`: projeto Rojo.
- `.github/workflows/publish-roblox.yml`: publicação automática existente.

## Interface e inventário

- `src/client/`: `Hotbar`, `Backpack` (mochila), `Shop`, `FishButton` (botão contextual), `Feedback` e `Layout` (posições por tamanho de tela).
- `src/shared/IconData.lua`: ícones vetoriais numa grade de 24x24, desenhados por `src/client/Icon.lua`.
- `src/shared/Inventory.lua`: regras dos 5 slots; o servidor decide e salva.
- `src/shared/FishingAreas.lua`: áreas de pesca são cilindros com a etiqueta `AreaDePesca` sobre a água. O cliente mostra o botão e o servidor valida com a mesma regra, confirmando a água no terreno.

## Publicação

Um push em `main` que altere `src/**` ou `default.project.json` aciona o GitHub Actions, que compila o projeto pelo Rojo e publica no Roblox usando a configuração e o secret existentes. Também é possível executar o workflow manualmente.

O projeto anterior foi preservado na branch `backup/prefeito-vs-chat-2026-12-31`.
