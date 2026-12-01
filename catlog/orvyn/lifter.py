"""Plain-Lua semantic lifting for the audited 73-handler profile."""

import json
import math


def lift(functions, entry):
    def literal(v):
        if v is None:
            return "nil"
        if v is True:
            return "true"
        if v is False:
            return "false"
        if isinstance(v, (int, float)):
            if isinstance(v, float) and not math.isfinite(v):
                return (
                    "(0/0)"
                    if math.isnan(v)
                    else ("math.huge" if v > 0 else "-math.huge")
                )
            if v == 0 and isinstance(v, float) and math.copysign(1, v) < 0:
                return "(-0.0)"
            return str(v)
        raw = (
            bytes.fromhex(v["bytes_hex"]) if isinstance(v, dict) else v.encode("utf-8")
        )
        return (
            '"'
            + "".join(
                '\\"'
                if b == 34
                else "\\\\"
                if b == 92
                else "\\n"
                if b == 10
                else "\\r"
                if b == 13
                else "\\t"
                if b == 9
                else chr(b)
                if 32 <= b < 127
                else "\\%03d" % b
                for b in raw
            )
            + '"'
        )

    header = """-- Lua / Luau | CatLog Orvyn backend | reconstructed source.
    -- Reconstructed semantics, not the author's original formatting or local names.
    -- Audited profile: authenticated decoded instructions. Payload was not invoked.
    -- Numbered blocks preserve control flow; r[n] are the recovered logical registers.
    local env = (getfenv and getfenv(1)) or _ENV or _G
    local unpack_values = table.unpack or unpack
    local function pack_values(...) return {n = select("#", ...), ...} end
    local function make_cell(value) return {value = value} end
    local function read_cell(cell) return cell.value end
    local function write_cell(cell, value) cell.value = value end
    local function store_open(r, start, ...)
        local values = pack_values(...)
        for i = 1, values.n do r[start + i - 1] = values[i] end
        return start + values.n
    end
    local function prepare_iterator(r, a)
        local value = r[a]
        if type(value) == "function" then return end
        local mt = getmetatable(value)
        local iter = type(mt) == "table" and rawget(mt, "__iter")
        if iter then
            r[a], r[a + 1], r[a + 2] = iter(value)
        elseif type(mt) == "table" and rawget(mt, "__call") then
            return
        elseif type(value) == "table" then
            r[a], r[a + 1], r[a + 2] = next, value, nil
        else
            error("invalid generic-for iterator", 0)
        end
    end
    local functions = {}
    """
    R = lambda i: f"r[{i}]"

    def lower_instruction(fid, fn, ins):
        a, b, c, d = [ins[k] for k in ["a", "b", "c", "d"]]
        h = ins["handler"]
        pc = ins["pc"]
        co = ins["constants"]
        K = lambda field: literal(co[field])
        glob = lambda field: "env[" + literal(ins.get("global_name") or co[field]) + "]"
        reverse = {v: int(k) for k, v in fn["register_map"].items() if int(k) >= 0}
        pp = ins["packed"]
        p = {int(k): v for k, v in pp.items()} if pp is not False else {}
        PR = lambda k: R(reverse[p[k]])
        PL = lambda k: literal(p[k])

        def assign(dst, src):
            return [", ".join(dst) + " = " + ", ".join(src)]

        def call_expr(func, base, argc):
            args = (
                ", ".join(R(x) for x in range(base + 1, base + argc))
                if argc
                else f"unpack_values(r, {base + 1}, top - 1)"
            )
            return func + "(" + args + ")"

        def call(func, base, argc, ret):
            ex = call_expr(func, base, argc)
            if ret == 0:
                return [f"top = store_open(r, {base}, {ex})"]
            if ret == 1:
                return [ex]
            return assign([R(x) for x in range(base, base + ret - 1)], [ex])

        def branch(condition):
            return [], (condition, d, pc + 1)

        if h == 1:
            return [f"{R(a)} = {R(a)} + 1"], (
                f"{R(a)} <= {R(a + 1)}",
                d,
                pc + 1,
                [f"{R(a + 3)} = {R(a)}"],
            )
        if h == 2:
            return assign(
                [PR(x) for x in range(4, 8)],
                [PL(1), str(p[2] - 32768), PL(3), str(p[2] - 32768)],
            ), None
        if h == 3:
            return assign([PR(3), PR(4)], [str(p[1] - 32768), PL(2)]), None
        if h == 4:
            return [f"{R(a)} = read_cell(u[{b}])"], None
        if h == 5:
            return [f"{R(a)} = ({R(b)} ~= {K('c')})"], None
        if h == 6:
            return [f"{PR(3)} = {PL(2)} .. {PR(1)}"], None
        if h in (7, 56, 73):
            n = {7: 8, 56: 7, 73: 5}[h]
            return assign(
                [PR(n + x) for x in range(1, n + 1)], [PL(x) for x in range(1, n + 1)]
            ), None
        if h == 8:
            return [f"{R(a)} = read_cell({R(b)})"], None
        if h == 9:
            return call(R(a), a, b, c), None
        if h == 10:
            return assign(
                [R(a + 3 + i) for i in range(b)], [f"{R(a)}({R(a + 1)}, {R(a + 2)})"]
            ), None
        if h == 11:
            return [f"{R(i)} = nil" for i in range(a, b + 1)], None
        if h in (12, 32, 37, 49, 66, 67):
            op = {12: "+", 32: "<", 37: "*", 49: "-", 66: "..", 67: "=="}[h]
            return [f"{R(a)} = ({R(b)} {op} {R(c)})"], None
        if h in (13, 27):
            n = {13: 3, 27: 2}[h]
            return assign(
                [PR(n + x) for x in range(1, n + 1)], [PR(x) for x in range(1, n + 1)]
            ), None
        if h == 14:
            return [f"{R(a)} = {R(b)} .. {K('c')}"], None
        if h == 15:
            return [f"{R(a)} = not {R(b)}"], None
        if h == 16:
            return ["return " + call_expr(R(a), a, b)], "return"
        if h == 17:
            return [f"write_cell({R(a)}, {R(b)})"], None
        if h == 18:
            return assign(
                [PR(x) for x in range(4, 8)],
                [PL(1), str(p[2] - 32768), PR(3), str(p[2] - 32768)],
            ), None
        if h == 19:
            return [
                f"for i = 1, "
                + (f"top - {a + 1}" if b == 0 else str(b))
                + f" do {R(a)}[{c} + i] = r[{a} + i] end"
            ], None
        if h == 20:
            return [f"{R(a)} = {K('b')} .. {R(c)}"], None
        if h == 21:
            return [f"write_cell(u[{a}], {R(b)})"], None
        if h == 22:
            return [], ("jump", d)
        if h == 23:
            return [
                f"{R(a)}, {R(a + 1)}, {R(a + 2)} = tonumber({R(a)}), tonumber({R(a + 1)}), tonumber({R(a + 2)})"
            ], (
                f"({R(a + 2)} > 0 and {R(a)} <= {R(a + 1)}) or ({R(a + 2)} <= 0 and {R(a + 1)} <= {R(a)})",
                pc + 1,
                d,
                [f"{R(a + 3)} = {R(a)}"],
            )
        if h == 24:
            return call(f"read_cell(u[{d}])", a, b, c), None
        if h == 25:
            return [f"{R(a + 1)} = {R(b)}", f"{R(a)} = {R(b)}[{K('c')}]"], None
        if h == 26:
            return assign(
                [PR(x) for x in range(5, 10)], [PR(x) for x in range(1, 5)] + ["nil"]
            ), None
        if h == 28:
            return [f"{R(a)} = #{R(b)}"], None
        if h == 29:
            return [f"{R(a)} = {{}}"], None
        if h == 30:
            return [f"{R(a)} = {R(b)}"], None
        if h == 31:
            uv = functions[b]["upvalues"]
            captures = []
            for j in range(1, len(uv) + 1):
                desc = uv[str(j)]
                captures.append(R(desc["2"]) if desc["1"] == 0 else f"u[{desc['2']}]")
            return [
                f"{R(a)} = (function(captured) return function(...) return functions[{b}](captured, ...) end end)({{"
                + ", ".join(captures)
                + "})"
            ], None
        if h == 33:
            return [f"{R(a)} = make_cell({R(b)})"], None
        if h == 34:
            return branch(f"{R(a)} ~= {R(b)}")
        if h == 35:
            return ["return " + call_expr(f"read_cell(u[{d}])", a, b)], "return"
        if h == 36:
            return [f"{R(a)} = {glob('b')}"], None
        if h == 38:
            return [f"{R(a)}[{K('b')}] = {R(c)}"], None
        if h == 39:
            return branch(f"{R(a)} == nil")
        if h == 40:
            return [f"{R(a)} = {glob('b')}[{K('c')}]"], None
        if h == 41:
            return [f"{R(a)} = {R(b)}[{K('c')}]"], None
        if h == 42:
            return [f"{R(a)} = ({R(b)} == {K('c')})"], None
        if h == 43:
            return branch(R(a))
        if h == 44:
            return assign([PR(x) for x in range(2, 5)], [str(p[1] - 32768)] * 3), None
        if h == 45:
            return [f"{R(a)} = " + ("true" if b else "false")], None
        if h == 46:
            return [f"{PR(3)} = ({PR(1)} == {PL(2)})"], None
        if h == 47:
            return [f"{R(a)}[{R(b)}] = {R(c)}"], None
        if h == 48:
            return assign([PR(3), PR(4)], [str(p[1] - 32768), str(p[2] - 32768)]), None
        if h == 50:
            return [], (f"{R(a + 3)} ~= nil", d, pc + 1, [f"{R(a + 2)} = {R(a + 3)}"])
        if h == 51:
            return branch(f"{R(a)} == {K('b')}")
        if h == 52:
            return [f'{R(a)} = (type({R(b)}) == "function")'], None
        if h == 53:
            return [f"prepare_iterator(r, {a})"], None
        if h == 54:
            return [f"{R(a)} = {R(b)}[{R(c)}]"], None
        if h == 55:
            return assign([PR(3), PR(4)], [PR(1), PL(2)]), None
        if h == 57:
            ex = (
                ""
                if b == 1
                else ", ".join(R(x) for x in range(a, a + b - 1))
                if b
                else f"unpack_values(r, {a}, top - 1)"
            )
            return ["return" + (" " + ex if ex else "")], "return"
        if h == 58:
            return [f"{PR(2)} = not {PR(1)}"], None
        if h == 59:
            return call(glob("d"), a, b, c), None
        if h == 60:
            return [f"{R(a)} = {K('b')}"], None
        if h == 61:
            return [f"{R(a)} = {R(b)} * {K('c')}"], None
        if h == 62:
            return branch(f"{R(a)} ~= {K('b')}")
        if h == 63:
            return assign([PR(3), PR(4)], [str(p[1] - 32768), "#" + PR(2)]), None
        if h == 64:
            return branch(f"{R(a)} ~= nil")
        if h == 65:
            return [f"{R(a)} = {R(b)} / {K('c')}"], None
        if h == 68:
            return [f"{R(a)} = {R(b)} + {K('c')}"], None
        if h == 69:
            return branch(f"{R(a)} == {R(b)}")
        if h == 70:
            if b == 0:
                return [
                    f"for i = 1, varargs.n do r[{a} + i - 1] = varargs[i] end",
                    f"top = {a} + varargs.n",
                ], None
            return [f"for i = 1, {b - 1} do r[{a} + i - 1] = varargs[i] end"], None
        if h == 71:
            return branch(f"not {R(a)}")
        if h == 72:
            return [f"{R(a + 1)} = {R(a)}"] + call(f"{R(a)}[{K('d')}]", a, b, c), None
        raise ValueError((fid, pc, h))

    all_lowered = {}
    listing = []
    compiled = [header]
    for fid, fn in functions.items():
        lower = {i["pc"]: lower_instruction(fid, fn, i) for i in fn["instructions"]}
        all_lowered[fid] = lower
        # Blocks are inferred from semantic branches rather than encryption page boundaries.
        starts = {1}
        last = len(lower)
        for pc, (code, flow) in lower.items():
            if flow:
                if pc < last:
                    starts.add(pc + 1)
                if isinstance(flow, tuple):
                    starts.update(flow[1:2] if flow[0] == "jump" else flow[1:3])
        starts = sorted(starts)
        blocks = []
        for n, start in enumerate(starts):
            end = starts[n + 1] - 1 if n + 1 < len(starts) else last
            blocks.append((start, end))
        comment = "entry point" if fid == entry else ""
        listing.append(
            f"FUNCTION {fid:02d} / params={fn['params']} registers={fn['registers']} upvalues={len(fn['upvalues'])} {comment}"
        )
        for pc, (code, flow) in lower.items():
            listing.append(
                f"  {pc:04d}  "
                + "; ".join(code)
                + ("  FLOW " + str(flow) if flow else "")
            )
        listing.append("")
        compiled.append(
            f"\n-- function {fid:02d}"
            + (" / " + comment if comment else "")
            + f"\nfunctions[{fid}] = function(u, ...)"
        )
        compiled.append(
            "    local arguments = pack_values(...)\n    local r, top = {}, 0"
        )
        if fn["params"]:
            compiled.append(
                f"    for i = 1, {fn['params']} do r[i - 1] = arguments[i] end"
            )
        compiled.append(
            f"    local varargs = {{n = math.max(0, arguments.n - {fn['params']})}}\n    for i = 1, varargs.n do varargs[i] = arguments[i + {fn['params']}] end"
        )
        if len(blocks) == 1:
            for pc in range(1, last + 1):
                code, flow = lower[pc]
                compiled.extend("    " + x for x in code)
                assert flow in (None, "return")
        else:
            compiled.append("    local block = 1\n    while true do")
            for n, (start, end) in enumerate(blocks):
                compiled.append(
                    ("        if" if n == 0 else "        elseif")
                    + f" block == {start} then"
                )
                flow = None
                for pc in range(start, end + 1):
                    code, flow = lower[pc]
                    compiled.extend("            " + x for x in code)
                if flow == "return":
                    pass
                elif not flow:
                    compiled.append(f"            block = {end + 1}")
                elif flow[0] == "jump":
                    compiled.append(f"            block = {flow[1]}")
                else:
                    condition, yes, no, *on_yes = flow
                    if on_yes:
                        compiled.append(f"            if {condition} then")
                        compiled.extend("                " + x for x in on_yes[0])
                        compiled.append(
                            f"                block = {yes}\n            else\n                block = {no}\n            end"
                        )
                    else:
                        compiled.append(
                            f"            if {condition} then block = {yes} else block = {no} end"
                        )
            compiled.append(
                '        else\n            error("invalid recovered control-flow block", 0)\n        end\n    end'
            )
        compiled.append("end")
    compiled.append(f"\nreturn functions[{entry}]({{}}, ...)\n")
    return "\n".join(compiled), "\n".join(listing), all_lowered, header
