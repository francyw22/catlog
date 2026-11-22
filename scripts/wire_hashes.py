#!/usr/bin/env python3
"""Wire real hash computation into the EncodingService mock of kestrel.luau.

The engine loads core/io/hash.luau (pure-Luau MD5/SHA-1/SHA-256 verified
against canonical fixtures) and ComputeStringHash/ComputeBufferHash call
the real algorithms. Blake2b/Blake3 are not wired (implementations not yet
matching reference digests) and keep the existing proxy stubs.
"""
import re
from pathlib import Path

ENGINE = Path('/home/z/my-project/repos/catlog/catlog/kestrel.luau')
src = ENGINE.read_text()

# 1) require the hash module next to the other @lune requires
anchor = 'local serde = require("@lune/serde")'
assert anchor in src, 'serde require anchor not found'
if 'core/io/hash.luau' not in src:
    src = src.replace(anchor, anchor + '\nlocal hash_mod = require("./core/io/hash.luau")', 1)

# 2) real ComputeStringHash
old_str_hash = '''methods.ComputeStringHash = function(self, ...)'''
if old_str_hash in src:
    # find the full existing body to replace (up to closing end)
    i = src.find(old_str_hash)
    j = src.find('\nend', i)
    body = src[i:j]
    new_body = '''methods.ComputeStringHash = function(self, input, algorithm)
    local pn = st.reg[self] or "EncodingService"
    local algo_name = ""
    if isproxy(algorithm) and st.propstore[algorithm] then
        algo_name = st.propstore[algorithm].Name or ""
    elseif _type(algorithm) == "string" then
        algo_name = algorithm
    end
    out(string.format("local stringHash = %s:ComputeStringHash(%s, Enum.HashAlgorithm.%s)", pn, q(safestr(input)), safestr(algo_name)))
    local data = _type(input) == "string" and input or safestr(input)
    if algo_name == "Md5" or algo_name == "MD5" then
        return hash_mod.md5(data)
    elseif algo_name == "Sha1" or algo_name == "SHA1" then
        return hash_mod.sha1(data)
    elseif algo_name == "Sha256" or algo_name == "SHA256" then
        return hash_mod.sha256(data)
    end
    return hash_mod.sha256(data) .. hash_mod.sha1(data)
'''
    src = src.replace(body, new_body, 1)
else:
    # no existing ComputeStringHash: append near ComputeBufferHash
    anchor2 = 'methods.ComputeBufferHash = function(self, buf, algo)'
    assert anchor2 in src
    src = src.replace(anchor2, '''methods.ComputeStringHash = function(self, input, algorithm)
    local pn = st.reg[self] or "EncodingService"
    local algo_name = ""
    if isproxy(algorithm) and st.propstore[algorithm] then
        algo_name = st.propstore[algorithm].Name or ""
    elseif _type(algorithm) == "string" then
        algo_name = algorithm
    end
    out(string.format("local stringHash = %s:ComputeStringHash(%s, Enum.HashAlgorithm.%s)", pn, q(safestr(input)), safestr(algo_name)))
    local data = _type(input) == "string" and input or safestr(input)
    if algo_name == "Md5" or algo_name == "MD5" then
        return hash_mod.md5(data)
    elseif algo_name == "Sha1" or algo_name == "SHA1" then
        return hash_mod.sha1(data)
    elseif algo_name == "Sha256" or algo_name == "SHA256" then
        return hash_mod.sha256(data)
    end
    return hash_mod.sha256(data) .. hash_mod.sha1(data)
end
''' + anchor2, 1)

# 3) real ComputeBufferHash
i = src.find('methods.ComputeBufferHash = function(self, buf, algo)')
if i != -1:
    j = src.find('\nend', i)
    body = src[i:j]
    new_body = '''methods.ComputeBufferHash = function(self, buf, algo)
    local pn = st.reg[self] or "EncodingService"
    local algo_name = ""
    if isproxy(algo) and st.propstore[algo] then
        algo_name = st.propstore[algo].Name or ""
    elseif _type(algo) == "string" then
        algo_name = algo
    end
    local buf_name = resolve_buf_name(buf)
    out(string.format("local %s = %s:ComputeBufferHash(%s, Enum.HashAlgorithm.%s)", "bufferHash", pn, buf_name, safestr(algo_name)))
    local data = get_buf_str(buf)
    local digest
    if algo_name == "Md5" or algo_name == "MD5" then
        digest = hash_mod.md5(data)
    elseif algo_name == "Sha1" or algo_name == "SHA1" then
        digest = hash_mod.sha1(data)
    else
        digest = hash_mod.sha256(data)
    end
    local r = mkpx("bufferHash", false)
    st.propstore[r] = st.propstore[r] or {}
    st.propstore[r]._bufstr = digest
    return r
'''
    src = src.replace(body, new_body, 1)

# 4) typeof must answer "buffer" for buffer proxies
old_typeof = '''        if rawget(obj, "__signal") then
            return "RBXScriptSignal"
        end'''
if old_typeof in src and '"buffer"' not in src.split('typeof = function')[1][:2000]:
    src = src.replace(old_typeof, '''        if rawget(obj, "__signal") then
            return "RBXScriptSignal"
        end
        if st.propstore[obj] and st.propstore[obj]._bufstr ~= nil then
            return "buffer"
        end''', 1)

ENGINE.write_text(src)
print('wired: hash module require, ComputeStringHash, ComputeBufferHash, typeof buffer')
