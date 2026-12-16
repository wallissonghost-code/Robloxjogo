#!/usr/bin/env python3
"""
Teste de fumaça de ponta a ponta: executa os scripts REAIS do servidor e do cliente
(src/) no mini-interpretador com APIs do Roblox simuladas (tools/roblox_mock.py).

Cobre: inicialização de todos os serviços, prefeito, construção/estrada/demolição/
melhoria com validação do servidor, conectividade, energia/água, crescimento
populacional, economia, eventos externos (fila, duplicados, limites, permissões),
salvamento/carregamento e a montagem/atualização da interface do cliente.

Limitações: física, renderização, rede real, filtros de texto e DataStore reais
não são reproduzidos. A validação final é no Roblox Studio.

Uso: python3 tests/test_integration.py [--verbose]
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from luau_interp import LuaTable, tbl, to_py  # noqa: E402
from roblox_mock import World  # noqa: E402

VERBOSE = "--verbose" in sys.argv
failures = 0


def check(cond, msg):
    global failures
    if not cond:
        failures += 1
        print("FALHOU:", msg)
    elif VERBOSE:
        print("ok:", msg)


def boot(datastore=None):
    w = World(ROOT)
    if datastore is not None:
        w.datastore = datastore
    w.run_script(w.find_path("ServerScriptService", "GameServer"))
    return w


def service(w, name):
    path = os.path.join(ROOT, "src", "server", "Services", name + ".lua")
    return w.interp.module_cache[os.path.abspath(path)]


def client_module(w, rel):
    return w.interp.module_cache[os.path.abspath(os.path.join(ROOT, "src", "client", rel))]


def call(w, obj, method, *args):
    return w.interp.call(obj.get(method), [obj, *args])


def request(w, player, action, payload):
    remote = w.find_path("ReplicatedStorage", "Remotes", "CityRequest")
    arg = tbl(payload) if isinstance(payload, dict) else payload
    res = w.interp.call(remote.props["OnServerInvoke"], [player, action, arg])[0]
    w.sched.flush()
    w.sched.clock += 0.2  # respeita o limite de frequência
    return res.get("Ok"), res.get("Message")


def dev(w, player, action, payload):
    remote = w.find_path("ReplicatedStorage", "Remotes", "DevRequest")
    res = w.interp.call(remote.props["OnServerInvoke"], [player, action, payload])[0]
    w.sched.flush()
    return res


def tick(w, hours=1):
    sim = service(w, "SimulationService")
    for _ in range(hours):
        call(w, sim, "TickHour")
        w.sched.flush()


# ------------------------------------------------------------------ servidor
w = boot()
check(not w.warnings, f"servidor inicia sem avisos {w.warnings}")
check(w.find_path("ReplicatedStorage", "Remotes", "CityRequest") is not None, "remotes criados")
ws = w.service("Workspace")
check(ws.find("Ground").props["Size"].X == 2048, "terreno 2048x2048")
roads_folder = ws.find("City").find("Roads")
check(len(roads_folder.children) == 134, f"estrada de acesso criada ({len(roads_folder.children)} células)")
bfolder = ws.find("City").find("Buildings")
check(len(bfolder.children) == 1 and bfolder.children[0].attrs.get("BuildingType") == "CityHall", "prefeitura inicial")

eco = service(w, "EconomyService")
check(eco.get("Balance") == 50000, "saldo inicial $50.000")

mayor = w.add_player(1001, "Prefeita", local=True)
check(mayor.attrs.get("IsMayor") is True, "primeiro jogador vira prefeito")
check(mayor.attrs.get("IsDeveloper") is True, "no Studio o prefeito é desenvolvedor")

# --- cliente
w.run_script(w.find_path("StarterPlayer", "StarterPlayerScripts", "GameClient"))
check(not w.warnings, f"cliente inicia sem avisos {w.warnings}")
gui = mayor.find("PlayerGui").find("CityHud")
check(gui is not None, "HUD criado")
mirror = client_module(w, "CityMirror.lua")
check(mirror.get("Ready") is True, "cliente recebeu o snapshot")
check(len(mirror.get("Buildings").d) == 1, "espelho do cliente tem a prefeitura")

# --- validações de construção
ok, msg = request(w, mayor, "place", {"Type": "House", "CX": 126.0, "CZ": 118.0, "Rot": 0.0})
check(ok is False and msg == "Espaço ocupado", f"não constrói sobre a prefeitura ({msg})")
ok, msg = request(w, mayor, "place", {"Type": "House", "CX": 255.0, "CZ": 10.0, "Rot": 0.0})
check(ok is False and msg == "Fora do mapa", f"não constrói fora do mapa ({msg})")
ok, msg = request(w, mayor, "place", {"Type": "CityHall", "CX": 10.0, "CZ": 10.0, "Rot": 0.0})
check(ok is False, f"prefeitura não pode ser construída ({msg})")
ok, msg = request(w, mayor, "place", {"Type": "House", "CX": 10.5, "CZ": 10.0, "Rot": 0.0})
check(ok is False, f"coordenada fracionária rejeitada ({msg})")
ok, msg = request(w, mayor, "place", "lixo")
check(ok is False, "payload inválido rejeitado")

# --- estrada horizontal z=124 de x=110 a x=146 (cruza a estrada de acesso em x=128)
ok, msg = request(w, mayor, "road", {"AX": 110.0, "AZ": 124.0, "BX": 146.0, "BZ": 124.0})
check(ok is True, f"estrada construída ({msg})")
check(eco.get("Balance") == 50000 - 36 * 25, f"cobrança só das células novas ({eco.get('Balance')})")
ok, msg = request(w, mayor, "road", {"AX": 110.0, "AZ": 124.0, "BX": 146.0, "BZ": 124.0})
check(ok is False, "estrada repetida não cobra de novo")

# --- utilidades e casas ao longo da estrada (z=125..)
placed = []
for t, cx, cz in [("PowerPlant", 110, 125), ("WaterTower", 114, 125)] + [("House", x, 125) for x in range(130, 146, 2)]:
    ok, msg = request(w, mayor, "place", {"Type": t, "CX": float(cx), "CZ": float(cz), "Rot": 0.0})
    check(ok is True, f"{t} em ({cx},{cz}): {msg}")
    placed.append(t)
# casa isolada (sem estrada)
ok, msg = request(w, mayor, "place", {"Type": "House", "CX": 50.0, "CZ": 50.0, "Rot": 1.0})
check(ok is True, "casa isolada construída")
blds = service(w, "BuildingService").get("Buildings")
isolated = [b for b in blds.d.values() if b.get("CX") == 50]
check(isolated and isolated[0].get("Connected") is False, "casa sem estrada fica desconectada")
check(isolated and isolated[0].get("Alert") is not None, "alerta visual de 'sem estrada'")

w.sched.flush()
util = service(w, "UtilityService")
totals = util.get("Totals")
check(totals.get("PowerSupply") == 160 and totals.get("WaterSupply") == 120, "usina e reservatório conectados produzem")
connected_houses = [b for b in blds.d.values() if b.get("Type") == "House" and b.get("Connected")]
check(len(connected_houses) == 8 and all(b.get("Status").get("Functional") for b in connected_houses), "casas conectadas funcionam")

pop = service(w, "PopulationService")
tick(w, 24)
check(pop.get("Population") > 40, f"população cresce em 1 dia ({pop.get('Population')})")
check(pop.get("Population") <= 96, "população limitada às moradias")
balance_after_day = eco.get("Balance")
check(eco.get("IncomeDay") > 0 and eco.get("ExpenseDay") > 0, "receitas e despesas calculadas")
logs = [e.get("Text") for e in service(w, "EventService").get("History").d.values()]
check(any("Dia 1 encerrado" in t for t in logs), f"fechamento diário no histórico {logs[-3:]}")

# --- comércio/indústria geram empregos
ok, msg = request(w, mayor, "place", {"Type": "Commerce", "CX": 118.0, "CZ": 125.0, "Rot": 0.0})
check(ok, f"comércio construído ({msg})")
ok, msg = request(w, mayor, "place", {"Type": "Industry", "CX": 120.0, "CZ": 120.0, "Rot": 0.0})
check(ok, f"indústria construída ({msg})")
tick(w, 6)
check(pop.get("Caps").get("Jobs") > 30, f"empregos disponíveis ({pop.get('Caps').get('Jobs')})")

# --- melhoria e demolição
house = connected_houses[0]
ok, msg = request(w, mayor, "upgrade", {"Id": house.get("Id")})
check(ok and house.get("Level") == 2, f"casa melhorada ({msg})")
before = eco.get("Balance")
ok, msg = request(w, mayor, "demolish", {"CX": 50.0, "CZ": 50.0})
check(ok and eco.get("Balance") == before + 600, f"demolição devolve 50% ({msg})")
ok, msg = request(w, mayor, "demolish", {"CX": 128.0, "CZ": 200.0})
check(ok is False, f"estrada de acesso protegida ({msg})")
ok, msg = request(w, mayor, "demolish", {"CX": 127.0, "CZ": 119.0})
check(ok is False, f"prefeitura protegida ({msg})")
ok, msg = request(w, mayor, "speed", {"Index": 1.0})
check(ok and service(w, "SimulationService").get("SpeedIndex") == 1, "pausa a simulação")
request(w, mayor, "speed", {"Index": 2.0})

# --- espelho e HUD do cliente acompanham
check(len(mirror.get("Buildings").d) == len(blds.d), "cliente espelha as construções")
hud = client_module(w, "UI/Hud.lua")
chips = hud.get("ChipByName")
check(chips.get("Population").get("Value").props["Text"].startswith(str(int(pop.get("Population")))), "HUD mostra a população")
check(chips.get("Balance").get("Value").props["Text"].startswith("$"), "HUD mostra o saldo")
check("/" in chips.get("Power").get("Value").props["Text"], "HUD mostra energia")

# fluxo do cliente: ferramenta de construção e pré-visualização
build = client_module(w, "BuildController.lua")
w.interp.call(build.get("SetTool"), [build, "build", "House"])
w.sched.flush()
check(build.get("Ghost") is not None, "pré-visualização criada")
w.interp.call(build.get("SetTool"), [build, "road"])
w.sched.flush()
check(build.get("Status").get("Text") != "", "status da estrada exibido")
w.interp.call(build.get("SetTool"), [build, "select"])
insp = client_module(w, "UI/Inspector.lua")
w.interp.call(hud.get("SelectBuilding"), [hud, house.get("Id")])
check(insp.get("Frame").props.get("Visible") is True, "inspetor abre para a construção")
check("Nível" in insp.get("Body").props["Text"], "inspetor mostra nível")

# layout vertical (9:16)
cam = w.service("Workspace").props["CurrentCamera"]
from roblox_mock import Vector2  # noqa: E402
cam.props["ViewportSize"] = Vector2(390, 844)
w.interp.call(hud.get("Relayout"), [hud])
check(hud.get("Portrait") is True, "layout vertical detectado")
cam.props["ViewportSize"] = Vector2(1920, 1080)
w.interp.call(hud.get("Relayout"), [hud])
check(hud.get("Portrait") is False, "layout horizontal detectado")

# --- eventos externos
live = service(w, "LiveIntegrationService")
bal0 = eco.get("Balance")


def ev(eid, viewer="v1", etype="DOACAO", value=10.0, name="Fulano"):
    return tbl({"eventId": eid, "viewerId": viewer, "displayName": name, "eventType": etype,
                "giftValue": value, "timestamp": 1767225600.0})


r = dev(w, mayor, "live", ev("e1"))
check(r.get("Ok") is True, f"evento aceito ({r.get('Message')})")
r = dev(w, mayor, "live", ev("e1"))
check(r.get("Code") == "duplicate", "duplicado rejeitado")
r = dev(w, mayor, "live", ev("e2", etype="NAO_EXISTE"))
check(r.get("Code") == "invalid", "tipo desconhecido rejeitado")
r = dev(w, mayor, "live", ev("e 3"))
check(r.get("Code") == "invalid", "eventId inválido rejeitado")
r = dev(w, mayor, "live", tbl({"eventId": "e4", "viewerId": "v9", "displayName": "X", "eventType": "DOACAO", "giftValue": 1.0, "timestamp": 1.0}))
check(r.get("Code") == "invalid", "timestamp fora da janela rejeitado")
dev(w, mayor, "live", ev("e5"))
dev(w, mayor, "live", ev("e6"))
r = dev(w, mayor, "live", ev("e7"))
check(r.get("Code") == "rate_limited", "limite por espectador")
r = dev(w, mayor, "live", ev("s1", viewer="v2", etype="APAGAO"))
check(r.get("Ok") is True, "sabotagem aceita")
r = dev(w, mayor, "live", ev("s2", viewer="v3", etype="APAGAO"))
check(r.get("Code") == "cooldown", "intervalo entre sabotagens")
for _ in range(6):
    call(w, live, "ProcessNext")
    w.sched.flush()
status = to_py(call(w, live, "GetStatus")[0])
check(status["Processed"] == 4 and status["QueueLength"] == 0, f"fila processada {status}")
check(eco.get("Balance") > bal0, "doações aumentaram o saldo")
check(len(util.get("Modifiers").d) == 1, "apagão ativo como modificador")
call(w, util, "Recompute")
check(util.get("Totals").get("PowerSupply") == 80, "apagão reduz a produção pela metade")
tick(w, 7)
check(len(util.get("Modifiers").d) == 0, "apagão expira após 6 horas")
logs = [e.get("Text") for e in service(w, "EventService").get("History").d.values()]
check(any("Fulano" in t and "Doação" in t for t in logs), "evento aparece no histórico com o nome")

spectator = w.add_player(2002, "Visitante")
check(spectator.attrs.get("IsMayor") is False, "segundo jogador é espectador")
ok, msg = request(w, spectator, "place", {"Type": "House", "CX": 20.0, "CZ": 20.0, "Rot": 0.0})
check(ok is False, f"espectador não constrói ({msg})")

# fonte não autorizada
res = w.interp.call(live.get("Submit"), [live, ev("x1"), tbl({"Source": "tiktok"})])
check(res[1] == "unauthorized", "fonte não registrada é rejeitada")

# --- persistência
persist = service(w, "PersistenceService")
saved = w.interp.call(persist.get("SaveFor"), [persist, mayor])[0]
check(saved is True, "cidade salva no DataStore")
n_buildings = len(blds.d)
n_roads = len(roads_folder.children)
pop_saved = pop.get("Population")
store = w.datastore

w2 = boot(datastore=store)
p2 = w2.add_player(1001, "Prefeita", local=True)
w2.sched.flush()
blds2 = service(w2, "BuildingService").get("Buildings")
check(len(blds2.d) == n_buildings, f"construções restauradas ({len(blds2.d)}/{n_buildings})")
roads2 = w2.service("Workspace").find("City").find("Roads")
check(len(roads2.children) == n_roads, "estradas restauradas")
check(service(w2, "PopulationService").get("Population") == pop_saved, "população restaurada")
check(any(b.get("Level") == 2 for b in blds2.d.values()), "nível restaurado")
check(not w2.warnings, f"carregamento sem avisos {w2.warnings}")

# falha de leitura bloqueia salvamento
w3 = boot(datastore=store)
store.fail_reads = True
p3 = w3.add_player(1001, "Prefeita")
store.fail_reads = False
persist3 = service(w3, "PersistenceService")
check(persist3.get("SaveBlocked").get(1001.0) is True and persist3.get("Loading") is False, "falha de leitura marca bloqueio de salvamento")
check(w3.interp.call(persist3.get("SaveFor"), [persist3, p3])[0] is False, "leitura falhou => não sobrescreve o salvamento")

# troca de prefeito
w.remove_player(mayor)
check(spectator.attrs.get("IsMayor") is True, "prefeito sai: próximo jogador assume")
check(len(blds.d) == 1, "nova cidade do novo prefeito começa só com a prefeitura")

check(not w.remote_problems, f"dados enviados por remotos são serializáveis {w.remote_problems[:3]}")
check(not w2.remote_problems, "remotos ok após carregar")

print("Todos os testes de integração passaram." if failures == 0 else f"{failures} teste(s) de integração falharam.")
sys.exit(1 if failures else 0)
