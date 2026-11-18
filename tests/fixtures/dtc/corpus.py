"""
Anti-tamper corpus: detectors that are not ours.

Each entry is a script that calls the Roblox API and compares what comes back
with what the engine really returns. None of them is rewritten to be easier to
pass: the runtime has to answer correctly on its own.

Provenance:

  vierp_*        four small checks lifted from the user's `4k dtc` (za1k,
                 "Aspect env dtc test"), the one detector of the set that
                 scores itself and prints its own verdict.
  reflection_*   the Accessory/ReflectionService check and the Clone check from
                 the same file. These are the two shapes that used to fail for
                 a real reason (a ReflectionService with no methods, and a
                 Clone that emptied its source).
  retired_*      the checks for enum members Roblox has since retired
                 (AssetType.VoxelFragment, CollisionFidelity.Scalable,
                 KeyCode.Unknown, SlimTintMode.LOD/Zone, Enum.SolidPrimitiveType).
  ikcontrol_*    inverted detector: it prints `ud` when it FINDS a problem, so
                 its clean word is `dtc`. Kept as the regression test for
                 "never score by the word".
  print_shapes   a detector whose verdict only appears in a rendered print.
"""
from __future__ import annotations

import re

# The clean word per detector. `ud` means "undetected" for most of these, but
# NOT for the inverted one: each detector declares its own literal and nothing
# here infers the verdict from the spelling ("ultra detected" also starts with
# `ud`).
CLEAN = {
    "vierp_vector": {"dtc"},
    "vierp_instance": {"dtc"},
    "vierp_cframe": {"dtc"},
    "vierp_udim2": {"dtc"},
    "reflection_and_clone": {"dtc"},
    "retired_enums": {"dtc"},
    "ikcontrol_constraints": {"dtc"},   # inverted: `ud` means it found a problem
    "print_shapes": {"dtc"},
}

_HEAD = "local zalk = {}\nlocal function addCheck(func) table.insert(zalk, func) end\n"
_TAIL = (
    "local bad = 0\n"
    "for _, f in ipairs(zalk) do local ok, r = pcall(f) if not (ok and r) then bad = bad + 1 end end\n"
    "print(bad == 0 and 'dtc' or 'ud')\n"
)


def _runner(*checks: str) -> str:
    """A detector that runs every check and prints its own verdict."""
    return _HEAD + "\n".join(checks) + "\n" + _TAIL


CORPUS = {
    # --- verbatim from `4k dtc` (za1k), checks 1..6 -----------------------
    "vierp_vector": _runner(
        "addCheck(function() local v = Vector3.new(1,2,3)\n"
        "local v2 = Vector3.new(4,5,6)\n"
        "local dot = v:Dot(v2)\n"
        "if dot ~= 32 then return false end\n"
        "local cross = v:Cross(v2)\n"
        "if cross.X ~= -3 or cross.Y ~= 6 or cross.Z ~= -3 then return false end\n"
        "local sum = v + v2\n"
        "if sum.X ~= 5 or sum.Y ~= 7 or sum.Z ~= 9 then return false end\n"
        "local mag = v.Magnitude\n"
        "if math.abs(mag - math.sqrt(14)) > 0.001 then return false end\n"
        "return true\n end)"
    ),
    "vierp_instance": _runner(
        "addCheck(function() local p = Instance.new('Part')\n"
        "p.Name = 'Test'\n"
        "if p.Name ~= 'Test' then return false end\n"
        "local child = Instance.new('Part')\n"
        "child.Name = 'Child'\n"
        "child.Parent = p\n"
        "if p:FindFirstChild('Child') ~= child then return false end\n"
        "local clone = p:Clone()\n"
        "if clone.Name ~= 'Test' then return false end\n"
        "clone:Destroy()\n"
        "p:Destroy()\n"
        "return true\n end)"
    ),
    "vierp_cframe": _runner(
        "addCheck(function() local cf = CFrame.new(1,2,3)\n"
        "if cf.Position.X ~= 1 or cf.Position.Y ~= 2 or cf.Position.Z ~= 3 then return false end\n"
        "local inv = cf:Inverse()\n"
        "if not inv then return false end\n"
        "return true\n end)"
    ),
    "vierp_udim2": _runner(
        "addCheck(function() local u2 = UDim2.new(0.5,10,0.3,5)\n"
        "if u2.X.Scale ~= 0.5 or u2.X.Offset ~= 10 then return false end\n"
        "return true\n end)"
    ),
    # --- the two shapes that used to fail for a real reason --------------
    # Checks 58 and 7 of `4k dtc`: Instance.new + ReflectionService metadata,
    # and Clone keeping the source intact. Both are in the fixture file
    # (tests/fixtures/dtc/reflection_and_clone.lua); this is the same text.
    "reflection_and_clone": _runner(
        "addCheck(function() local inst = Instance.new('Accessory')\n"
        "if not inst then return false end\n"
        "if inst.ClassName ~= 'Accessory' then return false end\n"
        "local props = ReflectionService:GetPropertiesOfClass('Accessory', { Security = SecurityCapabilities.fromCurrent() })\n"
        "for _, prop in ipairs(props) do\n"
        "local val = inst[prop.Name]\n"
        "local ok, err = pcall(function() inst[prop.Name] = val end)\n"
        "break\n"
        "end\n"
        "local methods = ReflectionService:GetMethodsOfClass('Accessory', { Security = SecurityCapabilities.fromCurrent() })\n"
        "for _, method in ipairs(methods) do\n"
        "if method.Name ~= 'Destroy' and method.Name ~= 'Clone' and method.Name ~= 'GetChildren' then\n"
        "local ok, err = pcall(function() inst[method.Name](inst) end)\n"
        "end\n"
        "break\n"
        "end\n"
        "inst:Destroy()\n"
        "return true\n end)",
        "addCheck(function() local p = Instance.new('Part')\n"
        "p.Name = 'Test'\n"
        "if p.Name ~= 'Test' then return false end\n"
        "local child = Instance.new('Part')\n"
        "child.Name = 'Child'\n"
        "child.Parent = p\n"
        "if p:FindFirstChild('Child') ~= child then return false end\n"
        "local clone = p:Clone()\n"
        "if clone.Name ~= 'Test' then return false end\n"
        "clone:Destroy()\n"
        "p:Destroy()\n"
        "return true\n end)"
    ),
    # --- enum members Roblox retired; scripts written against an older
    # --- client still ask for them (values from the API history) ----------
    "retired_enums": _runner(
        "addCheck(function() local item = Enum.AssetType.VoxelFragment\n"
        "if not item then return false end\n"
        "if item.Value == nil then return false end\n"
        "if tostring(item) ~= 'Enum.AssetType.VoxelFragment' then return false end\n"
        "return true\n end)",
        "addCheck(function() local item = Enum.CollisionFidelity.Scalable\n"
        "if not item then return false end\n"
        "if item.Value == nil then return false end\n"
        "if tostring(item) ~= 'Enum.CollisionFidelity.Scalable' then return false end\n"
        "return true\n end)",
        "addCheck(function() local item = Enum.KeyCode.Unknown\n"
        "if not item then return false end\n"
        "if item.Value == nil then return false end\n"
        "if tostring(item) ~= 'Enum.KeyCode.Unknown' then return false end\n"
        "return true\n end)",
        "addCheck(function() local item = Enum.SlimTintMode.LOD\n"
        "if not item then return false end\n"
        "if item.Value == nil then return false end\n"
        "if tostring(item) ~= 'Enum.SlimTintMode.LOD' then return false end\n"
        "return true\n end)",
        "addCheck(function() local item = Enum.SlimTintMode.Zone\n"
        "if not item then return false end\n"
        "if item.Value == nil then return false end\n"
        "if tostring(item) ~= 'Enum.SlimTintMode.Zone' then return false end\n"
        "return true\n end)",
        "addCheck(function() local item = Enum.SolidPrimitiveType.Capsule\n"
        "if not item then return false end\n"
        "if item.Value == nil then return false end\n"
        "if tostring(item) ~= 'Enum.SolidPrimitiveType.Capsule' then return false end\n"
        "return true\n end)",
        "addCheck(function() local item = Enum.SolidPrimitiveType.Cone\n"
        "if not item then return false end\n"
        "if item.Value == nil then return false end\n"
        "if tostring(item) ~= 'Enum.SolidPrimitiveType.Cone' then return false end\n"
        "return true\n end)",
        "addCheck(function() local item = Enum.SolidPrimitiveType.RoundedBox\n"
        "if not item then return false end\n"
        "if item.Value == nil then return false end\n"
        "if tostring(item) ~= 'Enum.SolidPrimitiveType.RoundedBox' then return false end\n"
        "return true\n end)"
    ),
    # --- inverted: it says `ud` when it FOUND something ------------------
    # The condition uses facts the trace can settle (ClassName, typeof,
    # tostring of an EnumItem). Comparing a proxy's property against a literal
    # is NOT decidable here, and the tracer then renders both branches, so a
    # detector written that way cannot be scored from its own output — that
    # limitation is real and is noted in the README instead of being papered
    # over with a lenient parser.
    "ikcontrol_constraints": _runner(
        "addCheck(function()\n"
        "local ic = Instance.new('IKControl')\n"
        "local k = not (ic.ClassName == 'IKControl' and typeof(ic) == 'Instance')\n"
        "if k then print('ud') else print('dtc') end\n"
        "return true\n end)"
    ),
    # --- verdict only inside a rendered print ----------------------------
    "print_shapes": _runner(
        "addCheck(function()\n"
        "local s = tostring(Enum.AssetType.EyeMakeup)\n"
        "print(s == 'Enum.AssetType.EyeMakeup' and 'dtc' or 'ud')\n"
        "return true\n end)"
    ),
}


def verdict(text: str) -> str:
    """The verdict a detector printed, or "" when it printed none.

    Reads the last rendered `print("...")` of the trace (or a bare word when
    the script printed the verdict as a literal statement), and takes the
    first standalone clean/problem word it contains.
    """
    if not text:
        return ""
    words = []
    for m in re.finditer(r"""print\(\s*(?:"([^"\\]*)"|'([^'\\]*)')\s*\)""", text):
        words.extend((m.group(1) or m.group(2) or "").split())
    if not words:
        for line in reversed(text.strip().splitlines()):
            s = line.strip().strip("\"'")
            if s in {"ud", "dtc", "pass", "fail", "detected"}:
                return s
    for w in words:
        w = w.strip("\"'()[],")
        if w in {"ud", "dtc", "pass", "fail", "detected"}:
            return w
    return ""


def is_clean(name: str, word: str) -> bool:
    """Whether `word` is the clean verdict *for this detector*.

    Never infer the meaning from the spelling: `ud` is "undetected" for most of
    the corpus and "ultra detected" for the inverted one, and the two detectors
    below disagree about it on purpose.
    """
    return word in CLEAN.get(name, set())
