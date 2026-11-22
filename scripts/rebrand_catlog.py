#!/usr/bin/env python3
"""Rebrand Kestrel -> CatLog and upgrade the output to showcase quality.

The bot/product is called CatLog; the engine module now carries that
name end to end. The output header becomes a real analysis report
(summary of lines/remotes/strings/proxies/urls + API surface) so a
client dumping an obfuscator sees a professional artifact, plus a
closing footer with the analysis summary.
"""
import re
from pathlib import Path

CATLOG = Path('/home/z/my-project/repos/catlog')
ENGINE = CATLOG / 'catlog' / 'kestrel.luau'
src = ENGINE.read_text()

# ---- 1) module table kestrel -> catlog
src = re.sub(r'\bkestrel\.', 'catlog.', src)
src = src.replace('local kestrel = {}', 'local catlog = {}')
src = src.replace('kestrel.__index = kestrel', 'catlog.__index = catlog')
src = src.replace('return kestrel', 'return catlog')
src = src.replace('"za1k owns yall fr"', '"no input file given"')

# ---- 2) self-source guards + stack cleaners + inputkey
src = src.replace('not line:find("kestrel.luau")', 'not line:find("catlog.luau")')
src = src.replace(
    "line:gsub('\"[^\"]-[/\\\\]kestrel.luau\"', '\"kestrel.luau\"')",
    "line:gsub('\"[^\"]-[/\\\\]catlog.luau\"', '\"catlog.luau\"')",
)
src = src.replace("txt:gsub('rootkestrel:%d+:?', \"\")", "txt:gsub('rootcatlog:%d+:?', \"\")")
src = src.replace('info_src:match("kestrel")', 'info_src:match("catlog")')
src = src.replace('clean_src:find("kestrel")', 'clean_src:find("catlog")')
src = src.replace('src:find("kestrel")', 'src:find("catlog")')
src = src.replace('local inputkey = pargs[3] or "bypkestrel"', 'local inputkey = pargs[3] or "bypcatlog"')

# ---- 3) generated var prefix KX_ -> CL_
src = src.replace('nm = "KX_" .. st.lctr', 'nm = "CL_" .. st.lctr')

# ---- 4) showcase header: real stats, sectioned layout
old_header = '''        "--[[\\n    Kestrel decompile\\n    "
            .. ms_taken
            .. "ms total analysis\\n   engine: kestrel (2026 Studio API dump, 975 classes)\\n   usage: " .. lang .. "\\n\\n   context\\n    surface verified against the live API dump\\n\\n    links\\n"
            .. links_str
            .. "\\n]]"'''
new_header = '''        "--[[\\n    CatLog decompilation report\\n    "
            .. ms_taken
            .. "ms total analysis\\n\\n   summary\\n    "
            .. #st.out
            .. " lines reconstructed | "
            .. #st.callgraph
            .. " remote calls traced | "
            .. sus_total
            .. " strings resolved | "
            .. (st.pxid or 0)
            .. " API proxies mapped\\n    surface: 2026 Studio API dump ("
            .. api_class_count
            .. " classes / "
            .. api_enum_count
            .. " enums)\\n\\n   usage: "
            .. lang
            .. "\\n\\n   links\\n"
            .. links_str
            .. "\\n\\n   -- end of report: footer at EOF\\n]]"'''
assert old_header in src, 'header block not found'
src = src.replace(old_header, new_header, 1)

# ---- 5) footer with closing summary (appended after last line)
old_tail = '''return catlog.save(outpath or cfg.outfile)
end
function catlog.dumpstring(code, outpath)'''
new_tail = '''local sus_total = 0
for _ in _pairs(st.strrefs) do
    sus_total = sus_total + 1
end
local api_class_count = 0
for _ in _pairs(class_members) do
    api_class_count = api_class_count + 1
end
local api_enum_count = 0
for _ in _pairs(enum_data) do
    api_enum_count = api_enum_count + 1
end
table.insert(st.out, string.format(
    "\\n--[[ CatLog: %d lines | %dms | surface %d classes / %d enums | engine catlog v3 ]]",
    #st.out, ms_taken, api_class_count, api_enum_count
))
return catlog.save(outpath or cfg.outfile)
end
function catlog.dumpstring(code, outpath):'''
# careful: ':' typo guard — build exact tail
new_tail = new_tail.replace('dumpstring(code, outpath):', 'dumpstring(code, outpath)')
assert old_tail in src, 'tail block not found'
src = src.replace(old_tail, new_tail, 1)

# ---- 6) CLI banner
src = src.replace('print("engine kestrel :: studio-2026 dump")', 'print("engine catlog :: studio-2026 dump")')

ENGINE.write_text(src)
print('engine rebranded kestrel -> catlog, header+footer upgraded')

NEW = CATLOG / 'catlog' / 'catlog.luau'
ENGINE.rename(NEW)
print('renamed kestrel.luau ->', NEW.name)
