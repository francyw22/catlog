-- Behaviour regressions, not a claim of a real Roblox executor.
local es = game:GetService('EncodingService')
local function hex(raw)
    return (raw:gsub('.', function(c) return string.format('%02x', string.byte(c)) end))
end
local vectors = {
    {'', '0e5751c026e543b2e8ab2eb06099daa1d1e5df47778f7787faab45cdf12fe3a8', 'af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262'},
    {'hello', '324dcf027dd4a30a932c441f365a25e86b173defa4b8e58948253471b81b72cf', 'ea8f163db38682925e4491c5e58d4bb3506ef8c14eb78a86e908c5624a67200f'},
    {string.rep('x',128), '164ffb7089bae6f5a62fb0795e751dc9e88eac92e1a5b2fafe93a25abf2d9c3b', '8dd73fe8eb6de6e1fa77060f3b97f32aa667ed2444e1773ca59f54fae0702039'},
    {string.rep('a',1025), 'a5e29f7bb879f3208335201069ac4e5bec5ab5c0bc64ebb495d68515a19a53b5', 'c59d2e12583df14d951e757a42f1734d355c8c5b1db6b6a33ab2bfabeed40c7d'},
}
for _, v in ipairs(vectors) do
    assert(hex(es:ComputeStringHash(v[1], Enum.HashAlgorithm.Blake2b)) == v[2])
    assert(hex(es:ComputeStringHash(v[1], Enum.HashAlgorithm.Blake3)) == v[3])
    assert(buffer.tostring(es:ComputeBufferHash(buffer.fromstring(v[1]), Enum.HashAlgorithm.Blake2b)) == es:ComputeStringHash(v[1], Enum.HashAlgorithm.Blake2b))
end
for _, input in ipairs({'aGVsbG8=', 'YQ==', 'YWJj', ''}) do
    local decoded = es:Base64Decode(buffer.fromstring(input))
    assert(buffer.tostring(es:Base64Encode(decoded)) == input)
end
for _, bad in ipairs({'%', 'YQ=', 'YQ===', 'AA=A', 'AB=='}) do
    assert(not pcall(function() es:Base64Decode(buffer.fromstring(bad)) end))
end
assert(game:GetService('HttpService'):UrlEncode('a b+c/') == 'a%20b%2Bc%2F')
assert(game:GetService('HttpService'):GenerateGUID(true):match('^{[%x%-]+}$'))
local axes = Axes.new(Enum.Axis.X, Enum.Axis.Z)
assert(axes.X and not axes.Y and axes.Z)
local faces = Faces.new(Enum.NormalId.Top, Enum.NormalId.Back)
assert(faces.Top and faces.Back and not faces.Front)
local ints = Vector3int16.new(1, -2, 65535)
assert(ints.X == 1 and ints.Y == -2 and ints.Z == -1)
local params = RaycastParams.new()
assert(not params.IgnoreWater and params.CollisionGroup == 'Default')
params.IgnoreWater = true
assert(params.IgnoreWater)
local region = Region3.new(Vector3.new(-2, -4, -6), Vector3.new(2, 4, 6))
assert(region.Size.X == 4 and region.Size.Y == 8 and region.Size.Z == 12)
local seq = ColorSequence.new(Color3.new(1,0,0), Color3.new(0,0,1))
assert(seq.Keypoints[1].Value.R == 1 and seq.Keypoints[2].Value.B == 1)
local part = Instance.new('Part')
local model = Instance.new('Model')
part.Parent = model
local cf, size = model:GetBoundingBox()
assert(typeof(cf) == 'CFrame' and size.X == 4 and math.abs(size.Y-1.2)<1e-5 and size.Z == 2)
local h = Instance.new('Humanoid')
assert(h:GetStateEnabled(Enum.HumanoidStateType.Climbing))
h:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
assert(not h:GetStateEnabled(Enum.HumanoidStateType.Climbing))
local key = Instance.new('Keyframe')
local marker = Instance.new('KeyframeMarker')
key:AddMarker(marker)
assert(marker.Parent == key and key:GetMarkers()[1] == marker)
key:RemoveMarker(marker)
assert(marker.Parent == nil and #key:GetMarkers() == 0)
local desc = Instance.new('HumanoidDescription')
desc:AddEmote('test', 12); desc:AddEmote('test', 34)
assert(desc:GetEmotes().test[2] == 34)
desc:RemoveEmote('test'); assert(desc:GetEmotes().test == nil)
local gui = game:GetService('GuiService')
gui:SetEmotesMenuOpen(true); assert(gui:GetEmotesMenuOpen())
gui:SetEmotesMenuOpen(false); assert(not gui:GetEmotesMenuOpen())
assert(not pcall(function() game:GetService('CoreGui').Parent = workspace end))
assert(not pcall(cloneref, 123))
assert(type(game.GetService) == 'function')
assert(UserSettings().GameSettings == UserSettings():GetService('UserGameSettings'))
local p = game:GetService('PathfindingService'):CreatePath({AgentRadius=2})
assert(p.Status == Enum.PathStatus.NoPath)
print('continued behaviour regression passed')
local source = 'actual zstd frame: ' .. string.rep('abcdef', 100)
local ok, compressed = pcall(function()
    return es:CompressBuffer(buffer.fromstring(source), Enum.CompressionAlgorithm.Zstd)
end)
if ok then
    local raw = buffer.tostring(compressed)
    assert(raw:sub(1,4) == string.char(0x28,0xb5,0x2f,0xfd))
    assert(es:GetDecompressedBufferSize(compressed, Enum.CompressionAlgorithm.Zstd) == #source)
    assert(buffer.tostring(es:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)) == source)
else
    assert(tostring(compressed):find('zstd compression unavailable', 1, true))
end
assert(es:GetDecompressedBufferSize(buffer.fromstring('bad'), Enum.CompressionAlgorithm.Zstd) == nil)
assert(not pcall(function() es:DecompressBuffer(buffer.fromstring('bad'), Enum.CompressionAlgorithm.Zstd) end))
