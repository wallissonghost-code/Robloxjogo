#!/usr/bin/env python3
"""
Testes das regras puras (GridMath, CityRules e configs) executando o próprio código
Luau no mini-interpretador de tools/luau_interp.py. Inclui uma simulação de
balanceamento com um "prefeito robô" para verificar se a meta de 1.000 habitantes
é alcançável partindo de $50.000.

Uso: python3 tests/test_rules.py [--verbose]
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from luau_interp import Interp, LuaTable, tbl, to_py  # noqa: E402

VERBOSE = "--verbose" in sys.argv
I = Interp()


def load(rel):
    return I.load_file(os.path.join(ROOT, rel))


Game = load("src/shared/Config/Game.lua")
Buildings = load("src/shared/Config/Buildings.lua")
Economy = load("src/shared/Config/Economy.lua")
Population = load("src/shared/Config/Population.lua")
LiveEvents = load("src/shared/Config/LiveEvents.lua")
load("src/shared/Config/Client.lua")
GridMath = load("src/shared/Sim/GridMath.lua")
CityRules = load("src/shared/Sim/CityRules.lua")


def call(mod, name, *args):
    return I.call(mod.get(name), list(args))


failures = 0


def check(cond, msg):
    global failures
    if not cond:
        failures += 1
        print("FALHOU:", msg)
    elif VERBOSE:
        print("ok:", msg)


# ------------------------------------------------------------------ configs
gs = Game.get("GridSize")
check(Game.get("MapSize") == gs * Game.get("CellSize"), "GridSize * CellSize == MapSize")
check(Economy.get("StartBalance") == 50000, "saldo inicial $50.000")
types = Buildings.get("Types")
for tid in ["Road", "House", "Commerce", "Industry", "PowerPlant", "WaterTower", "CityHall"]:
    d = types.get(tid)
    check(d is not None, f"tipo {tid} definido")
    for field in ["Id", "Name", "Cost", "Maintenance", "Size", "MaxIntegrity"]:
        check(d.get(field) is not None, f"{tid}.{field}")
    check(d.get("Id") == tid, f"{tid}.Id coerente")
for name in to_py(LiveEvents.get("Order")):
    t = LiveEvents.get("Types").get(name)
    check(t is not None and t.get("Kind") in ("ajuda", "sabotagem"), f"evento {name} válido")
    has_effect = any(t.get(k) is not None for k in ("Money", "Approval", "Utility"))
    check(has_effect, f"evento {name} tem efeito implementado")

# ------------------------------------------------------------------ GridMath
i = call(GridMath, "Index", gs, 10.0, 20.0)[0]
x, z = call(GridMath, "Coords", gs, i)
check((x, z) == (10, 20), "Index/Coords ida e volta")
wx, wz = call(GridMath, "CellCenter", Game, 0.0, 0.0)
check((wx, wz) == (-1020, -1020), "centro da célula (0,0)")
cx, cz = call(GridMath, "WorldToCell", Game, wx, wz)
check((cx, cz) == (0, 0), "WorldToCell inverso")
cx, cz = call(GridMath, "WorldToCell", Game, 1023.9, -1024.0)
check((cx, cz) == (255, 0), "WorldToCell nas bordas")

size3x2 = tbl(arr=[3.0, 2.0])
w, d = call(GridMath, "Footprint", size3x2, 1.0)
check((w, d) == (2, 3), "rotação ímpar troca dimensões")
cells = call(GridMath, "FootprintCells", gs, size3x2, 254.0, 0.0, 0.0)[0]
check(cells is None, "footprint fora do mapa retorna nil")
cells = call(GridMath, "FootprintCells", gs, size3x2, 0.0, 0.0, 0.0)[0]
check(len(to_py(cells)) == 6, "footprint 3x2 tem 6 células")
occupied = {call(GridMath, "Index", gs, 1.0, 1.0)[0]}
ok, reason, _ = call(GridMath, "CanPlace", gs, size3x2, 0.0, 0.0, 0.0, lambda idx: [idx in occupied])
check(ok is False and reason == "Espaço ocupado", "CanPlace detecta colisão")
ok, reason, _ = call(GridMath, "CanPlace", gs, size3x2, 5.0, 5.0, 0.0, lambda idx: [idx in occupied])
check(ok is True, "CanPlace aceita área livre")
ok, reason, _ = call(GridMath, "CanPlace", gs, size3x2, 5.5, 5.0, 0.0, lambda idx: [False])
check(ok is False, "CanPlace rejeita coordenada fracionária")
ok, reason, _ = call(GridMath, "CanPlace", gs, size3x2, 5.0, 5.0, 7.0, lambda idx: [False])
check(ok is False, "CanPlace rejeita rotação inválida")
ox, oz = call(GridMath, "OriginFromHover", tbl(arr=[4.0, 4.0]), 0.0, 100.0, 100.0)
check((ox, oz) == (99, 99), "origem centralizada no cursor (4x4)")

path = to_py(call(GridMath, "RoadPath", 0.0, 0.0, 5.0, 2.0, 64.0)[0])
check(len(path) == 8 and path[0] == [0, 0] and path[-1] == [5, 2], "estrada em L com pontas corretas")
path = to_py(call(GridMath, "RoadPath", 0.0, 0.0, 200.0, 0.0, 64.0)[0])
check(len(path) == 64, "estrada limitada a 64 células")
path = to_py(call(GridMath, "RoadPath", 3.0, 3.0, 3.0, 3.0, 64.0)[0])
check(len(path) == 1, "estrada de uma célula")

roads = LuaTable()
for zz in range(10, 20):
    roads.set(float(zz * gs + 5), True)
roads.set(float(50 * gs + 50), True)  # estrada isolada
net = call(GridMath, "ComputeRoadNetwork", gs, roads, tbl(arr=[float(19 * gs + 5)]))[0]
check(len(net.d) == 10, "BFS conecta só a malha ligada à origem")
house_cells = call(GridMath, "FootprintCells", gs, tbl(arr=[2.0, 2.0]), 6.0, 12.0, 0.0)[0]
check(call(GridMath, "TouchesRoad", gs, house_cells, net)[0] is True, "casa vizinha à estrada está conectada")
far_cells = call(GridMath, "FootprintCells", gs, tbl(arr=[2.0, 2.0]), 51.0, 50.0, 0.0)[0]
check(call(GridMath, "TouchesRoad", gs, far_cells, net)[0] is False, "casa perto de estrada isolada não conecta")

# ------------------------------------------------------------------ CityRules
def blist(items):
    return tbl(arr=[tbl({"Id": f"B{n:06d}", "Type": t, "Level": 1.0, "Integrity": 100.0, "Connected": c})
                    for n, (t, c) in enumerate(items)])


lst = blist([("CityHall", True), ("House", True), ("House", True), ("PowerPlant", False)])
totals, statuses = call(CityRules, "AllocateUtilities", lst, Buildings, None)
check(totals.get("PowerSupply") == 0, "usina desconectada não produz")
check(statuses.get("B000001").get("Functional") is False, "casa sem energia não funciona")

lst = blist([("CityHall", True), ("PowerPlant", True), ("WaterTower", True)] + [("House", True)] * 5)
totals, statuses = call(CityRules, "AllocateUtilities", lst, Buildings, tbl({"power": 1.0, "water": 1.0}))
check(totals.get("PowerSupply") == 160 and totals.get("WaterSupply") == 120, "produção base")
check(all(statuses.get(f"B{n:06d}").get("Functional") for n in range(8)), "cidade pequena toda abastecida")
totals2, statuses2 = call(CityRules, "AllocateUtilities", lst, Buildings, tbl({"power": 0.05, "water": 1.0}))
check(statuses2.get("B000000").get("Powered") is True, "prefeitura tem prioridade na energia")
check(statuses2.get("B000007").get("Powered") is False, "última casa fica sem energia no apagão")

caps = call(CityRules, "Capacities", lst, statuses, Buildings)[0]
check(caps.get("Housing") == 60, "5 casas = 60 moradias")
check(caps.get("Jobs") == 12 + 12 + 6, "empregos de prefeitura+usina+reservatório")

pop, appr, metrics = call(CityRules, "StepPopulation", tbl({"Population": 0.0, "Approval": 60.0}), caps, Population, False)
check(0 < pop <= 60, f"população cresce com moradia livre ({pop})")
pop2, _, _ = call(CityRules, "StepPopulation", tbl({"Population": 100.0, "Approval": 60.0}), caps, Population, False)
check(60 <= pop2 < 100, f"população excedente vai embora ({pop2})")
_, appr_broke, _ = call(CityRules, "StepPopulation", tbl({"Population": 30.0, "Approval": 60.0}), caps, Population, True)
check(appr_broke < 60, "dívida derruba aprovação")

inc, exp_, br = call(CityRules, "DailyBudget", lst, statuses, 60.0, 60.0, 1.0, 10.0, Buildings, Economy)
check(inc > 0 and exp_ > 0, "orçamento diário calculado")
check(call(CityRules, "IntegrityStep", 50.0, True, Buildings.get("Integrity"), 100.0)[0] == 44, "integridade cai sem saldo")
check(call(CityRules, "IntegrityStep", 99.0, False, Buildings.get("Integrity"), 100.0)[0] == 100, "integridade recupera até o máximo")
check(call(CityRules, "UpgradeCost", types.get("House"), 1.0, Buildings, 3.0)[0] == 960, "custo de melhoria nível 2")
check(call(CityRules, "UpgradeCost", types.get("House"), 3.0, Buildings, 3.0)[0] is None, "nível máximo não melhora")
check(call(CityRules, "UpgradeCost", types.get("CityHall"), 1.0, Buildings, 3.0)[0] is None, "prefeitura não melhora")


# ------------------------------------------------------------------ balanceamento
def balance_sim(max_days=400):
    """Prefeito robô: constrói o que falta quando tem dinheiro. Conectividade assumida."""
    defs = {k: to_py(types.get(k)) for k in ["Road", "House", "Commerce", "Industry", "PowerPlant", "WaterTower", "CityHall"]}
    city = [("CityHall", 1)]
    counter = [0]
    roads = 0
    balance = Economy.get("StartBalance")
    population, approval = 0.0, Population.get("ApprovalStart")
    goal = Game.get("PopulationGoal")
    log = []

    def build_list():
        return tbl(arr=[tbl({"Id": f"B{n:06d}", "Type": t, "Level": float(lv), "Integrity": 100.0, "Connected": True})
                        for n, (t, lv) in enumerate(city)])

    def cost_of(t):
        return defs[t]["Cost"] + 6 * defs["Road"]["Cost"]  # cada lote exige ~6 estradas

    for hour in range(max_days * 24):
        lst = build_list()
        totals, statuses = call(CityRules, "AllocateUtilities", lst, Buildings, None)
        caps = call(CityRules, "Capacities", lst, statuses, Buildings)[0]
        population, approval, metrics = call(CityRules, "StepPopulation",
                                             tbl({"Population": population, "Approval": approval}), caps, Population, balance < 0)
        inc, exp_, _ = call(CityRules, "DailyBudget", lst, statuses, population, approval, metrics.get("Staffing"),
                            float(roads), Buildings, Economy)
        balance += (inc - exp_) / 24
        if population >= goal:
            return hour / 24, balance, log, len(city)
        # decisões a cada 2 horas
        if hour % 2:
            continue
        want = None
        if totals.get("PowerDemand") + 12 > totals.get("PowerSupply"):
            want = "PowerPlant"
        elif totals.get("WaterDemand") + 10 > totals.get("WaterSupply"):
            want = "WaterTower"
        elif metrics.get("Unemployment") > 0.1:
            shops = sum(1 for t, _ in city if t == "Commerce")
            want = "Commerce" if shops * 40 < population else "Industry"
        elif population >= caps.get("Housing") - 4:
            want = "House"
        if want and balance >= cost_of(want):
            balance -= cost_of(want)
            roads += 6
            city.append((want, 1))
            log.append((round(hour / 24, 1), want, int(balance), int(population)))
        elif want == "House" and balance >= 960:
            # melhora casas quando faltar espaço/dinheiro para novas
            for n, (t, lv) in enumerate(city):
                if t == "House" and lv < 3:
                    up = call(CityRules, "UpgradeCost", types.get("House"), float(lv), Buildings, 3.0)[0]
                    if balance >= up:
                        balance -= up
                        city[n] = (t, lv + 1)
                    break
    return None, balance, log, len(city)


days, final_balance, log, nb = balance_sim()
if VERBOSE:
    for entry in log[:15]:
        print("  dia", entry)
print(f"Balanceamento: meta {'atingida em %.1f dias de jogo (~%.0f min reais em 1x)' % (days, days * 72 / 60) if days else 'NÃO atingida'}"
      f", saldo final ${final_balance:,.0f}, {nb} construções")
check(days is not None, "meta de 1.000 habitantes alcançável")
check(days is None or days >= 8, "meta não é trivial (>= 8 dias de jogo)")

print("Todos os testes passaram." if failures == 0 else f"{failures} teste(s) falharam.")
sys.exit(1 if failures else 0)
