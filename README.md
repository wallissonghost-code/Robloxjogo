# Roblox Game

Projeto base limpo, pronto para um novo jogo no Roblox. Contém apenas uma plataforma, um ponto de nascimento e os pontos de entrada do código.

## Estrutura

- `src/server/`: código do servidor.
- `src/client/`: código do cliente.
- `src/shared/`: módulos compartilhados.
- `default.project.json`: projeto Rojo.
- `.github/workflows/publish-roblox.yml`: publicação automática existente.

## Publicação

Um push em `main` que altere `src/**` ou `default.project.json` aciona o GitHub Actions, que compila o projeto pelo Rojo e publica no Roblox usando a configuração e o secret existentes. Também é possível executar o workflow manualmente.

O projeto anterior foi preservado na branch `backup/prefeito-vs-chat-2026-12-31`.
