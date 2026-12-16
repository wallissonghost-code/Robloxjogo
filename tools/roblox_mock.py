#!/usr/bin/env python3
"""
Simulação MÍNIMA das APIs do Roblox para executar o código Luau do projeto no
mini-interpretador (tools/luau_interp.py). Serve para testes de fumaça: garantir
que os scripts inicializam, que os serviços conversam entre si e que os fluxos
principais rodam sem erro. NÃO reproduz física, renderização, rede real nem as
regras exatas do motor — a validação final continua sendo no Roblox Studio.
"""
import json
import math
import os
import random

from luau_interp import Interp, LuaError, LuaTable, PyObj, tbl, to_lua, truthy  # noqa: F401


# ------------------------------------------------------------------ tipos de dados
class Vector3(PyObj):
    lua_typeof = "Vector3"

    def __init__(self, x=0.0, y=0.0, z=0.0):
        self.X, self.Y, self.Z = float(x), float(y), float(z)

    def __add__(self, o):
        return Vector3(self.X + o.X, self.Y + o.Y, self.Z + o.Z)

    def __sub__(self, o):
        return Vector3(self.X - o.X, self.Y - o.Y, self.Z - o.Z)

    def __mul__(self, o):
        if isinstance(o, Vector3):
            return Vector3(self.X * o.X, self.Y * o.Y, self.Z * o.Z)
        return Vector3(self.X * o, self.Y * o, self.Z * o)

    __rmul__ = __mul__

    def __truediv__(self, o):
        return Vector3(self.X / o, self.Y / o, self.Z / o)

    def __neg__(self):
        return Vector3(-self.X, -self.Y, -self.Z)

    def lua_eq(self, o):
        return (self.X, self.Y, self.Z) == (o.X, o.Y, o.Z)

    @property
    def Magnitude(self):
        return math.sqrt(self.X ** 2 + self.Y ** 2 + self.Z ** 2)

    def lua_index(self, k):
        if k in ("X", "Y", "Z"):
            return getattr(self, k)
        if k == "Magnitude":
            return self.Magnitude
        if k == "Unit":
            m = self.Magnitude
            return self / m if m else Vector3()
        if k == "Lerp":
            return lambda a, b, t: [a + (b - a) * t]
        if k == "Dot":
            return lambda a, b: [a.X * b.X + a.Y * b.Y + a.Z * b.Z]
        return super().lua_index(k)


class Vector2(PyObj):
    lua_typeof = "Vector2"

    def __init__(self, x=0.0, y=0.0):
        self.X, self.Y = float(x), float(y)

    def __add__(self, o):
        return Vector2(self.X + o.X, self.Y + o.Y)

    def __sub__(self, o):
        return Vector2(self.X - o.X, self.Y - o.Y)

    def __mul__(self, o):
        return Vector2(self.X * o, self.Y * o)

    def lua_eq(self, o):
        return (self.X, self.Y) == (o.X, o.Y)

    def lua_index(self, k):
        if k in ("X", "Y"):
            return getattr(self, k)
        if k == "Magnitude":
            return math.hypot(self.X, self.Y)
        return super().lua_index(k)


def _matmul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def _matvec(a, v):
    return Vector3(*(a[i][0] * v.X + a[i][1] * v.Y + a[i][2] * v.Z for i in range(3)))


IDENTITY = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


class CFrame(PyObj):
    lua_typeof = "CFrame"

    def __init__(self, pos=None, rot=None):
        self.Position = pos or Vector3()
        self.R = rot or IDENTITY

    def __mul__(self, o):
        if isinstance(o, CFrame):
            return CFrame(self.Position + _matvec(self.R, o.Position), _matmul(self.R, o.R))
        if isinstance(o, Vector3):
            return self.Position + _matvec(self.R, o)
        raise TypeError

    def __add__(self, o):
        return CFrame(self.Position + o, self.R)

    def __sub__(self, o):
        return CFrame(self.Position - o, self.R)

    def lua_index(self, k):
        if k == "Position" or k == "p":
            return self.Position
        if k in ("X", "Y", "Z"):
            return getattr(self.Position, k)
        if k == "LookVector":
            return _matvec(self.R, Vector3(0, 0, -1))
        if k == "VectorToWorldSpace":
            return lambda cf, v: [_matvec(cf.R, v)]
        if k == "Inverse":
            return lambda cf: [cf]
        return super().lua_index(k)


def cf_angles(rx, ry, rz):
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    rxm = [[1, 0, 0], [0, cx, -sx], [0, sx, cx]]
    rym = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    rzm = [[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]]
    return CFrame(Vector3(), _matmul(_matmul(rxm, rym), rzm))


def cf_new(*a):
    if not a:
        return CFrame()
    if isinstance(a[0], Vector3):
        return CFrame(a[0])
    return CFrame(Vector3(*a[:3]))


def cf_lookat(pos, target, *_):
    f = target - pos
    m = f.Magnitude
    if m < 1e-9:
        return CFrame(pos)
    f = f / m
    up = Vector3(0, 1, 0)
    rx = Vector3(f.Y * up.Z - f.Z * up.Y, f.Z * up.X - f.X * up.Z, f.X * up.Y - f.Y * up.X)
    rm = rx.Magnitude or 1
    rx = rx / rm
    uy = Vector3(rx.Y * f.Z - rx.Z * f.Y, rx.Z * f.X - rx.X * f.Z, rx.X * f.Y - rx.Y * f.X)
    rot = [[rx.X, uy.X, -f.X], [rx.Y, uy.Y, -f.Y], [rx.Z, uy.Z, -f.Z]]
    return CFrame(pos, rot)


class Color3(PyObj):
    lua_typeof = "Color3"

    def __init__(self, r=0.0, g=0.0, b=0.0):
        self.R, self.G, self.B = float(r), float(g), float(b)

    def lua_eq(self, o):
        return (self.R, self.G, self.B) == (o.R, o.G, o.B)

    def lua_index(self, k):
        if k in ("R", "G", "B"):
            return getattr(self, k)
        if k == "Lerp":
            return lambda a, b, t: [Color3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)]
        return super().lua_index(k)


class UDim(PyObj):
    lua_typeof = "UDim"

    def __init__(self, scale=0.0, offset=0.0):
        self.Scale, self.Offset = float(scale), float(offset)

    def lua_index(self, k):
        if k in ("Scale", "Offset"):
            return getattr(self, k)
        return super().lua_index(k)


class UDim2(PyObj):
    lua_typeof = "UDim2"

    def __init__(self, xs=0.0, xo=0.0, ys=0.0, yo=0.0):
        self.X, self.Y = UDim(xs, xo), UDim(ys, yo)

    def lua_index(self, k):
        if k in ("X", "Y"):
            return getattr(self, k)
        if k == "Width":
            return self.X
        if k == "Height":
            return self.Y
        return super().lua_index(k)


class EnumItem(PyObj):
    lua_typeof = "EnumItem"

    def __init__(self, enum, name):
        self.EnumType, self.Name = enum, name

    def lua_index(self, k):
        if k == "Name":
            return self.Name
        if k == "Value":
            return float(abs(hash(self.Name)) % 1000)
        return super().lua_index(k)

    def __repr__(self):
        return f"Enum.{self.EnumType}.{self.Name}"


class EnumGroup(PyObj):
    def __init__(self, name):
        self.name = name
        self.items = {}

    def lua_index(self, k):
        if k not in self.items:
            self.items[k] = EnumItem(self.name, k)
        return self.items[k]


class EnumRoot(PyObj):
    def __init__(self):
        self.groups = {}

    def lua_index(self, k):
        if k not in self.groups:
            self.groups[k] = EnumGroup(k)
        return self.groups[k]


ENUM = EnumRoot()
# Valores numéricos usados pelo código
ENUM.lua_index("RenderPriority").lua_index("Camera").lua_index("Value")


# ------------------------------------------------------------------ agendador (task)
class Scheduler:
    def __init__(self, interp):
        self.interp = interp
        self.deferred = []
        self.clock = 0.0
        self.waits = 0

    def run(self, f, args):
        saved = self.waits
        self.waits = 0
        try:
            self.interp.call(f, list(args))
        except YieldAbort:
            pass  # laços infinitos com task.wait param aqui (testes avançam manualmente)
        finally:
            self.waits = saved

    def flush(self, rounds=20):
        for _ in range(rounds):
            if not self.deferred:
                return
            batch, self.deferred = self.deferred, []
            for f, args in batch:
                self.run(f, args)


class YieldAbort(Exception):
    pass


# ------------------------------------------------------------------ sinais
class Connection(PyObj):
    def __init__(self, sig, fn):
        self.sig, self.fn, self.Connected = sig, fn, True

    def lua_index(self, k):
        if k == "Disconnect":
            def disc(c):
                c.Connected = False
                if c in c.sig.conns:
                    c.sig.conns.remove(c)
                return []
            return disc
        return super().lua_index(k)


class Signal(PyObj):
    lua_typeof = "RBXScriptSignal"

    def __init__(self, world):
        self.world = world
        self.conns = []

    def fire(self, *args):
        for c in list(self.conns):
            self.world.sched.run(c.fn, args)

    def lua_index(self, k):
        if k == "Connect":
            def connect(sig, fn):
                c = Connection(sig, fn)
                sig.conns.append(c)
                return [c]
            return connect
        if k == "Once":
            return self.lua_index("Connect")
        if k == "Wait":
            def wait(sig):
                raise YieldAbort()
            return wait
        return super().lua_index(k)


# ------------------------------------------------------------------ instâncias
BASEPART = {"Part", "WedgePart", "SpawnLocation", "MeshPart", "TrussPart"}
GUIOBJECT = {"Frame", "TextLabel", "TextButton", "TextBox", "ScrollingFrame", "ImageLabel", "ImageButton"}


class Instance(PyObj):
    lua_typeof = "Instance"

    def __init__(self, world, class_name, name=None):
        self.world = world
        self.ClassName = class_name
        self.props = {"Name": name or class_name}
        self.children = []
        self.parent = None
        self.attrs = {}
        self.signals = {}
        self.destroyed = False
        self.file = None

    def __repr__(self):
        return f"<{self.ClassName} {self.full_name()}>"

    def full_name(self):
        parts, n = [], self
        while n is not None:
            parts.append(n.props.get("Name"))
            n = n.parent
        return ".".join(reversed([p for p in parts if p]))

    def _signal(self, name):
        if name not in self.signals:
            self.signals[name] = Signal(self.world)
        return self.signals[name]

    def set_parent(self, p):
        if self.destroyed and p is not None:
            raise LuaError(f"Parent de instância destruída ({self.props['Name']})")
        if self.parent is not None and self in self.parent.children:
            self.parent.children.remove(self)
        self.parent = p
        if p is not None:
            p.children.append(self)
            p._signal("ChildAdded").fire(self)

    def find(self, name):
        for c in self.children:
            if c.props.get("Name") == name:
                return c
        return None

    def descendants(self):
        out = []
        for c in self.children:
            out.append(c)
            out.extend(c.descendants())
        return out

    def is_a(self, cls):
        if cls in (self.ClassName, "Instance"):
            return True
        if cls == "BasePart":
            return self.ClassName in BASEPART
        if cls == "GuiObject":
            return self.ClassName in GUIOBJECT
        if cls == "GuiButton":
            return self.ClassName in ("TextButton", "ImageButton")
        if cls == "LuaSourceContainer":
            return self.ClassName in ("Script", "LocalScript", "ModuleScript")
        return False

    # -------------------------------------------------- acesso pelo Luau
    def lua_index(self, k):
        if k == "Parent":
            return self.parent
        if k == "ClassName":
            return self.ClassName
        if k in self.props:
            return self.props[k]
        m = getattr(self, "m_" + k, None)
        if m is not None:
            return lambda obj, *a: m(*a)
        if k in SIGNAL_NAMES:
            return self._signal(k)
        child = self.find(k)
        if child is not None:
            return child
        default = DEFAULTS.get(k)
        if default is not None:
            return default() if callable(default) else default
        if k in NIL_PROPS:
            return None
        raise LuaError(f"{k} não é membro válido de {self.ClassName} \"{self.full_name()}\"")

    def lua_newindex(self, k, v):
        if self.destroyed and k == "Parent" and v is not None:
            raise LuaError("instância destruída")
        if k == "Parent":
            self.set_parent(v)
            return
        old = self.props.get(k)
        self.props[k] = v
        if old is not v:
            sig = self.signals.get("prop:" + k)
            if sig:
                sig.fire()

    # -------------------------------------------------- métodos
    def m_FindFirstChild(self, name, *_):
        return [self.find(name)]

    def m_WaitForChild(self, name, *_):
        c = self.find(name)
        if c is None:
            raise LuaError(f"WaitForChild esperaria para sempre: {self.full_name()}.{name}")
        return [c]

    def m_FindFirstChildOfClass(self, cls):
        for c in self.children:
            if c.ClassName == cls:
                return [c]
        return [None]

    def m_FindFirstChildWhichIsA(self, cls):
        for c in self.children:
            if c.is_a(cls):
                return [c]
        return [None]

    def m_GetChildren(self):
        return [tbl(arr=list(self.children))]

    def m_GetDescendants(self):
        return [tbl(arr=self.descendants())]

    def m_IsA(self, cls):
        return [self.is_a(cls)]

    def m_Destroy(self):
        for c in list(self.children):
            c.m_Destroy()
        self.set_parent(None)
        self.destroyed = True
        return []

    def m_ClearAllChildren(self):
        for c in list(self.children):
            c.m_Destroy()
        return []

    def m_SetAttribute(self, k, v=None):
        self.attrs[k] = v
        sig = self.signals.get("attr:" + k)
        if sig:
            sig.fire()
        return []

    def m_GetAttribute(self, k):
        return [self.attrs.get(k)]

    def m_GetAttributeChangedSignal(self, k):
        return [self._signal("attr:" + k)]

    def m_GetPropertyChangedSignal(self, k):
        return [self._signal("prop:" + k)]

    def m_PivotTo(self, cf):
        self.props["Pivot"] = cf
        return []

    def m_GetPivot(self):
        return [self.props.get("Pivot", CFrame())]

    def m_Clone(self):
        c = Instance(self.world, self.ClassName)
        c.props = dict(self.props)
        return [c]

    def m_GetFullName(self):
        return [self.full_name()]

    # remotos
    def _copy(self, args):
        problems = self.world.remote_problems
        return [remote_copy(a, problems, self.props["Name"]) for a in args]

    def m_FireAllClients(self, *args):
        args = self._copy(args)
        self.world.record(self, "all", args)
        self.world.deliver_client(self, args)
        return []

    def m_FireClient(self, player, *args):
        args = self._copy(args)
        self.world.record(self, player, args)
        if player is self.world.local_player:
            self.world.deliver_client(self, args)
        return []

    def m_InvokeServer(self, *args):
        handler = self.props.get("OnServerInvoke")
        if handler is None:
            raise LuaError(f"RemoteFunction {self.props['Name']} sem OnServerInvoke")
        result = self.world.interp.call(handler, [self.world.local_player] + self._copy(args))
        return self._copy(result)

    def m_FireServer(self, *args):
        self._signal("OnServerEvent").fire(self.world.local_player, *args)
        return []

    # serviços específicos
    def m_GetService(self, name):
        return [self.world.service(name)]

    def m_BindToClose(self, fn):
        self.world.bind_to_close.append(fn)
        return []

    def m_IsStudio(self):
        return [True]

    def m_IsServer(self):
        return [True]

    def m_IsClient(self):
        return [True]

    def m_BindToRenderStep(self, name, prio, fn):
        self.world.render_steps[name] = fn
        return []

    def m_UnbindFromRenderStep(self, name):
        self.world.render_steps.pop(name, None)
        return []

    def m_GetPlayers(self):
        return [tbl(arr=list(self.world.players))]

    def m_GetDataStore(self, name, *_):
        return [self.world.datastore]

    def m_SetCoreGuiEnabled(self, *a):
        return []

    def m_FilterStringAsync(self, text, user, *_):
        return [FilteredText(text)]

    def m_GetFocusedTextBox(self):
        return [None]

    def m_IsKeyDown(self, key):
        return [False]

    def m_GetMouseLocation(self):
        return [Vector2(0, 0)]

    def m_ScreenPointToRay(self, x, y, *_):
        return [Ray(self.props.get("CFrame", CFrame()).Position, Vector3(0, -1, 0))]

    def m_ViewportPointToRay(self, x, y, *_):
        return self.m_ScreenPointToRay(x, y)

    def m_BulkMoveTo(self, parts, cframes, *_):
        n = parts.length()
        for i in range(1, n + 1):
            parts.get(i).props["CFrame"] = cframes.get(i)
        return []

    def m_GetControls(self):
        return [self]

    def m_Enable(self, *a):
        return []

    def m_Disable(self, *a):
        return []


class FilteredText(PyObj):
    def __init__(self, text):
        self.text = text

    def lua_index(self, k):
        if k in ("GetNonChatStringForBroadcastAsync", "GetChatForUserAsync", "GetNonChatStringForUserAsync"):
            return lambda obj, *a: [self.text]
        return super().lua_index(k)


class Ray(PyObj):
    def __init__(self, origin, direction):
        self.Origin, self.Direction = origin, direction

    def lua_index(self, k):
        if k in ("Origin", "Direction"):
            return getattr(self, k)
        return super().lua_index(k)


class DataStore(PyObj):
    def __init__(self):
        self.data = {}
        self.fail_reads = False

    def lua_index(self, k):
        if k == "GetAsync":
            def get(store, key, *_):
                if self.fail_reads:
                    raise LuaError("DataStore indisponível (simulado)")
                v = self.data.get(key)
                return [to_lua(json.loads(v)) if v is not None else None]
            return get
        if k == "SetAsync":
            def set_(store, key, value, *_):
                self.data[key] = json.dumps(to_py_strict(value))
                return []
            return set_
        return super().lua_index(k)


def to_py_strict(v):
    """Converte valor Luau para JSON, rejeitando tipos que o DataStore não aceita."""
    if isinstance(v, LuaTable):
        n = v.length()
        if n and n == len(v.d):
            return [to_py_strict(v.get(i + 1)) for i in range(n)]
        out = {}
        for k, x in v.d.items():
            if not isinstance(k, str):
                raise LuaError(f"DataStore: chave não-string {k!r} em dicionário")
            out[k] = to_py_strict(x)
        return out
    if isinstance(v, PyObj) or callable(v):
        raise LuaError(f"DataStore: tipo não serializável {type(v).__name__}")
    return v


SIGNAL_NAMES = {
    "PlayerAdded", "PlayerRemoving", "Heartbeat", "RenderStepped", "Stepped", "InputBegan", "InputEnded",
    "InputChanged", "TouchTapInWorld", "TouchPan", "TouchPinch", "TouchRotate", "OnClientEvent", "OnServerEvent",
    "Activated", "MouseButton1Click", "FocusLost", "CharacterAdded", "CharacterRemoving", "ChildAdded",
    "ChildRemoved", "Changed",
}
NIL_PROPS = {
    "PrimaryPart", "Adornee", "Character", "CameraSubject", "OnServerInvoke", "OnClientInvoke",
}
DEFAULTS = {
    "ViewportSize": lambda: Vector2(1280, 720),
    "Text": "",
    "Visible": True,
    "Transparency": 0.0,
    "Size": lambda: Vector3(4, 1, 2),
    "Position": lambda: Vector3(),
    "CFrame": lambda: CFrame(),
    "CreatorId": 1.0,
    "TouchEnabled": False,
    "KeyboardEnabled": True,
    "AutoButtonColor": True,
    "LayoutOrder": 0.0,
}


def remote_copy(v, problems, path="arg"):
    """Copia um valor como o Roblox faria ao atravessar um RemoteEvent/RemoteFunction
    e anota estruturas que o Roblox não transmite corretamente."""
    if isinstance(v, LuaTable):
        out = LuaTable()
        keys = list(v.d.keys())
        num = [k for k in keys if isinstance(k, (int, float)) and not isinstance(k, bool)]
        strs = [k for k in keys if isinstance(k, str)]
        if num and strs:
            problems.append(f"{path}: tabela mista (array + dicionário) perde dados no remoto")
        if num and sorted(num) != list(range(1, len(num) + 1)):
            problems.append(f"{path}: array esparso/índices não sequenciais perde dados no remoto")
        for k in keys:
            if not isinstance(k, (str, int, float)):
                problems.append(f"{path}: chave não suportada {k!r}")
                continue
            out.set(k, remote_copy(v.d[k], problems, f"{path}.{k}"))
        return out
    if callable(v) and not isinstance(v, PyObj):
        problems.append(f"{path}: funções não atravessam remotos")
        return None
    return v


class World:
    """Liga interpretador, árvore de instâncias do Rojo e serviços simulados."""

    def __init__(self, root):
        self.root = root
        self.interp = Interp()
        self.sched = Scheduler(self.interp)
        self.services = {}
        self.players = []
        self.local_player = None
        self.remote_log = []
        self.remote_problems = []
        self.render_steps = {}
        self.bind_to_close = []
        self.datastore = DataStore()
        self.client_enabled = True
        self.game = Instance(self, "DataModel", "Game")
        self.game.props["CreatorType"] = ENUM.lua_index("CreatorType").lua_index("User")
        self.game.props["CreatorId"] = 1.0
        self._install_globals()
        self._build_tree()

    # -------------------------------------------------- globais
    def _install_globals(self):
        g = self.interp.globals.vars
        sched = self.sched

        def inst_new(cls, parent=None):
            i = Instance(self, cls)
            if cls == "Part" or cls == "WedgePart":
                i.props.update({"Size": Vector3(4, 1, 2), "Anchored": False, "CanCollide": True})
            if parent is not None:
                i.set_parent(parent)
            return [i]

        def t_spawn(f, *args):
            if isinstance(f, LuaTable) or callable(f):
                sched.run(f, args)
            return []

        def t_defer(f, *args):
            sched.deferred.append((f, args))
            return []

        def t_delay(t, f, *args):
            sched.deferred.append((f, args))
            return []

        def t_wait(*_):
            # task.wait volta na hora (tempo 0); laços infinitos são interrompidos após 30 esperas
            sched.waits += 1
            if sched.waits > 30:
                raise YieldAbort()
            return [0.0]

        g["task"] = tbl({"spawn": t_spawn, "defer": t_defer, "delay": t_delay, "wait": t_wait})
        g["game"] = self.game
        g["Instance"] = tbl({"new": inst_new})
        g["Vector3"] = tbl({"new": lambda x=0, y=0, z=0: [Vector3(x, y, z)], "zero": Vector3(), "one": Vector3(1, 1, 1)})
        g["Vector2"] = tbl({"new": lambda x=0, y=0: [Vector2(x, y)], "zero": Vector2()})
        g["CFrame"] = tbl({
            "new": lambda *a: [cf_new(*a)],
            "Angles": lambda x, y, z: [cf_angles(x, y, z)],
            "fromEulerAnglesXYZ": lambda x, y, z: [cf_angles(x, y, z)],
            "lookAt": lambda p, t, *u: [cf_lookat(p, t)],
        })
        g["Color3"] = tbl({
            "new": lambda r=0, gg=0, b=0: [Color3(r, gg, b)],
            "fromRGB": lambda r, gg, b: [Color3(r / 255, gg / 255, b / 255)],
        })
        g["UDim"] = tbl({"new": lambda s=0, o=0: [UDim(s, o)]})
        g["UDim2"] = tbl({
            "new": lambda a=0, b=0, c=0, d=0: [UDim2(a, b, c, d)],
            "fromOffset": lambda x=0, y=0: [UDim2(0, x, 0, y)],
            "fromScale": lambda x=0, y=0: [UDim2(x, 0, y, 0)],
        })
        g["Enum"] = ENUM
        rng = random.Random(7)

        class Rand(PyObj):
            def lua_index(self2, k):
                if k == "NextInteger":
                    return lambda o, a, b: [float(rng.randint(int(a), int(b)))]
                if k == "NextNumber":
                    return lambda o, a=0.0, b=1.0: [rng.uniform(a, b)]
                return PyObj.lua_index(self2, k)
        g["Random"] = tbl({"new": lambda *a: [Rand()]})
        g["warn"] = lambda *a: (self.warnings.append(" ".join(str(x) for x in a)), [])[1]
        self.warnings = []
        g["print"] = lambda *a: []
        os_t = g["os"]
        os_t.set("time", lambda *a: [1767225600.0])
        os_t.set("clock", lambda: [self.sched.clock])
        os_t.set("date", lambda *a: ["2026-01-01"])

    def service(self, name):
        if name not in self.services:
            cls = {"Workspace": "Workspace"}.get(name, name)
            s = Instance(self, cls, name)
            s.set_parent(self.game)
            self.services[name] = s
        return self.services[name]

    # -------------------------------------------------- árvore do Rojo
    def _build_tree(self):
        with open(os.path.join(self.root, "default.project.json"), encoding="utf-8") as fh:
            tree = json.load(fh)["tree"]
        self.interp.globals.vars["workspace"] = self.service("Workspace")
        cam = Instance(self, "Camera", "Camera")
        cam.props["CFrame"] = CFrame(Vector3(0, 100, 100))
        cam.set_parent(self.service("Workspace"))
        self.service("Workspace").props["CurrentCamera"] = cam

        def add_dir(inst, path):
            for entry in sorted(os.listdir(path)):
                full = os.path.join(path, entry)
                if os.path.isdir(full):
                    init = None
                    for cand, cls in (("init.server.lua", "Script"), ("init.client.lua", "LocalScript"), ("init.lua", "ModuleScript")):
                        if os.path.exists(os.path.join(full, cand)):
                            init = (os.path.join(full, cand), cls)
                    child = Instance(self, init[1] if init else "Folder", entry)
                    child.file = init[0] if init else None
                    child.set_parent(inst)
                    add_dir(child, full)
                elif entry.endswith(".lua") and not entry.startswith("init."):
                    base = entry[:-4]
                    cls = "ModuleScript"
                    if base.endswith(".server"):
                        base, cls = base[:-7], "Script"
                    elif base.endswith(".client"):
                        base, cls = base[:-7], "LocalScript"
                    child = Instance(self, cls, base)
                    child.file = full
                    child.set_parent(inst)

        def walk(node, inst):
            if "$path" in node:
                p = os.path.join(self.root, node["$path"])
                for cand, cls in (("init.server.lua", "Script"), ("init.client.lua", "LocalScript"), ("init.lua", "ModuleScript")):
                    if os.path.exists(os.path.join(p, cand)):
                        inst.ClassName = cls
                        inst.file = os.path.join(p, cand)
                add_dir(inst, p)
            for k, v in node.get("$properties", {}).items():
                if isinstance(v, list) and len(v) == 3:
                    v = Vector3(*v) if k in ("Size", "Position") else Color3(*v)
                inst.props[k] = v
            if k_is := node.get("$properties", {}).get("Position"):
                inst.props["CFrame"] = CFrame(Vector3(*k_is))
            for k, v in node.items():
                if k.startswith("$") or not isinstance(v, dict):
                    continue
                if inst is self.game:
                    child = self.service(k)
                else:
                    child = Instance(self, v.get("$className", "Folder"), k)
                    child.set_parent(inst)
                walk(v, child)

        walk(tree, self.game)

        def req(mod):
            if not isinstance(mod, Instance) or mod.file is None or mod.ClassName != "ModuleScript":
                raise LuaError(f"require inválido: {mod!r}")
            return [self.interp.load_file(mod.file, {"script": mod})]
        self.interp.globals.vars["require"] = req

    # -------------------------------------------------- jogadores e scripts
    def add_player(self, user_id, name, local=False):
        p = Instance(self, "Player", name)
        p.props.update({"UserId": float(user_id), "DisplayName": name})
        pg = Instance(self, "PlayerGui", "PlayerGui")
        pg.set_parent(p)
        ps = Instance(self, "PlayerScripts", "PlayerScripts")
        ps.set_parent(p)
        p.set_parent(self.service("Players"))
        self.players.append(p)
        if local:
            self.local_player = p
            self.service("Players").props["LocalPlayer"] = p
        self.service("Players")._signal("PlayerAdded").fire(p)
        self.sched.flush()
        return p

    def remove_player(self, p):
        self.service("Players")._signal("PlayerRemoving").fire(p)
        self.players.remove(p)
        p.set_parent(None)
        self.sched.flush()

    def run_script(self, inst):
        self.interp.load_file(inst.file, {"script": inst})
        self.sched.flush()

    def record(self, remote, target, args):
        self.remote_log.append((remote.props["Name"], target, args))

    def deliver_client(self, remote, args):
        if self.client_enabled:
            remote._signal("OnClientEvent").fire(*args)

    def find_path(self, *names):
        node = self.game
        for n in names:
            node = self.service(n) if node is self.game else node.find(n)
            if node is None:
                raise KeyError(".".join(names))
        return node
