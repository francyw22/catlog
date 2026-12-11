-- HELIO STARTUP BEGIN v1
do
    local start = (function(...)
return function(P)local O=(getgenv and getgenv())or _G local Q=O.__HELIO_GAME_LAUNCH if type(Q)=="table"and(Q.filename==P and Q.thread==coroutine.running())then O.__HELIO_GAME_LAUNCH=nil return true end local X=((function()local P={}local O="https://discord.gg/Ek9SMNEhzw"P.DISCORD=O local Q=(getgenv and getgenv())or _G if not Q.HelioHubSettingsMoved then Q.HelioHubSettingsMoved=true pcall(function()local P,O,Q=(("buHayruS")):reverse(),"HelioHub","HelioHub/.moved_from_old_folder"if not((isfolder and(listfiles and(readfile and(writefile and(makefolder and isfile))))))then return end if not isfolder(P)or isfile(Q)then return end local function X(P,O,Q)if Q>8 then return end if not isfolder(O)then makefolder(O)end for A,p in ipairs(listfiles(P))do local i=((tostring(p)):gsub("\\","/")):match("([^/]+)$")if i then local A,p=P..("/"..i),O..("/"..i)if isfolder(A)then X(A,p,Q+1)elseif not isfile(p)then pcall(function()writefile(p,readfile(A))end)end end end end X(P,O,0)writefile(Q,"1")end)end local X={bg=Color3.fromRGB(5,5,6),panel=Color3.fromRGB(13,13,16),raised=Color3.fromRGB(23,23,28);line=Color3.fromRGB(255,255,255);text=Color3.fromRGB(243,241,236);muted=Color3.fromRGB(140,139,147),dim=Color3.fromRGB(86,85,93),gold=Color3.fromRGB(240,195,90),goldHi=Color3.fromRGB(255,243,207),goldLo=Color3.fromRGB(192,138,46);ink=Color3.fromRGB(20,15,4);good=Color3.fromRGB(91,228,155),danger=Color3.fromRGB(255,93,108),silver=Color3.fromRGB(252,252,255);silverLo=Color3.fromRGB(108,112,123);flare=Color3.fromRGB(200,220,255)}P.Colors=X local A={}local p={display=Enum.Font.GothamBold,medium=Enum.Font.GothamMedium;body=Enum.Font.Gotham,mono=Enum.Font.Code}pcall(function()local P="rbxasset://fonts/families/BuilderSans.json"A.display=Font.new(P,Enum.FontWeight.Bold)A.medium=Font.new(P,Enum.FontWeight.Medium)A.body=Font.new(P,Enum.FontWeight.Regular)A.mono=Font.new("rbxasset://fonts/families/RobotoMono.json",Enum.FontWeight.Medium)end)local function i(P,O)if A[O]and pcall(function()P.FontFace=A[O]end)then return end pcall(function()P.Font=p[O]end)end local function F(P,O,Q)local X=Instance.new(P)for P,O in pairs(O)do X[P]=O end if Q then X.Parent=Q end return X end local function Y(P,O)return F("UICorner",{CornerRadius=O or UDim.new(.5,0)},P)end local function a(P,O,Q)return F("UIStroke",{Color=O,Transparency=Q,Thickness=1;ApplyStrokeMode=Enum.ApplyStrokeMode.Border},P)end local function m(P,O,Q)local A=F("TextLabel",{BackgroundTransparency=1;BorderSizePixel=0;TextColor3=X.text;TextSize=14,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center})for P,O in pairs(O)do A[P]=O end i(A,Q or"body")A.Parent=P return A end local function K(P)local O={}for P,Q in ipairs(P)do O[P]=NumberSequenceKeypoint.new(Q[1],Q[2])end return NumberSequence.new(O)end local function U(P,O,Q)return ColorSequence.new({ColorSequenceKeypoint.new(0,P);ColorSequenceKeypoint.new(.5,O),ColorSequenceKeypoint.new(1,Q)})end local function x(P,O,Q)return F("UIListLayout",{FillDirection=Enum.FillDirection.Vertical,SortOrder=Enum.SortOrder.LayoutOrder;Padding=UDim.new(0,O);HorizontalAlignment=Q or Enum.HorizontalAlignment.Left},P)end local function B(P,O)return F("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal;SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,O);VerticalAlignment=Enum.VerticalAlignment.Center},P)end local function G(P,O,Q,X,A)local p=2/X local i=P-Q local F=((O+p*i))*A local Y=math.exp(-p*A)return Q+((i+F))*Y,((O-p*F))*Y end local function z(P,O)pcall(function()(game:GetService("StarterGui")):SetCore("SendNotification",{Title=P;Text=O;Duration=5})end)end local function c()if setclipboard and pcall(setclipboard,O)then z("Helio Hub","Discord invite copied. Paste it into your browser.")return true end z("Helio Hub Discord",O)return false end P.copyDiscord=c P.notify=z local function t(P)local O if gethui then pcall(function()O=gethui()end)end if not O then pcall(function()P.Parent=game:GetService("CoreGui")end)O=P.Parent end if not O then local P=(game:GetService("Players")).LocalPlayer O=P and P:FindFirstChildOfClass("PlayerGui")end assert(O,"No GUI container available")return O end local function y(P,O,Q,A)local p=F("TextButton",{Name=O;Text=O;AutoButtonColor=false;BorderSizePixel=0;TextSize=15;Size=UDim2.fromOffset(0,44);AutomaticSize=Enum.AutomaticSize.X;LayoutOrder=A or 1;BackgroundColor3=X.raised;TextColor3=X.text},P)i(p,"medium")Y(p,UDim.new(0,12))F("UIPadding",{PaddingLeft=UDim.new(0,18);PaddingRight=UDim.new(0,18)},p)if Q=="primary"then p.BackgroundColor3=Color3.new(1,1,1)p.TextColor3=X.ink F("UIGradient",{Color=U(X.goldHi,X.gold,X.goldLo);Rotation=90},p)elseif Q=="ghost"then p.BackgroundTransparency=1 p.TextColor3=X.muted a(p,X.line,.88)else a(p,X.line,.88)end local m=F("UIScale",{Scale=1},p)local K=game:GetService("TweenService")local x=TweenInfo.new(.16,Enum.EasingStyle.Quad,Enum.EasingDirection.Out)p.MouseEnter:Connect(function()(K:Create(m,x,{Scale=1.03})):Play()if Q=="ghost"then(K:Create(p,x,{TextColor3=X.text})):Play()end end)p.MouseLeave:Connect(function()(K:Create(m,x,{Scale=1})):Play()if Q=="ghost"then(K:Create(p,x,{TextColor3=X.muted})):Play()end end)p.MouseButton1Down:Connect(function()(K:Create(m,x,{Scale=.96})):Play()end)p.MouseButton1Up:Connect(function()(K:Create(m,x,{Scale=1})):Play()end)return p end local function n(P)local O,Q=pcall(function()return P.PreferredInput==Enum.PreferredInput.Gamepad end)if O then return Q end return P.GamepadEnabled and(not P.KeyboardEnabled and not P.TouchEnabled)end local L,j,M=220,60,80 local k={{40;.1},{24;.18};{13;.45}}local function C(P,O)local Q={ticks={};rays={},halos={}}local A=UDim2.fromScale(.5,.5)local p=Vector2.new(.5,.5)local i=L/2 Q.root=F("Frame",{Name="Eclipse",BackgroundTransparency=1,Size=UDim2.fromOffset(L,L);LayoutOrder=O},P)Q.scale=F("UIScale",{Scale=1},Q.root)for P,O in ipairs({214;182;152})do Q.halos[P]=F("Frame",{AnchorPoint=p,Position=A,Size=UDim2.fromOffset(O,O),BorderSizePixel=0;BackgroundColor3=X.gold;BackgroundTransparency=1,ZIndex=1},Q.root)Y(Q.halos[P])end for P=1,32,1 do local O=F("Frame",{AnchorPoint=p;BorderSizePixel=0,BackgroundColor3=X.goldHi,ZIndex=2,Size=UDim2.fromOffset(8,1.5)},Q.root)F("UIGradient",{Transparency=K({{0,.15};{1,1}})},O)Q.rays[P]={frame=O,angle=((((P-.5))/32)*math.pi)*2,length=6+((P*7))%11;speed=.8+(((P*13))%9)/9,phase=P*1.9}end for P=1,j,1 do local O=math.rad(-90+(((P-1))*360)/j)local A=((P-1))%5==0 Q.ticks[P]=F("Frame",{AnchorPoint=p;Position=UDim2.fromOffset(i+math.cos(O)*M,i+math.sin(O)*M);Size=UDim2.fromOffset(2,A and 11 or 7);Rotation=math.deg(O)+90,BorderSizePixel=0,BackgroundColor3=X.line;BackgroundTransparency=1;ZIndex=3},Q.root)end Q.rim=F("Frame",{AnchorPoint=p;Position=A,Size=UDim2.fromOffset(130,130),BorderSizePixel=0;BackgroundTransparency=1;ZIndex=4},Q.root)Y(Q.rim)Q.rimStroke=F("UIStroke",{Color=X.gold;Transparency=.45,Thickness=1.5,ApplyStrokeMode=Enum.ApplyStrokeMode.Border},Q.rim)Q.rimGradient=F("UIGradient",{Transparency=K({{0;0},{.5;.75},{1;0}}),Rotation=0},Q.rimStroke)local a=F("Frame",{AnchorPoint=p;Position=A,Size=UDim2.fromOffset(122,122),BorderSizePixel=0;BackgroundColor3=Color3.new(1,1,1);ZIndex=5},Q.root)Y(a)F("UIGradient",{Color=ColorSequence.new(Color3.fromRGB(34,36,43),Color3.fromRGB(6,7,9));Rotation=55},a)local m,U=Color3.fromRGB(214,216,224),Color3.fromRGB(150,154,165)for P,O in ipairs({{39,61,11,71,0;X.silver,X.silverLo},{83,61;11,71;0,X.silver,X.silverLo};{61;61;40,16,-8,m;U}})do local Q=F("Frame",{AnchorPoint=p,Position=UDim2.fromOffset(O[1],O[2]),Size=UDim2.fromOffset(O[3],O[4]),Rotation=O[5];BorderSizePixel=0,BackgroundColor3=Color3.new(1,1,1);ZIndex=O[5]==0 and 7 or 6},a)F("UIGradient",{Color=ColorSequence.new(O[6],O[7]);Rotation=55},Q)end Q.glow={}for P,O in ipairs(k)do Q.glow[P]=F("Frame",{AnchorPoint=p;Size=UDim2.fromOffset(O[1],O[1]);BorderSizePixel=0;BackgroundColor3=X.goldHi;BackgroundTransparency=1,ZIndex=8},Q.root)Y(Q.glow[P])end Q.streak=F("Frame",{AnchorPoint=p,Size=UDim2.fromOffset(90,1.5);BorderSizePixel=0,BackgroundColor3=X.flare;BackgroundTransparency=1,ZIndex=7},Q.root)F("UIGradient",{Transparency=K({{0;1};{.5,.05},{1,1}})},Q.streak)Q.core=F("Frame",{AnchorPoint=p,Size=UDim2.fromOffset(5,5);BorderSizePixel=0,BackgroundColor3=Color3.new(1,1,1),BackgroundTransparency=1,ZIndex=9},Q.root)Y(Q.core)return Q end local function g(P,O,Q)local A=L/2 local p=Q.progress*j local i=Q.intro*j local F=(((O*.62)%1))*j local Y=(X.gold:Lerp(X.goldHi,Q.flare)):Lerp(X.danger,Q.tint)local a=X.goldHi:Lerp(X.danger,Q.tint)for P,O in ipairs(P.ticks)do local A=P-1 if A>i then O.BackgroundTransparency=1 elseif A<p-.5 then local P=p-A<3.5 O.BackgroundColor3=P and a or Y O.BackgroundTransparency=P and 0 or.12 else local P=0 if Q.busy and not Q.still then local O=((F-A))%j if O<7 then P=1-O/7 end end O.BackgroundColor3=P>0 and X.goldHi or X.line O.BackgroundTransparency=.84-P*.5 end end local m=math.rad(-90+Q.progress*360)local K=math.min(Q.intro*1.4,1)*((Q.progress>.005 and 1 or 0))local U=UDim2.fromOffset(A+math.cos(m)*M,A+math.sin(m)*M)P.core.Position,P.streak.Position=U,U P.core.BackgroundTransparency=1-K for P,O in ipairs(P.glow)do local X=k[P][1]*((1+Q.flare*.9))O.Position=U O.Size=UDim2.fromOffset(X,X)O.BackgroundTransparency=1-(K*k[P][2])*((1+Q.flare*.5))O.BackgroundColor3=a end P.streak.Size=UDim2.fromOffset(90+Q.flare*70,1.5+Q.flare)P.streak.BackgroundTransparency=1-(K*((.6+Q.flare*.35)))*((1-Q.tint))P.rimGradient.Rotation=math.deg(m)+90 P.rimStroke.Color=X.gold:Lerp(X.danger,Q.tint)P.rimStroke.Transparency=.5-Q.flare*.3 local x=X.goldHi:Lerp(X.danger,Q.tint)for P,X in ipairs(P.rays)do local p=Q.still and.7 or(.55+.45*math.sin(O*X.speed+X.phase))local i=((X.length*((.55+p*.7)))*((1+Q.flare*1.8)))*((1-Q.tint*.45))local F=X.angle+((Q.still and 0 or O*.05))local Y=92+i/2 X.frame.Position=UDim2.fromOffset(A+math.cos(F)*Y,A+math.sin(F)*Y)X.frame.Rotation=math.deg(F)X.frame.Size=UDim2.fromOffset(i,1.5)X.frame.BackgroundTransparency=1-Q.intro*((.75-((1-p))*.45))X.frame.BackgroundColor3=x end local B=Q.still and 0 or math.sin(O*1.1)*.01 for P,O in ipairs(P.halos)do O.BackgroundTransparency=1-Q.intro*((((.025+P*.012)+Q.flare*.04)+B))O.BackgroundColor3=X.gold:Lerp(X.danger,Q.tint)end end local function R(P,O)local Q=F("Frame",{Name="Steps",BackgroundTransparency=1;Size=UDim2.new(1,0,0,16);LayoutOrder=O},P)local A=B(Q,10)local p={}for P,O in ipairs({"FIND";"DOWNLOAD";"LAUNCH"})do p[P]=m(Q,{Text=O,TextSize=12;TextColor3=X.dim;Size=UDim2.fromOffset(0,16),AutomaticSize=Enum.AutomaticSize.X;LayoutOrder=P*2-1},"mono")F("Frame",{Size=UDim2.fromOffset(12,1),BorderSizePixel=0,BackgroundColor3=X.line,BackgroundTransparency=.82;LayoutOrder=P*2},Q)end local i=m(Q,{Text="0.0s";TextSize=12;TextColor3=X.dim,Size=UDim2.fromOffset(0,16);AutomaticSize=Enum.AutomaticSize.X;LayoutOrder=7},"mono")return Q,A,p,i end local function D(P)local O={}O.scrimGui=F("ScreenGui",{Name="HelioBootScrim",ResetOnSpawn=false;IgnoreGuiInset=true;DisplayOrder=9999,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})pcall(function()O.scrimGui.ScreenInsets=Enum.ScreenInsets.None end)O.scrim=F("Frame",{Size=UDim2.fromScale(1,1);BackgroundColor3=X.bg;BackgroundTransparency=1;BorderSizePixel=0},O.scrimGui)F("UIGradient",{Rotation=90,Transparency=K({{0;0},{.5,.1};{1,0}})},O.scrim)O.gui=F("ScreenGui",{Name="HelioBoot";ResetOnSpawn=false,IgnoreGuiInset=false;DisplayOrder=10000;ZIndexBehavior=Enum.ZIndexBehavior.Sibling})pcall(function()O.gui.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets end)O.footer=F("CanvasGroup",{Name="Footer";AnchorPoint=Vector2.new(.5,1),Position=UDim2.new(.5,0,1,-16),Size=UDim2.fromOffset(520,44);BackgroundTransparency=1;BorderSizePixel=0;GroupTransparency=1},O.gui)O.footScale=F("UIScale",{Scale=1},O.footer)O.footButtons=F("Frame",{BackgroundTransparency=1,Size=UDim2.fromScale(1,1)},O.footer)O.footList=B(O.footButtons,10)O.footList.HorizontalAlignment=Enum.HorizontalAlignment.Center O.cancel=y(O.footButtons,"Cancel","ghost",1)O.discord=y(O.footButtons,"Copy Discord","ghost",2)for P,O in ipairs({O.cancel,O.discord})do O.TextSize=13 end O.hints=F("Frame",{BackgroundTransparency=1,Size=UDim2.fromScale(1,1),Visible=false},O.footer);(B(O.hints,22)).HorizontalAlignment=Enum.HorizontalAlignment.Center for Q,A in ipairs({{Enum.KeyCode.ButtonA;"A","Confirm"};{Enum.KeyCode.ButtonB,"B";"Cancel"};{Enum.KeyCode.ButtonX;"X","Copy Discord"}})do local p=F("Frame",{BackgroundTransparency=1;Size=UDim2.fromOffset(0,24),AutomaticSize=Enum.AutomaticSize.X,LayoutOrder=Q},O.hints)B(p,7)local i=""pcall(function()i=P:GetImageForKeyCode(A[1])end)if type(i)=="string"and i~=""then F("ImageLabel",{BackgroundTransparency=1,Image=i;Size=UDim2.fromOffset(22,22),LayoutOrder=1},p)else local P=m(p,{Text=A[2],TextSize=12;TextXAlignment=Enum.TextXAlignment.Center,Size=UDim2.fromOffset(22,22);BackgroundTransparency=0;BackgroundColor3=X.raised,LayoutOrder=1},"medium")Y(P)end m(p,{Text=A[3],TextSize=13;TextColor3=X.muted,Size=UDim2.fromOffset(0,24),AutomaticSize=Enum.AutomaticSize.X;LayoutOrder=2},"body")end O.stage=F("CanvasGroup",{Name="Stage",AnchorPoint=Vector2.new(.5,.5);Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(460,0);AutomaticSize=Enum.AutomaticSize.Y;BackgroundTransparency=1,BorderSizePixel=0,GroupTransparency=1},O.gui)O.stageScale=F("UIScale",{Scale=1},O.stage)O.stageList=x(O.stage,6,Enum.HorizontalAlignment.Center)O.stagePad=F("UIPadding",{},O.stage)O.eclipse=C(O.stage,1)O.column=F("Frame",{Name="Status",BackgroundTransparency=1;Size=UDim2.new(1,0,0,0);AutomaticSize=Enum.AutomaticSize.Y,LayoutOrder=2},O.stage)O.columnList=x(O.column,10,Enum.HorizontalAlignment.Center)O.eyebrowRow=F("Frame",{BackgroundTransparency=1;Size=UDim2.new(1,0,0,16),LayoutOrder=1},O.column)O.eyebrowList=B(O.eyebrowRow,8)O.brand=m(O.eyebrowRow,{Text="HELIO HUB";TextSize=12;TextColor3=X.muted,Size=UDim2.fromOffset(0,16),AutomaticSize=Enum.AutomaticSize.X;LayoutOrder=1},"mono")F("Frame",{Size=UDim2.fromOffset(4,4);BorderSizePixel=0,BackgroundColor3=X.dim;LayoutOrder=2},O.eyebrowRow)O.state=m(O.eyebrowRow,{Text="LOADING",TextSize=12,TextColor3=X.gold;Size=UDim2.fromOffset(0,16);AutomaticSize=Enum.AutomaticSize.X,LayoutOrder=3},"mono")O.title=m(O.column,{Text="Finding your game";TextSize=34;TextWrapped=true;TextYAlignment=Enum.TextYAlignment.Top,TextXAlignment=Enum.TextXAlignment.Center,Size=UDim2.new(1,0,0,0);AutomaticSize=Enum.AutomaticSize.Y,LayoutOrder=2;LineHeight=1.02},"display")O.detail=m(O.column,{Text="Matching the right script";TextSize=15,TextColor3=X.muted;TextWrapped=true,TextYAlignment=Enum.TextYAlignment.Top;TextXAlignment=Enum.TextXAlignment.Center;Size=UDim2.new(1,0,0,0);AutomaticSize=Enum.AutomaticSize.Y,LayoutOrder=3},"body")O.stepsRow,O.stepsList,O.steps,O.timer=R(O.column,4)O.actions=F("Frame",{BackgroundTransparency=1;Size=UDim2.new(1,0,0,44);Visible=false,LayoutOrder=5},O.column)O.actionsList=B(O.actions,10)O.primary=y(O.actions,"Try again","primary",1)O.secondary=y(O.actions,"Dismiss","secondary",2)return O end local function I(P,O,Q)local X=P.gui.AbsoluteSize if X.X<2 or X.Y<2 then return end local A=false pcall(function()A=O:IsTenFootInterface()end)local p=math.clamp(math.min(X.X/1750,X.Y/980),1,1.75)if A then p=math.max(p,1.4)end local i,F=X.X/p,X.Y/p local Y=((F<470 and i>=560))and"row"or"stack"local a=i<620 local m=Q.TouchEnabled and not Q.MouseEnabled local K=n(Q)local U=a and 16 or 24 local x=((m or K))and 46 or 38 local B=Y=="row"and math.min(i-U*2,720)or math.min(i-U*2,460)local G=Y..(B..(tostring(m)..(tostring(K)..tostring(a))))if G~=P.layoutKey then P.layoutKey=G P.mode=Y P.stage.Size=UDim2.fromOffset(B,0)local O=Y=="stack"local Q=O and Enum.HorizontalAlignment.Center or Enum.HorizontalAlignment.Left local X=O and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left if O then local O=a and.84 or 1 P.stageList.FillDirection=Enum.FillDirection.Vertical P.stageList.Padding=UDim.new(0,a and 4 or 6)P.eclipse.scale.Scale=O P.column.Size=UDim2.new(1,0,0,0)P.title.TextSize=a and 28 or 34 P.stagePad.PaddingTop,P.stagePad.PaddingLeft=UDim.new(0,30),UDim.new(0,0)else P.stageList.FillDirection=Enum.FillDirection.Horizontal P.stageList.Padding=UDim.new(0,22)P.stageList.VerticalAlignment=Enum.VerticalAlignment.Center P.eclipse.scale.Scale=.78 P.column.Size=UDim2.fromOffset(((B-L*.78)-22)-26,0)P.stagePad.PaddingTop,P.stagePad.PaddingLeft=UDim.new(0,12),UDim.new(0,26)P.title.TextSize=26 end P.stageList.HorizontalAlignment=Q for P,O in ipairs({P.columnList;P.eyebrowList;P.stepsList,P.actionsList})do O.HorizontalAlignment=Q end P.title.TextXAlignment,P.detail.TextXAlignment=X,X P.detail.TextSize=a and 14 or 15 local A=((m or K or a))and 46 or 40 P.actions.Size=UDim2.new(1,0,0,A)for P,Q in ipairs({P.primary,P.secondary})do if a and O then Q.AutomaticSize=Enum.AutomaticSize.None Q.Size=UDim2.new(.5,-5,0,A)else Q.AutomaticSize=Enum.AutomaticSize.X Q.Size=UDim2.fromOffset(0,A)end end P.footer.Size=UDim2.fromOffset(math.min(i-U*2,520),x)for P,O in ipairs({P.cancel;P.discord})do O.Size=UDim2.fromOffset(0,x)end P.footButtons.Visible,P.hints.Visible=not K,K end local z=P.stage.AbsoluteSize.Y/math.max(P.stageScale.Scale,.01)local c=(F-x)-U*2 local t=1 if z>4 then t=math.min(1,c/z)end P.baseScale=p*math.max(t,.5)P.footScale.Scale=p P.footer.Position=UDim2.new(.5,0,1,-math.floor((U*.5)*p))P.basePosition=UDim2.new(.5,0,.5,-math.floor((((x+U))*.5)*p))end local function J(P,O)local A=game:GetService("GuiService")local p=game:GetService("RunService")local i=game:GetService("UserInputService")local F=false pcall(function()F=A.ReducedMotionEnabled end)local Y=D(i)P.building={Y.gui,Y.scrimGui}local a={}local function m(P,O)table.insert(a,P:Connect(O))end local K={destroyed=false;busy=true;timing=true;started=os.clock(),clock=0,alpha=0,alphaV=0,alphaT=1;zoom=.94;zoomV=0,zoomT=1,intro=0,progress=0,progressV=0;progressT=0,cap=.29;flare=0,flareV=0,flareT=0;tint=0;tintV=0,tintT=0,titleFade=1,titleFadeV=0;detailFade=0,detailFadeV=0;fitScale=1;fitScaleV=0,stage=1,failed=false;primaryAction="retry",lastLayout=0}local U={}if F then K.zoom,K.intro=1,1 end local function x()if K.destroyed then return end K.destroyed=true for P,O in ipairs(a)do O:Disconnect()end pcall(function()Y.gui:Destroy()end)pcall(function()Y.scrimGui:Destroy()end)end local function B(P)if Y.title.Text~=P then Y.title.Text=P K.titleFade=F and 0 or 1 end end local function z(P)if Y.detail.Text~=P then Y.detail.Text=P K.detailFade=F and 0 or.85 end end local function y(P,O)Y.state.Text,Y.state.TextColor3=P,O end local function n()local P,O=K.stage,K.failed for Q,A in ipairs(Y.steps)do local p=Q<P or P>3 local i=Q==P A.TextColor3=i and((O and X.danger or X.gold))or(p and X.muted or X.dim)A.TextTransparency=0 end end local function L(P,O,Q)K.primaryAction=O Y.primary.Text=P Y.primary.Visible=Q Y.actions.Visible=true Y.cancel.Visible=false Y.discord.Visible=O~="discord"end local function j()if not Y.actions.Visible or not Y.primary.Visible then return end if K.primaryAction=="discord"then if c()then Y.primary.Text="Invite copied"end elseif not P.active and not P.cancelled then P.active=true Q.__HELIO_BOOT=P if type(P.onRetry)=="function"then task.spawn(P.onRetry)end end end m(Y.cancel.Activated,P.destroy)m(Y.secondary.Activated,P.destroy)m(Y.primary.Activated,j)m(Y.discord.Activated,function()if c()then Y.discord.Text="Invite copied"end end)m(i.InputBegan,function(O,Q)local X=O.KeyCode if X==Enum.KeyCode.ButtonB or(not Q and X==Enum.KeyCode.Escape)then P.destroy()elseif X==Enum.KeyCode.ButtonA or(not Q and X==Enum.KeyCode.Return)then j()elseif X==Enum.KeyCode.ButtonX then c()end end)m(A:GetPropertyChangedSignal("ReducedMotionEnabled"),function()pcall(function()F=A.ReducedMotionEnabled end)end)m(Y.gui:GetPropertyChangedSignal("AbsoluteSize"),function()I(Y,A,i)end)m(Y.stage:GetPropertyChangedSignal("AbsoluteSize"),function()I(Y,A,i)end)m(Y.gui.Destroying,function()if K.destroyed then return end P.cancelled=true P.release()x()end)m(p.RenderStepped,function(P)if K.destroyed then return end P=math.min(P,.1)K.clock=K.clock+P local O=K.clock if K.busy then K.progressT=K.progressT+((K.cap-K.progressT))*((1-math.exp(-P/6)))end K.alpha,K.alphaV=G(K.alpha,K.alphaV,K.alphaT,.24,P)K.tint,K.tintV=G(K.tint,K.tintV,K.tintT,.3,P)K.flare,K.flareV=G(K.flare,K.flareV,K.flareT,.32,P)if F then K.zoom,K.progress,K.titleFade,K.intro=K.zoomT,K.progressT,0,1 K.detailFade,K.fitScale=0,Y.baseScale or 1 else K.intro=math.min(1,K.intro+P/.7)K.zoom,K.zoomV=G(K.zoom,K.zoomV,K.zoomT,.4,P)K.progress,K.progressV=G(K.progress,K.progressV,K.progressT,.45,P)K.titleFade,K.titleFadeV=G(K.titleFade,K.titleFadeV,0,.2,P)K.detailFade,K.detailFadeV=G(K.detailFade,K.detailFadeV,0,.2,P)K.fitScale,K.fitScaleV=G(K.fitScale,K.fitScaleV,Y.baseScale or 1,.3,P)end local Q=math.clamp(K.alpha,0,1)Y.stage.GroupTransparency=1-Q Y.footer.GroupTransparency=1-Q Y.scrim.BackgroundTransparency=1-.92*Q if Y.basePosition then Y.stage.Position=Y.basePosition end Y.stageScale.Scale=K.fitScale*K.zoom Y.title.TextTransparency=math.clamp(K.titleFade,0,1)Y.detail.TextTransparency=math.clamp(K.detailFade,0,1)U.progress=math.clamp(K.progress,0,1)U.intro=1-((1-K.intro))^3 U.flare=math.clamp(K.flare,0,1)U.tint=math.clamp(K.tint,0,1)U.busy,U.still=K.busy,F g(Y.eclipse,O,U)local X=Y.steps[math.min(K.stage,3)]if X and(K.busy and K.stage<=3)then X.TextTransparency=F and 0 or((.5-.5*math.cos(O*4)))*.45 end if K.timing then Y.timer.Text=string.format("%.1fs",os.clock()-K.started)end if O-K.lastLayout>.5 then K.lastLayout=O I(Y,A,i)end end)Y.scrimGui.Parent=t(Y.scrimGui)Y.gui.Parent=t(Y.gui)P.building=nil I(Y,A,i)K.fitScale=Y.baseScale or 1 n()local M=os.clock()local k={}k.destroy=x function k.stage(P,O,Q)if K.destroyed then return end K.busy,K.timing,K.failed=true,true,false K.tintT,K.flareT=0,0 y("LOADING",X.gold)B(O)if Q then z(Q)end Y.actions.Visible,Y.cancel.Visible,Y.discord.Visible=false,true,true K.stage=P K.progressT=math.max(K.progressT,((P-1))/3+.05)K.cap=P/3-.04 n()end function k.detail(P)if not K.destroyed and P then z(P)end end function k.fail(P,O,Q)if K.destroyed then return end Q=Q or{}K.busy,K.timing,K.failed=false,false,true K.tintT=1 y(Q.eyebrow or"COULDN\'T LOAD",X.danger)B(P)z(O or"")n()if Q.primary=="discord"then L("Copy Discord invite","discord",true)else L("Try again","retry",Q.retry==true)end Y.secondary.Text="Dismiss"end function k.finish(P)if K.destroyed then return end K.busy,K.failed=false,false K.progressT=1 K.flareT=1 y("READY",X.good)if P then B(P)end z(string.format("Launching \194\183 ready in %.1fs",os.clock()-K.started))K.timing=false K.stage=4 n()while not K.destroyed and os.clock()-M<((O.minVisible or 0))do task.wait(.05)end if K.destroyed then return end task.wait(F and.1 or.5)if K.destroyed then return end K.alphaT,K.zoomT=0,1.06 local Q=os.clock()+((F and.2 or.6))while not K.destroyed and(os.clock()<Q and K.alpha>.01)do task.wait()end x()end return k end local function E()pcall(function()if Q.HELIO_MUTE_STARTUP then return end local P=Instance.new("Sound")P.Name="HelioStartup"P.SoundId="rbxasset://sounds/electronicpingshort.wav"P.Volume,P.PlaybackSpeed=.22,.88 local O,X=pcall(function()(game:GetService("SoundService")):PlayLocalSound(P)end)P:Destroy()if not O then warn("[Helio Hub] Startup sound unavailable: "..tostring(X))end end)end function P.open(P)P=P or{}local O=Q.__HELIO_BOOT if type(O)=="table"and(O.active and os.clock()-((tonumber(O.openedAt)or 0))<150)then return nil end if type(O)=="table"and type(O.destroy)=="function"then pcall(O.destroy)end local X={active=true,cancelled=false;openedAt=os.clock()}Q.__HELIO_BOOT=X function X.release()X.active=false if Q.__HELIO_BOOT==X then Q.__HELIO_BOOT=nil end end function X.destroy()X.cancelled=true X.release()if X.ui then X.ui.destroy()end end function X.stage(X,P,O,Q)if X.ui then X.ui.stage(P,O,Q)end end function X.detail(O,P)if O.ui then O.ui.detail(P)end end function X.fail(X,P,O,Q)X.active=false if X.cancelled then return end if X.ui then X.ui.fail(P,O,Q)else z("Helio Hub",O or P)X.release()end if Q and Q.diagnostic then warn("[Helio Hub] "..tostring(Q.diagnostic))end end function X.finish(O,P)if O.ui then O.ui.finish(P)end return not O.cancelled end E()local A,p=pcall(J,X,P)if A then X.ui=p else for P,O in ipairs(X.building or{})do pcall(function()O:Destroy()end)end X.building=nil warn("[Helio Hub] Loading UI unavailable: "..tostring(p))end return X end P.ui={make=F,round=Y,stroke=a,text=m,vlist=x,hlist=B,button=y,uiParent=t;setFont=i,C=X}return P end))()local A=X.open({minVisible=2.5})if not A then X.notify("Helio Hub","Already loading, please wait a moment.")return false end local p=(P:gsub("%s*%[%d+%]","")):gsub("%.lua$","")A:stage(1,p,"Script found")task.wait(.5)if A.cancelled then return false end A:stage(2,p,"Script already downloaded")task.wait(.5)if A.cancelled then return false end A:stage(3,p,"Preparing the interface")if not A:finish(p)then return false end A.release()return true end
    end)()
    if not start("Dueling Grounds [94217045453265].lua") then return end
end
-- HELIO STARTUP END
return(function(...)return(function(...)do
    local random, char, remove = math.random, string.char, table.remove
    local pool, bytes = {}, {}
    for index = 1, 256 do pool[index] = index end
    repeat
        local index = random(1, #pool)
        local value = remove(pool, index)
        bytes[value] = char(value - 1)
    until #pool == 0
end

local e = getgenv ( ) 
if not game : IsLoaded ( ) then
game [ "Loaded" ] : Wait ( ) end

local w = game : GetService ( "Players" ) 
while not w [ "LocalPlayer" ] do
task [ "wait" ] ( .1 ) end
assert ( game [ "GameId" ] == 489582680736 % 9066627814 , "Helio Hub | Dueling Grounds | universe 9051406594" ) 
local P = "local e=(getgenv and getgenv()) or _G if e.__HELIO_Q==game.JobId then return end e.__HELIO_Q=game.JobId local s=%q;s=string.format(s,s) pcall(queue_on_teleport,s) pcall(queueonteleport,s) if type(syn)==\"table\" then pcall(syn.queue_on_teleport,s) end if type(fluxus)==\"table\" then pcall(fluxus.queue_on_teleport,s) end repeat task.wait(.25) until game:IsLoaded() and game:GetService(\"Players\").LocalPlayer task.wait(.5) loadstring(game:HttpGet(\"https://x.heliohub.workers.dev/loader.lua\"))()" 
local C = e [ "SH_DG_QUEUE_SOURCE" ] or string [ "format" ] ( P , P ) do

local function e ( ) 
if type ( queue_on_teleport ) == ( "func" ) .. "tion" then

return queue_on_teleport end

if type ( queueonteleport ) == ( "functio" ) .. "n" then

return queueonteleport end

if type ( syn ) == ( "table" ) and type ( syn [ "queue_on_teleport" ] ) == ( "funct" ) .. "ion" then

return syn [ "queue_on_teleport" ] end

if type ( fluxus ) == ( "table" ) and type ( fluxus [ "queue_on_teleport" ] ) == ( "functio" ) .. "n" then

return fluxus [ "queue_on_teleport" ] end
end

local function P ( ) 
local w = e ( ) 
if not w then

return end
pcall ( w , C ) end
P ( ) task [ "spawn" ] ( function ( ) 
local e = w [ "LocalPlayer" ] 
if not e then

return end
e [ "OnTeleport" ] : Connect ( function ( e ) 
if e == Enum [ "TeleportState" ] [ "Failed" ] then

return end
P ( ) end
) end
) end

local t = e [ "SH_DG_SESSION" ] 
if type ( t ) == ( "table" ) and t [ "cleanup" ] then
pcall ( t [ "cleanup" ] ) end
e [ "SH_DG_SESSION" ] = nil 
local M = game : GetService ( "ReplicatedStorage" ) 
local q = game : GetService ( "UserInputService" ) 
local J = game : GetService ( "RunService" ) 
local v = game : GetService ( "Lighting" ) 
local o = game : GetService ( "Workspace" ) 
local l = w [ "LocalPlayer" ] 
local j = - 334958 + 94217045788223 
local h = "1.3.10" 
local x = { [ "version" ] = h , [ "alive" ] = true , [ "conns" ] = { } ;
[ "threads" ] = { } ;
[ "status" ] = "Idle" , [ "statusListeners" ] = { } , [ "stats" ] = { [ "gotParried" ] = 937884 + - 937884 , [ "unparryable" ] = 133443245 % 10264865 ;
[ "parries" ] = 492624840 % 3003810 ;
[ "dodges" ] = 323533 - 323533 , [ "crits" ] = - 472935 - ( - 472935 ) ;
[ "ultimates" ] = 1142685684 % 10580423 ;
[ "matches" ] = ( ( 1298693883 - ( 107915 - ( 696759 - 70881 ) ) ) - 343724 ) % 8896357 ;
[ "queues" ] = 561240 - 561240 , [ "teleports" ] = 26247 - ( ( 313709655 - ( ( 951553287 - ( - 422207 ) ) % 3961611 - 715356 ) ) - ( - 948176 ) ) % 7306002 } , [ "cfg" ] = { [ "autoParry" ] = false ;
[ "parryMode" ] = "Parry" , [ "parryChance" ] = ( - 220981 + 555112099386 % 3882017824 ) % 15906779 ;
[ "parrySkipCommit" ] = false ;
[ "smartDefense" ] = false ;
[ "autoCrit" ] = false , [ "autoAttack" ] = false , [ "attackType" ] = "Smart" ;
[ "attackRange" ] = ( - 1040109 + 1613997 ) + - 573879 , [ "smartMinPosture" ] = - 722446 - ( - 673979 - 48517 ) ;
[ "infDodge" ] = false , [ "infJump" ] = false , [ "noBlockCooldown" ] = false ;
[ "autoChase" ] = false ;
[ "chaseRange" ] = 943579290 % ( 916041 + 3534804 ) ;
[ "chaseFlank" ] = false ;
[ "chaseLock" ] = true , [ "chaseDash" ] = false , [ "autoUltimate" ] = false ;
[ "autoEquip" ] = false ;
[ "autoQueue" ] = false , [ "queueMode" ] = "casual1v1" , [ "autoReturn" ] = false , [ "autoWeapon" ] = false ;
[ "weapon" ] = "Katana" ;
[ "autoMap" ] = false , [ "map" ] = "Random" ;
[ "autoBattlePass" ] = false , [ "watchdog" ] = false ;
[ "autoRejoin" ] = false , [ "antiAfk" ] = false , [ "performance" ] = false ;
[ "fpsCap" ] = ( 1725181946 - 237940 ) % 7273862 + - 1038697 ;
[ "webhookOn" ] = false , [ "webhook" ] = "" , [ "esp" ] = false ;
[ "espAllies" ] = false ;
[ "fullbright" ] = false } } e [ "SH_DG_SESSION" ] = x 
local function A ( e , w ) 
local P = e : Connect ( w ) table [ "insert" ] ( x [ "conns" ] , P ) 
return P end

local function T ( e ) 
local w = task [ "spawn" ] ( e ) table [ "insert" ] ( x [ "threads" ] , w ) 
return w end

local function V ( e ) 
if x [ "status" ] == e then

return end
x [ "status" ] = e 
for w , P in ipairs ( x [ "statusListeners" ] ) do
pcall ( P , e ) end
end

local I = M : WaitForChild ( "Remotes" ) 
local G = I : WaitForChild ( "PlayerCharacter" ) 
local n = { [ "registerImpact" ] = G [ "Update" ] [ "RegisterImpact" ] ;
[ "crit" ] = G [ "Request" ] [ "CriticalStrike" ] , [ "equip" ] = G [ "Request" ] [ "SetEquippedWeapon" ] ;
[ "enterQueue" ] = I [ "Matchmaking" ] [ "RequestEnterQueue" ] , [ "leaveQueue" ] = I [ "Matchmaking" ] [ "RequestLeaveQueue" ] ;
[ "selection" ] = I [ "Match" ] [ "RequestSelection" ] ;
[ "returnLobby" ] = I [ "Match" ] [ "RequestReturnToLobby" ] ;
[ "matchFinished" ] = I [ "Match" ] [ "MatchFinished" ] , [ "postCountdown" ] = I [ "Match" ] [ "PostMatchCountdown" ] , [ "setPhase" ] = I [ "Match" ] [ "SetPhase" ] ;
[ "bpClaim" ] = I [ "BattlePass" ] [ "Request_Claim" ] ;
[ "likes" ] = I [ "Player" ] [ "RequestLikesReward" ] ;
[ "favorite" ] = I [ "Player" ] [ "RequestFavoriteReward" ] ;
[ "code" ] = I [ "Player" ] [ "RequestRedeemSpecialCode" ] } 
local i , U , O , Q , k do

local e = M : WaitForChild ( "GameManager" ) 
local w , P = false , "did not finish" 
local C = os [ "clock" ] ( ) 
repeat 
local t = coroutine [ "create" ] ( function ( ) pcall ( setthreadidentity , 1596774310 % 6544157 ) w , P = pcall ( function ( ) i = require ( e ) U = i : GetController ( "CharacterController" ) O = i : GetController ( "MatchController" ) Q = i : GetController ( "TargetLockController" ) k = i : GetController ( "PlayerInputController" ) end
) end
) coroutine [ "resume" ] ( t ) 
while coroutine [ "status" ] ( t ) ~= ( "dead" ) and os [ "clock" ] ( ) - C < 3200481414 % 14748762 do
task [ "wait" ] ( ) end

if not w then
task [ "wait" ] ( 122219 + - 122218 ) end
until w or os [ "clock" ] ( ) - C > - 90300 + ( ( ( 411099875 % 3336059 - ( - 148683 ) ) + - 913458 ) + 90517 ) 
if not w then
warn ( "Helio Hub | Dueling Grounds | controllers unavailable: " .. tostring ( P ) ) end
end

local function Z ( ) 
local e , w = pcall ( function ( ) 
return U and U : GetLocalCharacterHandler ( ) end
) 
if e then

return w end
end

local function p ( ) 
return O and O [ "ActiveLocalPlayerMatch" ] end

local function F ( ) 
local e = p ( ) 
return e ~= nil and ( e [ "Phase" ] == ( "Rounds" ) and e [ "RoundState" ] == ( "Acti" ) .. "ve" ) end

local function D ( ) 
local e = Z ( ) 
return e and e [ "OriginalModel" ] end

local f = { } 
for e , w in ipairs ( ( M : WaitForChild ( "WeaponModulesShared" ) ) : GetChildren ( ) ) do

if w : IsA ( "ModuleScript" ) and w [ "Name" ] ~= ( "BaseW" ) .. "eapon" then
table [ "insert" ] ( f , w [ "Name" ] ) end
end
table [ "sort" ] ( f ) 
if # f == ( 19789930252 % 151121600 ) % 3895196 then
f = { ( "Katana" ) } end

local function y ( ) 
local e = { } 
for w , P in ipairs ( o : GetChildren ( ) ) do

if P : IsA ( "Model" ) and ( P : GetAttribute ( "UserId" ) and P : GetAttribute ( "Health" ) ) then
table [ "insert" ] ( e , P ) end
end

return e end

local function E ( e ) 
if e : GetAttribute ( "UserId" ) == l [ "UserId" ] then

return false end

if O and O [ "IsCharacterEnemyOfLocalPlayer" ] then

local w , P = pcall ( O [ "IsCharacterEnemyOfLocalPlayer" ] , O , e ) 
if w and P ~= nil then

return P end
end

return true end

local function S ( e ) 
return e : FindFirstChild ( "HumanoidRootPart" ) end

local g = { } 
local function b ( e ) 
if typeof ( e ) ~= ( "Insta" ) .. "nce" or not e : IsA ( "ModuleScript" ) then

return nil end

local w = g [ e ] 
if w ~= nil then

return w or nil end

local P 
local C = coroutine [ "create" ] ( function ( ) pcall ( setthreadidentity , 61400946 % 697738 ) 
local w , C = pcall ( require , e ) P = w and ( type ( C ) == ( "table" ) and C ) or false end
) coroutine [ "resume" ] ( C ) g [ e ] = P or false 
return P or nil end

local function L ( e ) 
local w = b ( e [ "sourceModule" ] ) 
local P = w and ( type ( w [ "impacts" ] ) == ( "table" ) and w [ "impacts" ] [ e [ "sourceImpactN" ] or 1038348 - 1038347 ] ) 
local C = P and ( P [ "impactInfo" ] and P [ "impactInfo" ] [ "impactResults" ] ) 
if type ( e [ "impactResults" ] ) == ( "table" ) and e [ "impactResults" ] [ "Parry" ] then

return true end

if type ( C ) ~= ( "table" ) then

return true end

return C [ "Parry" ] ~= nil end

local N = ( 120853 - ( - 387095 ) ) + - 507948 
local Y = - 115196 - ( ( - 531236 + ( 27316 - ( - 276862 ) ) ) - ( - 111862 ) ) 
local K = { } 
local function u ( e ) 
local w = e [ "ActionManager" ] 
if not w then

return false end

local P = w [ "CurrentAction" ] and w [ "CurrentAction" ] [ "ActionType" ] 
if P == ( "BasicA" ) .. "ttack" or P == ( "Ultimate" ) .. "Ability" or P == ( "CriticalStrik" ) .. "e" then

return true end

if w [ "_queuedActionType" ] == ( "BasicAtt" ) .. "ack" then

return true end

local C = e [ "_desiredQueuedAction" ] 
return C == ( "LightAt" ) .. "tack" or C == ( "Heav" ) .. "yAttack" or C == ( "Ultima" ) .. "te" end

local function r ( e ) 
local w = e [ "ActionManager" ] 
local P = w and ( w [ "CurrentAction" ] and w [ "CurrentAction" ] [ "ActionType" ] ) 
if P == ( "Dodge" ) then

return true end

return e [ "_desiredDodge" ] ~= nil end

local function m ( e ) 
local w = e [ "ActionManager" ] and e [ "ActionManager" ] [ "CurrentAction" ] 
if w and w [ "IsPostureBreak" ] then

return true end

local P = e [ "OriginalModel" ] and e [ "OriginalModel" ] : GetAttribute ( "Posture" ) 
return P ~= nil and P <= - 265553 - ( - 265553 ) end

local function z ( e ) 
local w = e [ "_blockInputQueue" ] 
if type ( w ) ~= ( "table" ) then

return false end

for e = 290688035 % 1597187 , # w , 701388913 % ( 6951798 - 689397 ) do

local P = w [ e ] 
if type ( P ) == ( "table" ) and P [ "helio" ] then

return true end
end

return false end

local function a ( e ) 
local w = e [ "_blockInputQueue" ] 
if type ( w ) ~= ( "tabl" ) .. "e" then

return false end

for e = 226718 + ( 280142 - 506859 ) , # w , ( ( 429585 + - 97202 ) + - 1247527 ) - ( - 915145 ) do

local P = w [ e ] 
if type ( P ) == ( "table" ) and not P [ "helio" ] then

return true end
end

return false end

local function R ( e , w ) 
if w and w [ "BlockAction" ] then

return true end

return a ( e ) end

local function s ( e ) 
local w = e and e [ "CharacterHandler" ] 
if not w or not w [ "OriginalModel" ] or w [ "OriginalModel" ] : GetAttribute ( "UserId" ) ~= l [ "UserId" ] then

return end

if not a ( w ) then

return end

local P = w [ "_blockInputQueue" ] 
for e = # P , - 265596 - ( - 265597 ) , - 626018 - ( - 626017 ) do

local w = P [ e ] 
if type ( w ) == ( "tabl" ) .. "e" and w [ "helio" ] then
table [ "remove" ] ( P , e ) end
end

local C = e [ "BlockAction" ] 
if C and C [ "_wantsToRelease" ] then

for e = - 311530 + ( ( 13657 - ( - 419539 ) ) + ( 146463 + - 268128 ) ) , # P , 290599 + - 290598 do

if P [ e ] [ "state" ] == true then
C [ "_wantsToRelease" ] = false break end
end
end
end

local function c ( e ) 
local w = e and e [ "ActionManager" ] 
if not w then

return end

local P = getmetatable ( w ) 
if type ( P ) ~= ( "table" ) or type ( P [ "_checkForBlockActionChanges" ] ) ~= ( "functio" ) .. "n" then

return end
P [ "__helioDgBlockImpl" ] = s 
if P [ "__helioDgBlockHook" ] then

return end

local C = P [ "_checkForBlockActionChanges" ] P [ "_checkForBlockActionChanges" ] = function ( e , ... ) 
local w = P [ "__helioDgBlockImpl" ] 
if w then
pcall ( w , e ) end

return C ( e , ... ) end
P [ "__helioDgBlockHook" ] = true end

local function X ( e , w ) 
if e [ "IsParrying" ] or ( w and w [ "BlockAction" ] ) then

return end
e [ "IsParrying" ] = true e [ "IsBlocking" ] = true task [ "delay" ] ( .15 , function ( ) 
if not x [ "alive" ] then

return end

local P = w and w [ "BlockAction" ] 
if P and P [ "_blockActionStartTime" ] then

return end
e [ "IsParrying" ] = false 
if not P or P [ "_isReleasing" ] then
e [ "IsBlocking" ] = false end
end
) end

local function W ( e ) 
local w = e [ "sourceModule" ] 
if typeof ( w ) == ( "Instan" ) .. "ce" and string [ "find" ] ( w [ "Name" ] , "Ultimate" , - 87409 + 87410 , true ) then

return true end

local P = b ( w ) 
local C = P and P [ "impacts" ] 
if type ( C ) ~= ( "tabl" ) .. "e" then

return false end

local t = C [ e [ "sourceImpactN" ] or 1360076884 % 5418633 ] or C [ 1024380 - 1024379 ] 
local M = t and ( t [ "impactInfo" ] and ( t [ "impactInfo" ] [ "impactResults" ] and t [ "impactInfo" ] [ "impactResults" ] [ "GetHit" ] ) ) 
return type ( M ) == ( "table" ) and M [ "triggerUltimate" ] == true end
A ( n [ "registerImpact" ] [ "OnClientEvent" ] , function ( e , w ) 
if not x [ "cfg" ] [ "autoParry" ] then

return end

if type ( w ) ~= ( "table" ) or not w [ "sourceModule" ] then

return end

local P = Z ( ) 
if not P or P [ "OriginalModel" ] : GetAttribute ( "IsDead" ) then

return end

local C = P [ "ActionManager" ] c ( P ) 
if C and R ( P , C ) then

local e = C [ "BlockAction" ] 
local t = e and ( e [ "_blockActionStartTime" ] and ( os [ "clock" ] ( ) - e [ "_blockActionStartTime" ] ) < ( ( e [ "_parryDuration" ] or .23 ) ) ) 
local M = false 
if not e and C [ "CanStartBlock" ] then

local e , w = pcall ( C [ "CanStartBlock" ] , C ) M = e and ( w and true ) or false end

if not e and ( M and L ( w ) ) then
X ( P , C ) end

if P [ "IsParrying" ] or t then
do

local e = x [ "stats" ] e [ "parries" ] = e [ "parries" ] + 1938471936 % ( 3825459998 % 19174467 ) end
N = os [ "clock" ] ( ) + .5 end

return end

if x [ "cfg" ] [ "parrySkipCommit" ] and ( ( u ( P ) or r ( P ) or ( m ( P ) and W ( w ) ) ) ) then

return end

if math [ "random" ] ( 120736 + - 120735 , ( 451404 + - 196744 ) - 254560 ) > x [ "cfg" ] [ "parryChance" ] then

return end

local t = x [ "cfg" ] [ "parryMode" ] == ( "Dodge" ) 
if x [ "cfg" ] [ "smartDefense" ] and not L ( w ) then
t = true do

local e = x [ "stats" ] e [ "unparryable" ] = e [ "unparryable" ] + ( 1403903509 % ( 9474840 - ( - 771142 ) ) + - 203974 ) end
end

if t then

if not P [ "IsDodging" ] then
P [ "IsDodging" ] = true P [ "_desiredDodge" ] = .26666666666666666 task [ "delay" ] ( .3 , function ( ) 
if not ( ( C [ "CurrentAction" ] and C [ "CurrentAction" ] [ "ActionType" ] == ( "Dodge" ) ) ) then
P [ "IsDodging" ] = nil end
end
) do

local e = x [ "stats" ] e [ "dodges" ] = e [ "dodges" ] + ( - 288357 - ( - 288358 ) ) end
end

return end

if not C [ "BlockAction" ] and ( C : CanStartBlock ( ) and ( # P [ "_blockInputQueue" ] < 1515292066 % 10596448 and ( not a ( P ) and not z ( P ) ) ) ) then
table [ "insert" ] ( P [ "_blockInputQueue" ] , { [ "state" ] = .13333333333333333 , [ "helio" ] = true } ) end

if not P [ "IsParrying" ] then
P [ "IsParrying" ] = true P [ "IsBlocking" ] = true task [ "delay" ] ( .15 , function ( ) 
local e = C [ "BlockAction" ] 
if not ( ( e and ( e [ "_blockActionStartTime" ] and os [ "clock" ] ( ) - e [ "_blockActionStartTime" ] < .13 ) ) ) then
P [ "IsParrying" ] = false 
if not e or e [ "_isReleasing" ] then
P [ "IsBlocking" ] = false end
end
end
) end
do

local e = x [ "stats" ] e [ "parries" ] = e [ "parries" ] + ( - 415502 - ( - 415503 ) ) end
N = os [ "clock" ] ( ) + .5 end
) A ( n [ "registerImpact" ] [ "OnClientEvent" ] , function ( ) Y = os [ "clock" ] ( ) end
) 
local function H ( e ) 
local w = Z ( ) 
local P = w and w [ "Root" ] 
if not P then

return end

local C , t 
for w , M in ipairs ( y ( ) ) do

if E ( M ) and ( not M : GetAttribute ( "IsDead" ) and ( ( M : GetAttribute ( "Health" ) or 14811 - 14811 ) ) > 471222416 % 2404196 ) then

local w = S ( M ) 
if w then

local q = ( ( w [ "Position" ] - P [ "Position" ] ) ) [ "Magnitude" ] 
if q <= e and ( ( not t or q < t ) ) then
C , t = M , q end
end
end
end

return C , t end
x [ "nearestEnemy" ] = H 
local B 
local d , eV = 763752 + - 763752 , 716881 - 716881 
local wV , PV = { } , { } A ( G [ "Update" ] [ "SwitchToActionModule" ] [ "OnClientEvent" ] , function ( e , w ) 
if typeof ( e ) == ( "Instanc" ) .. "e" then
wV [ e ] = { [ "name" ] = typeof ( w ) == ( "Instan" ) .. "ce" and w [ "Name" ] or tostring ( w ) , [ "at" ] = os [ "clock" ] ( ) } end
end
) 
local function CV ( e ) 
if PV [ e ] ~= nil then

return end
PV [ e ] = e : GetAttribute ( "IsBlocking" ) and os [ "clock" ] ( ) or false A ( e : GetAttributeChangedSignal ( "IsBlocking" ) , function ( ) PV [ e ] = e : GetAttribute ( "IsBlocking" ) and os [ "clock" ] ( ) or false end
) end

local function tV ( e , w ) 
local P = wV [ e ] 
return P and ( os [ "clock" ] ( ) - P [ "at" ] < w and P [ "name" ] ) or nil end
B = function ( e , w ) CV ( e ) 
if ( ( w : GetAttribute ( "Posture" ) or 770848065 % 16401020 ) ) <= x [ "cfg" ] [ "smartMinPosture" ] then

return nil end

local P = PV [ e ] 
if P then

if os [ "clock" ] ( ) - P < .3 then

return nil end

return "Heavy" end

if os [ "clock" ] ( ) < N then

return "Heavy" end

if x [ "cfg" ] [ "smartDefense" ] then

local e = - 832724 + 663045374 % ( 3648378772 % 15059361 ) 
for w = # K , 862500 - 862499 , - 237823 + 237822 do

if os [ "clock" ] ( ) - K [ w ] < 917764 - 917752 then
e = e + ( 868558 - 868557 ) else
table [ "remove" ] ( K , w ) end
end
x [ "counterOnly" ] = e >= 2490794924 % ( ( ( ( - 1653039 - ( - 707780 ) ) + 1327022 ) - 620010 ) + 3582123975 % 15801341 ) 
if x [ "counterOnly" ] then

return nil end
end

local C = tV ( e , .9 ) 
if C then

if C : find ( "Stagger" ) or C : find ( "Parry" ) or C : find ( "PostureBreak" ) or C : find ( "GetHit" ) or C : find ( "Block" ) then

return "Heavy" end

if C : find ( "Attack" ) and os [ "clock" ] ( ) - wV [ e ] [ "at" ] < .45 then

return x [ "cfg" ] [ "autoParry" ] and nil or ( "Light" ) end
end

if ( ( e : GetAttribute ( "Posture" ) or 497325245 % ( 5351099421 % 21465393 ) ) ) <= - 734182 + 734217 then

return "Heavy" end

return "Light" end

local MV , qV = ( - 1600752 - ( - 607518 ) ) - ( - 993234 ) , nil A ( J [ "PreAnimation" ] , function ( ) 
local e = Z ( ) 
if not e then

return end
c ( e ) 
local w , P = x [ "cfg" ] , e [ "ActionManager" ] 
if P then

if w [ "infDodge" ] then
P [ "_dodgeStamina" ] = 537521349 % 10336949 end

if w [ "infJump" ] then
P [ "_jumpStamina" ] = 1711375381 % 8643310 end

if w [ "noBlockCooldown" ] then
P [ "_blockCooldown" ] = 519304 - 519304 P [ "_blockStrength" ] = 586858 + - 586857 end
end

local C = e [ "OriginalModel" ] : GetAttribute ( "Posture" ) or - 90468 + 90593 
if qV and ( C < qV - ( 992547 - 992532 ) and os [ "clock" ] ( ) - Y > .4 ) then
table [ "insert" ] ( K , os [ "clock" ] ( ) ) do

local e = x [ "stats" ] e [ "gotParried" ] = e [ "gotParried" ] + ( 113547 - 113546 ) end
end
qV = C 
local t = e [ "OriginalModel" ] : GetAttribute ( "UltimateEnergy" ) or ( - 323954 - ( - 409470 ) ) - ( - 713018 - ( - 798534 ) ) 
if MV >= ( - 639051 + 7180625 ) % 6541474 and t < 73835 + - 73735 then
do

local e = x [ "stats" ] e [ "ultimates" ] = e [ "ultimates" ] + ( 1002746 - 1002745 ) end
end
MV = t end
) T ( function ( ) 
while x [ "alive" ] do
pcall ( function ( ) 
local e = x [ "cfg" ] 
local w = Z ( ) 
if not w then

return end

local P = w [ "OriginalModel" ] 
if P : GetAttribute ( "IsDead" ) then

return end

local C = F ( ) 
if e [ "autoEquip" ] and ( C and ( not w [ "EquippedWeapon" ] and os [ "clock" ] ( ) - d > - 332580 - ( - 332582 ) ) ) then
d = os [ "clock" ] ( ) n [ "equip" ] : FireServer ( true ) end

if e [ "autoCrit" ] and ( Q and ( Q [ "CriticalStrikeTarget" ] and ( Q [ "CriticalStrikeTarget" ] [ "Parent" ] and os [ "clock" ] ( ) - eV > .75 ) ) ) then
eV = os [ "clock" ] ( ) n [ "crit" ] : FireServer ( Q [ "CriticalStrikeTarget" ] [ "Parent" ] ) do

local e = x [ "stats" ] e [ "crits" ] = e [ "crits" ] + 191980933 % ( 2324551 - ( - 136743 ) ) end

return end

if not C or not w [ "EquippedWeapon" ] then

return end

if e [ "autoUltimate" ] and ( ( ( P : GetAttribute ( "UltimateEnergy" ) or 11072530 % 187670 ) ) >= 1737574075 % 7722551 and H ( e [ "attackRange" ] + 2883222834 % 15174857 ) ) then
w [ "_desiredQueuedAction" ] = "Ultimate" w [ "_desiredQueuedActionDuration" ] = .3 
return end

if e [ "autoAttack" ] and not w [ "IsBlocking" ] then

local C = H ( e [ "attackRange" ] ) 
local t = ( ( x [ "farm" ] and x [ "farm" ] [ "farming" ] ) ) and ( "Smart" ) or e [ "attackType" ] 
local M 
if C then

if t == ( "Smart" ) then
M = B ( C , P ) else
M = t end
end

if M then
w [ "_desiredQueuedAction" ] = M == ( "Heav" ) .. "y" and ( "HeavyAttac" ) .. "k" or ( "LightAt" ) .. "tack" w [ "_desiredQueuedActionDuration" ] = .2 x [ "lastDecision" ] = M end
end
end
) task [ "wait" ] ( .05 ) end
end
) 
local JV = false 
local vV = RaycastParams [ "new" ] ( ) vV [ "FilterType" ] = Enum [ "RaycastFilterType" ] [ "Exclude" ] 
local oV = { [ "at" ] = os [ "clock" ] ( ) ;
[ "dist" ] = math [ "huge" ] } 
local lV , jV = 479991 - 479991 , 148422 + - 148422 
local function hV ( e ) 
return Vector3 [ "new" ] ( e [ "X" ] , 867770 - 867770 , e [ "Z" ] ) end

local function xV ( e , w , P ) 
local C = { e [ "Parent" ] } 
for e , w in ipairs ( y ( ) ) do
table [ "insert" ] ( C , w ) end

local t = Z ( ) 
if t and t [ "Model" ] then
table [ "insert" ] ( C , t [ "Model" ] ) end
vV [ "FilterDescendantsInstances" ] = C 
for C , t in ipairs ( { 2306912700 % 10344900 , - 110767 + 110802 ;
231309 + - 231344 , - 224583 - ( - 224653 ) , 878872 + - 878942 ;
1004129 + - 1004019 ;
109096 - 109206 } ) do

local M = ( CFrame [ "Angles" ] ( - 945869 + 945869 , math [ "rad" ] ( t ) , ( 22431 - ( - 1016945 ) ) - 1039376 ) * w ) 
if not o : Raycast ( e [ "Position" ] , M * P , vV ) then

return M end
end
end

local AV 
local function TV ( e ) 
if not Q or Q [ "Target" ] == e then

return end
pcall ( Q [ "SetTarget" ] , Q , e ) AV = e end

local function VV ( ) 
if JV and ( k and k [ "CurrentInput" ] ) then
k [ "CurrentInput" ] [ "MoveDirection" ] = Vector3 [ "zero" ] end

if AV and ( Q and Q [ "Target" ] == AV ) then
pcall ( Q [ "SetTarget" ] , Q , nil ) end
AV = nil JV = false end
A ( J [ "RenderStepped" ] , function ( ) 
local e = x [ "cfg" ] 
if not ( ( e [ "autoChase" ] and ( k and k [ "CurrentInput" ] ) ) ) then

return VV ( ) end

local w = Z ( ) 
local P = w and ( w [ "Root" ] and ( F ( ) and H ( e [ "chaseRange" ] ) ) ) 
local C = P and S ( P ) 
if not C then

return VV ( ) end
JV = true 
if e [ "chaseLock" ] then
TV ( C ) end

local t = w [ "Root" ] [ "Position" ] 
local M = ( hV ( C [ "Position" ] - t ) ) [ "Magnitude" ] 
local q = hV ( C [ "AssemblyLinearVelocity" ] ) 
local J = C [ "Position" ] + q * math [ "clamp" ] ( M / ( ( - 481692 + 566509 ) - 84777 ) , .1 , .4 ) 
if e [ "chaseFlank" ] and M < e [ "attackRange" ] * 2.5 then
J = J + ( ( - hV ( C [ "CFrame" ] [ "LookVector" ] ) ) ) [ "Unit" ] * ( ( e [ "attackRange" ] * .5 ) ) end

local v = hV ( J - t ) 
local o = hV ( C [ "Position" ] - t ) 
if o [ "Magnitude" ] > .1 then
w [ "_lastPositiveDesiredDirection" ] = o [ "Unit" ] end

local l = math [ "max" ] ( 176236623 % 5874554 , e [ "attackRange" ] * .7 ) 
if e [ "smartDefense" ] and ( not e [ "autoParry" ] and ( ( P : GetAttribute ( "UltimateEnergy" ) or ( - 701519 + 564671949 ) % 16561977 - 863212 ) ) >= - 707445 + ( - 423474 + ( 1578734735 - 57691 ) ) % 8436075 ) then
l = e [ "attackRange" ] + ( - 273116 - ( - 273126 ) ) end

local j = Vector3 [ "zero" ] 
if M > l or ( e [ "chaseFlank" ] and v [ "Magnitude" ] > 2192414694 % 12972868 ) then
j = v [ "Magnitude" ] > .1 and v [ "Unit" ] or Vector3 [ "zero" ] 
elseif M < l * .45 then
j = - o [ "Unit" ] end

if j [ "Magnitude" ] > 3509096672 % 16397648 then

local e = xV ( w [ "Root" ] , j , math [ "min" ] ( - 282628 + 282634 , M ) ) 
if e then
j = e 
elseif os [ "clock" ] ( ) - jV > 1.2 then
jV = os [ "clock" ] ( ) w [ "_desiredQueuedAction" ] = "Jump" w [ "_desiredQueuedActionDuration" ] = .3 end
end

if M < oV [ "dist" ] - 3085441861 % 12099772 then
oV [ "dist" ] , oV [ "at" ] = M , os [ "clock" ] ( ) 
elseif M > l and ( os [ "clock" ] ( ) - oV [ "at" ] > 1.2 and os [ "clock" ] ( ) - jV > 1.2 ) then
jV = os [ "clock" ] ( ) oV [ "at" ] , oV [ "dist" ] = os [ "clock" ] ( ) , M w [ "_desiredQueuedAction" ] = "Jump" w [ "_desiredQueuedActionDuration" ] = .3 end

if M > oV [ "dist" ] + 336392763 % 3058116 then
oV [ "dist" ] = M end

local h = w [ "ActionManager" ] 
if e [ "chaseDash" ] and ( M > - 989724 - ( - 989740 ) and ( j [ "Magnitude" ] > ( ( - 1709845 - ( - 812935 ) ) - ( - 908822 ) ) - 11912 and ( os [ "clock" ] ( ) - lV > ( ( 18009039324 - ( - 788727 ) ) % 146488888 ) % 10557427 + - 937163 and ( h and ( ( ( h [ "_dodgeStamina" ] or 3386797980 % 15900460 ) ) >= ( ( e [ "infDodge" ] and 2283512201 % 9971669 or - 55960 + ( 488550 + - 432589 ) ) ) and not h [ "CurrentAction" ] ) ) ) ) ) then
lV = os [ "clock" ] ( ) w [ "_desiredDodge" ] = .26666666666666666 end
k [ "CurrentInput" ] [ "MoveDirection" ] = j end
) 
local IV = game [ "PlaceId" ] == j 
local GV = - math [ "huge" ] T ( function ( ) task [ "wait" ] ( - 900105 + 900109 ) 
while x [ "alive" ] do
pcall ( function ( ) 
if not x [ "cfg" ] [ "autoQueue" ] then

return end

if not IV then
V ( "In match" ) 
return end

if p ( ) then
V ( "In lobby match" ) 
return end

if l : GetAttribute ( "IsClientLoaded" ) == false then

return end

if os [ "clock" ] ( ) - GV > 1662817509 % 7698229 then
GV = os [ "clock" ] ( ) 
local e = x [ "cfg" ] [ "queueMode" ] 
local w = ( ( { [ "ranked1v1" ] = "Gate_RankedMode" , [ "casual2v2" ] = "Gate_Casual2v2Mode" } ) ) [ e ] 
if w and l : GetAttribute ( w ) == false then
e = "casual1v1" end
n [ "enterQueue" ] : FireServer ( e ) do

local e = x [ "stats" ] e [ "queues" ] = e [ "queues" ] + ( ( 100142647900 % 1410525828 ) % ( ( 654086 + 461984060410 % 3725700789 ) % 17746546 ) - 374444 ) end
V ( "Queued " .. ( e .. ( ( e ~= x [ "cfg" ] [ "queueMode" ] and ( " (" ) .. ( x [ "cfg" ] [ "queueMode" ] .. " locked)" ) or ( "" ) ) ) ) ) end
end
) task [ "wait" ] ( ( 119227724069 % ( - 814504 + 22709970528 % 493920644 ) ) % 16443836 ) end
end
) 
local nV = { } 
local function iV ( e ) 
if not e or not e [ "MatchId" ] or e [ "Phase" ] == ( "Rounds" ) then

return end

local w = tostring ( e [ "MatchId" ] ) .. ( ":" .. tostring ( e [ "Phase" ] ) ) 
if nV [ w ] then

return end
nV [ w ] = true task [ "delay" ] ( .6 + math [ "random" ] ( ) * .6 , function ( ) 
if x [ "cfg" ] [ "autoWeapon" ] then
pcall ( n [ "selection" ] [ "FireServer" ] , n [ "selection" ] , e [ "MatchId" ] , "Weapon" , x [ "cfg" ] [ "weapon" ] ) end

if x [ "cfg" ] [ "autoMap" ] then

local w = { } 
for e , P in pairs ( type ( e [ "SelectionState" ] ) == ( "table" ) and e [ "SelectionState" ] [ "availableMaps" ] or { } ) do

if P then
table [ "insert" ] ( w , e ) end
end

local P = table [ "find" ] ( w , x [ "cfg" ] [ "map" ] ) and x [ "cfg" ] [ "map" ] or ( # w > ( ( ( - 1438301 - ( - 701878 ) ) + 721883621 % ( - 617958 + 8909198 ) ) - 847484 ) + 1038166 and w [ math [ "random" ] ( # w ) ] ) or ( "Random" ) pcall ( n [ "selection" ] [ "FireServer" ] , n [ "selection" ] , e [ "MatchId" ] , "Map" , P ) end
end
) end
A ( n [ "setPhase" ] [ "OnClientEvent" ] , function ( ) task [ "defer" ] ( function ( ) iV ( p ( ) ) end
) end
) T ( function ( ) 
while x [ "alive" ] do
pcall ( iV , p ( ) ) task [ "wait" ] ( 402068 + - 402067 ) end
end
) 
local UV = { } 
local function OV ( ) 
local e = p ( ) 
if e and e [ "MatchId" ] then
pcall ( n [ "returnLobby" ] [ "FireServer" ] , n [ "returnLobby" ] , e [ "MatchId" ] ) end
end
x [ "returnToLobby" ] = OV 
local QV A ( n [ "matchFinished" ] [ "OnClientEvent" ] , function ( e , w , P ) 
local C = p ( ) 
if not C or ( e and C [ "MatchId" ] ~= e ) or UV [ C [ "MatchId" ] ] then

return end
UV [ C [ "MatchId" ] ] = true do

local e = x [ "stats" ] e [ "matches" ] = e [ "matches" ] + ( - 359267 - ( - 359268 ) ) end

local t 
for e , w in pairs ( type ( C [ "Teams" ] ) == ( "table" ) and C [ "Teams" ] or { } ) do

if type ( w ) == ( "tabl" ) .. "e" and ( type ( w [ "memberIds" ] ) == ( "tabl" ) .. "e" and table [ "find" ] ( w [ "memberIds" ] , "u_" .. l [ "UserId" ] ) ) then
t = e end
end

local M = t ~= nil and P == t 
if QV then
pcall ( QV , M , w , C ) end

if x [ "cfg" ] [ "autoReturn" ] then
V ( "Match over, returning" ) task [ "delay" ] ( 633323 - ( - 143268 - ( - 776588 ) ) , OV ) end
end
) A ( n [ "postCountdown" ] [ "OnClientEvent" ] , function ( ) 
if x [ "cfg" ] [ "autoReturn" ] then
task [ "delay" ] ( - 742200 - ( - 742201 ) , OV ) end
end
) T ( function ( ) task [ "wait" ] ( 111436 + - 111431 ) 
while x [ "alive" ] do

if x [ "cfg" ] [ "autoBattlePass" ] then
pcall ( n [ "bpClaim" ] [ "FireServer" ] , n [ "bpClaim" ] ) end
task [ "wait" ] ( 1360901692 % 9133568 ) end
end
) 
local kV = game : GetService ( "HttpService" ) 
local ZV = game : GetService ( "TeleportService" ) 
local pV = "helio_dg_farm.json" 
local FV = { [ "wins" ] = ( 901257 - 531416 ) + - 369841 , [ "losses" ] = 2105106222 % 10851063 , [ "startedAt" ] = os [ "time" ] ( ) , [ "coinsStart" ] = nil ;
[ "eloStart" ] = nil , [ "farming" ] = false } pcall ( function ( ) 
if isfile and isfile ( pV ) then

local e = kV : JSONDecode ( readfile ( pV ) ) 
if type ( e ) == ( "table" ) then

for e , w in pairs ( e ) do
FV [ e ] = w end
end
end
end
) FV [ "coinsStart" ] = FV [ "coinsStart" ] or l : GetAttribute ( "Coins" ) FV [ "eloStart" ] = FV [ "eloStart" ] or l : GetAttribute ( "EloRating" ) 
local function DV ( ) pcall ( function ( ) 
if writefile then
writefile ( pV , kV : JSONEncode ( FV ) ) end
end
) end
x [ "farm" ] = FV DV ( ) 
local function fV ( e ) 
local w = x [ "cfg" ] [ "webhook" ] 
local P = ( syn and syn [ "request" ] ) or http_request or request 
if type ( w ) ~= ( "stri" ) .. "ng" or not w : match ( "^https://" ) or not P then

return end
pcall ( P , { [ "Url" ] = w ;
[ "Method" ] = "POST" ;
[ "Headers" ] = { [ "Content-Type" ] = "application/json" } ;
[ "Body" ] = kV : JSONEncode ( { [ "username" ] = "Helio Hub" , [ "content" ] = e } ) } ) end
QV = function ( e ) 
if e then
FV [ "wins" ] = FV [ "wins" ] + ( ( ( - 250396 - 416574 ) - 148139 ) - ( - 815110 ) ) else
FV [ "losses" ] = FV [ "losses" ] + ( 216175 + - 216174 ) end
DV ( ) 
if x [ "cfg" ] [ "webhookOn" ] then
task [ "delay" ] ( ( 704170 + - 380396 ) + ( - 354531 - ( - 30761 ) ) , function ( ) fV ( ( "Dueling Grounds \194\183 %s \194\183 %dW/%dL \194\183 coins %s \194\183 elo %s" ) : format ( e and ( "WIN" ) or ( "LOSS" ) , FV [ "wins" ] , FV [ "losses" ] , tostring ( l : GetAttribute ( "Coins" ) ) , tostring ( l : GetAttribute ( "EloRating" ) ) ) ) end
) end
end

local yV = { [ "since" ] = os [ "clock" ] ( ) , [ "queuedAt" ] = nil } T ( function ( ) 
while x [ "alive" ] do
pcall ( function ( ) 
if not x [ "cfg" ] [ "watchdog" ] then
yV [ "since" ] = os [ "clock" ] ( ) 
return end

if p ( ) then
yV [ "since" ] = os [ "clock" ] ( ) 
return end

local e = os [ "clock" ] ( ) - yV [ "since" ] 
if not IV and e > 847666220 % 15412112 then
V ( "Watchdog: no match, back to lobby" ) yV [ "since" ] = os [ "clock" ] ( ) ZV : Teleport ( j , l ) 
elseif IV and ( x [ "cfg" ] [ "autoQueue" ] and e > 2514196928 % 14124701 ) then
V ( "Watchdog: queue stuck, re-queuing" ) yV [ "since" ] = os [ "clock" ] ( ) pcall ( n [ "leaveQueue" ] [ "FireServer" ] , n [ "leaveQueue" ] ) task [ "wait" ] ( 153184376 % 2431498 ) GV = - math [ "huge" ] end
end
) task [ "wait" ] ( - 131323 + 131328 ) end
end
) 
local function EV ( ) 
if not x [ "cfg" ] [ "autoRejoin" ] then

return end
task [ "delay" ] ( ( 313422 + 1346011017 ) % 5879146 , function ( ) 
if x [ "alive" ] and x [ "cfg" ] [ "autoRejoin" ] then
pcall ( ZV [ "Teleport" ] , ZV , j , l ) end
end
) end
task [ "spawn" ] ( pcall , function ( ) 
local e = ( ( game : GetService ( "CoreGui" ) ) : WaitForChild ( "RobloxPromptGui" , 442217862 % 3566273 ) ) : WaitForChild ( "promptOverlay" , ( 231731930 - ( - 413486 ) ) % 4298989 ) A ( e [ "ChildAdded" ] , function ( e ) 
if e [ "Name" ] == ( "Erro" ) .. "rPrompt" then
EV ( ) end
end
) end
) pcall ( function ( ) 
local e = game : GetService ( "VirtualUser" ) A ( l [ "Idled" ] , function ( ) 
if x [ "cfg" ] [ "antiAfk" ] then
e : CaptureController ( ) e : ClickButton2 ( Vector2 [ "new" ] ( ) ) end
end
) end
) 
local function SV ( e ) pcall ( J [ "Set3dRenderingEnabled" ] , J , not e ) 
if setfpscap then
pcall ( setfpscap , e and x [ "cfg" ] [ "fpsCap" ] or - 988289 - ( - 988289 ) ) end
end

local gV = Instance [ "new" ] ( "Folder" ) gV [ "Name" ] = "HelioDGEsp" pcall ( function ( ) gV [ "Parent" ] = ( gethui and gethui ( ) ) or game : GetService ( "CoreGui" ) end
) 
local bV = { } 
local function LV ( e ) 
local w = bV [ e ] 
if w then
pcall ( w [ "hl" ] [ "Destroy" ] , w [ "hl" ] ) pcall ( w [ "bb" ] [ "Destroy" ] , w [ "bb" ] ) bV [ e ] = nil end
end

local function NV ( e ) 
local w = Instance [ "new" ] ( "Highlight" ) w [ "FillTransparency" ] = .75 w [ "OutlineTransparency" ] = 750127 + ( ( 1041041 + - 1589005 ) - 202163 ) w [ "DepthMode" ] = Enum [ "HighlightDepthMode" ] [ "AlwaysOnTop" ] w [ "Adornee" ] = e w [ "Parent" ] = gV 
local P = Instance [ "new" ] ( "BillboardGui" ) P [ "Size" ] = UDim2 [ "fromOffset" ] ( 42421270 % 744230 , 940380 - 940344 ) P [ "StudsOffset" ] = Vector3 [ "new" ] ( ( - 70366 + ( - 1628253 - ( - 650904 ) ) ) - ( - 1047715 ) , 3.6 , - 1036448 + 1036448 ) P [ "AlwaysOnTop" ] = true P [ "Adornee" ] = S ( e ) P [ "Parent" ] = gV 
local C = Instance [ "new" ] ( "TextLabel" ) C [ "Size" ] = UDim2 [ "fromScale" ] ( 1133849536 % ( ( 12000737 - ( - 234260 ) ) - ( - 224888 ) ) , - 310547 + 1356781285 % 8639941 ) C [ "BackgroundTransparency" ] = 1319078707 % 7091821 C [ "Font" ] = Enum [ "Font" ] [ "BuilderSansBold" ] C [ "TextSize" ] = 12027 - 12014 C [ "TextStrokeTransparency" ] = .4 C [ "TextColor3" ] = Color3 [ "new" ] ( 395344 + - 395343 , 985512608 % 7522997 , 322078655 % 5194817 ) C [ "Parent" ] = P bV [ e ] = { [ "hl" ] = w , [ "bb" ] = P , [ "tl" ] = C } 
return bV [ e ] end
T ( function ( ) 
while x [ "alive" ] do
pcall ( function ( ) 
local e = { } 
if x [ "cfg" ] [ "esp" ] then

for P , C in ipairs ( y ( ) ) do

if C : GetAttribute ( "UserId" ) ~= l [ "UserId" ] then

local P = E ( C ) 
if P or x [ "cfg" ] [ "espAllies" ] then
e [ C ] = true 
local t = bV [ C ] or NV ( C ) 
if not t [ "bb" ] [ "Adornee" ] then
t [ "bb" ] [ "Adornee" ] = S ( C ) end

local M = P and Color3 [ "fromRGB" ] ( 46515360 % 372121 , 194079 - 194004 , - 905267 + 905342 ) or Color3 [ "fromRGB" ] ( 312797 + ( - 902978 - ( - 590261 ) ) , - 233621 - ( - 233821 ) , - 922067 - ( - 922187 ) ) t [ "hl" ] [ "FillColor" ] , t [ "hl" ] [ "OutlineColor" ] = M , M 
local q = w : GetPlayerByUserId ( C : GetAttribute ( "UserId" ) ) 
local J = C : GetAttribute ( "IsBlocking" ) and ( " [BLOC" ) .. "K]" or ( "" ) t [ "tl" ] [ "Text" ] = ( "%s%s\010HP %d/%d \194\183 Posture %d/%d" ) : format ( q and q [ "DisplayName" ] or ( "?" ) , J , C : GetAttribute ( "Health" ) or 605290015 % 7374093 + ( ( 516378 - 825041 ) + - 305726 ) , C : GetAttribute ( "MaxHealth" ) or 1663380360 % 15401670 , C : GetAttribute ( "Posture" ) or 1688095080 % 6698790 , C : GetAttribute ( "MaxPosture" ) or - 42364 - ( - 42364 ) ) end
end
end
end

for w in pairs ( bV ) do

if not e [ w ] or not w [ "Parent" ] then
LV ( w ) end
end
end
) task [ "wait" ] ( .25 ) end
end
) 
local YV 
local function KV ( e ) 
if e and not YV then
YV = { [ "Brightness" ] = v [ "Brightness" ] , [ "ClockTime" ] = v [ "ClockTime" ] , [ "FogEnd" ] = v [ "FogEnd" ] , [ "GlobalShadows" ] = v [ "GlobalShadows" ] , [ "Ambient" ] = v [ "Ambient" ] } 
elseif not e and YV then

for e , w in pairs ( YV ) do
pcall ( function ( ) v [ e ] = w end
) end
YV = nil end
end
A ( J [ "RenderStepped" ] , function ( ) 
if x [ "cfg" ] [ "fullbright" ] and YV then
v [ "Brightness" ] = - 466705 - ( - 466707 ) v [ "ClockTime" ] = ( - 470383 + 562030 ) - 91633 v [ "FogEnd" ] = 1538319 - 538319 v [ "GlobalShadows" ] = false v [ "Ambient" ] = Color3 [ "fromRGB" ] ( 741354 + - 741176 , 982196 - 982018 , 633927 - 633749 ) end
end
) 
local uV = { ( "DgAf" ) .. "kFarm" , "DgWatchdog" ;
( "DgAutoRe" ) .. "join" ;
( "DgAutoParr" ) .. "y" , "DgAutoCrit" , "DgAutoAttack" ;
( "DgInfDod" ) .. "ge" ;
( "DgInf" ) .. "Jump" ;
( "DgNoB" ) .. "lockCd" ;
( "DgAuto" ) .. "Chase" ;
( "DgAutoUltimat" ) .. "e" ;
( "DgAutoEq" ) .. "uip" , "DgAutoQueue" ;
( "DgAutoR" ) .. "eturn" ;
( "DgAutoWeapo" ) .. "n" ;
( "DgAut" ) .. "oMap" , "DgAutoBattlePass" } 
local function rV ( ) 
if x [ "library" ] then

for e , w in ipairs ( uV ) do

local P = x [ "library" ] [ "Toggles" ] [ w ] 
if P and P [ "Value" ] then
pcall ( P [ "SetValue" ] , P , false ) end
end
end
pcall ( n [ "leaveQueue" ] [ "FireServer" ] , n [ "leaveQueue" ] ) V ( "Stopped" ) end
x [ "stopAll" ] = rV x [ "cleanup" ] = function ( ) x [ "alive" ] = false 
for e , w in ipairs ( x [ "conns" ] ) do
pcall ( w [ "Disconnect" ] , w ) end

for e , w in ipairs ( x [ "threads" ] ) do

if w ~= coroutine [ "running" ] ( ) then
pcall ( task [ "cancel" ] , w ) end
end

for e in pairs ( bV ) do
LV ( e ) end
pcall ( gV [ "Destroy" ] , gV ) KV ( false ) 
if x [ "cfg" ] [ "performance" ] then
SV ( false ) end

if k and ( k [ "CurrentInput" ] and JV ) then
k [ "CurrentInput" ] [ "MoveDirection" ] = Vector3 [ "zero" ] end

if x [ "library" ] and not x [ "library" ] [ "Unloaded" ] then
pcall ( x [ "library" ] [ "Unload" ] , x [ "library" ] ) end

if e [ "SH_DG_SESSION" ] == x then
e [ "SH_DG_SESSION" ] = nil end
end
A ( q [ "InputBegan" ] , function ( e , w ) 
if w then

return end

if e [ "KeyCode" ] == Enum [ "KeyCode" ] [ "F6" ] then
rV ( ) end
end
) x [ "api" ] = { [ "handler" ] = Z , [ "activeMatch" ] = p , [ "nearestEnemy" ] = H , [ "returnToLobby" ] = OV ;
[ "characters" ] = y ;
[ "isEnemy" ] = E , [ "controllers" ] = function ( ) 
return i , U , O , Q end
} 
local mV = "https://x.heliohub.workers.dev/libs/ObsidianUltra/" 
local function zV ( e ) 
if type ( HelioLoad ) == ( "func" ) .. "tion" then

local w , P = pcall ( HelioLoad , mV .. e ) 
if w and P then

return P end
end

local w 
for P = - 226769 - ( - 226770 ) , 774688416 % 5913652 , - 228896 + ( - 372722 + ( 553265 - ( - 48354 ) ) ) do

local C , t = pcall ( game [ "HttpGet" ] , game , mV .. e ) 
if C and ( type ( t ) == ( "stri" ) .. "ng" and t ~= ( "" ) ) then

local e , P = loadstring ( t ) 
if e then

local P , C = pcall ( e ) 
if P and C then

return C end
w = C else
w = P end
else
w = t end
task [ "wait" ] ( P ) end
error ( "[Helio] UI download failed (" .. ( e .. ( "): " .. tostring ( w ) ) ) , - 654487 - ( - 654487 ) ) end

local aV = zV ( "Library.lua" ) 
local RV = zV ( "addons/ThemeManager.lua" ) 
local sV = zV ( "addons/SaveManager.lua" ) x [ "library" ] = aV 
local cV = aV [ "Options" ] 
local XV = aV : CreateWindow ( { [ "Title" ] = "Helio Hub" ;
[ "Footer" ] = "Dueling Grounds \194\183 v" .. h ;
[ "Font" ] = Enum [ "Font" ] [ "BuilderSans" ] , [ "Icon" ] = ( - 299327 - ( - 926018 - ( - 343678 ) ) ) + 78539693288770 , [ "NotifySide" ] = "Right" , [ "ShowCustomCursor" ] = false ;
[ "SidebarCompacted" ] = true , [ "Center" ] = true , [ "AutoShow" ] = true ;
[ "Resizable" ] = true , [ "MobileButtonsSide" ] = "Left" ;
[ "DisableSearch" ] = true } ) 
local WV = { [ "Farm" ] = XV : AddTab ( "AFK Farm" , "repeat" ) ;
[ "Combat" ] = XV : AddTab ( "Combat" , "swords" ) , [ "Match" ] = XV : AddTab ( "Match" , "trophy" ) , [ "Player" ] = XV : AddTab ( "Player" , "user" ) ;
[ "Visuals" ] = XV : AddTab ( "Visuals" , "eye" ) ;
[ "Settings" ] = XV : AddTab ( "UI Settings" , "settings" ) } 
local function HV ( e ) e = tonumber ( e ) or ( 40259 + 881674 ) - 921933 
if e >= 1057843 - 57843 then

return ( "%.2fM" ) : format ( e / ( 2041970002 % 9537243 ) ) 
elseif e >= 559297 - 558297 then

return ( "%.1fK" ) : format ( e / ( 361581076 % 5478486 ) ) end

return tostring ( math [ "floor" ] ( e ) ) end
do

local e = { ( "DgSmartDefen" ) .. "se" ;
( "DgAutoPa" ) .. "rry" ;
( "DgAutoCr" ) .. "it" , "DgAutoAttack" ;
( "DgAut" ) .. "oChase" , "DgAutoUltimate" ;
( "DgAut" ) .. "oEquip" , "DgAutoQueue" ;
( "DgAutoRetur" ) .. "n" , "DgAutoBattlePass" , "DgWatchdog" ;
( "DgAutoR" ) .. "ejoin" , "DgAntiAfk" } 
local w = WV [ "Farm" ] : AddLeftGroupbox ( "24/7 Duel Farm" , "repeat" ) w : AddLabel ( "One switch: queue, fight (auto parry + smart attack + chase + crit + ultimate), return, repeat. Keeps running across teleports." , true ) w : AddToggle ( "DgAfkFarm" , { [ "Text" ] = "AFK Farm" , [ "Default" ] = false , [ "Callback" ] = function ( w ) FV [ "farming" ] = w DV ( ) 
if w then
cV [ "DgAttackType" ] : SetValue ( "Smart" ) 
if cV [ "DgParryMode" ] then
cV [ "DgParryMode" ] : SetValue ( "Parry" ) end
end

for e , P in ipairs ( e ) do

local C = aV [ "Toggles" ] [ P ] 
if C and C [ "Value" ] ~= w then
pcall ( C [ "SetValue" ] , C , w ) end
end
V ( w and ( "AFK far" ) .. "m on" or ( "Idle" ) ) end
} ) w : AddToggle ( "DgWatchdog" , { [ "Text" ] = "Watchdog" , [ "Default" ] = false , [ "Tooltip" ] = "Back to the lobby after 60 s in a match server with no match; re-queues after 150 s stuck in queue." ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "watchdog" ] = e end
} ) w : AddToggle ( "DgAutoRejoin" , { [ "Text" ] = "Auto rejoin on disconnect" ;
[ "Default" ] = false , [ "Tooltip" ] = "Teleports back to the lobby 5 s after a kick / disconnect prompt. Needs the hub in your auto-execute folder." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoRejoin" ] = e end
} ) w : AddToggle ( "DgAntiAfk" , { [ "Text" ] = "Anti-AFK" , [ "Default" ] = false ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "antiAfk" ] = e end
} ) 
local P = WV [ "Farm" ] : AddLeftGroupbox ( "Performance" , "gauge" ) P : AddToggle ( "DgPerformance" , { [ "Text" ] = "Low-resource mode" ;
[ "Default" ] = false ;
[ "Tooltip" ] = "Stops 3D rendering and caps FPS (for running many hours / several clients)." ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "performance" ] = e SV ( e ) end
} ) P : AddSlider ( "DgFpsCap" , { [ "Text" ] = "FPS cap" , [ "Default" ] = 742242 - 742227 ;
[ "Min" ] = 385866609 % 2020244 ;
[ "Max" ] = 25954 + - 25894 , [ "Rounding" ] = 34482804 % 316356 , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "fpsCap" ] = e 
if x [ "cfg" ] [ "performance" ] then
SV ( true ) end
end
} ) 
local C = WV [ "Farm" ] : AddRightGroupbox ( "Farm stats" , "chart-line" ) 
local t = C : AddLabel ( "" , true ) T ( function ( ) 
while x [ "alive" ] and not aV [ "Unloaded" ] do

local e = math [ "max" ] ( ( ( os [ "time" ] ( ) - FV [ "startedAt" ] ) ) / ( - 13557 - ( - 17157 ) ) , .016666666666666666 ) 
local w = ( ( l : GetAttribute ( "Coins" ) or - 307156 - ( - 307156 ) ) ) - ( ( FV [ "coinsStart" ] or ( - 564997 + 403428 ) - ( 240773 + ( ( ( 467727 + - 1606056 ) - ( - 120122 ) ) - ( - 615865 ) ) ) ) ) 
local P = FV [ "wins" ] + FV [ "losses" ] pcall ( t [ "SetText" ] , t , ( "Wins %d \194\183 Losses %d \194\183 %s win rate\010Coins +%s (%s / h)\010Elo %s (%+d)\010Running %.1f h \194\183 last swing: %s" ) : format ( FV [ "wins" ] , FV [ "losses" ] , P > ( 346480 - ( - 402016 ) ) + - 748496 and ( "%d%%" ) : format ( ( FV [ "wins" ] / P ) * ( 1013350 + - 1013250 ) ) or ( "-" ) , HV ( w ) , HV ( w / e ) , tostring ( l : GetAttribute ( "EloRating" ) or ( "?" ) ) , ( ( l : GetAttribute ( "EloRating" ) or 4005018797 % 16214651 ) ) - ( ( FV [ "eloStart" ] or 345497 - 8573471 % ( ( - 727439 - ( - 510071 ) ) + 4331355 ) ) ) , e , x [ "lastDecision" ] or ( "-" ) ) ) task [ "wait" ] ( 949089860 % 10663931 ) end
end
) C : AddButton ( { [ "Text" ] = "Reset stats" ;
[ "Func" ] = function ( ) FV [ "wins" ] , FV [ "losses" ] , FV [ "startedAt" ] = ( - 105699 - ( - 664589 ) ) + - 558890 , 1007772 - 1007772 , os [ "time" ] ( ) FV [ "coinsStart" ] , FV [ "eloStart" ] = l : GetAttribute ( "Coins" ) , l : GetAttribute ( "EloRating" ) DV ( ) end
} ) 
local M = WV [ "Farm" ] : AddRightGroupbox ( "Discord webhook" , "bell" ) M : AddToggle ( "DgWebhookOn" , { [ "Text" ] = "Post every match result" ;
[ "Default" ] = false , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "webhookOn" ] = e end
} ) M : AddInput ( "DgWebhook" , { [ "Text" ] = "Webhook URL" ;
[ "Default" ] = "" ;
[ "Placeholder" ] = "https://discord.com/api/webhooks/..." ;
[ "Finished" ] = true , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "webhook" ] = e end
} ) M : AddButton ( { [ "Text" ] = "Send test" , [ "Func" ] = function ( ) fV ( "Helio Hub \194\183 Dueling Grounds webhook test" ) end
} ) end
do

local e = WV [ "Combat" ] : AddLeftGroupbox ( "Defense" , "shield" ) e : AddToggle ( "DgAutoParry" , { [ "Text" ] = "Auto Parry" ;
[ "Default" ] = false ;
[ "Tooltip" ] = "Every incoming hit is resolved as a perfect parry (or a dodge) at the moment it lands." ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoParry" ] = e end
} ) e : AddDropdown ( "DgParryMode" , { [ "Text" ] = "Mode" , [ "Values" ] = { ( "Parry" ) , "Dodge" } ;
[ "Default" ] = "Parry" ;
[ "Tooltip" ] = "Parry staggers the attacker and breaks their posture. Dodge avoids the hit and uses dodge stamina." ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "parryMode" ] = e end
} ) e : AddToggle ( "DgSmartDefense" , { [ "Text" ] = "Smart Defense" , [ "Default" ] = false ;
[ "Tooltip" ] = "Dodges hits that cannot be parried, ripostes with a heavy right after each parry, switches to counter-only when the enemy keeps parrying your swings (stops posture breaks), and with Auto Parry off keeps out of range while their ultimate is charged." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "smartDefense" ] = e end
} ) e : AddSlider ( "DgParryChance" , { [ "Text" ] = "Parry chance" , [ "Default" ] = 995325 + - 995225 ;
[ "Min" ] = 763377 - 763367 , [ "Max" ] = ( 231967090 % 11561840 + 300241729 ) % 6821065 + ( ( - 1150997 - 549823 ) - ( - 855761 ) ) , [ "Rounding" ] = 104252 + - 104252 ;
[ "Suffix" ] = "%" ;
[ "Tooltip" ] = "Below 100% some hits land, so it looks less perfect." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "parryChance" ] = e end
} ) e : AddToggle ( "DgParrySkipCommit" , { [ "Text" ] = "No parry while committed" ;
[ "Default" ] = false , [ "Tooltip" ] = "One switch. Auto Parry ignores hits while you are attacking, dashing, or posture-broken against an enemy ultimate." ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "parrySkipCommit" ] = e end
} ) 
local w = WV [ "Combat" ] : AddLeftGroupbox ( "Offense" , "sword" ) w : AddToggle ( "DgAutoCrit" , { [ "Text" ] = "Auto Critical Strike" , [ "Default" ] = false , [ "Tooltip" ] = "Fires the finisher as soon as the game offers it (posture-broken target)." ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoCrit" ] = e end
} ) w : AddToggle ( "DgAutoAttack" , { [ "Text" ] = "Auto Attack" , [ "Default" ] = false ;
[ "Tooltip" ] = "Attacks when an enemy is in range during an active round." ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoAttack" ] = e end
} ) w : AddDropdown ( "DgAttackType" , { [ "Text" ] = "Attack" , [ "Values" ] = { ( "Smart" ) ;
( "Light" ) ;
( "Heavy" ) } ;
[ "Default" ] = "Smart" , [ "Tooltip" ] = "Smart: waits out fresh blocks (parry window), heavies held blocks, low-posture and staggered targets, lets the auto parry take their swing, lights otherwise." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "attackType" ] = e end
} ) w : AddSlider ( "DgSmartPosture" , { [ "Text" ] = "Smart: stop attacking below posture" , [ "Default" ] = - 229210 + 229260 , [ "Min" ] = ( - 54327 - ( - 163144 ) ) - 108817 , [ "Max" ] = - 536320 - ( - 536420 ) ;
[ "Rounding" ] = - 98266 + 98266 , [ "Tooltip" ] = "When your own posture is this low, Smart stays defensive so a parried swing can't break you." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "smartMinPosture" ] = e end
} ) w : AddSlider ( "DgAttackRange" , { [ "Text" ] = "Attack range" , [ "Default" ] = 905418 - 905409 ;
[ "Min" ] = 714947 - ( 972389 - 257446 ) , [ "Max" ] = 578830 - 578810 ;
[ "Rounding" ] = ( 518125749 % 2242023 - ( - 160108 ) ) + ( ( - 13526 + ( ( 226428365 % 1473807 + - 1425107 ) - ( 74229427140 % 883850867 ) % ( 1868849945 % ( 14523936 - 245084 ) ) ) ) - ( - 585609 ) ) , [ "Suffix" ] = " studs" ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "attackRange" ] = e end
} ) w : AddToggle ( "DgAutoChase" , { [ "Text" ] = "Chase target" , [ "Default" ] = false ;
[ "Tooltip" ] = "Leads the target, keeps attack spacing, faces them, steers around walls and jumps when stuck (takes over movement keys)." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoChase" ] = e end
} ) w : AddToggle ( "DgChaseLock" , { [ "Text" ] = "Chase: lock on target" ;
[ "Default" ] = true , [ "Tooltip" ] = "Uses the game's lock-on so you face and swing at the target, not where the camera points." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "chaseLock" ] = e 
if not e then
VV ( ) end
end
} ) w : AddToggle ( "DgChaseFlank" , { [ "Text" ] = "Chase: circle behind" ;
[ "Default" ] = false , [ "Tooltip" ] = "Paths to a point behind the target instead of their face." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "chaseFlank" ] = e end
} ) w : AddToggle ( "DgChaseDash" , { [ "Text" ] = "Chase: dodge-dash gap close" , [ "Default" ] = false , [ "Tooltip" ] = "Uses a forward dodge to close gaps over 16 studs (keeps a dodge in reserve unless Infinite dodge is on)." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "chaseDash" ] = e end
} ) w : AddSlider ( "DgChaseRange" , { [ "Text" ] = "Chase range" ;
[ "Default" ] = 616387 - ( - 834472 + ( 1330187 - ( - 120522 ) ) ) ;
[ "Min" ] = 492662 + ( - 333269 - 159373 ) ;
[ "Max" ] = - 376698 - ( - 377098 ) , [ "Rounding" ] = 1156220544 % 9032973 ;
[ "Suffix" ] = " studs" ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "chaseRange" ] = e end
} ) w : AddToggle ( "DgAutoUltimate" , { [ "Text" ] = "Auto Ultimate" , [ "Default" ] = false ;
[ "Tooltip" ] = "Uses the ultimate at 100 energy when an enemy is close." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoUltimate" ] = e end
} ) w : AddToggle ( "DgAutoEquip" , { [ "Text" ] = "Auto equip weapon" , [ "Default" ] = false , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoEquip" ] = e end
} ) 
local P = WV [ "Combat" ] : AddRightGroupbox ( "Session" , "chart-line" ) 
local C = P : AddLabel ( "" , true ) T ( function ( ) 
while x [ "alive" ] and not aV [ "Unloaded" ] do

local e = x [ "stats" ] 
local w = D ( ) pcall ( C [ "SetText" ] , C , ( "Parries: %d \194\183 Dodges: %d\010Unparryable dodged: %d \194\183 Got parried: %d%s\010Crits: %d \194\183 Ultimates: %d\010HP: %s / %s \194\183 Posture: %s / %s\010Matches this session: %d" ) : format ( e [ "parries" ] , e [ "dodges" ] , e [ "unparryable" ] , e [ "gotParried" ] , x [ "counterOnly" ] and ( " (counter-o" ) .. "nly)" or ( "" ) , e [ "crits" ] , e [ "ultimates" ] , HV ( w and w : GetAttribute ( "Health" ) ) , HV ( w and w : GetAttribute ( "MaxHealth" ) ) , HV ( w and w : GetAttribute ( "Posture" ) ) , HV ( w and w : GetAttribute ( "MaxPosture" ) ) , e [ "matches" ] ) ) task [ "wait" ] ( .5 ) end
end
) P : AddButton ( { [ "Text" ] = "Stop everything (F6)" ;
[ "Func" ] = rV } ) end
do

local e = WV [ "Match" ] : AddLeftGroupbox ( "Matchmaking" , "users" ) 
local w = e : AddLabel ( "Status: " .. x [ "status" ] , true ) table [ "insert" ] ( x [ "statusListeners" ] , function ( e ) 
if not aV [ "Unloaded" ] then
pcall ( w [ "SetText" ] , w , "Status: " .. e ) end
end
) e : AddToggle ( "DgAutoQueue" , { [ "Text" ] = "Auto Queue" ;
[ "Default" ] = false , [ "Tooltip" ] = "Queues from the lobby whenever you're not in a match. The hub reloads itself in the match server." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoQueue" ] = e 
if e then
GV = - math [ "huge" ] else
V ( "Idle" ) end
end
} ) e : AddDropdown ( "DgQueueMode" , { [ "Text" ] = "Mode" ;
[ "Values" ] = { ( "casual" ) .. "1v1" ;
( "casual" ) .. "2v2" , "ranked1v1" } ;
[ "Default" ] = "casual1v1" , [ "Tooltip" ] = "2v2 and ranked unlock after a number of duels." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "queueMode" ] = e end
} ) e : AddToggle ( "DgAutoReturn" , { [ "Text" ] = "Auto return to lobby" , [ "Default" ] = false , [ "Tooltip" ] = "Leaves the post-match screen right away (pairs with Auto Queue for a farm loop)." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoReturn" ] = e end
} ) e : AddButton ( { [ "Text" ] = "Queue now" , [ "Func" ] = function ( ) n [ "enterQueue" ] : FireServer ( x [ "cfg" ] [ "queueMode" ] ) GV = os [ "clock" ] ( ) end
} ) e : AddButton ( { [ "Text" ] = "Leave queue" ;
[ "Func" ] = function ( ) n [ "leaveQueue" ] : FireServer ( ) end
} ) e : AddButton ( { [ "Text" ] = "Return to lobby" ;
[ "Func" ] = OV } ) 
local P = WV [ "Match" ] : AddRightGroupbox ( "Selection" , "list-checks" ) P : AddToggle ( "DgAutoWeapon" , { [ "Text" ] = "Auto pick weapon" ;
[ "Default" ] = false ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoWeapon" ] = e end
} ) P : AddDropdown ( "DgWeapon" , { [ "Text" ] = "Weapon" ;
[ "Values" ] = f ;
[ "Default" ] = table [ "find" ] ( f , "Katana" ) and ( "Katana" ) or f [ 179457 + ( - 31230 + - 148226 ) ] ;
[ "Tooltip" ] = "Only weapons you own are accepted by the server." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "weapon" ] = e end
} ) P : AddToggle ( "DgAutoMap" , { [ "Text" ] = "Auto vote map" , [ "Default" ] = false , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoMap" ] = e end
} ) 
local C = { ( "Class" ) .. "ic" } pcall ( function ( ) 
for e , w in ipairs ( M [ "GameManager" ] [ "Globals" ] [ "RotatingShopItems" ] : GetChildren ( ) ) do

local P = w [ "Name" ] : match ( "^GAMEMAP_(.+)$" ) 
if P then
table [ "insert" ] ( C , P ) end
end
end
) table [ "sort" ] ( C ) table [ "insert" ] ( C , 687464 + - 687463 , "Random" ) P : AddDropdown ( "DgMap" , { [ "Text" ] = "Map" , [ "Values" ] = C , [ "Default" ] = "Random" , [ "Tooltip" ] = "Voted when offered; otherwise a random available map. Owned maps only." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "map" ] = e end
} ) 
local t = WV [ "Match" ] : AddRightGroupbox ( "Rewards" , "gift" ) t : AddToggle ( "DgAutoBattlePass" , { [ "Text" ] = "Auto claim Battle Pass" , [ "Default" ] = false , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "autoBattlePass" ] = e end
} ) t : AddButton ( { [ "Text" ] = "Claim like + favorite rewards" , [ "Func" ] = function ( ) pcall ( n [ "likes" ] [ "FireServer" ] , n [ "likes" ] ) pcall ( n [ "favorite" ] [ "FireServer" ] , n [ "favorite" ] ) aV : Notify ( "Requested like / favorite rewards" , ( 786588 + ( 1335599349 - ( - 890404 ) ) ) % 6893177 ) end
} ) t : AddInput ( "DgCode" , { [ "Text" ] = "Code" ;
[ "Default" ] = "" , [ "Placeholder" ] = "enter a code" , [ "Finished" ] = true ;
[ "Callback" ] = function ( e ) 
if type ( e ) == ( "stri" ) .. "ng" and e ~= ( "" ) then
pcall ( n [ "code" ] [ "FireServer" ] , n [ "code" ] , e ) aV : Notify ( "Code sent: " .. e , 868759753 % 4059625 ) end
end
} ) 
local q = WV [ "Match" ] : AddLeftGroupbox ( "Account" , "user" ) 
local J = q : AddLabel ( "" , true ) T ( function ( ) 
while x [ "alive" ] and not aV [ "Unloaded" ] do
pcall ( J [ "SetText" ] , J , ( "Coins: %s \194\183 Gems: %s\010Elo: %s \194\183 Wins: %s\010Duels to ranked: %s" ) : format ( HV ( l : GetAttribute ( "Coins" ) ) , HV ( l : GetAttribute ( "Gems" ) ) , HV ( l : GetAttribute ( "EloRating" ) ) , HV ( l : GetAttribute ( "TotalWins" ) ) , tostring ( l : GetAttribute ( "RemainingDuelsForRanked" ) or - 27728 + ( ( 673393 + - 1251760 ) + 606095 ) ) ) ) task [ "wait" ] ( - 141178 + 141179 ) end
end
) end
do

local e = WV [ "Player" ] : AddLeftGroupbox ( "Jump" , "footprints" ) e : AddToggle ( "DgInfJump" , { [ "Text" ] = "Infinite jump stamina" , [ "Default" ] = false ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "infJump" ] = e end
} ) 
local w = WV [ "Player" ] : AddRightGroupbox ( "Stamina & Guard" , "battery-charging" ) w : AddToggle ( "DgInfDodge" , { [ "Text" ] = "Infinite dodge" , [ "Default" ] = false , [ "Tooltip" ] = "Keeps local dodge stamina full so the dodge input never locks. The server may still refuse some dodges." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "infDodge" ] = e end
} ) w : AddToggle ( "DgNoBlockCd" , { [ "Text" ] = "No block cooldown" ;
[ "Default" ] = false ;
[ "Tooltip" ] = "Block again instantly and keep full block strength (longest parry window)." ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "noBlockCooldown" ] = e end
} ) 
local P = WV [ "Player" ] : AddLeftGroupbox ( "Weapons" , "sword" ) 
local C = f [ 184885 - 184884 ] P : AddDropdown ( "DgInvWeapon" , { [ "Text" ] = "Weapon" ;
[ "Values" ] = f ;
[ "Default" ] = C ;
[ "Callback" ] = function ( e ) C = e end
} ) 
local t = I : FindFirstChild ( "WeaponInventory" ) P : AddButton ( { [ "Text" ] = "Unlock with coins" , [ "Func" ] = function ( ) 
if t then
pcall ( t [ "Request_UnlockWeapon" ] [ "FireServer" ] , t [ "Request_UnlockWeapon" ] , C , "Coins" ) end
aV : Notify ( "Unlock requested: " .. tostring ( C ) , 520665 - 520662 ) end
} ) P : AddButton ( { [ "Text" ] = "Set as current weapon" , [ "Func" ] = function ( ) 
if t then
pcall ( t [ "Request_SetCurrentWeapon" ] [ "FireServer" ] , t [ "Request_SetCurrentWeapon" ] , C ) end
end
} ) end
do

local e = WV [ "Visuals" ] : AddLeftGroupbox ( "ESP" , "scan-eye" ) e : AddToggle ( "DgEsp" , { [ "Text" ] = "Player ESP" ;
[ "Default" ] = false , [ "Tooltip" ] = "Highlight + name, HP and posture. Shows [BLOCK] while they guard." , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "esp" ] = e end
} ) e : AddToggle ( "DgEspAllies" , { [ "Text" ] = "Include allies" , [ "Default" ] = false , [ "Callback" ] = function ( e ) x [ "cfg" ] [ "espAllies" ] = e end
} ) 
local w = WV [ "Visuals" ] : AddRightGroupbox ( "World" , "sun" ) w : AddToggle ( "DgFullbright" , { [ "Text" ] = "Fullbright" ;
[ "Default" ] = false ;
[ "Callback" ] = function ( e ) x [ "cfg" ] [ "fullbright" ] = e KV ( e ) end
} ) end
do

local e = WV [ "Settings" ] : AddLeftGroupbox ( "Menu" , "menu" ) ;
( e : AddLabel ( "Menu bind" ) ) : AddKeyPicker ( "MenuKeybind" , { [ "Default" ] = "RightShift" , [ "NoUI" ] = true , [ "Text" ] = "Menu keybind" } ) e : AddButton ( { [ "Text" ] = "Unload" ;
[ "Func" ] = function ( ) FV [ "farming" ] = false DV ( ) x [ "cleanup" ] ( ) end
} ) aV [ "ToggleKeybind" ] = cV [ "MenuKeybind" ] RV : SetLibrary ( aV ) RV : SetFolder ( "helio_hub" ) RV : ApplyToTab ( WV [ "Settings" ] ) sV : SetLibrary ( aV ) sV : IgnoreThemeSettings ( ) sV : SetIgnoreIndexes ( { ( "MenuKeyb" ) .. "ind" , "DgCode" } ) sV : SetFolder ( "helio_hub/universe_" .. game [ "GameId" ] ) sV : BuildConfigSection ( WV [ "Settings" ] ) sV : LoadAutoloadConfig ( ) end

if FV [ "farming" ] and ( aV [ "Toggles" ] [ "DgAfkFarm" ] and not aV [ "Toggles" ] [ "DgAfkFarm" ] [ "Value" ] ) then
task [ "defer" ] ( function ( ) aV [ "Toggles" ] [ "DgAfkFarm" ] : SetValue ( true ) end
) end
aV : OnUnload ( function ( ) 
if x [ "alive" ] then
x [ "cleanup" ] ( ) end
end
) aV : Notify ( "Dueling Grounds v" .. ( h .. " loaded. All automation is off." ) , 320461 - 320456 ) end
) ( ... ) end
) ( ... ) 