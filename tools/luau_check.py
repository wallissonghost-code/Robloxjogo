#!/usr/bin/env python3
"""
Verificador estático leve para o código Luau deste projeto.

Não substitui o Roblox Studio nem o luau-analyze. Ele cobre o subconjunto de
Luau usado no projeto (sem anotações de tipo) e verifica:
  * sintaxe (blocos, expressões, atribuições compostas, if-expressions, continue);
  * variáveis globais desconhecidas (erros de digitação viram nil em runtime);
  * atribuição a globais (proibida no projeto);
  * ModuleScripts que não terminam com `return`;
  * `require(...)` apontando para módulos que não existem na árvore do Rojo.

Também expõe `parse()` para o mini-interpretador usado nos testes de regras puras.

Uso: python3 tools/luau_check.py [raiz-do-repo]
"""
import json
import os
import re
import sys

KEYWORDS = {
    "and", "break", "do", "else", "elseif", "end", "false", "for", "function",
    "if", "in", "local", "nil", "not", "or", "repeat", "return", "then", "true",
    "until", "while",
}

ROBLOX_GLOBALS = {
    "game", "workspace", "script", "plugin", "shared", "_G", "_VERSION",
    "Instance", "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Enum",
    "BrickColor", "TweenInfo", "Ray", "RaycastParams", "OverlapParams", "Rect",
    "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence",
    "ColorSequenceKeypoint", "PhysicalProperties", "Region3", "DateTime", "Random",
    "Font", "Axes", "Faces", "PathWaypoint", "Vector3int16", "Vector2int16",
    "task", "math", "table", "string", "os", "coroutine", "debug", "utf8", "bit32", "buffer",
    "typeof", "type", "pairs", "ipairs", "next", "select", "tostring", "tonumber",
    "pcall", "xpcall", "error", "assert", "print", "warn", "require", "setmetatable",
    "getmetatable", "rawget", "rawset", "rawequal", "rawlen", "unpack", "newproxy",
    "tick", "time", "gcinfo",
}


class LuauSyntaxError(Exception):
    def __init__(self, msg, line):
        super().__init__(f"linha {line}: {msg}")
        self.line = line


# ---------------------------------------------------------------- tokenizer
TOKEN_RE_OPS = [
    "...", "..=", "//=", "==", "~=", "<=", ">=", "+=", "-=", "*=", "/=", "%=", "^=",
    "//", "..", "::", "->",
    "+", "-", "*", "/", "%", "^", "#", "<", ">", "=", "(", ")", "{", "}", "[", "]",
    ";", ":", ",", ".", "?", "|", "&",
]


def tokenize(src):
    toks = []
    i, n, line = 0, len(src), 1

    def long_bracket(pos):
        m = re.match(r"\[(=*)\[", src[pos:])
        if not m:
            return None
        level = m.group(1)
        close = "]" + level + "]"
        end = src.find(close, pos + len(m.group(0)))
        if end < 0:
            raise LuauSyntaxError("string/comentário longo não fechado", line)
        return src[pos + len(m.group(0)):end], end + len(close)

    while i < n:
        c = src[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        if c in " \t\r":
            i += 1
            continue
        if src.startswith("--", i):
            lb = long_bracket(i + 2) if i + 2 < n and src[i + 2] == "[" else None
            if lb:
                body, j = lb
                line += src[i:j].count("\n")
                i = j
            else:
                j = src.find("\n", i)
                i = n if j < 0 else j
            continue
        if c.isalpha() or c == "_":
            m = re.match(r"[A-Za-z_][A-Za-z0-9_]*", src[i:])
            w = m.group(0)
            toks.append(("kw" if w in KEYWORDS else "name", w, line))
            i += len(w)
            continue
        if c.isdigit() or (c == "." and i + 1 < n and src[i + 1].isdigit()):
            m = re.match(r"0[xX][0-9A-Fa-f_]+|0[bB][01_]+|(\d[\d_]*)?(\.[\d_]*)?([eE][+-]?\d+)?", src[i:])
            s = m.group(0)
            if not s:
                raise LuauSyntaxError("número inválido", line)
            clean = s.replace("_", "")
            if clean[:2].lower() == "0x":
                val = float(int(clean, 16))
            elif clean[:2].lower() == "0b":
                val = float(int(clean[2:], 2))
            else:
                val = float(clean)
            toks.append(("number", val, line))
            i += len(s)
            continue
        if c in "\"'":
            j = i + 1
            buf = []
            while True:
                if j >= n or src[j] == "\n":
                    raise LuauSyntaxError("string não fechada", line)
                ch = src[j]
                if ch == "\\":
                    nx = src[j + 1]
                    esc = {"n": "\n", "t": "\t", "\\": "\\", '"': '"', "'": "'", "r": "\r", "0": "\0", "a": "\a", "b": "\b"}
                    if nx in esc:
                        buf.append(esc[nx])
                        j += 2
                        continue
                    if nx == "u":
                        m = re.match(r"u\{([0-9A-Fa-f]+)\}", src[j + 1:])
                        if not m:
                            raise LuauSyntaxError("escape \\u inválido", line)
                        buf.append(chr(int(m.group(1), 16)))
                        j += 1 + len(m.group(0))
                        continue
                    if nx.isdigit():
                        m = re.match(r"\d{1,3}", src[j + 1:])
                        buf.append(chr(int(m.group(0))))
                        j += 1 + len(m.group(0))
                        continue
                    raise LuauSyntaxError(f"escape inválido \\{nx}", line)
                if ch == c:
                    break
                buf.append(ch)
                j += 1
            toks.append(("string", "".join(buf), line))
            i = j + 1
            continue
        if c == "`":
            raise LuauSyntaxError("strings interpoladas (`) não são usadas no projeto", line)
        if c == "[":
            lb = long_bracket(i)
            if lb:
                body, j = lb
                if body.startswith("\n"):
                    body = body[1:]
                toks.append(("string", body, line))
                line += src[i:j].count("\n")
                i = j
                continue
        for op in TOKEN_RE_OPS:
            if src.startswith(op, i):
                toks.append(("op", op, line))
                i += len(op)
                break
        else:
            raise LuauSyntaxError(f"caractere inesperado {c!r}", line)
    toks.append(("eof", None, line))
    return toks


# ---------------------------------------------------------------- parser
BINARY_PRIORITY = {
    "or": (1, 1), "and": (2, 2),
    "<": (3, 3), ">": (3, 3), "<=": (3, 3), ">=": (3, 3), "~=": (3, 3), "==": (3, 3),
    "..": (5, 4),  # associativo à direita
    "+": (6, 6), "-": (6, 6),
    "*": (7, 7), "/": (7, 7), "//": (7, 7), "%": (7, 7),
    "^": (10, 9),  # associativo à direita
}
UNARY_PRIORITY = 8
COMPOUND = {"+=", "-=", "*=", "/=", "//=", "%=", "^=", "..="}


class Parser:
    def __init__(self, src, chunkname="?"):
        self.toks = tokenize(src)
        self.p = 0
        self.chunkname = chunkname

    # helpers
    def peek(self, k=0):
        return self.toks[self.p + k]

    def next(self):
        t = self.toks[self.p]
        self.p += 1
        return t

    def check(self, kind, val=None):
        t = self.peek()
        return t[0] == kind and (val is None or t[1] == val)

    def check_kw(self, w):
        return self.check("kw", w)

    def check_op(self, o):
        return self.check("op", o)

    def accept_kw(self, w):
        if self.check_kw(w):
            return self.next()
        return None

    def accept_op(self, o):
        if self.check_op(o):
            return self.next()
        return None

    def expect_kw(self, w, opener=None):
        if not self.check_kw(w):
            t = self.peek()
            extra = f" (para fechar '{opener[0]}' da linha {opener[1]})" if opener else ""
            raise LuauSyntaxError(f"esperado '{w}'{extra}, encontrado {t[1]!r}", t[2])
        return self.next()

    def expect_op(self, o):
        if not self.check_op(o):
            t = self.peek()
            raise LuauSyntaxError(f"esperado '{o}', encontrado {t[1]!r}", t[2])
        return self.next()

    def expect_name(self):
        t = self.peek()
        if t[0] != "name":
            raise LuauSyntaxError(f"esperado nome, encontrado {t[1]!r}", t[2])
        return self.next()

    # grammar
    def parse_chunk(self):
        body = self.block()
        if not self.check("eof"):
            t = self.peek()
            raise LuauSyntaxError(f"token inesperado {t[1]!r}", t[2])
        return ("Chunk", body)

    def block_end(self):
        t = self.peek()
        return t[0] == "eof" or (t[0] == "kw" and t[1] in ("end", "else", "elseif", "until"))

    def block(self):
        stats = []
        while not self.block_end():
            if self.accept_op(";"):
                continue
            st = self.statement()
            stats.append(st)
            if st[0] in ("Return", "Break", "Continue"):
                self.accept_op(";")
                if not self.block_end():
                    t = self.peek()
                    raise LuauSyntaxError(f"'{st[0].lower()}' deve ser a última instrução do bloco", t[2])
                break
        return stats

    def statement(self):
        t = self.peek()
        line = t[2]
        if t[0] == "kw":
            w = t[1]
            if w == "local":
                self.next()
                if self.accept_kw("function"):
                    name = self.expect_name()[1]
                    f = self.funcbody(line, name)
                    return ("LocalFunction", name, f, line)
                names = [self.expect_name()[1]]
                while self.accept_op(","):
                    names.append(self.expect_name()[1])
                exprs = []
                if self.accept_op("="):
                    exprs = self.explist()
                return ("Local", names, exprs, line)
            if w == "function":
                self.next()
                n = self.expect_name()
                target = ("Name", n[1], n[2])
                is_method = False
                fullname = n[1]
                while self.check_op(".") or self.check_op(":"):
                    op = self.next()[1]
                    k = self.expect_name()[1]
                    fullname += op + k
                    target = ("Index", target, ("String", k), line)
                    if op == ":":
                        is_method = True
                        break
                f = self.funcbody(line, fullname, is_method)
                return ("FunctionStat", target, f, line)
            if w == "if":
                self.next()
                clauses = []
                cond = self.expr()
                self.expect_kw("then")
                clauses.append((cond, self.block()))
                orelse = None
                while True:
                    if self.accept_kw("elseif"):
                        c = self.expr()
                        self.expect_kw("then")
                        clauses.append((c, self.block()))
                    elif self.accept_kw("else"):
                        orelse = self.block()
                        self.expect_kw("end", ("if", line))
                        break
                    else:
                        self.expect_kw("end", ("if", line))
                        break
                return ("If", clauses, orelse, line)
            if w == "while":
                self.next()
                c = self.expr()
                self.expect_kw("do")
                b = self.block()
                self.expect_kw("end", ("while", line))
                return ("While", c, b, line)
            if w == "do":
                self.next()
                b = self.block()
                self.expect_kw("end", ("do", line))
                return ("Do", b, line)
            if w == "for":
                self.next()
                n1 = self.expect_name()[1]
                if self.accept_op("="):
                    a = self.expr()
                    self.expect_op(",")
                    b = self.expr()
                    c = None
                    if self.accept_op(","):
                        c = self.expr()
                    self.expect_kw("do")
                    body = self.block()
                    self.expect_kw("end", ("for", line))
                    return ("NumFor", n1, a, b, c, body, line)
                names = [n1]
                while self.accept_op(","):
                    names.append(self.expect_name()[1])
                self.expect_kw("in")
                exprs = self.explist()
                self.expect_kw("do")
                body = self.block()
                self.expect_kw("end", ("for", line))
                return ("GenFor", names, exprs, body, line)
            if w == "repeat":
                self.next()
                b = self.block()
                self.expect_kw("until", ("repeat", line))
                c = self.expr()
                return ("Repeat", b, c, line)
            if w == "return":
                self.next()
                exprs = []
                if not self.block_end() and not self.check_op(";"):
                    exprs = self.explist()
                return ("Return", exprs, line)
            if w == "break":
                self.next()
                return ("Break", line)
        if t[0] == "name" and t[1] == "continue":
            nt = self.peek(1)
            if not (nt[0] == "op" and nt[1] in ("(", ".", "[", ":", "=", ",", "{")) and nt[0] != "string":
                self.next()
                return ("Continue", line)
        if t[0] == "name" and t[1] in ("type", "export") and self.peek(1)[0] == "name":
            raise LuauSyntaxError("declarações de tipo não são usadas no projeto", line)
        # expression statement
        e = self.suffixedexp()
        if self.check_op("=") or self.check_op(","):
            targets = [e]
            while self.accept_op(","):
                targets.append(self.suffixedexp())
            for tg in targets:
                if tg[0] not in ("Name", "Index"):
                    raise LuauSyntaxError("alvo de atribuição inválido", line)
            self.expect_op("=")
            exprs = self.explist()
            return ("Assign", targets, exprs, line)
        t2 = self.peek()
        if t2[0] == "op" and t2[1] in COMPOUND:
            if e[0] not in ("Name", "Index"):
                raise LuauSyntaxError("alvo de atribuição composta inválido", line)
            self.next()
            v = self.expr()
            return ("CompoundAssign", t2[1][:-1], e, v, line)
        if e[0] not in ("Call", "Method"):
            raise LuauSyntaxError("expressão solta não é instrução (falta '=' ou chamada?)", line)
        return ("ExprStat", e, line)

    def funcbody(self, line, name="<anon>", is_method=False):
        self.expect_op("(")
        params = []
        vararg = False
        if is_method:
            params.append("self")
        if not self.check_op(")"):
            while True:
                if self.accept_op("..."):
                    vararg = True
                    break
                params.append(self.expect_name()[1])
                if not self.accept_op(","):
                    break
        self.expect_op(")")
        body = self.block()
        self.expect_kw("end", ("function " + name, line))
        return ("Function", params, vararg, body, line, name)

    def explist(self):
        es = [self.expr()]
        while self.accept_op(","):
            es.append(self.expr())
        return es

    def expr(self, limit=0):
        t = self.peek()
        if (t[0] == "kw" and t[1] == "not") or (t[0] == "op" and t[1] in ("-", "#")):
            self.next()
            operand = self.expr(UNARY_PRIORITY)
            left = ("Unop", t[1], operand, t[2])
        else:
            left = self.simpleexp()
        while True:
            t = self.peek()
            op = t[1] if t[0] in ("op", "kw") else None
            if op not in BINARY_PRIORITY:
                break
            lp, rp = BINARY_PRIORITY[op]
            if lp <= limit:
                break
            self.next()
            right = self.expr(rp)
            left = ("Binop", op, left, right, t[2])
        return left

    def simpleexp(self):
        t = self.peek()
        if t[0] == "number":
            self.next()
            return ("Number", t[1])
        if t[0] == "string":
            self.next()
            return ("String", t[1])
        if t[0] == "kw":
            if t[1] == "nil":
                self.next()
                return ("Nil",)
            if t[1] == "true":
                self.next()
                return ("True",)
            if t[1] == "false":
                self.next()
                return ("False",)
            if t[1] == "function":
                self.next()
                return self.funcbody(t[2])
            if t[1] == "if":
                self.next()
                clauses = []
                c = self.expr()
                self.expect_kw("then")
                clauses.append((c, self.expr()))
                while self.accept_kw("elseif"):
                    c = self.expr()
                    self.expect_kw("then")
                    clauses.append((c, self.expr()))
                self.expect_kw("else")
                orelse = self.expr()
                return ("IfExpr", clauses, orelse, t[2])
        if t[0] == "op":
            if t[1] == "...":
                self.next()
                return ("Vararg", t[2])
            if t[1] == "{":
                return self.table()
        return self.suffixedexp()

    def primaryexp(self):
        t = self.peek()
        if t[0] == "name":
            self.next()
            return ("Name", t[1], t[2])
        if self.accept_op("("):
            e = self.expr()
            self.expect_op(")")
            return ("Paren", e)
        raise LuauSyntaxError(f"expressão inesperada {t[1]!r}", t[2])

    def suffixedexp(self):
        e = self.primaryexp()
        while True:
            t = self.peek()
            if t[0] == "op" and t[1] == ".":
                self.next()
                k = self.expect_name()[1]
                e = ("Index", e, ("String", k), t[2])
            elif t[0] == "op" and t[1] == "[":
                self.next()
                k = self.expr()
                self.expect_op("]")
                e = ("Index", e, k, t[2])
            elif t[0] == "op" and t[1] == ":":
                self.next()
                name = self.expect_name()[1]
                args = self.callargs()
                e = ("Method", e, name, args, t[2])
            elif (t[0] == "op" and t[1] in ("(", "{")) or t[0] == "string":
                if t[0] == "op" and t[1] == "(" and t[2] != self.toks[self.p - 1][2]:
                    raise LuauSyntaxError("chamada ambígua: '(' em nova linha", t[2])
                args = self.callargs()
                e = ("Call", e, args, t[2])
            else:
                return e

    def callargs(self):
        t = self.peek()
        if t[0] == "string":
            self.next()
            return [("String", t[1])]
        if t[0] == "op" and t[1] == "{":
            return [self.table()]
        self.expect_op("(")
        if self.accept_op(")"):
            return []
        args = self.explist()
        self.expect_op(")")
        return args

    def table(self):
        line = self.expect_op("{")[2]
        items = []  # ("pos", e) | ("kv", k, v)
        while not self.check_op("}"):
            if self.check_op("["):
                self.next()
                k = self.expr()
                self.expect_op("]")
                self.expect_op("=")
                items.append(("kv", k, self.expr()))
            elif self.peek()[0] == "name" and self.peek(1)[0] == "op" and self.peek(1)[1] == "=":
                k = self.next()[1]
                self.next()
                items.append(("kv", ("String", k), self.expr()))
            else:
                items.append(("pos", self.expr()))
            if not (self.accept_op(",") or self.accept_op(";")):
                break
        self.expect_op("}")
        return ("Table", items, line)


def parse(src, chunkname="?"):
    return Parser(src, chunkname).parse_chunk()


# ---------------------------------------------------------------- scope analysis
class Scoper:
    def __init__(self, allowed):
        self.allowed = allowed
        self.errors = []
        self.scopes = []

    def push(self):
        self.scopes.append(set())

    def pop(self):
        self.scopes.pop()

    def declare(self, n):
        self.scopes[-1].add(n)

    def is_local(self, n):
        return any(n in s for s in self.scopes)

    def use(self, n, line):
        if not self.is_local(n) and n not in self.allowed:
            self.errors.append(f"linha {line}: global desconhecida '{n}'")

    def block(self, stats, vararg):
        for st in stats:
            self.stat(st, vararg)

    def stat(self, st, vararg):
        k = st[0]
        if k == "Local":
            for e in st[2]:
                self.expr(e, vararg)
            for n in st[1]:
                self.declare(n)
        elif k == "LocalFunction":
            self.declare(st[1])
            self.func(st[2])
        elif k == "FunctionStat":
            tg = st[1]
            if tg[0] == "Name":
                if not self.is_local(tg[1]):
                    self.errors.append(f"linha {st[3]}: função global '{tg[1]}' (use local)")
            else:
                self.expr(tg, vararg)
            self.func(st[2])
        elif k == "If":
            for c, b in st[1]:
                self.expr(c, vararg)
                self.push(); self.block(b, vararg); self.pop()
            if st[2] is not None:
                self.push(); self.block(st[2], vararg); self.pop()
        elif k == "While":
            self.expr(st[1], vararg)
            self.push(); self.block(st[2], vararg); self.pop()
        elif k == "Do":
            self.push(); self.block(st[1], vararg); self.pop()
        elif k == "NumFor":
            for e in (st[2], st[3], st[4]):
                if e is not None:
                    self.expr(e, vararg)
            self.push(); self.declare(st[1]); self.block(st[5], vararg); self.pop()
        elif k == "GenFor":
            for e in st[2]:
                self.expr(e, vararg)
            self.push()
            for n in st[1]:
                self.declare(n)
            self.block(st[3], vararg)
            self.pop()
        elif k == "Repeat":
            self.push(); self.block(st[1], vararg); self.expr(st[2], vararg); self.pop()
        elif k == "Return":
            for e in st[1]:
                self.expr(e, vararg)
        elif k in ("Break", "Continue"):
            pass
        elif k == "Assign":
            for e in st[2]:
                self.expr(e, vararg)
            for tg in st[1]:
                if tg[0] == "Name":
                    if not self.is_local(tg[1]):
                        self.errors.append(f"linha {st[3]}: atribuição a global '{tg[1]}'")
                else:
                    self.expr(tg, vararg)
        elif k == "CompoundAssign":
            self.expr(st[2], vararg)
            self.expr(st[3], vararg)
        elif k == "ExprStat":
            self.expr(st[1], vararg)
        else:
            raise AssertionError(k)

    def func(self, f):
        _, params, vararg, body, line, name = f
        self.push()
        for p in params:
            self.declare(p)
        self.block(body, vararg)
        self.pop()

    def expr(self, e, vararg):
        k = e[0]
        if k == "Name":
            self.use(e[1], e[2])
        elif k == "Index":
            self.expr(e[1], vararg)
            self.expr(e[2], vararg)
        elif k == "Call":
            self.expr(e[1], vararg)
            for a in e[2]:
                self.expr(a, vararg)
        elif k == "Method":
            self.expr(e[1], vararg)
            for a in e[3]:
                self.expr(a, vararg)
        elif k == "Function":
            self.func(e)
        elif k == "Binop":
            self.expr(e[2], vararg)
            self.expr(e[3], vararg)
        elif k == "Unop":
            self.expr(e[2], vararg)
        elif k == "Paren":
            self.expr(e[1], vararg)
        elif k == "Table":
            for it in e[1]:
                if it[0] == "pos":
                    self.expr(it[1], vararg)
                else:
                    self.expr(it[1], vararg)
                    self.expr(it[2], vararg)
        elif k == "IfExpr":
            for c, v in e[1]:
                self.expr(c, vararg)
                self.expr(v, vararg)
            self.expr(e[2], vararg)
        elif k == "Vararg":
            if not vararg:
                self.errors.append(f"linha {e[1]}: '...' fora de função vararg")
        elif k in ("Number", "String", "Nil", "True", "False"):
            pass
        else:
            raise AssertionError(k)


def analyze(src, chunkname):
    tree = parse(src, chunkname)
    sc = Scoper(ROBLOX_GLOBALS)
    sc.push()
    sc.block(tree[1], True)
    return tree, sc.errors


# ---------------------------------------------------------------- rojo tree / requires
def build_instance_tree(root):
    """Mapeia caminhos de instância (tuplas) -> arquivo, a partir do default.project.json."""
    with open(os.path.join(root, "default.project.json"), encoding="utf-8") as fh:
        project = json.load(fh)
    instances = {}  # path tuple -> {"file": path or None, "kind": "module"|"server"|"client"|"folder"}

    def add_dir(inst_path, fs_path):
        init = None
        for cand, kind in (("init.server.lua", "server"), ("init.client.lua", "client"), ("init.lua", "module"),
                           ("init.server.luau", "server"), ("init.client.luau", "client"), ("init.luau", "module")):
            if os.path.exists(os.path.join(fs_path, cand)):
                init = (os.path.join(fs_path, cand), kind)
                break
        instances[inst_path] = {"file": init[0] if init else None, "kind": init[1] if init else "folder"}
        for entry in sorted(os.listdir(fs_path)):
            full = os.path.join(fs_path, entry)
            if os.path.isdir(full):
                add_dir(inst_path + (entry,), full)
            elif entry.endswith((".lua", ".luau")) and not entry.startswith("init."):
                base = re.sub(r"\.luau?$", "", entry)
                kind = "module"
                if base.endswith(".server"):
                    base, kind = base[:-7], "server"
                elif base.endswith(".client"):
                    base, kind = base[:-7], "client"
                instances[inst_path + (base,)] = {"file": full, "kind": kind}

    def walk(node, inst_path):
        if "$path" in node:
            p = os.path.join(root, node["$path"])
            if os.path.isdir(p):
                add_dir(inst_path, p)
            else:
                instances[inst_path] = {"file": p, "kind": "module"}
        for k, v in node.items():
            if not k.startswith("$") and isinstance(v, dict):
                walk(v, inst_path + (k,))

    walk(project["tree"], ())
    return instances


def resolve_requires(src, inst_path, instances, errors):
    """Resolve require(...) com caminhos estáticos (script / ReplicatedStorage / locais derivados)."""
    norm = re.sub(r':WaitForChild\("(\w+)"\)', r".\1", src)
    norm = re.sub(r'game:GetService\("(\w+)"\)', r"\1", norm)
    roots = {"script": inst_path, "ReplicatedStorage": ("ReplicatedStorage",)}

    def walk(path, parts):
        for part in parts:
            path = path[:-1] if part == "Parent" else path + (part,)
        return path

    for m in re.finditer(r"^\s*local\s+(\w+)\s*=\s*([A-Za-z_]\w*)((?:\.\w+)*)\s*$", norm, re.M):
        name, root, chain = m.group(1), m.group(2), m.group(3)
        if root in roots:
            roots[name] = walk(roots[root], [c for c in chain.split(".") if c])
    for m in re.finditer(r"require\(([A-Za-z_][\w\.]*)\)", norm):
        parts = m.group(1).split(".")
        if parts[0] not in roots:
            continue  # require dinâmico (ex.: módulo recebido como argumento)
        path = walk(roots[parts[0]], parts[1:])
        target = instances.get(path)
        if not target or target["kind"] != "module":
            line = norm[:m.start()].count("\n") + 1
            errors.append(f"linha {line}: require para módulo inexistente {'.'.join(path)}")


def check_service_calls(root):
    """Confere se R.<Serviço>:<Método>(...) chamado no servidor existe no módulo do serviço."""
    import glob
    svc_dir = os.path.join(root, "src", "server", "Services")
    if not os.path.isdir(svc_dir):
        return []
    methods = {}
    for f in glob.glob(os.path.join(svc_dir, "*.lua")):
        name = os.path.basename(f)[:-4]
        with open(f, encoding="utf-8") as fh:
            methods[name] = set(re.findall(r"function\s+" + name + r"[:.](\w+)\s*\(", fh.read()))
    errors = []
    for f in glob.glob(os.path.join(root, "src", "server", "**", "*.lua"), recursive=True):
        with open(f, encoding="utf-8") as fh:
            src = fh.read()
        for m in re.finditer(r"\b(?:R|self\.R|registry)\.(\w+Service)[:.](\w+)\s*\(", src):
            svc, meth = m.groups()
            line = src[:m.start()].count("\n") + 1
            rel = os.path.relpath(f, root)
            if svc not in methods:
                errors.append(f"ERRO {rel}: linha {line}: serviço inexistente {svc}")
            elif meth not in methods[svc]:
                errors.append(f"ERRO {rel}: linha {line}: {svc} não tem o método {meth}")
    return errors


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    instances = build_instance_tree(root)
    total_err = 0
    files = 0
    for inst_path, info in sorted(instances.items()):
        f = info["file"]
        if not f or not f.endswith((".lua", ".luau")):
            continue
        files += 1
        with open(f, encoding="utf-8") as fh:
            src = fh.read()
        rel = os.path.relpath(f, root)
        try:
            tree, errors = analyze(src, rel)
        except LuauSyntaxError as exc:
            print(f"ERRO {rel}: {exc}")
            total_err += 1
            continue
        if info["kind"] == "module":
            body = tree[1]
            if not body or body[-1][0] != "Return":
                errors.append("ModuleScript não termina com return")
        resolve_requires(src, inst_path, instances, errors)
        for e in errors:
            print(f"ERRO {rel}: {e}")
        total_err += len(errors)
    for e in check_service_calls(root):
        print(e)
        total_err += 1
    print(f"{files} arquivos verificados, {total_err} erro(s).")
    sys.exit(1 if total_err else 0)


if __name__ == "__main__":
    main()
