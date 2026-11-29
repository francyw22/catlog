-- Zstandard conformance harness for core/io/zstd.
--
--   lune run tests/zstd_vectors.luau <vector_dir> [<encoder_out_dir>]
--
-- <vector_dir> holds <name>.zst / <name>.bin pairs produced by
-- tests/zstd_vectors.py plus manifest.json. Every frame must decode to the
-- exact bytes, GetDecompressedBufferSize-style header sizes must match, and
-- our own encoder output must round-trip. With <encoder_out_dir> the encoder
-- output is written there so an external decoder can verify it too.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local zstd = require("../core/io/zstd")

local dir = process.args[1] or "./tests/data/zstd"
local enc_dir = process.args[2]
local manifest = serde.decode("json", fs.readFile(`{dir}/manifest.json`))
if enc_dir and not fs.isDir(enc_dir) then
    fs.writeDir(enc_dir)
end

local passed, failed = 0, {}
local clock = os.clock()

for _, entry in manifest do
	local name = entry.name
    local plain = fs.readFile(`{dir}/{name}.bin`)
    local frame = fs.readFile(`{dir}/{name}.zst`)
    local problem: string? = nil

    if not zstd.isZstd(frame) then
        problem = "isZstd rejected the frame"
    end
    local ok, decoded = pcall(zstd.decompress, frame)
    if not problem then
        if not ok then
            problem = `decompress failed: {decoded}`
        elseif decoded ~= plain then
            local at = 1
            while at <= #plain and at <= #decoded and string.byte(plain, at) == string.byte(decoded, at) do
                at += 1
            end
            problem = `decoded {#decoded} bytes, want {#plain}; first difference at {at}`
        end
    end
    local size_ok, size = pcall(zstd.decompressedSize, frame)
    if not problem then
        if not size_ok then
            problem = `decompressedSize failed: {size}`
        elseif entry.size_known and size ~= #plain then
            problem = `decompressedSize = {size}, want {#plain}`
        elseif not entry.size_known and size ~= nil then
            problem = `decompressedSize = {size}, want nil for a frame without FCS`
        end
    end
    if not problem then
        local enc_ok, encoded = pcall(zstd.compress, plain)
        if not enc_ok then
            problem = `compress failed: {encoded}`
        else
            local back_ok, back = pcall(zstd.decompress, encoded)
            if not back_ok then
                problem = `own frame rejected: {back}`
            elseif back ~= plain then
                problem = `own frame round-trip mismatch ({#back} vs {#plain} bytes)`
            elseif enc_dir then
                fs.writeFile(`{enc_dir}/{name}.zst`, encoded)
            end
        end
    end

    if problem then
        table.insert(failed, `{name}: {problem}`)
        print(`FAIL {name}: {problem}`)
    else
        passed += 1
    end
end

-- Corrupt input must raise a proper error, never return garbage or hang.
local corrupt = fs.readFile(`{dir}/readme-l3.zst`)
local mid = math.floor(#corrupt / 2)
local bad = string.sub(corrupt, 1, mid) .. string.char(bit32.bxor(string.byte(corrupt, mid + 1), 0xFF)) .. string.sub(corrupt, mid + 2)
local bad_ok, bad_res = pcall(zstd.decompress, bad)
local rejects = not bad_ok and typeof(bad_res) == "string" and string.sub(tostring(bad_res), 1, 6) == "zstd: "
if not rejects then
    table.insert(failed, `corrupt frame: accepted or bad error ({bad_ok}: {tostring(bad_res):sub(1, 80)})`)
end
for _, junk in { "", "not zstd at all", string.char(0x28, 0xB5, 0x2F, 0xFD) } do
    local j_ok, j_res = pcall(zstd.decompress, junk)
    if j_ok or typeof(j_res) ~= "string" or string.sub(j_res, 1, 6) ~= "zstd: " then
        table.insert(failed, `junk input accepted ({#junk} bytes)`)
    end
end

print(string.format("zstd vectors: %d/%d passed (%.1fs)", passed, #manifest, os.clock() - clock))
if #failed > 0 then
    for _, line in failed do
        print("  " .. line)
    end
    process.exit(1)
end
