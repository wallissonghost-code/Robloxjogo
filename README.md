# Prefeito vs. Chat: Cidade do Caos

Jogo 3D de construção e administração de cidade no Roblox, pensado para transmissões no TikTok LIVE.
O jogador é o prefeito e precisa levar a cidade a **1.000 habitantes**; os espectadores poderão
ajudar ou sabotar por meio de eventos externos.

Projeto Rojo com publicação automática pelo GitHub Actions (`.github/workflows/publish-roblox.yml`,
inalterado): todo push em `main` que mexa em `src/**` ou `default.project.json` é compilado e publicado.

## Estado da primeira fase

| Sistema | Situação |
|---|---|
| Mapa plano 2.048 × 2.048 studs, terreno verde low-poly, grade lógica 256 × 256 (células de 8 studs) | Implementado |
| Estrada de acesso inicial (borda sul → prefeitura) e prefeitura inicial | Implementado |
| Câmera aérea (pan, zoom, rotação; mouse, teclado e toque) e alternância para terceira pessoa | Implementado |
| Posicionamento com pré-visualização, rotação, demolição, validação e melhoria de nível | Implementado |
| Estradas em "L" por arraste/toques e conectividade construção ↔ malha viária | Implementado |
| Construções: estrada, residência, comércio, indústria, usina, reservatório, prefeitura | Implementado |
| Economia: saldo inicial $50.000, impostos, custos, manutenção, empregos | Implementado |
| População condicionada a moradia, empregos, energia, água e aprovação | Implementado |
| Integridade (degrada com saldo negativo, recupera com manutenção em dia) | Implementado |
| Interface responsiva (vertical e horizontal), histórico, inspetor, velocidade/pausa | Implementado |
| População visual separada da simulada (bonecos em pool, movidos em lote) | Implementado |
| Salvamento da cidade (DataStore) | Implementado, depende de API Services ligadas |
| Pipeline de eventos externos + painel de testes do desenvolvedor | Implementado (somente fonte de teste) |
| Conexão real com o TikTok LIVE | **Pendente** |
| CitizenService (perfis individuais), MemoryService, DisasterService, EmergencyService | **Preparados, não implementados** |

Os serviços marcados como preparados têm `Implemented = false` e métodos que retornam
"não implementado"; nenhum deles altera a simulação.

## Como jogar (prefeito)

- **PC:** WASD/setas movem a câmera, Q/E giram, roda do mouse dá zoom, botão direito gira, botão do meio arrasta.
  Clique para construir, arraste com a ferramenta Estrada, `R` gira, `Esc` cancela, `C` alterna a câmera.
- **Celular/tablet:** um dedo arrasta, pinça dá zoom, dois dedos giram. Toque posiciona e ✓ confirma;
  na estrada, o 1º toque marca o início e o 2º o fim.
- Toque/clique em uma construção (ferramenta 🔍) para ver nível, integridade, estado, consumo e melhorar/demolir.
- O chip de velocidade alterna pausa / 1x / 2x / 4x.
- O primeiro jogador do servidor é o prefeito; os demais são espectadores.

## Arquitetura

```
src/
  shared/                      ReplicatedStorage.Shared
    Config/                    TODO o balanceamento (Game, Buildings, Economy, Population, LiveEvents, Client)
    Sim/GridMath.lua           grade, footprints, rotação, caminhos de estrada, conectividade (puro)
    Sim/CityRules.lua          energia/água, população, aprovação, orçamento, integridade (puro)
    BuildingModels.lua         modelos low-poly procedurais (servidor e pré-visualização)
    Net.lua, Format.lua
  server/                      ServerScriptService.GameServer (autoridade da simulação)
    Services/
      GridService  BuildingService  RoadService  EconomyService  PopulationService
      UtilityService  SimulationService (relógio + tick agrupado)  EventService (histórico)
      LiveIntegrationService  PersistenceService  MayorService  MapService  RemoteService
      CitizenService  MemoryService  DisasterService  EmergencyService   (preparados)
  client/                      StarterPlayerScripts.GameClient
    CityMirror  CameraController  BuildController  CrowdRenderer  Atmosphere
    UI/ Hud  BuildBar  Inspector  DevPanel  Theme
```

- O cliente só desenha e envia pedidos (`CityRequest`); o servidor valida tipos, permissão,
  frequência (token bucket), espaço, saldo e regras, e devolve o resultado.
- A simulação roda em **um único laço** que avança 1 hora de jogo por tick (3 s reais em 1x):
  utilidades → população/aprovação → economia → integridade diária → envio dos indicadores.
- A população é um número agregado; o cliente desenha no máximo 40 bonecos (18 no celular),
  1 a cada 20 moradores, reaproveitados e movidos com `BulkMoveTo` a 12 Hz.

## Eventos externos (TikTok LIVE — preparação)

Formato aceito por `LiveIntegrationService:Submit(evento, contexto)`:

```lua
{
  eventId = "abc-123",        -- único; duplicados são ignorados por 15 min
  viewerId = "viewer-42",
  displayName = "Nome",       -- higienizado e filtrado pelo TextService antes de exibir
  eventType = "DOACAO",       -- ver Config/LiveEvents.lua
  giftValue = 10,             -- 0..100000
  timestamp = 1767225600,     -- unix, até 24 h de diferença
}
```

Proteções: autenticação por fonte (`RegisterSource`), validação de esquema, deduplicação,
limite por espectador (3 a cada 10 s), intervalo entre sabotagens do mesmo tipo (20 s),
fila limitada (100) processada a cada 0,5 s, novas tentativas (2) e lista de descartados.

Tipos disponíveis (todos usam sistemas já funcionais): Doação, Apoio popular, Turbo nas usinas,
Apagão, Seca, Desvio de verba, Protesto.

**Painel de testes:** botão 🧪 DEV (visível só no Studio, para o dono do jogo ou IDs em
`Config.LiveEvents.DeveloperUserIds`). Permite enviar eventos, repetir o último ID (testa
duplicados) e mandar rajadas (testa limites). O servidor confere a permissão a cada envio.

**Integração real (pendente):** o Roblox não recebe conexões externas diretamente. Caminhos a
avaliar depois de verificar as regras do TikTok e do Roblox: um serviço externo que receba os
eventos da LIVE por um método permitido e os entregue ao jogo (por exemplo, publicando em um
tópico via Open Cloud Messaging e o jogo assinando com `MessagingService`), registrado com
`LiveIntegrationService:RegisterSource("nome", autenticador)` e com assinatura/segredo no payload.

## Validação

Sem dependências externas (só Python 3):

```bash
python3 tools/luau_check.py          # sintaxe, globais desconhecidas, requires, chamadas entre serviços
python3 tests/test_rules.py          # regras puras + simulação de balanceamento (meta de 1.000 habitantes)
python3 tests/test_integration.py    # servidor + cliente reais rodando sobre APIs do Roblox simuladas
```

O workflow `validate.yml` roda esses três passos a cada push/PR (separado da publicação).
O simulador do Roblox em `tools/roblox_mock.py` é propositalmente mínimo: física, renderização,
rede, DataStore e filtro de texto reais **precisam ser conferidos no Studio**.

### Checklist no Roblox Studio

- [ ] Câmera aérea e terceira pessoa (PC e emulador de celular, vertical e horizontal).
- [ ] Posição do cursor x célula da grade (inclusive com a barra superior do Roblox).
- [ ] Orientação dos telhados (WedgePart) e aparência geral dos modelos.
- [ ] Gestos de toque (arrastar, pinça, girar) sem conflito com os toques de construção.
- [ ] Salvamento: ativar *Game Settings → Security → Enable Studio Access to API Services*.
- [ ] Filtro de nomes de espectadores (TextService) em servidor publicado.
- [ ] Desempenho com centenas de construções e estradas no celular.
