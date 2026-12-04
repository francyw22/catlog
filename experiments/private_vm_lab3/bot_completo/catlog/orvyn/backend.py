"""Versioned Orvyn data decoders. Input scripts and VM handlers are never invoked.

A profile is an audited executable scaffold, not a watermark match. Only string
literal values from a matching upload are passed as byte strings to its trusted
Lua template. Unsupported builds fail closed and cannot fall back to execution.
Run this backend in the resource-limited worker, not the Discord event loop.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from .lexer import ProfileMismatch, signature, tokenize

PROFILES = Path(__file__).with_name("profiles")


class UnsupportedOrvyn(ValueError):
    pass


class InvalidOrvyn(ValueError):
    pass


def registry():
    for path in sorted(PROFILES.glob("*.json")):
        profile = json.loads(path.read_text())
        template = PROFILES / profile["template"]
        if template.parent != PROFILES or not template.is_file():
            raise RuntimeError("invalid installed Orvyn profile")
        yield profile, template


def identify(source: str):
    tokens = tokenize(source)
    shape = signature(tokens)
    strings = [t.value for t in tokens if t.kind == "string"]
    for profile, template in registry():
        if shape == profile["signature"] and len(strings) == profile["literal_count"]:
            if all(
                hashlib.sha256(strings[int(i)]).hexdigest() == expected
                for i, expected in profile["literal_sha256"].items()
            ):
                return profile, template, strings
    raise UnsupportedOrvyn(
        "Orvyn detected; no audited profile matches this executable scaffold. No input code was executed."
    )


def decode(source: str):
    try:
        profile, template, strings = identify(source)
    except ProfileMismatch as exc:
        raise UnsupportedOrvyn(
            "Orvyn input cannot be matched to an audited profile."
        ) from exc
    from lupa.lua51 import LuaRuntime

    lua = LuaRuntime(
        encoding=None,
        unpack_returned_tuples=True,
        register_eval=False,
        register_builtins=False,
        max_memory=384 * 1024 * 1024,
    )
    # No host libraries or Python objects are available to the trusted template.
    lua.execute(
        b"os=nil;io=nil;package=nil;require=nil;dofile=nil;loadfile=nil;python=nil"
    )
    lua.globals()[b"__catlog_literals"] = lua.table_from(strings)
    lua_type = lua.eval(b"type")
    try:
        result = lua.execute(template.read_bytes())
        count = result[b"count"]
        if not isinstance(count, int) or not 1 <= count <= profile["max_functions"]:
            raise InvalidOrvyn("invalid prototype count")
        get_proto = result[b"decoder"][b"get_proto"]
        get_instruction = result[b"decoder"][b"get_instruction"]

        def value(v, depth=0):
            if depth > 16:
                raise InvalidOrvyn("metadata nesting exceeds limit")
            if isinstance(v, bytes):
                try:
                    return v.decode("utf-8")
                except UnicodeDecodeError:
                    return {"bytes_hex": v.hex()}
            if lua_type(v) == b"table":
                return {str(k): value(x, depth + 1) for k, x in v.items()}
            if lua_type(v) == b"function":
                return "<handler>"
            return v

        functions = {}
        total = 0
        for fid in range(1, count + 1):
            obj = get_proto(fid)
            proto, cache = obj[1], obj[2]
            ctx = lua.table_from([fid])
            instruction_count = proto[2]
            if not isinstance(instruction_count, int) or instruction_count < 1:
                raise InvalidOrvyn("invalid instruction count")
            total += instruction_count
            if total > profile["max_instructions"]:
                raise InvalidOrvyn("instruction limit exceeded")
            if not 1 <= proto[6] <= 513:
                raise InvalidOrvyn("register limit exceeded")
            instructions = []
            pc = 1
            while pc <= instruction_count:
                block = proto[1][pc]
                if block is None or not pc <= block[1] <= instruction_count:
                    raise InvalidOrvyn("invalid block boundary")
                state = block[4]
                for ip in range(pc, block[1] + 1):
                    ins = get_instruction(
                        proto, cache, ctx, fid, proto[3], ip, state, block
                    )
                    state = ins[6]
                    decoded = dict(
                        pc=ip,
                        handler=ins[4],
                        a=ins[3],
                        b=ins[9],
                        c=ins[5],
                        d=ins[1],
                        state=state,
                        packed=value(ins[11]),
                        constant_mask=ins[10],
                        constants={},
                    )
                    if not 1 <= ins[4] <= 73:
                        raise InvalidOrvyn("unsupported handler")
                    for bit, field in ((1, "b"), (2, "c"), (4, "d")):
                        if ins[10] & bit:
                            decoded["constants"][field] = value(
                                result[b"constant_context"](
                                    decoded[field], fid, ip, state
                                )
                            )
                    if ins[4] in (36, 40, 59):
                        field = "d" if ins[4] == 59 else "b"
                        raw = decoded["constants"][field]
                        name = result[b"global_names"][result[b"jn"][48](raw)]
                        if name is None and not isinstance(raw, str):
                            raise InvalidOrvyn("unresolved global")
                        decoded["global_name"] = value(name)
                    instructions.append(decoded)
                pc = block[1] + 1
            functions[fid] = dict(
                params=proto[5],
                vararg=proto[4],
                registers=proto[6],
                instructions=instructions,
                register_map=value(proto[7]),
                upvalues=value(result[b"prototypes"](fid)[2]),
                blocks=value(proto[1]),
            )
        fingerprint = result[b"fingerprint"]
        a, b, c, d = [fingerprint[i] % 4096 for i in (8, 13, 5, 15)]
        entry = (
            ((((a ^ b) + (a & c)) * 5 + (b & d) * 37) % 65521) ^ ((c * 15 + d) % 65521)
        ) - 46116
        if entry not in functions or functions[entry]["upvalues"]:
            raise InvalidOrvyn("invalid entry prototype")
        from .lifter import lift
        from .structure import render

        block_source, listing, lowered, header = lift(functions, entry)
        text, fallbacks = render(functions, entry, lowered, header, block_source)
        metadata = {
            "profile": profile["id"],
            "functions": count,
            "instructions": total,
            "entry_function": entry,
            "block_fallbacks": fallbacks,
            "input_sha256": hashlib.sha256(source.encode()).hexdigest(),
            "payload_executed": False,
            "verification": "authenticated container/pages and instruction schemas; reconstructed semantics, not original names/comments",
        }
        from catlog.output import brand_lua
        text = brand_lua(text.encode("utf-8")).decode("utf-8")
        return text, metadata, functions
    except (InvalidOrvyn, UnsupportedOrvyn):
        raise
    except Exception as exc:
        raise InvalidOrvyn(
            "Orvyn profile matched, but authentication, decoding or lifting failed. No recovery is claimed."
        ) from exc
