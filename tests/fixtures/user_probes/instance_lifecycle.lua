local service=game:GetService("HttpService")
local ok,result=pcall(function()
    local folder=Instance.new("Folder")
    folder.Name=service:GenerateGUID(true)
    folder.Parent=workspace
    assert(folder and folder.Parent==workspace)
    folder:Destroy()
    assert(folder.Parent==nil)
    return true
end)
assert(ok and result)
print("PASS: instance-lifecycle")
