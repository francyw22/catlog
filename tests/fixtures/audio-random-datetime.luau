-- Regression tests for the simulated environment. No native Roblox claim.
local input = Instance.new('AudioDeviceInput')
local fader = Instance.new('AudioFader')
local output = Instance.new('AudioDeviceOutput')
assert(fader.Volume == 1 and input.Volume == 1)
assert(#input:GetInputPins() == 0 and input:GetOutputPins()[1] == 'Output')
assert(fader:GetInputPins()[1] == 'Input' and fader:GetOutputPins()[1] == 'Output')
assert(output:GetInputPins()[1] == 'Input' and #output:GetOutputPins() == 0)
local w = Instance.new('Wire')
assert(w.SourceName == 'Output' and w.TargetName == 'Input')
assert(w.SourceInstance == nil and w.TargetInstance == nil and not w.Connected)
w.SourceInstance = input; w.TargetInstance = fader
assert(w.Connected and input:GetConnectedWires('Output')[1] == w)
assert(fader:GetConnectedWires('Input')[1] == w and #input:GetConnectedWires('Input') == 0)
local wire2 = Instance.new('Wire')
wire2.SourceInstance = fader; wire2.TargetInstance = output
assert(wire2.Connected and output:GetConnectedWires('Input')[1] == wire2)
wire2.TargetName = 'Invalid'
assert(not wire2.Connected and #output:GetConnectedWires('Input') == 0)
wire2.TargetName = 'Input'
assert(wire2.Connected)
local a, b = Instance.new('AudioFader'), Instance.new('AudioFader')
local ab, ba = Instance.new('Wire'), Instance.new('Wire')
ab.SourceInstance = a; ab.TargetInstance = b
assert(ab.Connected)
ba.SourceInstance = b; ba.TargetInstance = a
assert(not ab.Connected and not ba.Connected) -- conservative cycle handling
ba:Destroy(); assert(ab.Connected)
input:SetUserIdAccessList({123,456}); local ids = input:GetUserIdAccessList()
ids[1] = 0; assert(input:GetUserIdAccessList()[1] == 123)
assert(not pcall(function() input:SetUserIdAccessList({false}) end))
local analyzer = Instance.new('AudioAnalyzer')
assert(type(analyzer:GetSpectrum()) == 'table')
local label = Instance.new('TextLabel')
label.Text = '<b>Hello</b> &amp; <i>bye</i><br/>now'
assert(label.ContentText == label.Text)
label.RichText = true
assert(label.ContentText == 'Hello & bye\nnow')
label.Text = '<unknown>kept</unknown>'
assert(label.ContentText == '<unknown>kept</unknown>')
local gradient = Instance.new('UIGradient')
assert(typeof(gradient.Color) == 'ColorSequence' and typeof(gradient.Transparency) == 'NumberSequence')
local r = Random.new(12345)
assert(r:NextInteger(1,1000) == 904 and r:NextInteger(1,1000) == 412)
local clone = r:Clone()
for _=1,30 do assert(clone:NextInteger(-10000,10000) == r:NextInteger(-10000,10000)) end
local u = r:NextUnitVector(); assert(typeof(u) == 'Vector3' and math.abs(u.Magnitude - 1) < 1e-6)
local seq = {1,2,3,4,5,6}; r:Shuffle(seq); table.sort(seq); assert(table.concat(seq,',') == '1,2,3,4,5,6')
local dt = DateTime.fromUnixTimestampMillis(1709210096789)
assert(dt:FormatUniversalTime('YYYY-MM-DD HH:mm:ss.SSS [UTC]', 'en-us') == '2024-02-29 12:34:56.789 UTC')
assert(dt:FormatUniversalTime('MMM D, YYYY', 'en-us') == 'Feb 29, 2024')
assert(DateTime.fromUnixTimestamp(0):ToIsoDate() == '1970-01-01T00:00:00Z')
assert(DateTime.fromIsoDate(dt:ToIsoDate()) == dt)
local core = game:GetService('CoreGui')
assert(core:FindFirstChild('PlayerList').DisplayOrder == 1)
assert(core:FindFirstChild('ExperienceChat').DisplayOrder == -1)
assert(core:FindFirstChild('RobloxPromptGui').DisplayOrder == 9)
local starter = game:GetService('StarterGui')
starter:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
assert(not starter:GetCoreGuiEnabled(Enum.CoreGuiType.Chat))
starter:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
assert(starter:GetCoreGuiEnabled(Enum.CoreGuiType.Chat))
w:Destroy(); assert(#input:GetConnectedWires('Output') == 0)
print('audio random datetime regression passed')
