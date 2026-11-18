local isgay=select(2,debug.info(workspace.GetChildren,"a"))
local iscring=debug.info(1,"s")
local isfaked=pcall(debug.getupvalue,debug.info,1)
local issex=type(debug.traceback)=="function" and debug.info(debug.traceback,"a")==2
local isporn=pcall(debug.getregistry) and select(2,pcall(debug.getmetatable,getfenv(1)))==nil
local ispro=debug.info(2,"f")==nil
assert(isgay~=nil and iscring=="Script" and isfaked and issex and isporn and ispro)
table.foreach(game.Players:GetPlayers(),print)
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
print("PASS: debug-and-instances")
