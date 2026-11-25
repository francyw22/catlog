-- Focused functional probes; assertions are independent of scoring suites.
local function near(a,b,t) return math.abs(a-b) < (t or 1e-4) end
assert(_G ~= getgenv())
assert(_G.getfenv == nil and _G.getcallingscript == nil)
assert(type(getfenv) == 'function' and type(getgenv) == 'function')
_G.catmio_test_key = 42
assert(_G.catmio_test_key == 42 and getgenv()._G.catmio_test_key == 42)
_G.catmio_test_key = nil
local scene = Instance.new('Folder', workspace)
local a = Instance.new('Part',scene); local b = Instance.new('Part',scene)
a.Name='same'; b.Name='same'; a.Anchored=true;b.Anchored=true
a.Size=Vector3.new(4,4,4);b.Size=Vector3.new(4,4,4)
a.CFrame=CFrame.new(5000,100,0); b.CFrame=CFrame.new(5000,90,0)
assert(scene:FindFirstChild('same')==a)
a.Parent=nil;a.Parent=scene;assert(scene:FindFirstChild('same')==b)
local hit=workspace:Raycast(Vector3.new(5000,120,0),Vector3.new(0,-50,0))
assert(hit and hit.Instance==a and near(hit.Distance,18) and near(hit.Normal.Y,1))
local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;params.FilterDescendantsInstances={a}
assert(workspace:Raycast(Vector3.new(5000,120,0),Vector3.new(0,-50,0),params).Instance==b)
assert(workspace:Raycast(Vector3.new(5000,120,200),Vector3.new(0,-50,0))==nil)
local hits=workspace:GetPartBoundsInBox(CFrame.new(5000,100,0),Vector3.new(3,3,3))
assert(#hits==1 and hits[1]==a)
local m=Instance.new('Model',scene); local p=Instance.new('Part',m)
p.Anchored=true;p.Size=Vector3.new(2,2,2);m.PrimaryPart=p
m:PivotTo(CFrame.new(5010,100,0));assert(near(p.Position.X,5010))
m:ScaleTo(2);assert(near(p.Size.X,4));m:ScaleTo(1);assert(near(p.Size.X,2))
local falling=Instance.new('Part',scene); falling.Position=Vector3.new(5020,200,0);falling.CanCollide=false
local fixed=Instance.new('Part',scene);fixed.Position=Vector3.new(5025,200,0);fixed.CanCollide=false;fixed.Anchored=true
local value=Instance.new('NumberValue');local tween=game:GetService('TweenService'):Create(value,TweenInfo.new(1,Enum.EasingStyle.Linear),{Value=100})
tween:Play();task.wait(0.2)
assert(near(value.Value,20,0.5));assert(falling.Position.Y < 200 and falling.AssemblyLinearVelocity.Y < 0);assert(near(fixed.Position.Y,200))
tween:Pause(); local paused=value.Value;task.wait(0.2);assert(near(value.Value,paused))
tween:Play();task.wait(0.2);assert(value.Value > paused)
tween:Cancel();local cancelled=value.Value;task.wait(1);assert(value.Value==cancelled and tween.PlaybackState==Enum.PlaybackState.Cancelled)
local curve=Instance.new('RotationCurve');curve:InsertKey(RotationCurveKey.new(0,CFrame.new(),Enum.KeyInterpolationMode.Linear))
curve:InsertKey(RotationCurveKey.new(1,CFrame.Angles(0,math.pi/2,0),Enum.KeyInterpolationMode.Linear))
local v=curve:GetValueAtTime(0.5);assert(typeof(v)=='CFrame' and near(v.RightVector.Magnitude,1))
assert(curve:RemoveKeyAtIndex(2,1)==1 and #curve:GetKeys()==1)
scene:Destroy();value:Destroy();curve:Destroy()
print('compatibility regression probes passed')
