for _, s in ipairs({'', 'hello', string.rep('abcd', 200), string.rep('\0\255', 100), string.rep('x', 90000)}) do
    local compressed = lz4compress(s)
    assert(type(compressed) == 'string')
    assert(lz4decompress(compressed, #s) == s)
end
assert(#lz4compress(string.rep('abc', 300)) < 200)
assert(not pcall(lz4decompress, '', 0))
assert(not pcall(lz4decompress, '\16', 10))
assert(not pcall(lz4decompress, '\0\0\0', 10))
assert(not pcall(lz4decompress, lz4compress('hi'), 3))
assert(not pcall(lz4decompress, '\0', 999999999))
print('lz4 pass')
