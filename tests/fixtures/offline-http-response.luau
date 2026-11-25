-- Request is logged but is not a real network response in CatLog.
for _, send in ipairs({request, http_request, syn.request, http.request, fluxus.request}) do
    local res = send({Url = "https://example.invalid/payload", Method = "GET"})
    assert(res.Success == false)
    assert(res.StatusCode == 0)
    assert(res.Body == "")
    assert(type(res.StatusMessage) == "string")
end
local r = request({Url = "https://example.invalid/payload", Method = "GET"})
if r.StatusCode == 200 then
    local f = loadstring(r.Body)
    assert(f)
    f()
end
print("offline request not fabricated")
