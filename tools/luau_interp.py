#!/usr/bin/env python3
"""
Mini-interpretador do subconjunto de Luau usado nos módulos PUROS do projeto
(src/shared/Config/*, src/shared/Sim/*). Serve só para testes automatizados de
regras (grade, conectividade, utilidades, economia, população) fora do Roblox.
Não implementa APIs do Roblox; módulos que usam `script`/`game` não rodam aqui.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from luau_check import parse  # noqa: E402


class LuaError(Exception):
    def __init__(self, value):
        super().__init__(value)
        self.value = value


class LuaTable:
    __slots__ = ("d", "meta")

    def __init__(self):
        self.d = {}
        self.meta = None

    def get(self, k):
        if isinstance(k, float) and k.is_integer():
            k = int(k)
        v = self.d.get(k)
        if v is None and self.meta is not None:
            idx = self.meta.get("__index")
            if isinstance(idx, LuaTable):
                return idx.get(k)
        return v

    def set(self, k, v):
        if k is None:
            raise LuaError("chave nil em tabela")
        if isinstance(k, float) and k.is_integer():
            k = int(k)
        if v is None:
            self.d.pop(k, None)
        else:
            self.d[k] = v

    def length(self):
        n = 0
        while (n + 1) in self.d:
            n += 1
        return n


class LuaFunction:
    def __init__(self, node, env, interp):
        self.node, self.env, self.interp = node, env, interp

    def __call__(self, *args):
        return self.interp.call_function(self, list(args))


class BreakEx(Exception):
    pass


class ContinueEx(Exception):
    pass


class ReturnEx(Exception):
    def __init__(self, vals):
        self.vals = vals


class Env:
    __slots__ = ("vars", "parent")

    def __init__(self, parent=None):
        self.vars = {}
        self.parent = parent

    def lookup(self, n):
        e = self
        while e is not None:
            if n in e.vars:
                return e
            e = e.parent
        return None


def tbl(d=None, arr=None):
    t = LuaTable()
    if arr:
        for i, v in enumerate(arr):
            t.set(i + 1, v)
    if d:
        for k, v in d.items():
            t.set(k, v)
    return t


def to_py(v):
    if isinstance(v, LuaTable):
        n = v.length()
        if n and n == len(v.d):
            return [to_py(v.get(i + 1)) for i in range(n)]
        return {k: to_py(x) for k, x in v.d.items()}
    return v


def to_lua(v):
    if isinstance(v, dict):
        return tbl({k: to_lua(x) for k, x in v.items()})
    if isinstance(v, (list, tuple)):
        return tbl(arr=[to_lua(x) for x in v])
    if isinstance(v, int) and not isinstance(v, bool):
        return float(v)
    return v


class PyObj:
    """Base para objetos simulados (Roblox) expostos ao Luau."""
    lua_typeof = "userdata"

    def lua_index(self, key):
        raise LuaError(f"{type(self).__name__} não tem membro {key!r}")

    def lua_newindex(self, key, value):
        raise LuaError(f"não é possível definir {key!r} em {type(self).__name__}")


def lua_type(v):
    if isinstance(v, PyObj):
        return "userdata"
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "boolean"
    if isinstance(v, (int, float)):
        return "number"
    if isinstance(v, str):
        return "string"
    if isinstance(v, LuaTable):
        return "table"
    if callable(v):
        return "function"
    return "userdata"


def tostr(v):
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float):
        if v.is_integer() and abs(v) < 1e15:
            return str(int(v))
        return repr(v)
    if isinstance(v, int):
        return str(v)
    if isinstance(v, str):
        return v
    return f"{lua_type(v)}: {id(v):x}"


def truthy(v):
    return v is not None and v is not False


_CLASS = {"a": r"A-Za-z", "d": r"0-9", "l": r"a-z", "u": r"A-Z", "s": r"\s", "w": r"A-Za-z0-9",
          "x": r"0-9A-Fa-f", "c": r"\x00-\x1f\x7f", "p": r"!-/:-@\[-`{-~"}


def lua_pattern_to_re(pat):
    """Converte o subconjunto de padrões Lua usado no projeto para regex Python."""
    import re as _re
    out, i, n = [], 0, len(pat)
    in_set = False
    while i < n:
        c = pat[i]
        if c == "%" and i + 1 < n:
            d = pat[i + 1]
            if d in _CLASS:
                out.append(_CLASS[d] if in_set else "[" + _CLASS[d] + "]")
            elif d.upper() in _CLASS and d.isupper():
                out.append("[^" + _CLASS[d.lower()] + "]")
            else:
                out.append(_re.escape(d))
            i += 2
            continue
        if c == "[" and not in_set:
            in_set = True
            out.append("[")
            if i + 1 < n and pat[i + 1] == "^":
                out.append("^")
                i += 1
        elif c == "]" and in_set:
            in_set = False
            out.append("]")
        elif in_set:
            out.append(_re.escape(c) if c in "\\]^-" and c != "-" else c)
        elif c == "-":
            out.append("*?")
        elif c in ".^$*+?()":
            out.append(c)
        else:
            out.append(_re.escape(c))
        i += 1
    return "".join(out)


class Interp:
    def __init__(self, require_root=None):
        self.globals = Env()
        self.require_root = require_root
        self.module_cache = {}
        self._install_stdlib()

    # ----------------------------------------------------------- stdlib
    def _install_stdlib(self):
        g = self.globals.vars

        def _pairs(t):
            items = list(t.d.items())
            it = iter(items)

            def nxt(*_):
                try:
                    k, v = next(it)
                    return [float(k) if isinstance(k, int) else k, v]
                except StopIteration:
                    return [None]
            return [nxt, t, None]

        def _ipairs(t):
            state = {"i": 0}

            def nxt(*_):
                state["i"] += 1
                v = t.get(state["i"])
                if v is None:
                    return [None]
                return [float(state["i"]), v]
            return [nxt, t, None]

        def _tonumber(v, *_):
            if isinstance(v, (int, float)) and not isinstance(v, bool):
                return [float(v)]
            try:
                return [float(v)]
            except (TypeError, ValueError):
                return [None]

        def _error(msg=None, *_):
            raise LuaError(msg)

        def _assert(v=None, msg="assertion failed!", *rest):
            if not truthy(v):
                raise LuaError(msg)
            return [v, msg, *rest]

        def _pcall(f, *args):
            try:
                return [True, *self.call(f, list(args))]
            except LuaError as e:
                return [False, e.value]

        def _select(n, *args):
            if n == "#":
                return [float(len(args))]
            n = int(n)
            return list(args[n - 1:]) if n > 0 else list(args[n:])

        def _setmetatable(t, m):
            t.meta = m
            return [t]

        g.update({
            "pairs": lambda t: _pairs(t),
            "ipairs": lambda t: _ipairs(t),
            "type": lambda v=None: [lua_type(v)],
            "typeof": lambda v=None: [v.lua_typeof if isinstance(v, PyObj) else lua_type(v)],
            "tostring": lambda v=None: [tostr(v)],
            "tonumber": _tonumber,
            "error": _error,
            "assert": _assert,
            "pcall": _pcall,
            "select": _select,
            "setmetatable": _setmetatable,
            "getmetatable": lambda t: [t.meta],
            "print": lambda *a: (print("\t".join(tostr(x) for x in a)), [])[1],
            "next": lambda t, k=None: self._next(t, k),
        })

        def mround(x):
            return float(math.floor(x + 0.5)) if x >= 0 else -float(math.floor(-x + 0.5))

        g["math"] = tbl({
            "floor": lambda x: [float(math.floor(x))],
            "ceil": lambda x: [float(math.ceil(x))],
            "abs": lambda x: [abs(x)],
            "sqrt": lambda x: [math.sqrt(x)],
            "min": lambda *a: [min(a)],
            "max": lambda *a: [max(a)],
            "clamp": lambda x, a, b: [min(max(x, a), b)],
            "round": lambda x: [mround(x)],
            "huge": float("inf"),
            "pi": math.pi,
            "sign": lambda x: [float((x > 0) - (x < 0))],
            "fmod": lambda a, b: [math.fmod(a, b)],
            "random": lambda *a: [0.5],
            "rad": lambda x: [math.radians(x)],
            "deg": lambda x: [math.degrees(x)],
            "exp": lambda x: [math.exp(x)],
            "log": lambda x, b=None: [math.log(x) if b is None else math.log(x, b)],
            "sin": lambda x: [math.sin(x)],
            "cos": lambda x: [math.cos(x)],
            "atan2": lambda y, x: [math.atan2(y, x)],
        })

        def t_insert(t, a, b=None):
            if b is None:
                t.set(t.length() + 1, a)
            else:
                pos = int(a)
                n = t.length()
                for i in range(n, pos - 1, -1):
                    t.set(i + 1, t.get(i))
                t.set(pos, b)
            return []

        def t_remove(t, pos=None):
            n = t.length()
            if n == 0:
                return [None]
            pos = n if pos is None else int(pos)
            v = t.get(pos)
            for i in range(pos, n):
                t.set(i, t.get(i + 1))
            t.set(n, None)
            return [v]

        def t_sort(t, cmp=None):
            n = t.length()
            vals = [t.get(i + 1) for i in range(n)]
            import functools
            if cmp is None:
                vals.sort(key=lambda v: v)
            else:
                def c(a, b):
                    if truthy(self.call(cmp, [a, b])[0]):
                        return -1
                    if truthy(self.call(cmp, [b, a])[0]):
                        return 1
                    return 0
                vals.sort(key=functools.cmp_to_key(c))
            for i, v in enumerate(vals):
                t.set(i + 1, v)
            return []

        def t_find(t, v, init=None):
            for i in range(int(init or 1), t.length() + 1):
                if t.get(i) == v:
                    return [float(i)]
            return [None]

        def t_clear(t):
            t.d.clear()
            return []

        def t_concat(t, sep="", *_):
            return ["".join([]) if t.length() == 0 else sep.join(tostr(t.get(i + 1)) for i in range(t.length()))]

        g["table"] = tbl({
            "insert": t_insert, "remove": t_remove, "sort": t_sort, "find": t_find,
            "clear": t_clear, "concat": t_concat,
            "clone": lambda t: [tbl(dict(t.d))],
            "create": lambda n, v=None: [tbl(arr=[v] * int(n)) if v is not None else LuaTable()],
            "unpack": lambda t, i=1, j=None: [t.get(k) for k in range(int(i), int(j if j is not None else t.length()) + 1)],
        })

        def s_format(fmt, *args):
            out, ai, i = [], 0, 0
            while i < len(fmt):
                c = fmt[i]
                if c != "%":
                    out.append(c)
                    i += 1
                    continue
                j = i + 1
                while fmt[j] in "-+ #0123456789.":
                    j += 1
                spec = fmt[i:j + 1]
                conv = fmt[j]
                if conv == "%":
                    out.append("%")
                elif conv in "di":
                    out.append(spec[:-1].__add__("d") % int(args[ai])); ai += 1
                elif conv in "fgeEx":
                    out.append(spec % (args[ai] if conv != "x" else int(args[ai]))); ai += 1
                elif conv == "s":
                    out.append(spec % tostr(args[ai])); ai += 1
                elif conv == "q":
                    out.append(repr(args[ai])); ai += 1
                else:
                    raise LuaError("formato não suportado " + spec)
                i = j + 1
            return ["".join(out)]

        def s_rep(s, n, sep=""):
            return [sep.join([s] * int(n))]

        import re as _re

        def s_match(st, pat, init=1):
            m = _re.compile(lua_pattern_to_re(pat)).search(st, int(init) - 1)
            if not m:
                return [None]
            return list(m.groups()) if m.groups() else [m.group(0)]

        def s_find(st, pat, init=1, plain=False):
            init = int(init or 1)
            if plain:
                k = st.find(pat, init - 1)
                return [None] if k < 0 else [float(k + 1), float(k + len(pat))]
            m = _re.compile(lua_pattern_to_re(pat)).search(st, init - 1)
            if not m:
                return [None]
            return [float(m.start() + 1), float(m.end())]

        def s_gsub(st, pat, repl, *_):
            rx = _re.compile(lua_pattern_to_re(pat))
            count = [0]

            def sub(m):
                count[0] += 1
                if isinstance(repl, str):
                    return _re.sub(r"%(.)", lambda mm: m.group(0) if mm.group(1) == "0" else (m.group(int(mm.group(1))) if mm.group(1).isdigit() else mm.group(1)), repl)
                if isinstance(repl, LuaTable):
                    v = repl.get(m.group(0))
                    return m.group(0) if v is None or v is False else tostr(v)
                v = self.call(repl, [m.group(0)])
                return m.group(0) if not v or v[0] is None or v[0] is False else tostr(v[0])
            return [rx.sub(sub, st), float(count[0])]

        g["utf8"] = tbl({
            "len": lambda st, *a: [float(len(st.encode("utf-8").decode("utf-8")))],
            "offset": lambda st, n, *a: [float(len(st[:int(n) - 1].encode("utf-8")) + 1)],
            "char": lambda *a: ["".join(chr(int(x)) for x in a)],
        })
        g["string"] = tbl({
            "match": s_match,
            "find": s_find,
            "gsub": s_gsub,
            "format": s_format,
            "rep": s_rep,
            "sub": lambda s, i, j=-1: [self._sub(s, int(i), int(j))],
            "len": lambda s: [float(len(s))],
            "upper": lambda s: [s.upper()],
            "lower": lambda s: [s.lower()],
        })
        g["os"] = tbl({"clock": lambda: [0.0], "time": lambda *a: [1767225600.0]})

    @staticmethod
    def _sub(s, i, j):
        n = len(s)
        if i < 0:
            i = max(n + i + 1, 1)
        elif i == 0:
            i = 1
        if j < 0:
            j = n + j + 1
        elif j > n:
            j = n
        return s[i - 1:j] if i <= j else ""

    def _next(self, t, k):
        keys = list(t.d.keys())
        if k is None:
            idx = 0
        else:
            if isinstance(k, float) and k.is_integer():
                k = int(k)
            idx = keys.index(k) + 1
        if idx >= len(keys):
            return [None]
        kk = keys[idx]
        return [float(kk) if isinstance(kk, int) else kk, t.d[kk]]

    # ----------------------------------------------------------- loading
    def load_file(self, path, env_vars=None):
        path = os.path.abspath(path)
        if path in self.module_cache:
            return self.module_cache[path]
        with open(path, encoding="utf-8") as fh:
            tree = parse(fh.read(), path)
        env = Env(self.globals)
        env.vars.update(env_vars or {})
        try:
            self.exec_block(tree[1], env, [])
            res = None
        except ReturnEx as r:
            res = r.vals[0] if r.vals else None
        self.module_cache[path] = res
        return res

    # ----------------------------------------------------------- calls
    def call(self, f, args):
        if isinstance(f, LuaFunction):
            return self.call_function(f, args)
        if isinstance(f, LuaTable) and f.meta is not None and f.meta.get("__call"):
            return self.call(f.meta.get("__call"), [f] + args)
        if callable(f):
            r = f(*args)
            if r is None:
                return []
            return r if isinstance(r, list) else [r]
        raise LuaError(f"tentativa de chamar {lua_type(f)}")

    def call_function(self, f, args):
        _, params, vararg, body, line, name = f.node
        env = Env(f.env)
        for i, p in enumerate(params):
            env.vars[p] = args[i] if i < len(args) else None
        varargs = args[len(params):] if vararg else []
        try:
            self.exec_block(body, env, varargs)
        except ReturnEx as r:
            return r.vals
        return []

    # ----------------------------------------------------------- statements
    def exec_block(self, stats, env, varargs):
        for st in stats:
            self.exec_stat(st, env, varargs)

    def exec_stat(self, st, env, va):
        k = st[0]
        if k == "Local":
            vals = self.eval_list(st[2], env, va)
            for i, n in enumerate(st[1]):
                env.vars[n] = vals[i] if i < len(vals) else None
        elif k == "LocalFunction":
            env.vars[st[1]] = None
            env.vars[st[1]] = LuaFunction(st[2], env, self)
        elif k == "FunctionStat":
            self.assign(st[1], LuaFunction(st[2], env, self), env, va)
        elif k == "If":
            for cond, block in st[1]:
                if truthy(self.eval(cond, env, va)):
                    self.exec_block(block, Env(env), va)
                    return
            if st[2] is not None:
                self.exec_block(st[2], Env(env), va)
        elif k == "While":
            while truthy(self.eval(st[1], env, va)):
                try:
                    self.exec_block(st[2], Env(env), va)
                except BreakEx:
                    break
                except ContinueEx:
                    continue
        elif k == "Do":
            self.exec_block(st[1], Env(env), va)
        elif k == "NumFor":
            a = self.eval(st[2], env, va)
            b = self.eval(st[3], env, va)
            c = self.eval(st[4], env, va) if st[4] is not None else 1.0
            i = a
            while (c > 0 and i <= b) or (c < 0 and i >= b):
                e = Env(env)
                e.vars[st[1]] = i
                try:
                    self.exec_block(st[5], e, va)
                except BreakEx:
                    break
                except ContinueEx:
                    pass
                i += c
        elif k == "GenFor":
            vals = self.eval_list(st[2], env, va)
            f, s, ctl = (vals + [None, None, None])[:3]
            if isinstance(f, LuaTable):  # iteração generalizada do Luau
                f, s, ctl = self.globals.vars["pairs"](f)
            while True:
                rs = self.call(f, [s, ctl])
                if not rs or rs[0] is None:
                    break
                ctl = rs[0]
                e = Env(env)
                for i, n in enumerate(st[1]):
                    e.vars[n] = rs[i] if i < len(rs) else None
                try:
                    self.exec_block(st[3], e, va)
                except BreakEx:
                    break
                except ContinueEx:
                    pass
        elif k == "Repeat":
            while True:
                e = Env(env)
                try:
                    self.exec_block(st[1], e, va)
                except BreakEx:
                    break
                except ContinueEx:
                    pass
                if truthy(self.eval(st[2], e, va)):
                    break
        elif k == "Return":
            raise ReturnEx(self.eval_list(st[1], env, va))
        elif k == "Break":
            raise BreakEx()
        elif k == "Continue":
            raise ContinueEx()
        elif k == "Assign":
            vals = self.eval_list(st[2], env, va)
            for i, tg in enumerate(st[1]):
                self.assign(tg, vals[i] if i < len(vals) else None, env, va)
        elif k == "CompoundAssign":
            cur = self.eval(st[2], env, va)
            rhs = self.eval(st[3], env, va)
            self.assign(st[2], self.binop(st[1], cur, rhs, st[4]), env, va)
        elif k == "ExprStat":
            self.eval_multi(st[1], env, va)
        else:
            raise AssertionError(k)

    def assign(self, tg, v, env, va):
        if tg[0] == "Name":
            e = env.lookup(tg[1])
            (e or self.globals).vars[tg[1]] = v
        else:
            t = self.eval(tg[1], env, va)
            key = self.eval(tg[2], env, va)
            if isinstance(t, PyObj):
                t.lua_newindex(key, v)
                return
            if isinstance(t, LuaTable) and t.meta is not None and t.meta.get("__newindex") is not None and t.get(key) is None:
                self.call(t.meta.get("__newindex"), [t, key, v])
                return
            if not isinstance(t, LuaTable):
                raise LuaError(f"indexar {lua_type(t)} (linha {tg[3]})")
            t.set(key, v)

    # ----------------------------------------------------------- expressions
    def eval_list(self, exprs, env, va):
        out = []
        for i, e in enumerate(exprs):
            if i == len(exprs) - 1:
                out.extend(self.eval_multi(e, env, va))
            else:
                out.append(self.eval(e, env, va))
        return out

    def eval_multi(self, e, env, va):
        k = e[0]
        if k == "Call":
            f = self.eval(e[1], env, va)
            args = self.eval_list(e[2], env, va)
            try:
                return self.call(f, args)
            except LuaError as ex:
                if isinstance(ex.value, str) and "(linha" not in ex.value:
                    ex.value = f"{ex.value} (linha {e[3]})"
                raise
        if k == "Method":
            obj = self.eval(e[1], env, va)
            if isinstance(obj, str):
                f = self.globals.vars["string"].get(e[2])
            elif isinstance(obj, PyObj):
                try:
                    f = obj.lua_index(e[2])
                except LuaError as ex:
                    raise LuaError(f"{ex.value} (linha {e[4]})")
            elif isinstance(obj, LuaTable):
                f = obj.get(e[2])
            else:
                raise LuaError(f"método {e[2]} em {lua_type(obj)} (linha {e[4]})")
            if f is None:
                raise LuaError(f"método inexistente {e[2]} (linha {e[4]})")
            return self.call(f, [obj] + self.eval_list(e[3], env, va))
        if k == "Vararg":
            return list(va)
        return [self.eval(e, env, va)]

    def eval(self, e, env, va):
        k = e[0]
        if k == "Number":
            return e[1]
        if k == "String":
            return e[1]
        if k == "Nil":
            return None
        if k == "True":
            return True
        if k == "False":
            return False
        if k == "Name":
            en = env.lookup(e[1])
            return (en or self.globals).vars.get(e[1])
        if k == "Index":
            t = self.eval(e[1], env, va)
            key = self.eval(e[2], env, va)
            if isinstance(t, LuaTable):
                v = t.get(key)
                idx = t.meta.get("__index") if (v is None and t.meta is not None) else None
                if idx is not None and not isinstance(idx, LuaTable):
                    r = self.call(idx, [t, key])
                    return r[0] if r else None
                return v
            if isinstance(t, PyObj):
                try:
                    return t.lua_index(key)
                except LuaError as ex:
                    raise LuaError(f"{ex.value} (linha {e[3]})")
            if isinstance(t, str):
                return self.globals.vars["string"].get(key)
            raise LuaError(f"indexar {lua_type(t)} com {tostr(key)!r} (linha {e[3]})")
        if k in ("Call", "Method", "Vararg"):
            r = self.eval_multi(e, env, va)
            return r[0] if r else None
        if k == "Paren":
            return self.eval(e[1], env, va)
        if k == "Function":
            return LuaFunction(e, env, self)
        if k == "Table":
            t = LuaTable()
            n = 1
            items = e[1]
            for idx, it in enumerate(items):
                if it[0] == "pos":
                    if idx == len(items) - 1:
                        for v in self.eval_multi(it[1], env, va):
                            t.set(n, v)
                            n += 1
                    else:
                        t.set(n, self.eval(it[1], env, va))
                        n += 1
                else:
                    t.set(self.eval(it[1], env, va), self.eval(it[2], env, va))
            return t
        if k == "IfExpr":
            for c, v in e[1]:
                if truthy(self.eval(c, env, va)):
                    return self.eval(v, env, va)
            return self.eval(e[2], env, va)
        if k == "Unop":
            v = self.eval(e[2], env, va)
            if e[1] == "not":
                return not truthy(v)
            if e[1] == "-":
                if isinstance(v, PyObj):
                    return -v
                self._num(v, e[3])
                return -v
            if e[1] == "#":
                if isinstance(v, str):
                    return float(len(v))
                return float(v.length())
        if k == "Binop":
            op = e[1]
            if op == "and":
                a = self.eval(e[2], env, va)
                return self.eval(e[3], env, va) if truthy(a) else a
            if op == "or":
                a = self.eval(e[2], env, va)
                return a if truthy(a) else self.eval(e[3], env, va)
            return self.binop(op, self.eval(e[2], env, va), self.eval(e[3], env, va), e[4])
        raise AssertionError(k)

    @staticmethod
    def _num(v, line):
        if not isinstance(v, (int, float)) or isinstance(v, bool):
            raise LuaError(f"aritmética com {lua_type(v)} (linha {line})")

    def binop(self, op, a, b, line):
        if isinstance(a, PyObj) or isinstance(b, PyObj):
            if op == "==":
                return a is b or (type(a) is type(b) and hasattr(a, "lua_eq") and a.lua_eq(b))
            if op == "~=":
                return not self.binop("==", a, b, line)
            import operator
            fn = {"+": operator.add, "-": operator.sub, "*": operator.mul, "/": operator.truediv}.get(op)
            if fn is None:
                raise LuaError(f"operador {op} não suportado em userdata (linha {line})")
            try:
                return fn(a, b)
            except TypeError:
                raise LuaError(f"aritmética inválida {lua_type(a)} {op} {lua_type(b)} (linha {line})")
        if op == "==":
            return a == b if type(a) is type(b) or (isinstance(a, (int, float)) and isinstance(b, (int, float))) else False
        if op == "~=":
            return not self.binop("==", a, b, line)
        if op == "..":
            for v in (a, b):
                if not isinstance(v, (str, int, float)) or isinstance(v, bool):
                    raise LuaError(f"concatenar {lua_type(v)} (linha {line})")
            return tostr(a) + tostr(b)
        if op in ("<", ">", "<=", ">="):
            if not ((isinstance(a, str) and isinstance(b, str)) or
                    (isinstance(a, (int, float)) and isinstance(b, (int, float)) and not isinstance(a, bool) and not isinstance(b, bool))):
                raise LuaError(f"comparar {lua_type(a)} com {lua_type(b)} (linha {line})")
            return {"<": a < b, ">": a > b, "<=": a <= b, ">=": a >= b}[op]
        self._num(a, line)
        self._num(b, line)
        if op == "+":
            return a + b
        if op == "-":
            return a - b
        if op == "*":
            return a * b
        if op == "/":
            if b == 0:
                return math.copysign(float("inf"), a) if a != 0 else float("nan")
            return a / b
        if op == "//":
            return float(math.floor(a / b))
        if op == "%":
            return a - math.floor(a / b) * b
        if op == "^":
            return float(a) ** b
        raise AssertionError(op)
