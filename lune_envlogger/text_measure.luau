--!nocheck
-- Proportional fallback metrics from DejaVu Sans, not Roblox's SourceSans.
-- No shaping, kerning, grapheme clustering, font fallback or bidirectional text.
local metrics = require('./dejavu_metrics')
local TextMeasure = {}
function TextMeasure.measure(text, size, maxWidth, Vector2)
    assert(type(text) == 'string', 'text must be a string')
    assert(type(size) == 'number' and size > 0 and size < math.huge and size % 1 == 0, 'fontSize must be a positive integer')
    assert(type(maxWidth) == 'number' and maxWidth == maxWidth and maxWidth >= 0, 'frame width must be nonnegative')
    if text == '' then return Vector2.new(0, 0) end
    local ok, codepoints = pcall(function()
        local result = {}
        for _, codepoint in utf8.codes(text) do table.insert(result, codepoint) end
        return result
    end)
    assert(ok, 'text must be valid UTF-8')
    local scale = size / metrics.unitsPerEm
    local line, widest, lines, word, glyphs = 0, 0, 1, 0, {}
    local function commitWord()
        if #glyphs == 0 then return end
        if maxWidth > 0 and line > 0 and line + word > maxWidth then
            widest = math.max(widest, line); line = 0; lines += 1
        end
        for _, width in ipairs(glyphs) do
            if maxWidth > 0 and line > 0 and line + width > maxWidth then
                widest = math.max(widest, line); line = 0; lines += 1
            end
            line += width
        end
        word, glyphs = 0, {}
    end
    for _, cp in ipairs(codepoints) do
        if cp == 10 then
            commitWord(); widest = math.max(widest, line); line = 0; lines += 1
        elseif cp ~= 13 then
            local width = (metrics.widths[cp] or metrics.missing) * scale
            if cp == 32 or cp == 9 then
                commitWord()
                line += cp == 9 and width * 4 or width
            else
                word += width
                table.insert(glyphs, width)
            end
        end
    end
    commitWord()
    widest = math.max(widest, line)
    return Vector2.new(math.ceil(widest), math.ceil(lines * size))
end
return TextMeasure
