--!nocheck
-- Independent experimental event recorder. Dependencies are supplied by the host.
-- This is a behavioural trace, not a source decompiler or an OS sandbox.
local Logger = {}
local SUPERCLASS = require('./classes')
local Scheduler = require('./scheduler')
local Spatial = require('./spatial')
local Tween = require('./tween')
local Joints = require('./joints')
local Attachment = require('./attachment')
local CollisionGroups = require('./collision_groups')
local LogService = require('./log_service')
local RotationCurve = require('./rotation_curve')
local Ballistics = require('./ballistics')
local Path2D = require('./path2d')
local TextMeasure = require('./text_measure')
local FixedSimulation = require('./fixed_simulation')
local HostBridges = require('./host_bridges')
local Secrets = require('./secrets')
local PlanarJoin = require('./planar_join')
local Receipts = require('./receipts')
local WebStream = require('./web_stream')
local DataStore = require('./datastore')

function Logger.new(deps, options)
    options = options or {}
    if options.localPlayerUserId ~= nil then
        assert(type(options.localPlayerUserId) == 'number' and options.localPlayerUserId > 0
            and options.localPlayerUserId < math.huge and options.localPlayerUserId % 1 == 0,
            'localPlayerUserId must be a positive finite integer')
    end
    if options.localPlayerName ~= nil then
        assert(type(options.localPlayerName) == 'string' and #options.localPlayerName > 0,
            'localPlayerName must be a nonempty string')
    end
    if options.localeId ~= nil then
        assert(type(options.localeId) == 'string' and #options.localeId > 0, 'localeId must be a nonempty string')
    end
    assert(options.fixedSimulation == nil or type(options.fixedSimulation) == 'boolean', 'fixedSimulation must be boolean')
    assert(options.serverMode == nil or type(options.serverMode) == 'boolean', 'serverMode must be boolean')
    assert(options.studioMode == nil or type(options.studioMode) == 'boolean', 'studioMode must be boolean')
    if options.serverPlayers ~= nil then
        assert(options.serverMode and type(options.serverPlayers) == 'table', 'serverPlayers requires serverMode and an array')
        local ids, count = {}, 0
        for index, player in pairs(options.serverPlayers) do
            count += 1
            assert(type(index) == 'number' and index >= 1 and index % 1 == 0 and index <= #options.serverPlayers,
                'serverPlayers must be a dense array')
            assert(type(player) == 'table' and type(player.userId) == 'number' and player.userId > 0
                and player.userId < math.huge and player.userId % 1 == 0 and not ids[player.userId], 'invalid or duplicate userId')
            assert(type(player.name) == 'string' and #player.name > 0, 'player name must be nonempty')
            assert(player.localeId == nil or (type(player.localeId) == 'string' and #player.localeId > 0), 'invalid player locale')
            ids[player.userId] = true
        end
        assert(count == #options.serverPlayers, 'serverPlayers must be a dense array')
    end
    assert(options.internalTestCapabilities == nil or type(options.internalTestCapabilities) == 'boolean',
        'internalTestCapabilities must be boolean')
    assert(deps.totalMemoryUsageMb == nil or type(deps.totalMemoryUsageMb) == 'function', 'totalMemoryUsageMb must be a function')
    assert(deps.audioMixerTime == nil or type(deps.audioMixerTime) == 'function', 'audioMixerTime must be a function')
    assert(deps.physicsMetrics == nil or type(deps.physicsMetrics) == 'function', 'physicsMetrics must be a function')
    assert(deps.getSecret == nil or type(deps.getSecret) == 'function', 'getSecret must be a function')
    if options.memoryCategoryNames ~= nil then
        assert(type(options.memoryCategoryNames) == 'table', 'memoryCategoryNames must be an array')
        for _, name in ipairs(options.memoryCategoryNames) do assert(type(name) == 'string', 'memory category must be a string') end
    end
    if options.serverEpoch ~= nil then
        assert(type(options.serverEpoch) == 'number' and options.serverEpoch == options.serverEpoch
            and math.abs(options.serverEpoch) < math.huge, 'serverEpoch must be finite Unix seconds')
    end
    if options.sensorSamples ~= nil then
        assert(type(options.sensorSamples) == 'table' and deps.roblox.Vector3 and deps.roblox.CFrame,
            'sensorSamples requires Roblox datatypes')
        for _, key in ipairs({'gravity', 'acceleration', 'rotationPosition', 'rotationDelta'}) do
            local sample = options.sensorSamples[key]
            assert(sample == nil or deps.typeof(sample) == 'Vector3', key .. ' must be a Vector3')
        end
        assert(options.sensorSamples.rotation == nil or deps.typeof(options.sensorSamples.rotation) == 'CFrame',
            'rotation must be a CFrame')
        assert((options.sensorSamples.rotation == nil) == (options.sensorSamples.rotationDelta == nil)
            and (options.sensorSamples.rotation == nil) == (options.sensorSamples.rotationPosition == nil),
            'rotation, rotationPosition and rotationDelta must be configured together')
    end
    local events, objects, properties, children, parents, attributes = {}, {}, {}, {}, {}, {}
    local names, connections, destroyed, mockTypes, tags, modelPivots, humanoidStates, modelScales = {}, {}, {}, {}, {}, {}, {}, {}
    -- Optional host hook called for every emitted event (used by the driver
    -- to mirror the trace to disk incrementally; crash recovery). The hook
    -- runs between scheduler steps — never inside a script coroutine —
    -- because Lune file writes yield, and a yield inside the traced script
    -- corrupts the scheduler's run state.
    local onEvent = type(deps.onEvent) == 'function' and deps.onEvent or nil
    local pendingMirror = {}
    local secrets = Secrets.new(mockTypes)
    local humanoidStateEnabled, humanoidWalks, humanoidMoveInputs = {}, {}, {}
    local focusedTextBox
    local listenerKind, listenerValue, lastMixerTime
    local boundActions, activationBindings, actionOrder = {}, {}, 0
    local renderBindings, renderOrder, predictionModes = {}, 0, {}
    local guiState = {inspectEnabled=true, emotesOpen=false, pausedNotification=true}
    local coreValues = {ChatActive=true, PointsNotificationsActive=true, BadgesNotificationsActive=true,
        AvatarContextMenuEnabled=false, ChatBarDisabled=false}
    local notifications, notificationSerial = {}, 0
    local chatCallbacks, bubbleSettings, localizationEntries, translatorSources = {}, {}, {}, {}
    local cameraRolls, navigationGamepads, persistentPlayers, coreGuiEnabled, soundStartPositions = {}, {}, {}, {}, {}
    local serial, limit, eventBytes = 0, options.maxEvents or 10000, 0
    local unsupportedValues, subscriptions = 0, 0
    local environment, limitExceeded = nil, false
    local os_time, format_date  -- deterministic civil-time helpers, defined with the os mock
    local classCache = {}
    local function classInfo(class)
        if not deps.reflection then return nil end
        if classCache[class] == nil then
            local ok, info = pcall(function() return deps.reflection:GetClass(class) end)
            classCache[class] = ok and info or false
        end
        return classCache[class] or nil
    end
    local function superclass(class)
        local info = classInfo(class)
        return (info and info.Superclass) or SUPERCLASS[class]
    end
    local descriptorCache = {}
    local function propertyDescriptor(class, name)
        if not deps.reflection then return nil, false end
        if not descriptorCache[class] then descriptorCache[class] = {} end
        if descriptorCache[class][name] ~= nil then
            local cached = descriptorCache[class][name]
            return cached ~= false and cached or nil, true
        end
        local current, seen, available = class, {}, false
        while current and not seen[current] do
            seen[current] = true
            local info = classInfo(current)
            if info and info.Properties then
                available = true
                local descriptor = info.Properties[name]
                if descriptor then descriptorCache[class][name] = descriptor; return descriptor, true end
            end
            current = superclass(current)
        end
        if available then descriptorCache[class][name] = false end
        return nil, available
    end
    local function emit(text)
        if #events >= limit or eventBytes + #text > (options.maxEventBytes or 4 * 1024 * 1024) then
            limitExceeded = true
            error('event limit reached', 0)
        end
        eventBytes += #text
        table.insert(events, text)
        if onEvent then table.insert(pendingMirror, text) end
    end
    local function quote(value)
        local kind = type(value)
        if value == nil then return 'nil' end
        if kind == 'string' then return string.format('%q', value) end
        if kind == 'number' then
            if value ~= value then return '(0/0)' end
            if value == math.huge then return 'math.huge' end
            if value == -math.huge then return '-math.huge' end
            return tostring(value)
        end
        if kind == 'boolean' then return tostring(value) end
        if names[value] then return names[value] end
        if mockTypes[value] == 'Path2DControlPoint' then
            return 'Path2DControlPoint.new(' .. quote(value.Position) .. ', ' .. quote(value.LeftTangent) .. ', ' .. quote(value.RightTangent) .. ')'
        end
        if mockTypes[value] == 'RotationCurveKey' then
            local constructor = 'RotationCurveKey.new(' .. quote(value.Time) .. ', ' .. quote(value.Value) .. ', '
                .. quote(value.Interpolation) .. ')'
            if value.LeftTangent ~= nil or value.RightTangent ~= nil then
                local setters = ''
                if value.LeftTangent ~= nil then setters ..= ' k.LeftTangent = ' .. quote(value.LeftTangent) .. ';' end
                if value.RightTangent ~= nil then setters ..= ' k.RightTangent = ' .. quote(value.RightTangent) .. ';' end
                return '(function() local k = ' .. constructor .. ';' .. setters .. ' return k end)()'
            end
            return constructor
        end
        local robloxType = deps.typeof(value)
        if robloxType == 'Vector3' or robloxType == 'vector' then
            return 'Vector3.new(' .. quote(value.X) .. ', ' .. quote(value.Y) .. ', ' .. quote(value.Z) .. ')'
        elseif robloxType == 'Vector2' then
            return 'Vector2.new(' .. quote(value.X) .. ', ' .. quote(value.Y) .. ')'
        elseif robloxType == 'Color3' then
            return 'Color3.new(' .. quote(value.R) .. ', ' .. quote(value.G) .. ', ' .. quote(value.B) .. ')'
        elseif robloxType == 'UDim' then
            return 'UDim.new(' .. quote(value.Scale) .. ', ' .. quote(value.Offset) .. ')'
        elseif robloxType == 'UDim2' then
            return 'UDim2.new(' .. quote(value.X.Scale) .. ', ' .. quote(value.X.Offset) .. ', '
                .. quote(value.Y.Scale) .. ', ' .. quote(value.Y.Offset) .. ')'
        elseif robloxType == 'CFrame' then
            local ok, components = pcall(function() return table.pack(value:GetComponents()) end)
            if ok and components.n == 12 then
                local items = {}
                for i = 1, 12 do
                    if type(components[i]) ~= 'number' then ok = false; break end
                    items[i] = quote(components[i])
                end
                if ok then return 'CFrame.new(' .. table.concat(items, ', ') .. ')' end
            end
        elseif robloxType == 'EnumItem' then
            local ok, text = pcall(tostring, value)
            if ok and string.match(text, '^Enum%.[%a_][%w_]*%.[%a_][%w_]*$') then return text end
        end
        -- Avoid invoking arbitrary user-defined __tostring metamethods.
        unsupportedValues += 1
        return 'nil --[[unsupported value]]'
    end
    local function args(...)
        local packed, out = table.pack(...), {}
        for i = 1, packed.n do out[i] = quote(packed[i]) end
        return table.concat(out, ', ')
    end
    local signalState, connectionState = {}, {}
    local scheduler, spatial, tween, joints, logging, rotationCurves, ballistics, paths2d, fixedSimulation, receipts, webStream, datastore
    local function disconnect(connection)
        local state = connectionState[connection]
        if state then state.connected = false end
    end
    local function fireSignal(sig, ...)
        local state = signalState[sig]
        if not state then return end
        -- Snapshot: listeners added by a callback only see subsequent fires.
        for _, connection in ipairs(table.clone(state.listeners)) do
            local entry = connectionState[connection]
            if entry and entry.connected then
                if entry.once then entry.connected = false end
                scheduler.invoke(entry.callback, ...)
            end
        end
        local waiters = state.waiters
        state.waiters = {}
        for _, thread in ipairs(waiters) do
            if coroutine.status(thread) == 'suspended' then
                scheduler.resumeWaiter(thread, ...)
            end
        end
    end
    local function signal()
        local sig = newproxy(true)
        local mt = getmetatable(sig)
        local state = {listeners = {}, waiters = {}}
        signalState[sig], mockTypes[sig] = state, 'RBXScriptSignal'
        local function connect(_, fn, once)
            assert(type(fn) == 'function', 'callback must be a function')
            -- Callbacks run in the mock, but their definitions are not yet
            -- reconstructed in the emitted event stream.
            subscriptions += 1
            local connection = newproxy(true)
            local cmt = getmetatable(connection)
            connectionState[connection] = {connected=true, callback=fn, once=once}
            mockTypes[connection] = 'RBXScriptConnection'
            cmt.__index = function(_, key)
                if key == 'Connected' then return connectionState[connection].connected end
                if key == 'Disconnect' then return disconnect end
                return nil
            end
            cmt.__newindex = function() error('connection properties are read only', 2) end
            cmt.__metatable = 'locked'
            table.insert(state.listeners, connection)
            return connection
        end
        mt.__index = function(_, key)
            if key == 'Connect' then return function(self, fn) return connect(self, fn, false) end end
            if key == 'Once' then return function(self, fn) return connect(self, fn, true) end end
            if key == 'Wait' then return function()
                if not coroutine.isyieldable() then error('signal wait requires a yieldable thread', 2) end
                table.insert(state.waiters, coroutine.running())
                return scheduler.waitSignal()
            end end
            return nil
        end
        mt.__newindex = function() error('signal properties are read only', 2) end
        mt.__metatable = 'locked'
        return sig
    end
    local function fireAncestry(obj)
        local sig = connections[obj].AncestryChanged
        if sig then fireSignal(sig, obj, parents[obj]) end
        for _, child in ipairs(table.clone(children[obj])) do fireAncestry(child) end
    end
    local function subtree(obj, result)
        table.insert(result, obj)
        for _, child in ipairs(table.clone(children[obj])) do subtree(child, result) end
    end
    local function ancestry(start)
        local result, current = {}, start
        while current do
            table.insert(result, current)
            current = parents[current]
        end
        return result
    end
    local function fireDescendants(ancestors, descendants, event)
        for _, ancestor in ipairs(ancestors) do
            local sig = connections[ancestor][event]
            if sig then
                for _, descendant in ipairs(descendants) do fireSignal(sig, descendant) end
            end
        end
    end
    local game
    local tagAddedSignals, tagRemovedSignals = {}, {}
    local function inDataModel(obj)
        local current = parents[obj]
        while current do
            if current == game then return true end
            current = parents[current]
        end
        return false
    end
    local function fireTagMembership(descendants, added)
        local registry = added and tagAddedSignals or tagRemovedSignals
        for _, obj in ipairs(descendants) do
            for tag in pairs(tags[obj]) do
                if registry[tag] then fireSignal(registry[tag], obj) end
            end
        end
    end
    local methods, services = {}, {}
    local restrictedMethods = {
        GetService={'DataModel'}, FindService={'DataModel'}, IsLoaded={'DataModel'}, HttpGet={'DataModel'},
        GetPlayers={'Players'}, GetPlayerByUserId={'Players'}, GetPlayerFromCharacter={'Players'},
        GetLastInputType={'UserInputService'}, GetKeysPressed={'UserInputService'},
        GetMouseButtonsPressed={'UserInputService'}, IsKeyDown={'UserInputService'},
        IsMouseButtonPressed={'UserInputService'}, GetConnectedGamepads={'UserInputService'},
        GetGamepadConnected={'UserInputService'}, GetGamepadState={'UserInputService'},
        GamepadSupports={'UserInputService'}, GetSupportedGamepadKeyCodes={'UserInputService'},
        GetScrollVelocity={'ScrollingFrame'}, ResetScrollVelocity={'ScrollingFrame'},
        IsGamepadButtonDown={'UserInputService'}, GetNavigationGamepads={'UserInputService'},
        SetNavigationGamepad={'UserInputService'}, IsNavigationGamepad={'UserInputService'}, GetMouseLocation={'UserInputService'},
        GetMouseDelta={'UserInputService'}, GetFocusedTextBox={'UserInputService'}, GetStringForKeyCode={'UserInputService'},
        RecenterUserHeadCFrame={'UserInputService'}, GetDeviceGravity={'UserInputService'},
        GetDeviceAcceleration={'UserInputService'}, GetDeviceRotation={'UserInputService'}, CreateVirtualInput={'UserInputService'},
        GetServerTimeNow={'Workspace'}, GetMemoryUsageMbAllCategories={'Stats'}, GetMemoryCategoryNames={'Stats'},
        GetTotalMemoryUsageMb={'Stats'}, GetMixerTime={'SoundService'}, SetTextureOffset={'Beam'},
        GetRealPhysicsFPS={'Workspace'}, GetPhysicsThrottling={'Workspace'}, GetNumAwakeParts={'Workspace'},
        BindReceiptHandler={'MarketplaceService'},
        GetDataStore={'DataStoreService'}, GetOrderedDataStore={'DataStoreService'},
        GetSortedAsync={'OrderedDataStore'}, GetCurrentPage={'Pages'}, AdvanceToNextPageAsync={'Pages'},
        GetAsync={'GlobalDataStore'}, SetAsync={'GlobalDataStore'},
        UpdateAsync={'GlobalDataStore'}, IncrementAsync={'GlobalDataStore'}, RemoveAsync={'GlobalDataStore'},
        GetVersionAsync={'DataStore'}, OnUpdate={'GlobalDataStore'},
        GetMetadata={'DataStoreKeyInfo', 'DataStoreSetOptions'}, SetMetadata={'DataStoreSetOptions'}, GetUserIds={'DataStoreKeyInfo'},
        CaptureFocus={'TextBox'}, ReleaseFocus={'TextBox'}, IsFocused={'TextBox'},
        BindAction={'ContextActionService'}, BindActionAtPriority={'ContextActionService'}, BindActivate={'ContextActionService'}, UnbindActivate={'ContextActionService'},
        UnbindAction={'ContextActionService'}, UnbindAllActions={'ContextActionService'},
        GetBoundActionInfo={'ContextActionService'}, GetAllBoundActionInfo={'ContextActionService'},
        SetDescription={'ContextActionService'}, SetTitle={'ContextActionService'},
        SetImage={'ContextActionService'}, SetPosition={'ContextActionService'}, GetButton={'ContextActionService'},
        IsClient={'RunService'}, IsServer={'RunService'}, IsStudio={'RunService'},
        IsRunning={'RunService'}, IsRunMode={'RunService'}, IsResimulating={'RunService'}, GetTeams={'Teams'},
        BindToRenderStep={'RunService'}, UnbindFromRenderStep={'RunService'}, BindToSimulation={'RunService'},
        SetPredictionMode={'RunService'}, GetPredictionStatus={'RunService'},
        GetCoreGuiEnabled={'StarterGui'}, SetCoreGuiEnabled={'StarterGui'}, GetCore={'StarterGui'}, SetCore={'StarterGui'},
        Create={'TweenService'}, GetValue={'TweenService'}, SmoothDamp={'TweenService'},
        Play={'TweenBase', 'Sound'}, Pause={'TweenBase', 'Sound'}, Cancel={'TweenBase'},
        Stop={'Sound'}, Resume={'Sound'},
        Fire={'BindableEvent'}, FireServer={'RemoteEvent', 'UnreliableRemoteEvent'},
        TakeDamage={'Humanoid'}, GetState={'Humanoid'}, ChangeState={'Humanoid'}, MoveTo={'Humanoid', 'Model'},
        Move={'Humanoid'}, GetMoveVelocity={'Humanoid'}, GetLimb={'Humanoid'}, GetBodyPartR15={'Humanoid'}, GetRelativeVelocityAtFloor={'Humanoid'},
        PGSIsEnabled={'Workspace'}, UnjoinFromOutsiders={'Workspace'}, JoinToOutsiders={'Workspace'},
        GetStateEnabled={'Humanoid'}, SetStateEnabled={'Humanoid'},
        GetAccessories={'Humanoid'}, RemoveAccessories={'Humanoid'}, AddAccessory={'Humanoid'}, EquipTool={'Humanoid'}, UnequipTools={'Humanoid'}, BuildRigFromAttachments={'Humanoid'},
        GetCurrentLocalToolIcon={'ContextActionService'},
        GetPlayingAnimationTracks={'Humanoid', 'Animator'}, GetGuiInset={'GuiService'},
        GetInspectMenuEnabled={'GuiService'}, SetInspectMenuEnabled={'GuiService'}, CloseInspectMenu={'GuiService'}, GetInsetArea={'GuiService'},
        SendNotification={'GuiService'}, DismissNotification={'GuiService'}, Select={'GuiService'},
        GetEmotesMenuOpen={'GuiService'}, SetEmotesMenuOpen={'GuiService'},
        GetGameplayPausedNotificationEnabled={'GuiService'}, SetGameplayPausedNotificationEnabled={'GuiService'},
        IsTenFootInterface={'GuiService'},
        Invoke={'BindableFunction'}, GetBoundingBox={'Model'},
        GetExtentsSize={'Model'}, GetPivot={'PVInstance'}, PivotTo={'PVInstance'}, TranslateBy={'Model'},
        GetControlPoint={'Path2D'}, GetControlPoints={'Path2D'}, SetControlPoints={'Path2D'},
        InsertControlPoint={'Path2D'}, UpdateControlPoint={'Path2D'}, RemoveControlPoint={'Path2D'},
        GetMaxControlPoints={'Path2D'}, GetPositionOnCurve={'Path2D'}, GetTangentOnCurve={'Path2D'},
        GetKeyAtIndex={'RotationCurve'}, GetKeyIndicesAtTime={'RotationCurve'}, GetKeys={'RotationCurve'},
        GetValueAtTime={'RotationCurve'}, InsertKey={'RotationCurve'}, RemoveKeyAtIndex={'RotationCurve'}, SetKeys={'RotationCurve'},
        CreatePath={'PathfindingService'}, GetWaypoints={'Path'}, ComputeAsync={'Path'},
        GetBaseMaterialOverride={'MaterialService'}, SetBaseMaterialOverride={'MaterialService'}, GetMaterialVariant={'MaterialService'},
        GetListener={'SoundService'}, SetListener={'SoundService'},
        RegisterChatCallback={'Chat'}, InvokeChatCallback={'Chat'}, SetBubbleChatSettings={'Chat'}, Chat={'Chat'},
        GetMemoryUsageMbForTag={'Stats'}, GetTextSize={'TextService'},
        GetEntries={'LocalizationTable'}, SetEntries={'LocalizationTable'},
        GetTableEntries={'LocalizationService'}, GetCorescriptLocalizations={'LocalizationService'},
        GetTranslatorForPlayer={'LocalizationService'}, GetTranslator={'LocalizationTable'}, FormatByKey={'Translator'},
        GetLogHistory={'LogService'}, ClearOutput={'LogService'}, Log={'LogService'},
        Output={'LogService'}, Info={'LogService'}, Warn={'LogService'}, Error={'LogService'},
        GetScale={'Model'}, ScaleTo={'Model'}, AddPersistentPlayer={'Model'},
        RemovePersistentPlayer={'Model'}, GetPersistentPlayers={'Model'},
        GetMinutesAfterMidnight={'Lighting'}, SetMinutesAfterMidnight={'Lighting'}, GetMoonPhase={'Lighting'}, GetSunDirection={'Lighting'}, GetMoonDirection={'Lighting'},
        JSONEncode={'HttpService'}, JSONDecode={'HttpService'}, UrlEncode={'HttpService'}, GetSecret={'HttpService'},
        CreateWebStreamClient={'HttpService'},
        GenerateGUID={'HttpService'}, AddItem={'Debris'},
        GetJoints={'BasePart'}, GetConnectedParts={'BasePart'}, GetMass={'BasePart'}, GetConstraints={'Attachment'},
        RegisterCollisionGroup={'PhysicsService'}, UnregisterCollisionGroup={'PhysicsService'},
        RenameCollisionGroup={'PhysicsService'}, IsCollisionGroupRegistered={'PhysicsService'},
        GetRegisteredCollisionGroups={'PhysicsService'}, GetMaxCollisionGroups={'PhysicsService'},
        CollisionGroupsAreCollidable={'PhysicsService'}, CollisionGroupSetCollidable={'PhysicsService'},
        Raycast={'WorldRoot'}, GetPartBoundsInBox={'WorldRoot'},
        GetPartBoundsInRadius={'WorldRoot'}, GetPartsInPart={'WorldRoot'},
        WorldToViewportPoint={'Camera'}, WorldToScreenPoint={'Camera'}, GetRenderCFrame={'Camera'}, GetPartsObscuringTarget={'Camera'}, ZoomToExtents={'Camera'},
        GetRoll={'Camera'}, SetRoll={'Camera'},
        ViewportPointToRay={'Camera'}, ScreenPointToRay={'Camera'},
        GetTagged={'CollectionService'}, GetAllTags={'CollectionService'},
        GetInstanceAddedSignal={'CollectionService'}, GetInstanceRemovedSignal={'CollectionService'},
    }
    local classSignals = {
        Activated={'GuiButton'}, MouseButton1Click={'GuiButton'}, MouseButton1Down={'GuiButton'},
        MouseButton1Up={'GuiButton'}, MouseButton2Click={'GuiButton'}, MouseButton2Down={'GuiButton'},
        MouseButton2Up={'GuiButton'}, MouseEnter={'GuiObject'}, MouseLeave={'GuiObject'},
        InputBegan={'GuiObject'}, InputChanged={'GuiObject'}, InputEnded={'GuiObject'},
        OnClientEvent={'RemoteEvent', 'UnreliableRemoteEvent'}, OnServerEvent={'RemoteEvent', 'UnreliableRemoteEvent'},
        Focused={'TextBox'}, FocusLost={'TextBox'}, MessageOut={'LogService'}, ControlPointChanged={'Path2D'}, Chatted={'Chat'},
        SelectionGained={'GuiObject'}, SelectionLost={'GuiObject'},
        CoreGuiChangedSignal={'StarterGui'}, MoveToFinished={'Humanoid'}, Blocked={'Path'}, Unblocked={'Path'}, Played={'Sound'}, Paused={'Sound'},
        Resumed={'Sound'}, Stopped={'Sound'}, Ended={'Sound'}, Loaded={'Sound'},
    }
    local attachment = deps.roblox.CFrame and deps.roblox.Vector3 and Attachment.new(deps.roblox, {
        properties=properties, parents=parents, objects=objects,
        isA=function(obj, class) return methods.IsA(obj, class) end,
        typeof=function(value) return environment.typeof(value) end,
    }) or nil
    local groups = CollisionGroups.new({objects=objects, properties=properties,
        isA=function(obj, class) return methods.IsA(obj, class) end,
        onRename=function(a, b) emit(names[services.PhysicsService] .. ':RenameCollisionGroup(' .. args(a, b) .. ')') end,
        onUnregister=function(name) emit(names[services.PhysicsService] .. ':UnregisterCollisionGroup(' .. quote(name) .. ')') end})
    local function cameraAxisRatio(obj, key)
        local viewport = properties[obj].ViewportSize
        local width, height = viewport.X, viewport.Y
        assert(width > 0 and height > 0, 'camera viewport must be positive')
        if key == 'DiagonalFieldOfView' then return math.sqrt(width * width + height * height) / height end
        return math.max(width, height) / height
    end
    local createService
    local serviceNames = {
        Workspace=true, Players=true, ReplicatedStorage=true, ReplicatedFirst=true,
        ServerStorage=true, ServerScriptService=true, StarterPlayer=true, StarterPack=true,
        StarterGui=true, Lighting=true, SoundService=true, RunService=true, TweenService=true,
        UserInputService=true, GuiService=true, ContextActionService=true, LogService=true, HttpService=true, CollectionService=true,
        TeleportService=true, Debris=true, PhysicsService=true, Teams=true, PathfindingService=true, MaterialService=true, Chat=true, LocalizationService=true, Stats=true, TextService=true, MarketplaceService=true, DataStoreService=true,
    }
    local function make(class, explicit)
        serial += 1
        local obj = newproxy(true)
        local id = explicit or ('instance' .. serial)
        objects[obj], names[obj] = class, id
        properties[obj], children[obj], attributes[obj], connections[obj], tags[obj] = {Name = class, ClassName = class, Archivable = true}, {}, {}, {}, {}
        local prop = properties[obj]
        -- Lune's bundled reflection database provides class inheritance and
        -- default properties. The portable test adapter uses the small local
        -- hierarchy instead. Neither supplies Roblox service behaviour.
        local chain, seen, current = {}, {}, class
        while current and not seen[current] and #chain < 64 do
            seen[current] = true
            local info = classInfo(current)
            if info then table.insert(chain, info) end
            current = superclass(current)
        end
        for i = #chain, 1, -1 do
            local defaults = chain[i].DefaultProperties or {}
            for key, value in pairs(defaults) do
                local kind = type(value)
                if type(key) == 'string' and key ~= 'Parent' and key ~= 'ClassName' and key ~= 'Name'
                    and (kind == 'boolean' or kind == 'number' or kind == 'string' or kind == 'userdata') then
                    prop[key] = value
                end
            end
        end
        local parentClass = class
        local visited = {}
        while parentClass and not visited[parentClass] do
            visited[parentClass] = true
            if parentClass == 'BasePart' then
                if prop.Anchored == nil then prop.Anchored = false end
                if prop.CanCollide == nil then prop.CanCollide = true end
                if prop.CanQuery == nil then prop.CanQuery = true end
                if prop.CollisionGroup == nil then prop.CollisionGroup = 'Default' end
                if prop.Transparency == nil then prop.Transparency = 0 end
                if prop.Material == nil and deps.roblox.Enum then prop.Material = deps.roblox.Enum.Material.Plastic end
                if deps.roblox.Vector3 then
                    if prop.Size == nil then prop.Size = deps.roblox.Vector3.new(4, 1, 2) end
                    if prop.Position == nil then prop.Position = deps.roblox.Vector3.new(0, 0, 0) end
                    if prop.AssemblyLinearVelocity == nil then prop.AssemblyLinearVelocity = deps.roblox.Vector3.new(0, 0, 0) end
                    prop.Velocity = prop.AssemblyLinearVelocity
                    if prop.AssemblyAngularVelocity == nil then prop.AssemblyAngularVelocity = deps.roblox.Vector3.new(0, 0, 0) end
                    prop.RotVelocity = prop.AssemblyAngularVelocity
                end
                if deps.roblox.CFrame then
                    if prop.CFrame == nil then prop.CFrame = deps.roblox.CFrame.new(0, 0, 0) end
                    prop.Position = prop.CFrame.Position
                end
                break
            end
            parentClass = superclass(parentClass)
        end
        if prop.Value == nil then
            if class == 'StringValue' then prop.Value = ''
            elseif class == 'NumberValue' or class == 'IntValue' then prop.Value = 0
            elseif class == 'BoolValue' then prop.Value = false
            elseif class == 'Vector3Value' and deps.roblox.Vector3 then prop.Value = deps.roblox.Vector3.new(0, 0, 0)
            elseif class == 'CFrameValue' and deps.roblox.CFrame then prop.Value = deps.roblox.CFrame.new()
            elseif class == 'Color3Value' and deps.roblox.Color3 then prop.Value = deps.roblox.Color3.new(0, 0, 0) end
        end
        if class == 'Path' and deps.roblox.Enum then prop.Status = deps.roblox.Enum.PathStatus.NoPath end
        if class == 'Stats' then prop.MemoryTrackingEnabled = false end
        if class == 'UserInputService' then
            local samples = options.sensorSamples or {}
            prop.AccelerometerEnabled = samples.acceleration ~= nil
            prop.GyroscopeEnabled = samples.gravity ~= nil or samples.rotation ~= nil
        end
        if class == 'Sound' then
            if prop.Playing == nil then prop.Playing = false end
            if prop.TimePosition == nil then prop.TimePosition = 0 end
            prop.TimeLength, prop.IsLoaded = 0, false
            soundStartPositions[obj] = prop.TimePosition
        end
        if class == 'GuiService' then
            if prop.TouchControlsEnabled == nil then prop.TouchControlsEnabled = true end
            if prop.GuiNavigationEnabled == nil then prop.GuiNavigationEnabled = true end
            if prop.AutoSelectGuiEnabled == nil then prop.AutoSelectGuiEnabled = true end
        end
        if class == 'UserInputService' then
            if prop.MouseDeltaSensitivity == nil then prop.MouseDeltaSensitivity = 1 end
            if prop.MouseIconEnabled == nil then prop.MouseIconEnabled = true end
            if prop.MouseBehavior == nil and deps.roblox.Enum then prop.MouseBehavior = deps.roblox.Enum.MouseBehavior.Default end
        end
        if class == 'ScreenGui' and prop.IgnoreGuiInset == nil then prop.IgnoreGuiInset = false end
        if class == 'BillboardGui' and prop.DistanceStep == nil then prop.DistanceStep = 0 end
        if class == 'TextBox' then
            if prop.CursorPosition == nil then prop.CursorPosition = -1 end
            if prop.SelectionStart == nil then prop.SelectionStart = -1 end
        end
        if class == 'UICorner' and prop.CornerRadius == nil and deps.roblox.UDim then
            prop.CornerRadius = deps.roblox.UDim.new(0, 8)
        end
        if class == 'Workspace' then
            if prop.Gravity == nil then prop.Gravity = 196.2 end
            -- There is no Studio toolbox; its configurable insertion point starts at the origin.
            if prop.InsertPoint == nil and deps.roblox.Vector3 then prop.InsertPoint = deps.roblox.Vector3.new(0, 0, 0) end
        end
        if class == 'BallSocketConstraint' and prop.MaxFrictionTorque == nil then prop.MaxFrictionTorque = 0 end
        if class == 'Lighting' and prop.ClockTime == nil then prop.ClockTime = 14 end
        if class == 'Camera' then
            if prop.FieldOfView == nil then prop.FieldOfView = 70 end
            if prop.CFrame == nil and deps.roblox.CFrame then prop.CFrame = deps.roblox.CFrame.new() end
            if prop.ViewportSize == nil and deps.roblox.Vector2 then
                -- The mock has no client display; this explicit viewport is a
                -- configurable simulation, not a claim about the real client.
                local viewport = options.viewportSize or {800, 600}
                prop.ViewportSize = deps.roblox.Vector2.new(viewport[1], viewport[2])
            end
            prop.NearPlaneZ = -0.5
        end
        if class == 'Humanoid' then
            if prop.Sit == nil then prop.Sit = false end
            if prop.Jump == nil then prop.Jump = false end
            if prop.PlatformStand == nil then prop.PlatformStand = false end
            if deps.roblox.Vector3 then
                local zero = deps.roblox.Vector3.new(0, 0, 0)
                if prop.CameraOffset == nil then prop.CameraOffset = zero end
                if prop.WalkToPoint == nil then prop.WalkToPoint = zero end
                if prop.TargetPoint == nil then prop.TargetPoint = zero end
            end
            if deps.roblox.Enum then humanoidStates[obj] = deps.roblox.Enum.HumanoidStateType.Running end
            if prop.MaxHealth == nil then prop.MaxHealth = 100 end
            if prop.Health == nil then prop.Health = prop.MaxHealth end
            if prop.WalkSpeed == nil then prop.WalkSpeed = 16 end
            if prop.JumpPower == nil then prop.JumpPower = 50 end
            if prop.JumpHeight == nil then prop.JumpHeight = 7.2 end
            if prop.UseJumpPower == nil then prop.UseJumpPower = true end
            if prop.MoveDirection == nil and deps.roblox.Vector3 then
                prop.MoveDirection = deps.roblox.Vector3.new(0, 0, 0)
            end
        end
        local mt = getmetatable(obj)
        local definition = {
            __metatable = 'locked',
            __tostring = function() return properties[obj].Name end,
            __index = function(_, key)
                -- Sound.IsLoaded is a property; DataModel:IsLoaded is a method.
                if objects[obj] == 'Sound' and key == 'IsLoaded' then return properties[obj].IsLoaded end
                local method = methods[key]
                if method and not (objects[obj] == 'DataModel' and serviceNames[key]) then
                    local allowed = restrictedMethods[key]
                    if not allowed then return method end
                    for _, class in ipairs(allowed) do
                        if methods.IsA(obj, class) then return method end
                    end
                    return nil
                end
                if key == 'Parent' then return parents[obj] end
                local allowedSignals = classSignals[key]
                if allowedSignals then
                    for _, class in ipairs(allowedSignals) do
                        if methods.IsA(obj, class) then
                            if not connections[obj][key] then connections[obj][key] = signal() end
                            return connections[obj][key]
                        end
                    end
                    return nil
                end
                if key == 'Changed' or key == 'AttributeChanged' or key == 'ChildAdded' or key == 'ChildRemoved'
                    or key == 'DescendantAdded' or key == 'DescendantRemoving' or key == 'Destroying' or key == 'AncestryChanged'
                    or (key == 'Event' and objects[obj] == 'BindableEvent')
                    or (key == 'Completed' and methods.IsA(obj, 'TweenBase'))
                    or (objects[obj] == 'Humanoid' and (key == 'HealthChanged' or key == 'Died' or key == 'StateChanged')) then
                    if not connections[obj][key] then connections[obj][key] = signal() end
                    return connections[obj][key]
                end
                if (key == 'AbsoluteSize' or key == 'AbsolutePosition') and methods.IsA(obj, 'GuiObject')
                    and deps.roblox.Vector2 then
                    local Vector2 = deps.roblox.Vector2
                    local parent = parents[obj]
                    local parentSize, parentPosition = Vector2.new(0, 0), Vector2.new(0, 0)
                    if parent and methods.IsA(parent, 'GuiObject') then
                        parentSize, parentPosition = parent.AbsoluteSize, parent.AbsolutePosition
                    elseif parent and methods.IsA(parent, 'LayerCollector') then
                        local viewport = options.viewportSize or {800, 600}
                        parentSize = Vector2.new(viewport[1], viewport[2])
                    end
                    local size, position, anchor = properties[obj].Size, properties[obj].Position, properties[obj].AnchorPoint
                    if size and position and anchor then
                        local absoluteSize = Vector2.new(parentSize.X * size.X.Scale + size.X.Offset,
                            parentSize.Y * size.Y.Scale + size.Y.Offset)
                        if key == 'AbsoluteSize' then return absoluteSize end
                        return parentPosition + Vector2.new(parentSize.X * position.X.Scale + position.X.Offset,
                            parentSize.Y * position.Y.Scale + position.Y.Offset)
                            - Vector2.new(absoluteSize.X * anchor.X, absoluteSize.Y * anchor.Y)
                    end
                end
                if objects[obj] == 'Sound' and (key == 'IsPlaying' or key == 'IsPaused') then
                    if key == 'IsPlaying' then return properties[obj].Playing end
                    return not properties[obj].Playing
                end
                if attachment and attachment.keys[key] and objects[obj] == 'Attachment' then
                    return attachment.get(obj, key)
                end
                if objects[obj] == 'Camera' and (key == 'DiagonalFieldOfView' or key == 'MaxAxisFieldOfView') then
                    local tangent = math.tan(math.rad(properties[obj].FieldOfView) / 2) * cameraAxisRatio(obj, key)
                    return math.deg(2 * math.atan(tangent))
                end
                local value = properties[obj][key]
                if value ~= nil then return value end
                if objects[obj] == 'DataModel' and serviceNames[key] then
                    return createService(key, true)
                end
                if objects[obj] == 'Workspace' and key == 'Terrain' then
                    local terrain = make('Terrain')
                    properties[obj].Terrain = terrain
                    parents[terrain] = obj
                    table.insert(children[obj], terrain)
                    emit('local ' .. names[terrain] .. ' = ' .. id .. '.Terrain')
                    return terrain
                end
                if objects[obj] == 'Workspace' and key == 'CurrentCamera' and not connections[obj]['internal:cameraInitialized'] then
                    local camera = make('Camera')
                    properties[camera].Name = 'Camera'
                    properties[obj].CurrentCamera = camera
                    parents[camera] = obj
                    table.insert(children[obj], camera)
                    connections[obj]['internal:cameraInitialized'] = true
                    emit('local ' .. names[camera] .. ' = ' .. id .. '.CurrentCamera')
                    return camera
                end
                if objects[obj] == 'Players' and key == 'LocalPlayer' then
                    if options.serverMode then return nil end
                    local player = make('Player')
                    properties[player].Name = options.localPlayerName or 'Player'
                    -- This is a synthetic fixture ID, not an observed Roblox account.
                    properties[player].UserId = options.localPlayerUserId or 1000000000000
                    -- A configured mock locale, not the real account's settings.
                    properties[player].LocaleId = options.localeId or 'en-us'
                    properties[obj].LocalPlayer = player
                    parents[player] = obj
                    table.insert(children[obj], player)
                    emit('local ' .. names[player] .. ' = ' .. id .. '.LocalPlayer')
                    local playerGui = make('PlayerGui')
                    parents[playerGui] = player
                    table.insert(children[player], playerGui)
                    emit('local ' .. names[playerGui] .. ' = ' .. names[player] .. ':WaitForChild("PlayerGui")')
                    return player
                end
                for _, child in ipairs(children[obj]) do
                    if properties[child].Name == key then return child end
                end
                return nil
            end,
            __newindex = function(_, key, value)
                if key == 'ClassName' then error('ClassName is read only', 2) end
                if objects[obj] == 'Camera' and (key == 'DiagonalFieldOfView' or key == 'MaxAxisFieldOfView') then
                    assert(type(value) == 'number' and value == value and math.abs(value) < math.huge, 'field of view must be finite')
                    local previous = prop.FieldOfView
                    local tangent = math.tan(math.rad(math.clamp(value, 1, 120)) / 2) / cameraAxisRatio(obj, key)
                    local vertical = math.clamp(math.deg(2 * math.atan(tangent)), 1, 120)
                    if previous == vertical then return end
                    prop.FieldOfView = vertical
                    emit(id .. '[' .. quote(key) .. '] = ' .. quote(value))
                    if connections[obj].Changed then fireSignal(connections[obj].Changed, key) end
                    local changed = connections[obj]['property:' .. key]
                    if changed then fireSignal(changed) end
                    if connections[obj].Changed then fireSignal(connections[obj].Changed, 'FieldOfView') end
                    changed = connections[obj]['property:FieldOfView']
                    if changed then fireSignal(changed) end
                    return
                end
                if attachment and attachment.keys[key] and objects[obj] == 'Attachment' then
                    local old = attachment.get(obj, key)
                    attachment.set(obj, key, value)
                    if old ~= attachment.get(obj, key) then
                        emit(id .. '[' .. quote(key) .. '] = ' .. quote(value))
                        if connections[obj].Changed then fireSignal(connections[obj].Changed, key) end
                        local changed = connections[obj]['property:' .. key]
                        if changed then fireSignal(changed) end
                    end
                    return
                end
                local signalClasses = classSignals[key]
                if signalClasses then
                    for _, class in ipairs(signalClasses) do
                        if methods.IsA(obj, class) then error(key .. ' is read only', 2) end
                    end
                end
                if (objects[obj] == 'Translator' and key == 'LocaleId')
                    or (objects[obj] == 'Player' and key == 'LocaleId')
                    or (objects[obj] == 'Stats' and key == 'MemoryTrackingEnabled')
                    or (objects[obj] == 'DataStorePages' and key == 'IsFinished')
                    or (objects[obj] == 'DataStoreKeyInfo' and (key == 'Version' or key == 'CreatedTime' or key == 'UpdatedTime'))
                    or (objects[obj] == 'Humanoid' and key == 'MoveDirection')
                    or (objects[obj] == 'Path' and key == 'Status')
                    or (objects[obj] == 'Sound' and (key == 'TimeLength' or key == 'IsLoaded' or key == 'IsPlaying' or key == 'IsPaused'))
                    or (objects[obj] == 'Camera' and (key == 'NearPlaneZ' or key == 'ViewportSize'))
                    or (objects[obj] == 'Workspace' and key == 'Terrain')
                    or (methods.IsA(obj, 'TweenBase') and (key == 'PlaybackState' or key == 'TweenInfo' or key == 'Instance'))
                    or (methods.IsA(obj, 'GuiObject') and (key == 'AbsoluteSize' or key == 'AbsolutePosition')) then
                    error(key .. ' is read only', 2)
                end
                if objects[obj] == 'Workspace' and key == 'CurrentCamera' then
                    if value ~= nil and (not objects[value] or objects[value] ~= 'Camera') then
                        error('CurrentCamera must be a Camera or nil', 2)
                    end
                    connections[obj]['internal:cameraInitialized'] = true
                end
                if objects[obj] == 'Camera' and key == 'CameraSubject' and value ~= nil and not objects[value] then
                    error('CameraSubject must be an Instance or nil', 2)
                end
                if key == 'Parent' and destroyed[obj] and value ~= nil then
                    error('Parent is locked after Destroy', 2)
                end
                if key == 'Parent' then
                    if value ~= nil and not objects[value] then error('Parent must be an Instance or nil', 2) end
                    local p = value
                    while p do
                        if p == obj then error('cannot create cyclic ancestry', 2) end
                        p = parents[p]
                    end
                    local old = parents[obj]
                    if old == value then return end
                    local descendants = {}
                    subtree(obj, descendants)
                    local oldAncestors = ancestry(old)
                    local newAncestors = ancestry(value)
                    local wasInDataModel = inDataModel(obj)
                    -- DescendantRemoving is raised while the old ancestry is still visible.
                    fireDescendants(oldAncestors, descendants, 'DescendantRemoving')
                    if parents[obj] ~= old then return end
                    if old then
                        local index = table.find(children[old], obj)
                        if index then table.remove(children[old], index) end
                    end
                    parents[obj] = value
                    if value then table.insert(children[value], obj) end
                    emit(id .. '.Parent = ' .. quote(value))
                    local isInDataModel = inDataModel(obj)
                    if wasInDataModel ~= isInDataModel then fireTagMembership(descendants, isInDataModel) end
                    if old and connections[old].ChildRemoved then fireSignal(connections[old].ChildRemoved, obj) end
                    if value and connections[value].ChildAdded then fireSignal(connections[value].ChildAdded, obj) end
                    fireDescendants(newAncestors, descendants, 'DescendantAdded')
                    fireAncestry(obj)
                else
                    assert(type(key) == 'string', 'property name must be a string')
                    local descriptor, hasDescriptors = propertyDescriptor(objects[obj], key)
                    local callbackProperty = objects[obj] == 'BindableFunction' and key == 'OnInvoke'
                    if hasDescriptors and not descriptor and not callbackProperty and properties[obj][key] == nil then
                        error(key .. ' is not a valid property of ' .. objects[obj], 2)
                    end
                    if descriptor then
                        if descriptor.Scriptability == 'Read' or (descriptor.Tags and table.find(descriptor.Tags, 'ReadOnly')) then
                            error(key .. ' is read only', 2)
                        end
                        local datatype = descriptor.Datatype
                        local enumName = string.match(datatype, '^Enum%.(.+)$')
                        if datatype == 'Ref' then
                            assert(value == nil or objects[value], key .. ' expects an Instance or nil')
                        elseif enumName then
                            assert(value ~= nil and deps.typeof(value) == 'EnumItem' and deps.roblox.Enum
                                and value.EnumType == deps.roblox.Enum[enumName], key .. ' expects ' .. datatype)
                        elseif datatype == 'Bool' then
                            assert(type(value) == 'boolean', key .. ' expects a boolean')
                        elseif datatype == 'String' or datatype == 'BinaryString' or datatype == 'ProtectedString' then
                            assert(type(value) == 'string', key .. ' expects a string')
                        elseif datatype == 'Float32' or datatype == 'Float64' or datatype == 'Int32' or datatype == 'Int64' then
                            assert(type(value) == 'number', key .. ' expects a number')
                        elseif datatype == 'Vector2' or datatype == 'Vector3' or datatype == 'CFrame' or datatype == 'Color3'
                            or datatype == 'UDim' or datatype == 'UDim2' or datatype == 'NumberRange'
                            or datatype == 'NumberSequence' or datatype == 'ColorSequence' or datatype == 'Rect'
                            or datatype == 'BrickColor' or datatype == 'PhysicalProperties' or datatype == 'Font' then
                            assert((datatype == 'PhysicalProperties' and value == nil) or environment.typeof(value) == datatype,
                                key .. ' expects ' .. datatype)
                        end
                    end
                    if objects[obj] == 'BindableFunction' and key == 'OnInvoke'
                        and value ~= nil and type(value) ~= 'function' then
                        error('OnInvoke must be a function or nil', 2)
                    end
                    if (key == 'Attachment0' or key == 'Attachment1') and methods.IsA(obj, 'Constraint')
                        and value ~= nil and (not objects[value] or not methods.IsA(value, 'Attachment')) then
                        error(key .. ' must be an Attachment or nil', 2)
                    end
                    if (key == 'Part0' or key == 'Part1') and (methods.IsA(obj, 'JointInstance')
                        or methods.IsA(obj, 'WeldConstraint')) and value ~= nil
                        and (not objects[value] or not methods.IsA(value, 'BasePart')) then
                        error(key .. ' must be a BasePart or nil', 2)
                    end
                    if key == 'CollisionGroup' and methods.IsA(obj, 'BasePart') then groups.requireGroup(value) end
                    if objects[obj] == 'GuiService' and key == 'SelectedObject' and value ~= nil
                        and (not objects[value] or not methods.IsA(value, 'GuiObject')) then
                        error('SelectedObject must be a GuiObject or nil', 2)
                    end
                    if objects[obj] == 'Humanoid' and key == 'WalkToPart' and value ~= nil
                        and (not objects[value] or not methods.IsA(value, 'BasePart')) then
                        error('WalkToPart must be a BasePart or nil', 2)
                    end
                    if objects[obj] == 'ObjectValue' and key == 'Value' and value ~= nil and not objects[value] then
                        error('Value must be an Instance or nil', 2)
                    end
                    if key == 'PrimaryPart' and methods.IsA(obj, 'Model') and value ~= nil
                        and (not objects[value] or not methods.IsA(value, 'BasePart')) then
                        error('PrimaryPart must be a BasePart or nil', 2)
                    end
                    local current = properties[obj][key]
                    -- Enforce the scalar defaults we model. This is not a full
                    -- Roblox property database and unknown properties remain
                    -- outside the model's fidelity guarantees.
                    local expected = type(current)
                    if (expected == 'boolean' or expected == 'number' or expected == 'string')
                        and type(value) ~= expected then
                        error(key .. ' expects ' .. expected, 2)
                    end
                    local expectedType = current ~= nil and environment.typeof(current) or nil
                    local strictTypes = {Vector2=true, Vector3=true, CFrame=true, Color3=true,
                        UDim=true, UDim2=true, EnumItem=true}
                    if strictTypes[expectedType] then
                        if environment.typeof(value) ~= expectedType then
                            error(key .. ' expects ' .. expectedType, 2)
                        end
                        if expectedType == 'EnumItem' and current.EnumType ~= value.EnumType then
                            error(key .. ' expects an item of the same enum', 2)
                        end
                    end
                    local requestedValue = value
                    if objects[obj] == 'Sound' and key == 'TimePosition' then
                        assert(type(value) == 'number' and value == value and value >= 0 and value < math.huge,
                            'TimePosition must be a nonnegative finite number')
                        soundStartPositions[obj] = value
                    end
                    if (key == 'Transparency' and (methods.IsA(obj, 'BasePart') or methods.IsA(obj, 'Decal')))
                        or (methods.IsA(obj, 'GuiObject') and (key == 'BackgroundTransparency' or
                            ((objects[obj] == 'ImageLabel' or objects[obj] == 'ImageButton') and key == 'ImageTransparency') or
                            ((objects[obj] == 'TextLabel' or objects[obj] == 'TextButton' or objects[obj] == 'TextBox')
                                and (key == 'TextTransparency' or key == 'TextStrokeTransparency')))) then
                        value = math.clamp(value, 0, 1)
                    end
                    if objects[obj] == 'Camera' and key == 'FieldOfView' then
                        value = math.clamp(value, 1, 120)
                    end
                    if objects[obj] == 'Lighting' and key == 'ClockTime' then
                        if value ~= value or value == math.huge or value == -math.huge then
                            error('ClockTime must be finite', 2)
                        end
                        value %= 24
                    end
                    if objects[obj] == 'IntValue' and key == 'Value' then
                        if value ~= value or value == math.huge or value == -math.huge then
                            error('Value must be finite', 2)
                        end
                        value = math.modf(value)
                    end
                    if objects[obj] == 'Humanoid' and key == 'Health' then
                        value = math.clamp(value, 0, math.max(0, prop.MaxHealth))
                    end
                    if current == value then return end
                    if objects[obj] == 'Humanoid' and (key == 'WalkToPoint' or key == 'WalkToPart') and humanoidWalks[obj] then
                        scheduler.task.cancel(humanoidWalks[obj])
                        humanoidWalks[obj] = nil
                    end
                    properties[obj][key] = value
                    if objects[obj] == 'GuiService' and key == 'SelectedObject' then
                        if current and connections[current].SelectionLost then fireSignal(connections[current].SelectionLost) end
                        if value and properties[obj][key] == value and connections[value].SelectionGained then fireSignal(connections[value].SelectionGained) end
                    end
                    if objects[obj] == 'Camera' and key == 'CameraType' and deps.roblox.Enum
                        and current == deps.roblox.Enum.CameraType.Scriptable and value ~= current then
                        cameraRolls[obj] = nil
                    end
                    local coupledKey, coupledChanged
                    if deps.roblox.CFrame and methods.IsA(obj, 'BasePart') then
                        if key == 'Position' and prop.CFrame then
                            local frame = prop.CFrame + (value - prop.CFrame.Position)
                            coupledKey, coupledChanged = 'CFrame', frame ~= prop.CFrame
                            prop.CFrame = frame
                        elseif key == 'CFrame' then
                            local position = value.Position
                            coupledKey, coupledChanged = 'Position', position ~= prop.Position
                            prop.Position = position
                        elseif key == 'AssemblyLinearVelocity' then
                            coupledKey, coupledChanged = 'Velocity', value ~= prop.Velocity
                            prop.Velocity = value
                        elseif key == 'Velocity' then
                            coupledKey, coupledChanged = 'AssemblyLinearVelocity', value ~= prop.AssemblyLinearVelocity
                            prop.AssemblyLinearVelocity = value
                        elseif key == 'AssemblyAngularVelocity' then
                            coupledKey, coupledChanged = 'RotVelocity', value ~= prop.RotVelocity
                            prop.RotVelocity = value
                        elseif key == 'RotVelocity' then
                            coupledKey, coupledChanged = 'AssemblyAngularVelocity', value ~= prop.AssemblyAngularVelocity
                            prop.AssemblyAngularVelocity = value
                        end
                    end
                    emit(id .. '[' .. quote(key) .. '] = ' .. quote(requestedValue))
                    if coupledChanged then
                        if connections[obj].Changed then fireSignal(connections[obj].Changed, coupledKey) end
                        local changed = connections[obj]['property:' .. coupledKey]
                        if changed then fireSignal(changed) end
                    end
                    if objects[obj] == 'BindableFunction' and key == 'OnInvoke' and value ~= nil
                        and connections[obj]['internal:OnInvoke'] then
                        fireSignal(connections[obj]['internal:OnInvoke'])
                    end
                    if objects[obj] == 'Humanoid' and key == 'Health' then
                        if connections[obj].HealthChanged then fireSignal(connections[obj].HealthChanged, value) end
                        if value <= 0 and current > 0 and connections[obj].Died then fireSignal(connections[obj].Died) end
                    end
                end
                if connections[obj].Changed then
                    local valueClass, visited = objects[obj], {}
                    while valueClass and valueClass ~= 'ValueBase' and not visited[valueClass] do
                        visited[valueClass] = true
                        valueClass = superclass(valueClass)
                    end
                    if valueClass == 'ValueBase' and key == 'Value' then
                        fireSignal(connections[obj].Changed, value)
                    else
                        fireSignal(connections[obj].Changed, key)
                    end
                end
                local changed = connections[obj]['property:' .. tostring(key)]
                if changed then fireSignal(changed) end
            end,
        }
        for key, value in pairs(definition) do mt[key] = value end
        return obj
    end
    function methods:IsA(class)
        assert(type(class) == 'string', 'class name must be a string')
        local own, visited = objects[self], {}
        while own and not visited[own] do
            visited[own] = true
            if own == class then return true end
            if own == 'Instance' then break end
            own = superclass(own) or 'Instance'
        end
        return false
    end
    function methods:GetChildren() return table.clone(children[self]) end
    function methods:GetDescendants()
        local result = {}
        local function visit(obj)
            for _, child in ipairs(children[obj]) do
                table.insert(result, child)
                visit(child)
            end
        end
        visit(self)
        return result
    end
    function methods:IsDescendantOf(ancestor)
        assert(objects[ancestor], 'argument must be an Instance')
        local current = parents[self]
        while current do
            if current == ancestor then return true end
            current = parents[current]
        end
        return false
    end
    function methods:IsAncestorOf(descendant)
        assert(objects[descendant], 'argument must be an Instance')
        return methods.IsDescendantOf(descendant, self)
    end
    function methods:GetFullName()
        local parts, current = {}, self
        while current do
            table.insert(parts, 1, properties[current].Name)
            current = parents[current]
        end
        return table.concat(parts, '.')
    end
    function methods:FindFirstChildOfClass(class)
        for _, child in ipairs(children[self]) do
            if objects[child] == class then return child end
        end
        return nil
    end
    function methods:FindFirstChildWhichIsA(class, recursive)
        for _, child in ipairs(children[self]) do
            if methods.IsA(child, class) then return child end
            if recursive then
                local found = methods.FindFirstChildWhichIsA(child, class, true)
                if found then return found end
            end
        end
        return nil
    end
    function methods:FindFirstAncestor(name)
        local current = parents[self]
        while current do
            if properties[current].Name == name then return current end
            current = parents[current]
        end
        return nil
    end
    function methods:FindFirstAncestorOfClass(class)
        assert(type(class) == 'string', 'class name must be a string')
        local current = parents[self]
        while current do
            if objects[current] == class then return current end
            current = parents[current]
        end
        return nil
    end
    function methods:FindFirstAncestorWhichIsA(class)
        assert(type(class) == 'string', 'class name must be a string')
        local current = parents[self]
        while current do
            if methods.IsA(current, class) then return current end
            current = parents[current]
        end
        return nil
    end
    function methods:FindFirstChild(name, recursive)
        for _, child in ipairs(children[self]) do
            if properties[child].Name == name then return child end
            if recursive then local found = methods.FindFirstChild(child, name, true); if found then return found end end
        end
        return nil
    end
    function methods:WaitForChild(name, timeout)
        assert(type(name) == 'string', 'child name must be a string')
        if timeout ~= nil then
            assert(type(timeout) == 'number' and timeout == timeout and timeout ~= math.huge and timeout ~= -math.huge,
                'timeout must be a finite number')
        end
        local child = methods.FindFirstChild(self, name)
        if child then return child end
        if timeout and timeout <= 0 then return nil end
        if timeout == nil then
            repeat
                child = self.ChildAdded:Wait()
            until properties[child] and properties[child].Name == name and parents[child] == self
            return child
        end
        local waiting = coroutine.running()
        local done, connection, timer = false, nil, nil
        connection = self.ChildAdded:Connect(function(added)
            if not done and properties[added].Name == name and parents[added] == self then
                done = true
                connection:Disconnect()
                scheduler.task.cancel(timer)
                scheduler.resumeWaiter(waiting, added)
            end
        end)
        timer = scheduler.task.delay(timeout, function()
            if not done then
                done = true
                connection:Disconnect()
                scheduler.resumeWaiter(waiting, nil)
            end
        end)
        return scheduler.waitSignal()
    end
    function methods:GetPropertyChangedSignal(name)
        local key = 'property:' .. name
        if not connections[self][key] then connections[self][key] = signal() end
        return connections[self][key]
    end
    local attributeTypes = {boolean=true, number=true, string=true, Vector2=true, Vector3=true,
        CFrame=true, Color3=true, UDim=true, UDim2=true, BrickColor=true, NumberRange=true,
        NumberSequence=true, ColorSequence=true, Rect=true, Font=true}
    local function validateAttributeName(name)
        assert(type(name) == 'string' and #name > 0 and #name <= 100
            and string.match(name, '^[%w_%.%-%/]+$') and string.sub(name, 1, 3) ~= 'RBX',
            'invalid attribute name')
    end
    function methods:SetAttribute(name, value)
        validateAttributeName(name)
        if value ~= nil then
            assert(attributeTypes[environment.typeof(value)], 'unsupported attribute value type')
        end
        if attributes[self][name] == value then return end
        attributes[self][name] = value
        emit(names[self] .. ':SetAttribute(' .. args(name, value) .. ')')
        if connections[self].AttributeChanged then fireSignal(connections[self].AttributeChanged, name) end
        local changed = connections[self]['attribute:' .. name]
        if changed then fireSignal(changed) end
    end
    function methods:GetAttribute(name)
        assert(type(name) == 'string', 'attribute name must be a string')
        return attributes[self][name]
    end
    function methods:GetAttributes() return table.clone(attributes[self]) end
    function methods:GetAttributeChangedSignal(name)
        assert(type(name) == 'string', 'attribute name must be a string')
        local key = 'attribute:' .. name
        if not connections[self][key] then connections[self][key] = signal() end
        return connections[self][key]
    end
    local function destroyRecursive(obj)
        if destroyed[obj] then return end
        destroyed[obj] = true
        humanoidMoveInputs[obj] = nil
        predictionModes[obj] = nil
        localizationEntries[obj] = nil
        translatorSources[obj] = nil
        local guiServiceInstance = services.GuiService
        if guiServiceInstance and properties[guiServiceInstance].SelectedObject == obj then
            guiServiceInstance.SelectedObject = nil
        end
        if humanoidWalks[obj] then
            scheduler.task.cancel(humanoidWalks[obj])
            humanoidWalks[obj] = nil
        end
        if focusedTextBox == obj then
            focusedTextBox = nil
            if connections[obj].FocusLost then fireSignal(connections[obj].FocusLost, false) end
        end
        if tween then tween.onDestroy(obj) end
        if connections[obj].Destroying then fireSignal(connections[obj].Destroying) end
        for _, child in ipairs(table.clone(children[obj])) do destroyRecursive(child) end
        local parent = parents[obj]
        if parent then
            fireDescendants(ancestry(parent), {obj}, 'DescendantRemoving')
            local index = table.find(children[parent], obj)
            if index then table.remove(children[parent], index) end
            local wasInDataModel = inDataModel(obj)
            parents[obj] = nil
            if wasInDataModel then fireTagMembership({obj}, false) end
            if connections[parent].ChildRemoved then fireSignal(connections[parent].ChildRemoved, obj) end
            fireAncestry(obj)
        end
        for _, sig in pairs(connections[obj]) do
            local state = signalState[sig]
            if state then
                for _, connection in ipairs(state.listeners) do disconnect(connection) end
            end
        end
    end
    function methods:Destroy()
        if destroyed[self] then return end
        emit(names[self] .. ':Destroy()')
        destroyRecursive(self)
    end
    function methods:ClearAllChildren()
        assert(objects[self], 'ClearAllChildren expects an Instance')
        emit(names[self] .. ':ClearAllChildren()')
        for _, child in ipairs(table.clone(children[self])) do
            if parents[child] == self then destroyRecursive(child) end
        end
    end
    function methods:Clone()
        if not properties[self].Archivable or destroyed[self] then return nil end
        local map = {}
        local function copyTree(original, path)
            if not properties[original].Archivable then return nil end
            local copy = make(objects[original], path)
            map[original] = copy
            -- The instance's metamethods close over its original property
            -- table; preserve that identity when copying the source values.
            table.clear(properties[copy])
            for key, value in pairs(properties[original]) do properties[copy][key] = value end
            humanoidStates[copy] = humanoidStates[original]
            if humanoidStateEnabled[original] then
                humanoidStateEnabled[copy] = table.clone(humanoidStateEnabled[original])
            end
            modelPivots[copy] = modelPivots[original]
            modelScales[copy] = modelScales[original]
            cameraRolls[copy] = cameraRolls[original]
            soundStartPositions[copy] = soundStartPositions[original]
            if rotationCurves and objects[original] == 'RotationCurve' then rotationCurves.copy(original, copy) end
            if paths2d and objects[original] == 'Path2D' then paths2d.copy(original, copy) end
            if objects[original] == 'LocalizationTable' and localizationEntries[original] then
                local entries = {}
                for i, entry in ipairs(localizationEntries[original]) do
                    entries[i] = table.clone(entry); entries[i].Values = table.clone(entry.Values)
                end
                localizationEntries[copy] = entries
            end
            attributes[copy] = table.clone(attributes[original])
            tags[copy] = table.clone(tags[original])
            local index = 0
            for _, child in ipairs(children[original]) do
                if properties[child].Archivable then
                    index += 1
                    local childCopy = copyTree(child, names[copy] .. ':GetChildren()[' .. index .. ']')
                    parents[childCopy] = copy
                    table.insert(children[copy], childCopy)
                end
            end
            return copy
        end
        local copy = copyTree(self)
        for _, cloned in pairs(map) do
            for key, value in pairs(properties[cloned]) do
                if (type(value) == 'userdata' or type(value) == 'table') and map[value] then
                    properties[cloned][key] = map[value]
                end
            end
        end
        emit('local ' .. names[copy] .. ' = ' .. names[self] .. ':Clone()')
        return copy
    end
    function methods:GetBoundingBox()
        assert(methods.IsA(self, 'Model'), 'GetBoundingBox is only available on Model')
        local CFrame, Vector3 = deps.roblox.CFrame, deps.roblox.Vector3
        if not CFrame or not Vector3 then error('CFrame and Vector3 are required for bounding boxes', 2) end
        local primary = properties[self].PrimaryPart
        local orientation = primary and properties[primary].CFrame.Rotation or CFrame.new()
        local minX, minY, minZ = math.huge, math.huge, math.huge
        local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
        local found = false
        for _, item in ipairs(methods.GetDescendants(self)) do
            if methods.IsA(item, 'BasePart') then
                local frame, size = properties[item].CFrame, properties[item].Size
                if frame and size then
                    found = true
                    -- Transform all eight corners into the primary part's rotation
                    -- space before measuring, not merely the centers of the parts.
                    for _, sx in ipairs({-0.5, 0.5}) do
                        for _, sy in ipairs({-0.5, 0.5}) do
                            for _, sz in ipairs({-0.5, 0.5}) do
                                local corner = frame:PointToWorldSpace(Vector3.new(size.X * sx, size.Y * sy, size.Z * sz))
                                local p = orientation:PointToObjectSpace(corner)
                                minX, minY, minZ = math.min(minX, p.X), math.min(minY, p.Y), math.min(minZ, p.Z)
                                maxX, maxY, maxZ = math.max(maxX, p.X), math.max(maxY, p.Y), math.max(maxZ, p.Z)
                            end
                        end
                    end
                end
            end
        end
        if not found then return CFrame.new(), Vector3.new(0, 0, 0) end
        local center = Vector3.new((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2)
        return orientation * CFrame.new(center), Vector3.new(maxX - minX, maxY - minY, maxZ - minZ)
    end
    function methods:Create(target, info, goals)
        assert(objects[self] == 'TweenService' and tween, 'TweenService is unavailable')
        local obj = tween.create(target, info, goals)
        local entries = {}
        for key, value in pairs(goals) do table.insert(entries, '[' .. quote(key) .. '] = ' .. quote(value)) end
        table.sort(entries)
        local infoText = 'TweenInfo.new(' .. args(info.Time, info.EasingStyle, info.EasingDirection,
            info.RepeatCount, info.Reverses, info.DelayTime) .. ')'
        emit('local ' .. names[obj] .. ' = ' .. names[self] .. ':Create(' .. quote(target) .. ', '
            .. infoText .. ', {' .. table.concat(entries, ', ') .. '})')
        return obj
    end
    function methods:GetValue(alpha, style, direction)
        assert(objects[self] == 'TweenService' and tween, 'TweenService is unavailable')
        return tween.getValue(alpha, style, direction)
    end
    function methods:SmoothDamp(current, target, velocity, smoothTime, maxSpeed, dt)
        assert(objects[self] == 'TweenService' and tween, 'TweenService is unavailable')
        return tween.smoothDamp(current, target, velocity, smoothTime, maxSpeed, dt)
    end
    function methods:Play()
        assert(objects[self] == 'Sound' or (methods.IsA(self, 'TweenBase') and tween), 'Play is unavailable')
        emit(names[self] .. ':Play()')
        if objects[self] == 'Sound' then
            -- Logical transport only: assets are never loaded or rendered.
            self.TimePosition = soundStartPositions[self] or 0
            self.Playing = true
            if connections[self].Played then fireSignal(connections[self].Played) end
            return
        end
        assert(methods.IsA(self, 'TweenBase') and tween, 'Play is unavailable')
        tween.play(self)
    end
    function methods:Pause()
        assert(objects[self] == 'Sound' or (methods.IsA(self, 'TweenBase') and tween), 'Pause is unavailable')
        emit(names[self] .. ':Pause()')
        if objects[self] == 'Sound' then
            if not self.Playing then return end
            self.Playing = false
            if connections[self].Paused then fireSignal(connections[self].Paused) end
            return
        end
        assert(methods.IsA(self, 'TweenBase') and tween, 'Pause is unavailable')
        tween.pause(self)
    end
    function methods:Stop()
        assert(objects[self] == 'Sound', 'Stop is only available on Sound')
        emit(names[self] .. ':Stop()')
        self.Playing = false
        self.TimePosition = 0
        if connections[self].Stopped then fireSignal(connections[self].Stopped) end
    end
    function methods:Resume()
        assert(objects[self] == 'Sound', 'Resume is only available on Sound')
        emit(names[self] .. ':Resume()')
        self.Playing = true
        if connections[self].Resumed then fireSignal(connections[self].Resumed) end
    end
    function methods:Cancel()
        assert(methods.IsA(self, 'TweenBase') and tween, 'Cancel is unavailable')
        emit(names[self] .. ':Cancel()')
        tween.cancel(self)
    end
    function methods:GetMass()
        assert(methods.IsA(self, 'BasePart'), 'GetMass expects a BasePart')
        local prop = properties[self]
        local shapeFactor
        if methods.IsA(self, 'Part') then
            local partShape = prop.Shape
            if not partShape or (deps.roblox.Enum and partShape == deps.roblox.Enum.PartType.Block) then
                shapeFactor = 1
            elseif deps.roblox.Enum and partShape == deps.roblox.Enum.PartType.Ball then
                shapeFactor = math.pi / 6
            elseif deps.roblox.Enum and partShape == deps.roblox.Enum.PartType.Cylinder then
                shapeFactor = math.pi / 4
            else
                error('mass for this part shape is not implemented', 2)
            end
        elseif objects[self] == 'WedgePart' then
            shapeFactor = 0.5
        else
            error('mass for this BasePart class is not implemented', 2)
        end
        local physical = prop.CustomPhysicalProperties
        if not physical then
            assert(deps.roblox.PhysicalProperties and prop.Material, 'material density is unavailable')
            physical = deps.roblox.PhysicalProperties.new(prop.Material)
        end
        local size = prop.Size
        return size.X * size.Y * size.Z * shapeFactor * physical.Density
    end
    function methods:GetJoints()
        assert(methods.IsA(self, 'BasePart') and joints, 'GetJoints expects a BasePart')
        return joints.getJoints(self)
    end
    function methods:GetConnectedParts(recursive)
        assert(methods.IsA(self, 'BasePart') and joints, 'GetConnectedParts expects a BasePart')
        return joints.connected(self, recursive)
    end
    function methods:Raycast(origin, direction, params)
        assert(methods.IsA(self, 'WorldRoot') and spatial, 'Raycast is unavailable')
        return spatial.raycast(self, origin, direction, params)
    end
    function methods:GetPartBoundsInBox(frame, size, params)
        assert(methods.IsA(self, 'WorldRoot') and spatial, 'GetPartBoundsInBox is unavailable')
        return spatial.boundsInBox(self, frame, size, params)
    end
    function methods:GetPartBoundsInRadius(center, radius, params)
        assert(methods.IsA(self, 'WorldRoot') and spatial, 'GetPartBoundsInRadius is unavailable')
        return spatial.boundsInRadius(self, center, radius, params)
    end
    function methods:GetPartsInPart(part, params)
        assert(methods.IsA(self, 'WorldRoot') and spatial, 'GetPartsInPart is unavailable')
        return spatial.partsInPart(self, part, params)
    end
    function methods:GetExtentsSize()
        local _, size = methods.GetBoundingBox(self)
        return size
    end
    function methods:GetPivot()
        assert(methods.IsA(self, 'PVInstance'), 'GetPivot is only available on PVInstance')
        if methods.IsA(self, 'BasePart') then return properties[self].CFrame end
        if methods.IsA(self, 'Model') then
            local primary = properties[self].PrimaryPart
            if primary then return properties[primary].CFrame end
            if modelPivots[self] then return modelPivots[self] end
            local frame = methods.GetBoundingBox(self)
            return frame
        end
        error('pivot not implemented for this PVInstance', 2)
    end
    function methods:PivotTo(target)
        assert(methods.IsA(self, 'PVInstance'), 'PivotTo is only available on PVInstance')
        assert(environment.typeof(target) == 'CFrame', 'PivotTo expects a CFrame')
        if methods.IsA(self, 'BasePart') then self.CFrame = target; return end
        assert(methods.IsA(self, 'Model'), 'pivot not implemented for this PVInstance')
        local old = methods.GetPivot(self)
        local transform = target * old:Inverse()
        local descendants = methods.GetDescendants(self)
        -- Snapshot target transforms before invoking any change callbacks.
        local changes = {}
        for _, obj in ipairs(descendants) do
            if methods.IsA(obj, 'BasePart') then
                table.insert(changes, {obj, transform * properties[obj].CFrame})
            elseif methods.IsA(obj, 'Model') and modelPivots[obj] then
                modelPivots[obj] = transform * modelPivots[obj]
            end
        end
        modelPivots[self] = target
        for _, change in ipairs(changes) do change[1].CFrame = change[2] end
    end
    function methods:TranslateBy(offset)
        assert(methods.IsA(self, 'Model') and environment.typeof(offset) == 'Vector3', 'TranslateBy expects a Vector3')
        methods.PivotTo(self, methods.GetPivot(self) + offset)
    end
    function methods:AddPersistentPlayer(player)
        assert(methods.IsA(self, 'Model') and objects[player] == 'Player' and not destroyed[player], 'expected a Player')
        if not persistentPlayers[self] then persistentPlayers[self] = {} end
        persistentPlayers[self][player] = true
        emit(names[self] .. ':AddPersistentPlayer(' .. quote(player) .. ')')
    end
    function methods:RemovePersistentPlayer(player)
        assert(methods.IsA(self, 'Model') and objects[player] == 'Player', 'expected a Player')
        if persistentPlayers[self] then persistentPlayers[self][player] = nil end
        emit(names[self] .. ':RemovePersistentPlayer(' .. quote(player) .. ')')
    end
    function methods:GetPersistentPlayers()
        assert(methods.IsA(self, 'Model'), 'GetPersistentPlayers is only available on Model')
        -- This mock has client semantics: only the local player is observable.
        local player = services.Players and properties[services.Players].LocalPlayer
        if player and not destroyed[player] and persistentPlayers[self] and persistentPlayers[self][player] then return {player} end
        return {}
    end
    function methods:GetScale()
        assert(methods.IsA(self, 'Model'), 'GetScale is only available on Model')
        return modelScales[self] or 1
    end
    function methods:ScaleTo(scale)
        assert(methods.IsA(self, 'Model'), 'ScaleTo is only available on Model')
        assert(type(scale) == 'number' and scale > 0 and scale == scale and scale < math.huge,
            'scale must be a positive finite number')
        local ratio = scale / (modelScales[self] or 1)
        if ratio == 1 then return end
        local descendants = methods.GetDescendants(self)
        -- Scaling joints, meshes, attachments and nested models requires more
        -- engine state than this model implements. Fail before mutating any
        -- part instead of silently applying only part of the operation.
        for _, obj in ipairs(descendants) do
            if methods.IsA(obj, 'Attachment') or methods.IsA(obj, 'JointInstance')
                or methods.IsA(obj, 'WeldConstraint') or methods.IsA(obj, 'Constraint')
                or methods.IsA(obj, 'DataModelMesh') or methods.IsA(obj, 'Model') then
                error('ScaleTo does not support this model hierarchy yet', 2)
            end
        end
        local pivot = methods.GetPivot(self)
        local center = pivot.Position
        local updates = {}
        for _, obj in ipairs(descendants) do
            if methods.IsA(obj, 'BasePart') then
                local prop = properties[obj]
                local position = center + (prop.CFrame.Position - center) * ratio
                table.insert(updates, {obj=obj, size=prop.Size * ratio, frame=prop.CFrame.Rotation + position})
            end
        end
        emit(names[self] .. ':ScaleTo(' .. quote(scale) .. ')')
        modelScales[self] = scale
        modelPivots[self] = pivot
        for _, update in ipairs(updates) do
            update.obj.Size = update.size
            update.obj.CFrame = update.frame
        end
    end
    function methods:GetSunDirection()
        assert(objects[self] == 'Lighting' and deps.roblox.Vector3, 'GetSunDirection requires Lighting')
        -- Community-derived approximation; exact engine astronomy is not available.
        local latitude = math.rad((properties[self].GeographicLatitude or 41.7333) - 23.5)
        local hour = math.rad(((properties[self].ClockTime or 14) - 6) * 15)
        return deps.roblox.Vector3.new(math.cos(latitude) * math.cos(hour),
            math.cos(latitude) * math.sin(hour), math.sin(latitude))
    end
    function methods:GetMoonDirection()
        assert(objects[self] == 'Lighting', 'GetMoonDirection requires Lighting')
        -- Approximate an opposing moon, not a measured astronomical ephemeris.
        return -methods.GetSunDirection(self)
    end
    function methods:GetMoonPhase()
        assert(objects[self] == 'Lighting', 'GetMoonPhase requires Lighting')
        return 0.75 -- Roblox documents this as a fixed, non-configurable phase.
    end
    function methods:GetMinutesAfterMidnight()
        assert(objects[self] == 'Lighting', 'GetMinutesAfterMidnight is only available on Lighting')
        return properties[self].ClockTime * 60
    end
    function methods:SetMinutesAfterMidnight(minutes)
        assert(objects[self] == 'Lighting' and type(minutes) == 'number', 'minutes must be a number')
        self.ClockTime = minutes / 60
    end
    function methods:WorldToViewportPoint(point)
        assert(objects[self] == 'Camera' and environment.typeof(point) == 'Vector3', 'expected a Vector3')
        local prop = properties[self]
        local viewport, frame = prop.ViewportSize, prop.CFrame
        local p = frame:PointToObjectSpace(point)
        local depth = -p.Z
        local focal = viewport.Y / (2 * math.tan(math.rad(prop.FieldOfView) / 2))
        local divisor = depth == 0 and 1e-30 or depth
        local x, y = viewport.X / 2 + p.X * focal / divisor, viewport.Y / 2 - p.Y * focal / divisor
        local visible = depth > 0 and x >= 0 and x <= viewport.X and y >= 0 and y <= viewport.Y
        return deps.roblox.Vector3.new(x, y, depth), visible
    end
    function methods:GetRoll()
        assert(objects[self] == 'Camera', 'GetRoll is only available on Camera')
        return cameraRolls[self] or 0
    end
    function methods:SetRoll(value)
        assert(objects[self] == 'Camera' and type(value) == 'number' and value == value and math.abs(value) < math.huge,
            'SetRoll expects a finite number')
        assert(deps.roblox.Enum and self.CameraType == deps.roblox.Enum.CameraType.Scriptable,
            'SetRoll is only simulated for Scriptable cameras')
        cameraRolls[self] = value
        emit(names[self] .. ':SetRoll(' .. quote(value) .. ')')
    end
    function methods:ZoomToExtents(boxFrame, boxSize)
        assert(objects[self] == 'Camera' and environment.typeof(boxFrame) == 'CFrame' and environment.typeof(boxSize) == 'Vector3', 'ZoomToExtents expects CFrame and Vector3')
        assert(boxSize.X >= 0 and boxSize.Y >= 0 and boxSize.Z >= 0, 'bounding box size must be nonnegative')
        local viewport = properties[self].ViewportSize
        assert(viewport.X > 0 and viewport.Y > 0, 'camera viewport must be nonempty')
        local rotation = properties[self].CFrame.Rotation
        local tanY = math.tan(math.rad(properties[self].FieldOfView) / 2)
        local tanX = tanY * viewport.X / viewport.Y
        local distance = 0.01
        for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
            local corner = boxFrame:PointToWorldSpace(deps.roblox.Vector3.new(x * boxSize.X / 2, y * boxSize.Y / 2, z * boxSize.Z / 2))
            local localCorner = rotation:VectorToObjectSpace(corner - boxFrame.Position)
            distance = math.max(distance, localCorner.Z + math.abs(localCorner.X) / tanX,
                localCorner.Z + math.abs(localCorner.Y) / tanY, localCorner.Z + 0.01)
        end end end
        self.CFrame = deps.roblox.CFrame.new(boxFrame.Position) * rotation * deps.roblox.CFrame.new(0, 0, distance)
        emit(names[self] .. ':ZoomToExtents(' .. args(boxFrame, boxSize) .. ')')
    end
    function methods:GetPartsObscuringTarget(castPoints, ignoreList)
        assert(objects[self] == 'Camera' and spatial and type(castPoints) == 'table' and type(ignoreList) == 'table', 'expected cast points and ignore list')
        for _, point in ipairs(castPoints) do assert(environment.typeof(point) == 'Vector3', 'cast points must be Vector3') end
        for _, item in ipairs(ignoreList) do assert(objects[item], 'ignore list must contain Instances') end
        local world = services.Workspace
        local origin = properties[self].CFrame.Position
        local found, result = {}, {}
        for _, point in ipairs(castPoints) do
            local direction = point - origin
            if direction.Magnitude > 0 then
                local params = environment.RaycastParams.new()
                local ignored = table.clone(ignoreList)
                for _ = 1, #methods.GetDescendants(world) + 1 do
                    params.FilterDescendantsInstances = ignored
                    local hit = spatial.raycast(world, origin, direction, params)
                    if not hit then break end
                    local item = hit.Instance
                    table.insert(ignored, item)
                    if not found[item] then found[item] = true; table.insert(result, item) end
                end
            end
        end
        return result
    end
    function methods:GetRenderCFrame()
        assert(objects[self] == 'Camera', 'GetRenderCFrame is only available on Camera')
        -- The explicitly simulated roll is applied after CFrame; VR is absent.
        return self.CFrame * deps.roblox.CFrame.Angles(0, 0, cameraRolls[self] or 0)
    end
    function methods:WorldToScreenPoint(point)
        -- The mock has no GUI inset configured, so screen and viewport match.
        return methods.WorldToViewportPoint(self, point)
    end
    function methods:ViewportPointToRay(x, y, depth)
        assert(objects[self] == 'Camera' and type(x) == 'number' and type(y) == 'number', 'expected screen coordinates')
        if depth ~= nil then assert(type(depth) == 'number', 'depth must be a number') end
        local prop = properties[self]
        local viewport, frame = prop.ViewportSize, prop.CFrame
        local focal = viewport.Y / (2 * math.tan(math.rad(prop.FieldOfView) / 2))
        local direction = frame:VectorToWorldSpace(deps.roblox.Vector3.new((x - viewport.X / 2) / focal,
            -(y - viewport.Y / 2) / focal, -1)).Unit
        return deps.roblox.Ray.new(frame.Position + direction * (depth or 0), direction)
    end
    function methods:ScreenPointToRay(x, y, depth)
        return methods.ViewportPointToRay(self, x, y, depth)
    end
    function methods:AddItem(item, lifetime)
        assert(objects[self] == 'Debris' and objects[item], 'AddItem expects an Instance')
        if lifetime == nil then lifetime = 10 end
        assert(type(lifetime) == 'number' and lifetime == lifetime and lifetime ~= math.huge and lifetime ~= -math.huge,
            'lifetime must be finite')
        emit(names[self] .. ':AddItem(' .. args(item, lifetime) .. ')')
        scheduler.task.delay(math.max(0, lifetime), function() item:Destroy() end)
    end
    local function path2d(self)
        assert(objects[self] == 'Path2D' and paths2d, 'Path2D is unavailable')
    end
    local function pointChanged(self)
        if connections[self].ControlPointChanged then fireSignal(connections[self].ControlPointChanged) end
    end
    function methods:GetControlPoints() path2d(self); return paths2d.get(self) end
    function methods:GetControlPoint(index)
        path2d(self)
        local points = paths2d.get(self)
        assert(type(index) == 'number' and index % 1 == 0 and index >= 1 and index <= #points, 'invalid control point index')
        return points[index]
    end
    function methods:GetMaxControlPoints() path2d(self); return 100 end
    function methods:SetControlPoints(points)
        path2d(self); paths2d.set(self, points)
        local parts = {}
        for i, value in ipairs(points) do parts[i] = quote(value) end
        emit(names[self] .. ':SetControlPoints({' .. table.concat(parts, ', ') .. '})')
        pointChanged(self)
    end
    function methods:InsertControlPoint(index, point)
        path2d(self); paths2d.insert(self, index, point)
        emit(names[self] .. ':InsertControlPoint(' .. args(index, point) .. ')'); pointChanged(self)
    end
    function methods:UpdateControlPoint(index, point)
        path2d(self); paths2d.update(self, index, point)
        emit(names[self] .. ':UpdateControlPoint(' .. args(index, point) .. ')'); pointChanged(self)
    end
    function methods:RemoveControlPoint(index)
        path2d(self); paths2d.remove(self, index)
        emit(names[self] .. ':RemoveControlPoint(' .. quote(index) .. ')'); pointChanged(self)
    end
    local function samplePath(self, t)
        path2d(self)
        local parent = parents[self]
        local size = parent and methods.IsA(parent, 'GuiObject') and parent.AbsoluteSize or deps.roblox.Vector2.new(800, 600)
        return paths2d.sample(self, t, size)
    end
    function methods:GetPositionOnCurve(t) local position = samplePath(self, t); return position end
    function methods:GetTangentOnCurve(t) local _, tangent = samplePath(self, t); return tangent end
    local function rotationCurve(self)
        assert(objects[self] == 'RotationCurve' and rotationCurves, 'RotationCurve is unavailable')
    end
    function methods:GetKeys() rotationCurve(self); return rotationCurves.getKeys(self) end
    function methods:GetKeyAtIndex(index)
        rotationCurve(self)
        local keys = rotationCurves.getKeys(self)
        assert(type(index) == 'number' and index % 1 == 0 and index >= 1 and index <= #keys, 'invalid key index')
        return keys[index]
    end
    function methods:GetKeyIndicesAtTime(time) rotationCurve(self); return rotationCurves.indices(self, time) end
    function methods:GetValueAtTime(time) rotationCurve(self); return rotationCurves.sample(self, time) end
    function methods:InsertKey(key)
        rotationCurve(self)
        local result = rotationCurves.insert(self, key)
        emit(names[self] .. ':InsertKey(' .. quote(key) .. ')')
        return result
    end
    function methods:SetKeys(keys)
        rotationCurve(self)
        local count = rotationCurves.setKeys(self, keys)
        emit(names[self] .. ':SetKeys(' .. quote(keys) .. ')')
        return count
    end
    function methods:RemoveKeyAtIndex(index, count)
        rotationCurve(self)
        local removed = rotationCurves.remove(self, index, count)
        emit(names[self] .. ':RemoveKeyAtIndex(' .. args(index, count) .. ')')
        return removed
    end
    function methods:GetConstraints()
        assert(methods.IsA(self, 'Attachment'), 'GetConstraints is only available on Attachment')
        local result = {}
        for obj in pairs(objects) do
            local prop = properties[obj]
            if not destroyed[obj] and methods.IsA(obj, 'Constraint') and (prop.Attachment0 == self or prop.Attachment1 == self) then
                table.insert(result, obj)
            end
        end
        return result
    end
    function methods:GetAccessories()
        assert(objects[self] == 'Humanoid', 'GetAccessories is only available on Humanoid')
        local result, parent = {}, parents[self]
        if parent then
            for _, child in ipairs(children[parent]) do
                if methods.IsA(child, 'Accessory') then table.insert(result, child) end
            end
        end
        return result
    end
    function methods:BuildRigFromAttachments()
        assert(objects[self] == 'Humanoid', 'BuildRigFromAttachments requires a Humanoid')
        local character = parents[self]
        assert(character and methods.IsA(character, 'Model'), 'Humanoid must belong to a Model')
        local root = methods.FindFirstChild(character, 'HumanoidRootPart')
        assert(root and methods.IsA(root, 'BasePart'), 'Humanoid root part is required')
        local parts, visited, queue = {}, {[root]=true}, {root}
        for _, item in ipairs(methods.GetDescendants(character)) do
            if methods.IsA(item, 'BasePart') and parents[item] == character then table.insert(parts, item) end
        end
        emit(names[self] .. ':BuildRigFromAttachments()')
        local i = 1
        while i <= #queue do
            local current = queue[i]; i += 1
            for _, attach in ipairs(children[current]) do
                if methods.IsA(attach, 'Attachment') and string.match(attach.Name, 'RigAttachment$') then
                    for _, other in ipairs(parts) do
                        if not visited[other] then
                            local match = methods.FindFirstChild(other, attach.Name)
                            if match and methods.IsA(match, 'Attachment') then
                                local motor
                                for _, existing in ipairs(children[current]) do
                                    if methods.IsA(existing, 'Motor6D') and properties[existing].Part0 == current
                                        and properties[existing].Part1 == other then motor = existing; break end
                                end
                                if not motor then
                                    motor = make('Motor6D')
                                    emit('local ' .. names[motor] .. ' = Instance.new("Motor6D")')
                                    motor.Name = string.gsub(attach.Name, 'RigAttachment$', '')
                                    motor.Part0, motor.Part1 = current, other
                                    motor.Parent = current
                                end
                                motor.C0, motor.C1 = attach.CFrame, match.CFrame
                                visited[other] = true
                                table.insert(queue, other)
                                break
                            end
                        end
                    end
                end
            end
        end
    end
    function methods:AddAccessory(accessory)
        assert(objects[self] == 'Humanoid' and objects[accessory] and methods.IsA(accessory, 'Accessory'), 'AddAccessory requires an Accessory')
        local character = parents[self]
        assert(character and methods.IsA(character, 'Model'), 'Humanoid must belong to a Model')
        emit(names[self] .. ':AddAccessory(' .. quote(accessory) .. ')')
        local handle = methods.FindFirstChild(accessory, 'Handle')
        local accessoryAttachment = handle and methods.IsA(handle, 'BasePart') and methods.FindFirstChildWhichIsA(handle, 'Attachment')
        local target
        if accessoryAttachment then
            for _, candidate in ipairs(methods.GetDescendants(character)) do
                local parent = parents[candidate]
                if methods.IsA(candidate, 'Attachment') and candidate.Name == accessoryAttachment.Name
                    and parent and methods.IsA(parent, 'BasePart') and not methods.IsDescendantOf(candidate, accessory) then
                    target = candidate
                    break
                end
            end
        end
        accessory.Parent = character
        if target then
            local weld = make('Weld')
            emit('local ' .. names[weld] .. ' = Instance.new("Weld")')
            weld.Name = 'AccessoryWeld'
            weld.Part0, weld.Part1 = parents[target], handle
            weld.C0, weld.C1 = target.CFrame, accessoryAttachment.CFrame
            handle.CFrame = weld.Part0.CFrame * weld.C0 * weld.C1:Inverse()
            weld.Parent = handle
        end
    end
    local function playerBackpackForCharacter(character)
        if not character or not services.Players then return nil end
        for _, player in ipairs(methods.GetPlayers(services.Players)) do
            if player.Character == character then return methods.FindFirstChildOfClass(player, 'Backpack') end
        end
        return nil
    end
    function methods:UnequipTools()
        assert(objects[self] == 'Humanoid', 'UnequipTools requires a Humanoid')
        local character = parents[self]
        local backpack = playerBackpackForCharacter(character)
        emit(names[self] .. ':UnequipTools()')
        if not backpack then return end
        for _, child in ipairs(table.clone(children[character])) do
            if methods.IsA(child, 'Tool') then child.Parent = backpack end
        end
    end
    function methods:EquipTool(tool)
        assert(objects[self] == 'Humanoid' and objects[tool] and methods.IsA(tool, 'Tool'), 'EquipTool requires a Tool')
        local character = parents[self]
        assert(character and methods.IsA(character, 'Model'), 'Humanoid must belong to a Model')
        emit(names[self] .. ':EquipTool(' .. quote(tool) .. ')')
        methods.UnequipTools(self)
        tool.Parent = character
    end
    function methods:RemoveAccessories()
        assert(objects[self] == 'Humanoid', 'RemoveAccessories is only available on Humanoid')
        emit(names[self] .. ':RemoveAccessories()')
        for _, accessory in ipairs(methods.GetAccessories(self)) do destroyRecursive(accessory) end
    end
    function methods:GetPlayingAnimationTracks()
        assert(objects[self] == 'Humanoid' or objects[self] == 'Animator', 'expected a Humanoid or Animator')
        -- Animation loading and playback are not implemented: this mock cannot
        -- create a playing track. The returned list is a fresh snapshot.
        return {}
    end
    function methods:GetGuiInset()
        assert(objects[self] == 'GuiService' and deps.roblox.Vector2, 'GuiService is unavailable')
        -- The headless viewport has no system bars or configured inset.
        return deps.roblox.Vector2.new(0, 0), deps.roblox.Vector2.new(0, 0)
    end
    local function guiService(self)
        assert(objects[self] == 'GuiService', 'method is only available on GuiService')
    end
    local function setGuiState(self, field, method, value)
        guiService(self); assert(type(value) == 'boolean', 'expected a boolean')
        guiState[field] = value
        emit(names[self] .. ':' .. method .. '(' .. quote(value) .. ')')
    end
    function methods:Select(selectionParent)
        guiService(self); assert(objects[selectionParent], 'selectionParent must be an Instance')
        local ancestor, playerGui = selectionParent, nil
        while ancestor do
            if methods.IsA(ancestor, 'PlayerGui') then playerGui = ancestor; break end
            ancestor = parents[ancestor]
        end
        assert(playerGui, 'selectionParent must be a PlayerGui or descendant')
        local best, bestOrder
        local viewport = options.viewportSize or {800, 600}
        for _, candidate in ipairs(methods.GetDescendants(selectionParent)) do
            if methods.IsA(candidate, 'GuiObject') and candidate.Selectable then
                local visible, node = true, candidate
                while node and node ~= playerGui do
                    if methods.IsA(node, 'GuiObject') and properties[node].Visible == false then visible = false; break end
                    if methods.IsA(node, 'LayerCollector') and properties[node].Enabled == false then visible = false; break end
                    node = parents[node]
                end
                local pos, size = candidate.AbsolutePosition, candidate.AbsoluteSize
                local onScreen = pos and size and size.X > 0 and size.Y > 0 and pos.X < viewport[1]
                    and pos.Y < viewport[2] and pos.X + size.X > 0 and pos.Y + size.Y > 0
                local order = candidate.SelectionOrder or 0
                if visible and onScreen and (bestOrder == nil or order < bestOrder) then best, bestOrder = candidate, order end
            end
        end
        emit(names[self] .. ':Select(' .. quote(selectionParent) .. ')')
        if best then self.SelectedObject = best end
    end
    function methods:SendNotification(info)
        guiService(self); assert(type(info) == 'table', 'notificationInfo must be a table')
        for _, key in ipairs({'Title', 'Text', 'Icon'}) do
            assert(info[key] == nil or type(info[key]) == 'string', key .. ' must be a string')
        end
        for _, key in ipairs({'OnDisplay', 'OnDismiss'}) do
            assert(info[key] == nil or type(info[key]) == 'function', key .. ' must be a function')
        end
        assert(info.Buttons == nil or type(info.Buttons) == 'table', 'Buttons must be an array')
        if info.Buttons then
            for _, button in ipairs(info.Buttons) do
                assert(type(button) == 'table' and type(button.Text) == 'string'
                    and environment.typeof(button.ButtonType) == 'EnumItem'
                    and button.ButtonType.EnumType == deps.roblox.Enum.NotificationButtonType
                    and type(button.OnActivated) == 'function', 'invalid notification button')
            end
        end
        notificationSerial += 1
        local id = 'mock-notification-' .. tostring(notificationSerial)
        notifications[id] = {onDismiss=info.OnDismiss}
        emit('local ' .. id:gsub('%-', '_') .. ' = ' .. names[self] .. ':SendNotification(' .. quote(info) .. ')')
        if info.OnDisplay then scheduler.invoke(info.OnDisplay) end
        return id
    end
    function methods:DismissNotification(id)
        guiService(self); assert(type(id) == 'string', 'notificationId must be a string')
        local entry = notifications[id]
        emit(names[self] .. ':DismissNotification(' .. quote(id) .. ')')
        if not entry then return false end
        notifications[id] = nil
        if entry.onDismiss then scheduler.invoke(entry.onDismiss) end
        return true
    end
    function methods:CloseInspectMenu()
        guiService(self)
        -- No inspection menu is created in the headless client.
        emit(names[self] .. ':CloseInspectMenu()')
    end
    function methods:GetInsetArea(inset)
        guiService(self)
        assert(deps.roblox.Enum and environment.typeof(inset) == 'EnumItem' and inset.EnumType == deps.roblox.Enum.ScreenInsets, 'expected ScreenInsets')
        local viewport = options.viewportSize or {800, 600}
        return deps.roblox.Rect.new(0, 0, viewport[1], viewport[2])
    end
    function methods:GetInspectMenuEnabled() guiService(self); return guiState.inspectEnabled end
    function methods:SetInspectMenuEnabled(value) setGuiState(self, 'inspectEnabled', 'SetInspectMenuEnabled', value) end
    function methods:GetEmotesMenuOpen() guiService(self); return guiState.emotesOpen end
    function methods:SetEmotesMenuOpen(value) setGuiState(self, 'emotesOpen', 'SetEmotesMenuOpen', value) end
    function methods:GetGameplayPausedNotificationEnabled() guiService(self); return guiState.pausedNotification end
    function methods:SetGameplayPausedNotificationEnabled(value)
        setGuiState(self, 'pausedNotification', 'SetGameplayPausedNotificationEnabled', value)
    end
    function methods:IsTenFootInterface() guiService(self); return false end -- headless non-console mode
    local function validateCoreGui(self, kind)
        assert(objects[self] == 'StarterGui' and deps.roblox.Enum and environment.typeof(kind) == 'EnumItem'
            and kind.EnumType == deps.roblox.Enum.CoreGuiType, 'expected CoreGuiType')
    end
    function methods:GetCore(name)
        assert(objects[self] == 'StarterGui' and type(name) == 'string', 'GetCore requires a string')
        local value = coreValues[name]
        if value == nil then error('this core setting is not registered in the mock', 2) end
        return value
    end
    function methods:SetCore(name, value)
        assert(objects[self] == 'StarterGui' and type(name) == 'string', 'SetCore requires a string')
        if coreValues[name] == nil then error('this core setting is not registered in the mock', 2) end
        assert(type(value) == 'boolean', 'core setting must be boolean')
        coreValues[name] = value
        emit(names[self] .. ':SetCore(' .. args(name, value) .. ')')
    end
    function methods:GetCoreGuiEnabled(kind)
        validateCoreGui(self, kind)
        if kind == deps.roblox.Enum.CoreGuiType.All then
            for _, item in ipairs(deps.roblox.Enum.CoreGuiType:GetEnumItems()) do
                if item ~= kind and coreGuiEnabled[item] == false then return false end
            end
            return true
        end
        return coreGuiEnabled[kind] ~= false
    end
    function methods:SetCoreGuiEnabled(kind, enabled)
        validateCoreGui(self, kind)
        assert(type(enabled) == 'boolean', 'enabled must be a boolean')
        local items = kind == deps.roblox.Enum.CoreGuiType.All and deps.roblox.Enum.CoreGuiType:GetEnumItems() or {kind}
        emit(names[self] .. ':SetCoreGuiEnabled(' .. args(kind, enabled) .. ')')
        for _, item in ipairs(items) do
            if item ~= deps.roblox.Enum.CoreGuiType.All then
                local changed = (coreGuiEnabled[item] ~= false) ~= enabled
                coreGuiEnabled[item] = enabled
                if changed and connections[self].CoreGuiChangedSignal then fireSignal(connections[self].CoreGuiChangedSignal, item, enabled) end
            end
        end
    end
    local function inputService(self)
        assert(objects[self] == 'UserInputService' and deps.roblox.Enum, 'UserInputService is unavailable')
    end
    local function inputEnum(value, family)
        assert(environment.typeof(value) == 'EnumItem' and value.EnumType == family, 'invalid input enum')
    end
    local function gamepad(value)
        inputEnum(value, deps.roblox.Enum.UserInputType)
        assert(string.match(value.Name, '^Gamepad[1-8]$'), 'expected a gamepad input type')
    end
    -- This is an explicitly headless input environment: no host input is
    -- sampled or injected. Returned collections are independent snapshots.
    function methods:GetLastInputType() inputService(self); return deps.roblox.Enum.UserInputType.None end
    function methods:GetKeysPressed() inputService(self); return {} end
    function methods:GetMouseButtonsPressed() inputService(self); return {} end
    function methods:GetConnectedGamepads() inputService(self); return {} end
    function methods:IsKeyDown(key)
        inputService(self); inputEnum(key, deps.roblox.Enum.KeyCode); return false
    end
    function methods:IsMouseButtonPressed(button)
        inputService(self); inputEnum(button, deps.roblox.Enum.UserInputType)
        assert(string.match(button.Name, '^MouseButton[1-3]$'), 'expected a mouse button')
        return false
    end
    function methods:GetNavigationGamepads() inputService(self); return {} end -- no connected gamepads
    function methods:SetNavigationGamepad(input, enabled)
        inputService(self); gamepad(input); assert(type(enabled) == 'boolean', 'enabled must be a boolean')
        navigationGamepads[input] = enabled
        emit(names[self] .. ':SetNavigationGamepad(' .. args(input, enabled) .. ')')
    end
    function methods:IsNavigationGamepad(input) inputService(self); gamepad(input); return navigationGamepads[input] == true end
    function methods:GetGamepadConnected(input) inputService(self); gamepad(input); return false end
    function methods:GetGamepadState(input) inputService(self); gamepad(input); return {} end
    function methods:GetSupportedGamepadKeyCodes(input)
        inputService(self); gamepad(input); return {}
    end
    function methods:GamepadSupports(input, key)
        inputService(self); gamepad(input); inputEnum(key, deps.roblox.Enum.KeyCode); return false
    end
    -- Without input injection the frame never acquires inertial velocity.
    function methods:GetScrollVelocity()
        assert(objects[self] == 'ScrollingFrame', 'GetScrollVelocity requires a ScrollingFrame')
        return deps.roblox.Vector2.new(0, 0)
    end
    function methods:ResetScrollVelocity()
        assert(objects[self] == 'ScrollingFrame', 'ResetScrollVelocity requires a ScrollingFrame')
        emit(names[self] .. ':ResetScrollVelocity()')
    end
    function methods:IsGamepadButtonDown(input, key)
        inputService(self); gamepad(input); inputEnum(key, deps.roblox.Enum.KeyCode); return false
    end
    function methods:GetDeviceGravity()
        inputService(self)
        local sample = options.sensorSamples and options.sensorSamples.gravity
        assert(sample, 'no gravity sensor sample configured')
        local result = make('InputObject')
        properties[result].UserInputType = deps.roblox.Enum.UserInputType.Gyro
        properties[result].UserInputState = deps.roblox.Enum.UserInputState.Change
        properties[result].Position, properties[result].Delta = sample, deps.roblox.Vector3.new(0, 0, 0)
        emit('local ' .. names[result] .. ' = ' .. names[self] .. ':GetDeviceGravity()')
        return result
    end
    function methods:GetDeviceAcceleration()
        inputService(self)
        local sample = options.sensorSamples and options.sensorSamples.acceleration
        assert(sample, 'no accelerometer sample configured')
        local result = make('InputObject')
        properties[result].UserInputType = deps.roblox.Enum.UserInputType.Accelerometer
        properties[result].UserInputState = deps.roblox.Enum.UserInputState.Change
        properties[result].Position, properties[result].Delta = sample, deps.roblox.Vector3.new(0, 0, 0)
        emit('local ' .. names[result] .. ' = ' .. names[self] .. ':GetDeviceAcceleration()')
        return result
    end
    function methods:GetDeviceRotation()
        inputService(self)
        local samples = options.sensorSamples
        assert(samples and samples.rotation, 'no rotation sensor sample configured')
        local result = make('InputObject')
        properties[result].UserInputType = deps.roblox.Enum.UserInputType.Gyro
        properties[result].UserInputState = deps.roblox.Enum.UserInputState.Change
        properties[result].Position, properties[result].Delta = samples.rotationPosition, samples.rotationDelta
        emit('local ' .. names[result] .. ' = ' .. names[self] .. ':GetDeviceRotation()')
        return result, samples.rotation
    end
    function methods:CreateVirtualInput(target)
        inputService(self)
        if target ~= nil then
            assert(objects[target] and methods.IsA(target, 'LayerCollector') and inDataModel(target),
                'target must be a LayerCollector in the DataModel')
        end
        -- There is no input injector in this runtime. Roblox permits nil when
        -- the feature is unavailable; never send input to the host OS.
        return nil
    end
    function methods:RecenterUserHeadCFrame()
        inputService(self)
        -- Headless environment has no VR headset or tracked head pose to recenter.
        emit(names[self] .. ':RecenterUserHeadCFrame()')
    end
    function methods:GetStringForKeyCode(key, abbreviated)
        inputService(self); inputEnum(key, deps.roblox.Enum.KeyCode)
        assert(abbreviated == nil or type(abbreviated) == 'boolean', 'abbreviated must be boolean')
        local name = key.Name
        -- QWERTY is a simulated layout; no physical host keyboard is inspected.
        if string.match(name, '^[A-Z]$') then return name end
        local digits = {Zero='0', One='1', Two='2', Three='3', Four='4', Five='5', Six='6', Seven='7', Eight='8', Nine='9'}
        if digits[name] then return digits[name] end
        error('key label is unavailable in the simulated keyboard layout', 2)
    end
    function methods:GetMouseLocation() inputService(self); return deps.roblox.Vector2.new(0, 0) end
    function methods:GetMouseDelta() inputService(self); return deps.roblox.Vector2.new(0, 0) end
    function methods:GetFocusedTextBox() inputService(self); return focusedTextBox end
    function methods:IsFocused()
        assert(objects[self] == 'TextBox', 'IsFocused is only available on TextBox')
        return focusedTextBox == self
    end
    function methods:CaptureFocus()
        assert(objects[self] == 'TextBox' and not destroyed[self], 'CaptureFocus expects a live TextBox')
        if focusedTextBox == self then return end
        local old = focusedTextBox
        focusedTextBox = self
        emit(names[self] .. ':CaptureFocus()')
        if old and connections[old].FocusLost then fireSignal(connections[old].FocusLost, false) end
        if focusedTextBox == self and connections[self].Focused then fireSignal(connections[self].Focused) end
    end
    function methods:ReleaseFocus(enterPressed)
        assert(objects[self] == 'TextBox', 'ReleaseFocus is only available on TextBox')
        assert(enterPressed == nil or type(enterPressed) == 'boolean', 'enterPressed must be boolean')
        if focusedTextBox ~= self then return end
        focusedTextBox = nil
        emit(names[self] .. ':ReleaseFocus(' .. (enterPressed == nil and '' or quote(enterPressed)) .. ')')
        if connections[self].FocusLost then fireSignal(connections[self].FocusLost, enterPressed == true) end
    end
    local function actionService(self)
        assert(objects[self] == 'ContextActionService' and deps.roblox.Enum, 'ContextActionService unavailable')
    end
    local function activationInput(self, input)
        actionService(self); inputEnum(input, deps.roblox.Enum.UserInputType)
        assert(input == deps.roblox.Enum.UserInputType.Keyboard or string.match(input.Name, '^Gamepad[1-8]$'), 'activation input must be Keyboard or a gamepad')
    end
    function methods:BindActivate(input, ...)
        activationInput(self, input)
        local keys = table.pack(...)
        for i = 1, keys.n do inputEnum(keys[i], deps.roblox.Enum.KeyCode) end
        if not activationBindings[input] then activationBindings[input] = {} end
        for i = 1, keys.n do activationBindings[input][keys[i]] = true end
        emit(names[self] .. ':BindActivate(' .. args(input, ...) .. ')')
    end
    function methods:UnbindActivate(input, key)
        activationInput(self, input)
        key = key or deps.roblox.Enum.KeyCode.None
        inputEnum(key, deps.roblox.Enum.KeyCode)
        if activationBindings[input] then activationBindings[input][key] = nil end
        emit(names[self] .. ':UnbindActivate(' .. args(input, key) .. ')')
    end
    local function bindAction(self, name, callback, touch, priority, ...)
        actionService(self)
        assert(type(name) == 'string' and type(callback) == 'function' and type(touch) == 'boolean', 'invalid action binding')
        assert(type(priority) == 'number' and priority == priority and math.abs(priority) < math.huge, 'invalid priority')
        local inputs = table.pack(...)
        for i = 1, inputs.n do
            local value = inputs[i]
            assert(environment.typeof(value) == 'EnumItem' and (value.EnumType == deps.roblox.Enum.KeyCode
                or value.EnumType == deps.roblox.Enum.UserInputType), 'invalid action input')
        end
        inputs.n = nil
        actionOrder += 1
        boundActions[name] = {callback=callback, stackOrder=actionOrder, priorityLevel=priority,
            createTouchButton=touch, inputTypes=inputs}
    end
    function methods:BindAction(name, callback, touch, ...)
        bindAction(self, name, callback, touch, 2000, ...)
        emit(names[self] .. ':BindAction(' .. args(name, callback, touch, ...) .. ')')
    end
    function methods:BindActionAtPriority(name, callback, touch, priority, ...)
        bindAction(self, name, callback, touch, priority, ...)
        emit(names[self] .. ':BindActionAtPriority(' .. args(name, callback, touch, priority, ...) .. ')')
    end
    function methods:UnbindAction(name)
        actionService(self); assert(type(name) == 'string', 'action name must be a string')
        boundActions[name] = nil
        emit(names[self] .. ':UnbindAction(' .. quote(name) .. ')')
    end
    function methods:UnbindAllActions()
        actionService(self); table.clear(boundActions)
        emit(names[self] .. ':UnbindAllActions()')
    end
    function methods:GetBoundActionInfo(name)
        actionService(self); assert(type(name) == 'string', 'action name must be a string')
        local entry = boundActions[name]
        if not entry then return nil end
        local info = table.clone(entry)
        info.callback = nil
        info.inputTypes = table.clone(entry.inputTypes)
        return info
    end
    function methods:GetAllBoundActionInfo()
        actionService(self)
        local result = {}
        for name in pairs(boundActions) do result[name] = methods.GetBoundActionInfo(self, name) end
        return result
    end
    function methods:SetDescription(name, value)
        actionService(self); assert(type(name) == 'string' and type(value) == 'string', 'invalid description')
        if boundActions[name] then boundActions[name].description = value end
        emit(names[self] .. ':SetDescription(' .. args(name, value) .. ')')
    end
    function methods:GetCurrentLocalToolIcon()
        actionService(self)
        local players = services.Players
        local player = players and properties[players].LocalPlayer
        local character = player and properties[player].Character
        if character and children[character] then
            for _, item in ipairs(children[character]) do
                if methods.IsA(item, 'Tool') then return item.TextureId end
            end
        end
        return nil
    end
    function methods:GetButton(name)
        actionService(self); assert(type(name) == 'string', 'action name must be a string')
        return nil -- This headless environment has no touch buttons.
    end
    function methods:SetTitle(name, value)
        actionService(self); assert(type(name) == 'string' and type(value) == 'string', 'invalid title')
        emit(names[self] .. ':SetTitle(' .. args(name, value) .. ')')
    end
    function methods:SetImage(name, value)
        actionService(self); assert(type(name) == 'string' and type(value) == 'string', 'invalid image')
        emit(names[self] .. ':SetImage(' .. args(name, value) .. ')')
    end
    function methods:SetPosition(name, value)
        actionService(self); assert(type(name) == 'string' and environment.typeof(value) == 'UDim2', 'invalid position')
        emit(names[self] .. ':SetPosition(' .. args(name, value) .. ')')
    end
    local function physicsService(self)
        assert(objects[self] == 'PhysicsService', 'method is only available on PhysicsService')
    end
    function methods:RegisterCollisionGroup(name)
        physicsService(self); groups.register(name)
        emit(names[self] .. ':RegisterCollisionGroup(' .. quote(name) .. ')')
    end
    function methods:UnregisterCollisionGroup(name)
        physicsService(self); groups.unregister(name)
    end
    function methods:RenameCollisionGroup(oldName, newName)
        physicsService(self); groups.rename(oldName, newName)
    end
    function methods:IsCollisionGroupRegistered(name) physicsService(self); return groups.registered(name) end
    function methods:GetRegisteredCollisionGroups() physicsService(self); return groups.list() end
    function methods:GetMaxCollisionGroups() physicsService(self); return 32 end
    function methods:CollisionGroupsAreCollidable(a, b) physicsService(self); return groups.collidable(a, b) end
    function methods:CollisionGroupSetCollidable(a, b, enabled)
        physicsService(self); groups.setCollidable(a, b, enabled)
        emit(names[self] .. ':CollisionGroupSetCollidable(' .. args(a, b, enabled) .. ')')
    end
    local function validateLogService(self)
        assert(objects[self] == 'LogService' and logging, 'LogService is unavailable')
    end
    function methods:GetDataStore(name, scope, options)
        return datastore.getStore(self, name, scope, options)
    end
    function methods:GetOrderedDataStore(name, scope)
        return datastore.getStore(self, name, scope, nil, true)
    end
    function methods:GetSortedAsync(ascending, pageSize, minimum, maximum)
        local pages = datastore.sorted(self, ascending, pageSize, minimum, maximum)
        emit('local ' .. names[pages] .. ' = ' .. names[self] .. ':GetSortedAsync(' .. args(ascending, pageSize, minimum, maximum) .. ')')
        return pages
    end
    function methods:GetCurrentPage() return datastore.currentPage(self) end
    function methods:AdvanceToNextPageAsync()
        datastore.nextPage(self)
        emit(names[self] .. ':AdvanceToNextPageAsync()')
    end
    function methods:GetAsync(key, options)
        return datastore.get(self, key, options)
    end
    function methods:SetAsync(key, value, userIds, options)
        local version = datastore.set(self, key, value, userIds, options)
        emit(names[self] .. ':SetAsync(' .. args(key, value, userIds, options) .. ')')
        return version
    end
    function methods:UpdateAsync(key, callback)
        local value, info = datastore.update(self, key, callback)
        emit(names[self] .. ':UpdateAsync(' .. args(key, callback) .. ')')
        return value, info
    end
    function methods:IncrementAsync(key, delta, userIds, options)
        local value = datastore.increment(self, key, delta, userIds, options)
        emit(names[self] .. ':IncrementAsync(' .. args(key, delta, userIds, options) .. ')')
        return value
    end
    function methods:RemoveAsync(key)
        local value, info = datastore.remove(self, key)
        emit(names[self] .. ':RemoveAsync(' .. quote(key) .. ')')
        return value, info
    end
    function methods:GetVersionAsync(key, version)
        return datastore.getVersion(self, key, version)
    end
    function methods:OnUpdate(key, callback)
        local connection = datastore.onUpdate(self, key, callback)
        emit(names[self] .. ':OnUpdate(' .. args(key, callback) .. ')')
        return connection
    end
    function methods:GetMetadata() return datastore.getMetadata(self) end
    function methods:SetMetadata(value)
        datastore.setMetadata(self, value)
        emit(names[self] .. ':SetMetadata(' .. quote(value) .. ')')
    end
    function methods:GetUserIds() return datastore.getUserIds(self) end
    function methods:GetTextSize(text, fontSize, font, frameSize)
        assert(objects[self] == 'TextService' and deps.roblox.Enum, 'GetTextSize requires TextService')
        inputEnum(font, deps.roblox.Enum.Font)
        assert(font == deps.roblox.Enum.Font.SourceSans, 'font metrics unavailable for this font')
        assert(environment.typeof(frameSize) == 'Vector2' and frameSize.Y >= 0, 'frameSize must be a nonnegative Vector2')
        return TextMeasure.measure(text, fontSize, frameSize.X, deps.roblox.Vector2)
    end
    function methods:BindReceiptHandler(kind, callback, filter)
        assert(objects[self] == 'MarketplaceService' and options.serverMode and receipts,
            'BindReceiptHandler requires the simulated server mode')
        local connection = receipts.bind(kind, callback, filter)
        emit(names[self] .. ':BindReceiptHandler(' .. args(kind, callback, filter) .. ')')
        return connection
    end
    function methods:GetMemoryCategoryNames()
        assert(objects[self] == 'Stats', 'GetMemoryCategoryNames requires Stats')
        assert(options.internalTestCapabilities == true, 'GetMemoryCategoryNames requires InternalTest capability')
        assert(options.memoryCategoryNames, 'no host memory categories configured')
        return table.clone(options.memoryCategoryNames)
    end
    function methods:GetTotalMemoryUsageMb()
        assert(objects[self] == 'Stats' and deps.totalMemoryUsageMb, 'host memory measurement is unavailable')
        local value = deps.totalMemoryUsageMb()
        assert(type(value) == 'number' and value == value and value >= 0 and value < math.huge,
            'host returned an invalid memory measurement')
        return value
    end
    function methods:GetMemoryUsageMbAllCategories()
        assert(objects[self] == 'Stats', 'GetMemoryUsageMbAllCategories requires Stats')
        assert(options.internalTestCapabilities == true, 'GetMemoryUsageMbAllCategories requires InternalTest capability')
        logging.ordinary('warn', 'Memory tracking is disabled in the mock')
        return {}
    end
    function methods:GetMemoryUsageMbForTag(tag)
        assert(objects[self] == 'Stats' and deps.roblox.Enum, 'GetMemoryUsageMbForTag requires Stats')
        inputEnum(tag, deps.roblox.Enum.DeveloperMemoryTag)
        -- Tracking is disabled rather than conflating host process memory with Roblox memory.
        logging.ordinary('warn', 'Memory tracking is disabled in the mock')
        return 0
    end
    local function copyLocalizationEntries(entries)
        assert(type(entries) == 'table', 'entries must be an array')
        local result, keys = {}, {}
        for i, entry in ipairs(entries) do
            assert(type(entry) == 'table', 'entry must be a dictionary')
            local copy = {}
            for _, field in ipairs({'Key', 'Source', 'Context', 'Example'}) do
                assert(entry[field] == nil or type(entry[field]) == 'string', 'entry fields must be strings')
                copy[field] = entry[field] or ''
            end
            assert(not (copy.Key ~= '' and keys[copy.Key]), 'duplicate localization key')
            if copy.Key ~= '' then keys[copy.Key] = true end
            assert(entry.Values == nil or type(entry.Values) == 'table', 'Values must be a dictionary')
            copy.Values = {}
            for locale, value in pairs(entry.Values or {}) do
                assert(type(locale) == 'string' and type(value) == 'string', 'translations must be strings')
                copy.Values[locale] = value
            end
            result[i] = copy
        end
        return result
    end
    function methods:SetEntries(entries)
        assert(objects[self] == 'LocalizationTable', 'SetEntries requires LocalizationTable')
        localizationEntries[self] = copyLocalizationEntries(entries)
        emit(names[self] .. ':SetEntries(' .. quote(entries) .. ')')
    end
    function methods:GetEntries()
        assert(objects[self] == 'LocalizationTable', 'GetEntries requires LocalizationTable')
        return copyLocalizationEntries(localizationEntries[self] or {})
    end
    function methods:GetCorescriptLocalizations()
        assert(objects[self] == 'LocalizationService', 'GetCorescriptLocalizations requires LocalizationService')
        return {} -- No CoreScripts or built-in localization tables are loaded.
    end
    function methods:GetTableEntries(instance)
        assert(objects[self] == 'LocalizationService' and (instance == nil or objects[instance]), 'invalid localization instance')
        local result, seen = {}, {}
        local function append(tableObject)
            if not seen[tableObject] then
                seen[tableObject] = true
                table.insert(result, methods.GetEntries(tableObject))
            end
        end
        local current = instance
        while current do
            if methods.IsA(current, 'GuiBase2d') and properties[current].RootLocalizationTable then
                local tableObject = properties[current].RootLocalizationTable
                while tableObject and objects[tableObject] == 'LocalizationTable' do
                    append(tableObject); tableObject = parents[tableObject]
                end
                break
            end
            current = parents[current]
        end
        local function addTree(node)
            for _, child in ipairs(children[node]) do
                if objects[child] == 'LocalizationTable' then addTree(child); append(child) end
            end
        end
        addTree(self)
        return result
    end
    function methods:GetTranslatorForPlayer(player)
        assert(objects[self] == 'LocalizationService' and objects[player] == 'Player', 'GetTranslatorForPlayer requires a Player')
        local locale = properties[player].LocaleId
        assert(type(locale) == 'string' and locale ~= '', 'player locale is unavailable')
        local translator = make('Translator')
        properties[translator].LocaleId = locale
        translatorSources[translator] = self
        emit('local ' .. names[translator] .. ' = ' .. names[self] .. ':GetTranslatorForPlayer(' .. quote(player) .. ')')
        return translator
    end
    function methods:GetTranslator(locale)
        assert(objects[self] == 'LocalizationTable' and type(locale) == 'string' and locale ~= '', 'expected a locale ID')
        local translator = make('Translator')
        properties[translator].LocaleId = locale
        translatorSources[translator] = self
        emit('local ' .. names[translator] .. ' = ' .. names[self] .. ':GetTranslator(' .. quote(locale) .. ')')
        return translator
    end
    function methods:FormatByKey(key, arguments)
        assert(objects[self] == 'Translator' and type(key) == 'string', 'FormatByKey expects a key')
        assert(arguments == nil or type(arguments) == 'table', 'format arguments must be a table')
        local source, lists = translatorSources[self], {}
        assert(source and not destroyed[source], 'translator source is unavailable')
        if objects[source] == 'LocalizationService' then
            lists = methods.GetTableEntries(source, nil)
        else
            local current = source
            while current and objects[current] == 'LocalizationTable' do
                table.insert(lists, methods.GetEntries(current)); current = parents[current]
            end
        end
        local locale = string.lower(properties[self].LocaleId)
        for _, entries in ipairs(lists) do
            for _, entry in ipairs(entries) do
                if entry.Key == key then
                    local text = entry.Values[locale] or entry.Values[string.match(locale, '^[^-]+')] or entry.Source
                    assert(text and text ~= '', 'no translation for key')
                    return (string.gsub(text, '{([%w_]+)}', function(name)
                        local index = tonumber(name)
                        local value = arguments and arguments[index or name]
                        assert(value ~= nil, 'missing localization argument: ' .. name)
                        return tostring(value)
                    end))
                end
            end
        end
        error('no localization entry for key', 2)
    end
    function methods:RegisterChatCallback(kind, callback)
        assert(objects[self] == 'Chat', 'RegisterChatCallback requires Chat')
        inputEnum(kind, deps.roblox.Enum.ChatCallbackType)
        assert(kind ~= deps.roblox.Enum.ChatCallbackType.OnServerReceivingMessage, 'server chat callback unavailable in client mode')
        assert(type(callback) == 'function', 'callback must be a function')
        chatCallbacks[kind] = callback
        emit(names[self] .. ':RegisterChatCallback(' .. args(kind, callback) .. ')')
    end
    function methods:InvokeChatCallback(kind, ...)
        assert(objects[self] == 'Chat', 'InvokeChatCallback requires Chat')
        inputEnum(kind, deps.roblox.Enum.ChatCallbackType)
        local callback = chatCallbacks[kind]
        assert(callback, 'chat callback is not registered')
        emit(names[self] .. ':InvokeChatCallback(' .. args(kind, ...) .. ')')
        return callback(...)
    end
    function methods:SetBubbleChatSettings(settings)
        assert(objects[self] == 'Chat' and type(settings) == 'table', 'expected bubble chat settings')
        for key, value in pairs(settings) do bubbleSettings[key] = value end
        emit(names[self] .. ':SetBubbleChatSettings(' .. quote(settings) .. ')')
    end
    function methods:Chat(part, message, color)
        assert(objects[self] == 'Chat' and objects[part] and type(message) == 'string', 'Chat requires an Instance and message')
        color = color or deps.roblox.Enum.ChatColor.Blue
        inputEnum(color, deps.roblox.Enum.ChatColor)
        emit(names[self] .. ':Chat(' .. args(part, message, color) .. ')')
        if connections[self].Chatted then fireSignal(connections[self].Chatted, part, message, color) end
    end
    local function materialOverrideProperty(self, material)
        assert(objects[self] == 'MaterialService' and deps.roblox.Enum, 'MaterialService is unavailable')
        inputEnum(material, deps.roblox.Enum.Material)
        local key = material.Name .. 'Name'
        assert(type(properties[self][key]) == 'string', 'material has no base override property')
        return key
    end
    function methods:GetBaseMaterialOverride(material)
        return properties[self][materialOverrideProperty(self, material)]
    end
    function methods:SetBaseMaterialOverride(material, name)
        local key = materialOverrideProperty(self, material)
        assert(type(name) == 'string', 'override name must be a string')
        self[key] = name
    end
    function methods:GetMaterialVariant(material, name)
        assert(objects[self] == 'MaterialService' and deps.roblox.Enum, 'MaterialService is unavailable')
        inputEnum(material, deps.roblox.Enum.Material)
        assert(type(name) == 'string', 'variant name must be a string')
        for _, item in ipairs(methods.GetDescendants(self)) do
            if objects[item] == 'MaterialVariant' and item.Name == name and item.BaseMaterial == material then return item end
        end
        return nil
    end
    function methods:GetListener()
        assert(objects[self] == 'SoundService' and deps.roblox.Enum, 'SoundService is unavailable')
        return listenerKind or deps.roblox.Enum.ListenerType.Camera, listenerValue
    end
    function methods:SetListener(kind, value)
        assert(objects[self] == 'SoundService' and deps.roblox.Enum, 'SoundService is unavailable')
        inputEnum(kind, deps.roblox.Enum.ListenerType)
        if kind == deps.roblox.Enum.ListenerType.Camera then
            assert(value == nil, 'Camera listener takes no value')
        elseif kind == deps.roblox.Enum.ListenerType.CFrame then
            assert(environment.typeof(value) == 'CFrame', 'CFrame listener requires a CFrame')
        elseif kind == deps.roblox.Enum.ListenerType.ObjectPosition or kind == deps.roblox.Enum.ListenerType.ObjectCFrame then
            assert(objects[value] and methods.IsA(value, 'BasePart'), 'object listener requires a BasePart')
        else error('unsupported listener type', 2) end
        listenerKind, listenerValue = kind, value
        emit(names[self] .. ':SetListener(' .. args(kind, value) .. ')')
    end
    function methods:CreatePath(parameters)
        assert(objects[self] == 'PathfindingService', 'CreatePath requires PathfindingService')
        assert(parameters == nil or type(parameters) == 'table', 'agent parameters must be a table')
        local path = make('Path')
        emit('local ' .. names[path] .. ' = ' .. names[self] .. ':CreatePath(' .. args(parameters) .. ')')
        return path
    end
    function methods:GetWaypoints()
        assert(objects[self] == 'Path', 'GetWaypoints requires Path')
        emit(names[self] .. ':GetWaypoints()')
        return {}
    end
    function methods:ComputeAsync(start, finish)
        assert(objects[self] == 'Path' and environment.typeof(start) == 'Vector3' and environment.typeof(finish) == 'Vector3', 'ComputeAsync requires two Vector3 positions')
        error('Path:ComputeAsync is unsupported: navigation mesh generation is not implemented', 2)
    end
    function methods:GetLogHistory()
        validateLogService(self)
        return logging.snapshot()
    end
    function methods:ClearOutput()
        validateLogService(self)
        emit(names[self] .. ':ClearOutput()')
        logging.clear()
    end
    local function structuredLog(self, method, kind, message, context)
        validateLogService(self)
        assert(type(message) == 'string' and (context == nil or type(context) == 'table'), 'invalid log arguments')
        emit(names[self] .. ':' .. method .. '(' .. args(message, context) .. ')')
        logging.structured(kind, message, context)
    end
    function methods:Output(message, context) structuredLog(self, 'Output', logging.kind('MessageOutput'), message, context) end
    function methods:Info(message, context) structuredLog(self, 'Info', logging.kind('MessageInfo'), message, context) end
    function methods:Warn(message, context) structuredLog(self, 'Warn', logging.kind('MessageWarning'), message, context) end
    function methods:Error(message, context) structuredLog(self, 'Error', logging.kind('MessageError'), message, context) end
    function methods:Log(kind, message, context)
        validateLogService(self)
        assert(deps.roblox.Enum and environment.typeof(kind) == 'EnumItem' and kind.EnumType == deps.roblox.Enum.MessageType,
            'expected a MessageType')
        assert(type(message) == 'string' and (context == nil or type(context) == 'table'), 'invalid log arguments')
        emit(names[self] .. ':Log(' .. args(kind, message, context) .. ')')
        logging.structured(kind, message, context)
    end
    function methods:GenerateGUID(wrapped)
        assert(objects[self] == 'HttpService', 'GenerateGUID is only available on HttpService')
        if wrapped == nil then wrapped = true end
        assert(type(wrapped) == 'boolean', 'wrapInCurlyBraces must be boolean')
        assert(deps.roblox.UniqueId and deps.roblox.UniqueId.new, 'UUID entropy source is unavailable')
        -- UniqueId's random field is a nonnegative i64, so its leading bit is
        -- always zero. Discard its first nibble, timestamp and counter; three
        -- independent IDs supply 128 unbiased random bits before UUID masking.
        local first = tostring(deps.roblox.UniqueId.new())
        local second = tostring(deps.roblox.UniqueId.new())
        local third = tostring(deps.roblox.UniqueId.new())
        for _, text in ipairs({first, second, third}) do
            assert(#text == 32 and string.match(text, '^%x+$'), 'invalid UUID entropy source')
        end
        local hex = string.lower(string.sub(first, 2, 16) .. string.sub(second, 2, 16) .. string.sub(third, 2, 3))
        local variant = tonumber(string.sub(hex, 17, 17), 16)
        hex = string.sub(hex, 1, 12) .. '4' .. string.sub(hex, 14, 16)
            .. string.format('%x', bit32.bor(bit32.band(variant, 3), 8)) .. string.sub(hex, 18)
        local guid = string.sub(hex, 1, 8) .. '-' .. string.sub(hex, 9, 12) .. '-' .. string.sub(hex, 13, 16)
            .. '-' .. string.sub(hex, 17, 20) .. '-' .. string.sub(hex, 21, 32)
        return wrapped and ('{' .. guid .. '}') or guid
    end
    function methods:CreateWebStreamClient(kind, requestOptions)
        assert(objects[self] == 'HttpService' and options.studioMode and webStream,
            'CreateWebStreamClient requires simulated Studio mode')
        local client = webStream.create(kind, requestOptions)
        serial += 1
        names[client] = 'stream' .. serial
        emit('local ' .. names[client] .. ' = ' .. names[self] .. ':CreateWebStreamClient(' .. args(kind, requestOptions) .. ')')
        return client
    end
    function methods:GetSecret(key)
        assert(objects[self] == 'HttpService' and type(key) == 'string' and #key > 0, 'GetSecret expects a nonempty key')
        assert(deps.getSecret, 'no host secret store is configured')
        local value = deps.getSecret(key)
        assert(type(value) == 'string', 'secret does not exist or the store returned an invalid value')
        return secrets.new(value)
    end
    function methods:JSONEncode(value)
        assert(objects[self] == 'HttpService' and deps.jsonEncode, 'JSON encoding unavailable')
        return deps.jsonEncode(value)
    end
    function methods:JSONDecode(value)
        assert(objects[self] == 'HttpService' and deps.jsonDecode and type(value) == 'string', 'invalid JSONDecode call')
        return deps.jsonDecode(value)
    end
    function methods:UrlEncode(value)
        assert(objects[self] == 'HttpService' and type(value) == 'string', 'UrlEncode expects a string')
        return (string.gsub(value, '[^%w%-%._~]', function(c)
            return string.format('%%%02X', string.byte(c))
        end))
    end
    function methods:GetPlayers()
        assert(objects[self] == 'Players', 'GetPlayers is only available on Players')
        if not options.serverMode then local _ = self.LocalPlayer end
        local result = {}
        for _, child in ipairs(children[self]) do
            if objects[child] == 'Player' then table.insert(result, child) end
        end
        return result
    end
    function methods:GetPlayerByUserId(userId)
        assert(objects[self] == 'Players' and type(userId) == 'number' and userId == userId,
            'GetPlayerByUserId expects a number')
        for _, player in ipairs(methods.GetPlayers(self)) do
            if player.UserId == userId then return player end
        end
        return nil
    end
    function methods:GetPlayerFromCharacter(character)
        assert(objects[self] == 'Players' and objects[character] and methods.IsA(character, 'Model'),
            'GetPlayerFromCharacter expects a Model')
        for _, player in ipairs(methods.GetPlayers(self)) do
            if player.Character == character then return player end
        end
        return nil
    end
    local function tagTarget(self, first, second)
        local target, tag = self, first
        if objects[self] == 'CollectionService' then target, tag = first, second end
        assert(objects[target], 'tag target must be an Instance')
        assert(type(tag) == 'string', 'tag must be a string')
        return target, tag
    end
    function methods:AddTag(first, second)
        local target, tag = tagTarget(self, first, second)
        if tags[target][tag] then return end
        tags[target][tag] = true
        emit(names[target] .. ':AddTag(' .. quote(tag) .. ')')
        if inDataModel(target) and tagAddedSignals[tag] then fireSignal(tagAddedSignals[tag], target) end
    end
    function methods:RemoveTag(first, second)
        local target, tag = tagTarget(self, first, second)
        if not tags[target][tag] then return end
        tags[target][tag] = nil
        emit(names[target] .. ':RemoveTag(' .. quote(tag) .. ')')
        if inDataModel(target) and tagRemovedSignals[tag] then fireSignal(tagRemovedSignals[tag], target) end
    end
    function methods:HasTag(first, second)
        local target, tag = tagTarget(self, first, second)
        return tags[target][tag] == true
    end
    function methods:GetTags(target)
        target = objects[self] == 'CollectionService' and target or self
        assert(objects[target], 'tag target must be an Instance')
        local result = {}
        for tag in pairs(tags[target]) do table.insert(result, tag) end
        table.sort(result)
        return result
    end
    function methods:GetTagged(tag)
        assert(objects[self] == 'CollectionService' and type(tag) == 'string', 'invalid GetTagged call')
        local result = {}
        for obj in pairs(objects) do
            if tags[obj][tag] and inDataModel(obj) then table.insert(result, obj) end
        end
        return result
    end
    function methods:GetAllTags()
        assert(objects[self] == 'CollectionService', 'invalid GetAllTags call')
        local seen, result = {}, {}
        for obj in pairs(objects) do
            if inDataModel(obj) then
                for tag in pairs(tags[obj]) do
                    if not seen[tag] then seen[tag] = true; table.insert(result, tag) end
                end
            end
        end
        table.sort(result)
        return result
    end
    function methods:GetInstanceAddedSignal(tag)
        assert(objects[self] == 'CollectionService' and type(tag) == 'string', 'invalid tag signal call')
        if not tagAddedSignals[tag] then tagAddedSignals[tag] = signal() end
        return tagAddedSignals[tag]
    end
    function methods:GetInstanceRemovedSignal(tag)
        assert(objects[self] == 'CollectionService' and type(tag) == 'string', 'invalid tag signal call')
        if not tagRemovedSignals[tag] then tagRemovedSignals[tag] = signal() end
        return tagRemovedSignals[tag]
    end
    function methods:Invoke(...)
        assert(objects[self] == 'BindableFunction', 'Invoke is only available on BindableFunction')
        emit(names[self] .. ':Invoke(' .. args(...) .. ')')
        while not properties[self].OnInvoke do
            local key = 'internal:OnInvoke'
            if not connections[self][key] then connections[self][key] = signal() end
            connections[self][key]:Wait()
        end
        return properties[self].OnInvoke(...)
    end
    function methods:GetState()
        assert(objects[self] == 'Humanoid' and humanoidStates[self], 'Humanoid state is unavailable')
        return humanoidStates[self]
    end
    local function validateHumanoidState(self, state)
        assert(objects[self] == 'Humanoid' and deps.roblox.Enum and environment.typeof(state) == 'EnumItem'
            and state.EnumType == deps.roblox.Enum.HumanoidStateType, 'expected HumanoidStateType')
    end
    function methods:GetStateEnabled(state)
        validateHumanoidState(self, state)
        return not humanoidStateEnabled[self] or humanoidStateEnabled[self][state] ~= false
    end
    function methods:SetStateEnabled(state, enabled)
        validateHumanoidState(self, state)
        assert(type(enabled) == 'boolean', 'enabled must be boolean')
        if not humanoidStateEnabled[self] then humanoidStateEnabled[self] = {} end
        humanoidStateEnabled[self][state] = enabled
        emit(names[self] .. ':SetStateEnabled(' .. args(state, enabled) .. ')')
    end
    function methods:ChangeState(state)
        assert(objects[self] == 'Humanoid' and deps.roblox.Enum and environment.typeof(state) == 'EnumItem'
            and state.EnumType == deps.roblox.Enum.HumanoidStateType, 'expected HumanoidStateType')
        local old = humanoidStates[self]
        if state == old then return end
        humanoidStates[self] = state
        emit(names[self] .. ':ChangeState(' .. quote(state) .. ')')
        if connections[self].StateChanged then fireSignal(connections[self].StateChanged, old, state) end
    end
    function methods:Move(direction, relativeToCamera)
        assert(objects[self] == 'Humanoid' and environment.typeof(direction) == 'Vector3', 'Move expects a Vector3')
        assert(relativeToCamera == nil or type(relativeToCamera) == 'boolean', 'relativeToCamera must be a boolean')
        if relativeToCamera then error('camera-relative Humanoid movement is not implemented', 2) end
        assert(direction.X == direction.X and direction.Y == direction.Y and direction.Z == direction.Z
            and math.abs(direction.X) < math.huge and math.abs(direction.Y) < math.huge and math.abs(direction.Z) < math.huge,
            'move direction must be finite')
        local horizontal = deps.roblox.Vector3.new(direction.X, 0, direction.Z)
        local magnitude = horizontal.Magnitude
        local unit = magnitude > 0 and horizontal / magnitude or deps.roblox.Vector3.new(0, 0, 0)
        humanoidMoveInputs[self] = math.min(magnitude, 1)
        emit(names[self] .. ':Move(' .. args(direction, relativeToCamera) .. ')')
        if properties[self].MoveDirection ~= unit then
            properties[self].MoveDirection = unit
            if connections[self].Changed then fireSignal(connections[self].Changed, 'MoveDirection') end
            if connections[self]['property:MoveDirection'] then fireSignal(connections[self]['property:MoveDirection']) end
        end
    end
    local r15BodyParts = {Head=true, UpperTorso=true, LowerTorso=true, HumanoidRootPart=true,
        LeftUpperArm=true, LeftLowerArm=true, LeftHand=true, RightUpperArm=true, RightLowerArm=true, RightHand=true,
        LeftUpperLeg=true, LeftLowerLeg=true, LeftFoot=true, RightUpperLeg=true, RightLowerLeg=true, RightFoot=true}
    function methods:GetBodyPartR15(part)
        assert(objects[self] == 'Humanoid' and deps.roblox.Enum and objects[part] and methods.IsA(part, 'BasePart'), 'GetBodyPartR15 requires a BasePart')
        if parents[self] == nil or parents[part] ~= parents[self] then return deps.roblox.Enum.BodyPartR15.Unknown end
        local name = properties[part].Name
        if name == 'HumanoidRootPart' then name = 'RootPart' end
        return r15BodyParts[properties[part].Name] and deps.roblox.Enum.BodyPartR15[name] or deps.roblox.Enum.BodyPartR15.Unknown
    end
    function methods:GetLimb(part)
        assert(objects[self] == 'Humanoid' and deps.roblox.Enum and objects[part] and methods.IsA(part, 'BasePart'), 'GetLimb requires a BasePart')
        assert(parents[self] ~= nil and parents[part] == parents[self], 'part must belong to the humanoid character')
        local name = properties[part].Name
        local limb
        if name == 'Head' then limb = 'Head'
        elseif name == 'Torso' or name == 'UpperTorso' or name == 'LowerTorso' then limb = 'Torso'
        elseif name == 'Left Arm' or name == 'LeftUpperArm' or name == 'LeftLowerArm' or name == 'LeftHand' then limb = 'LeftArm'
        elseif name == 'Right Arm' or name == 'RightUpperArm' or name == 'RightLowerArm' or name == 'RightHand' then limb = 'RightArm'
        elseif name == 'Left Leg' or name == 'LeftUpperLeg' or name == 'LeftLowerLeg' or name == 'LeftFoot' then limb = 'LeftLeg'
        elseif name == 'Right Leg' or name == 'RightUpperLeg' or name == 'RightLowerLeg' or name == 'RightFoot' then limb = 'RightLeg'
        else limb = 'Unknown' end
        return deps.roblox.Enum.Limb[limb]
    end
    function methods:GetRelativeVelocityAtFloor()
        assert(objects[self] == 'Humanoid', 'GetRelativeVelocityAtFloor requires a Humanoid')
        local parent = parents[self]
        local root = parent and methods.FindFirstChild(parent, 'HumanoidRootPart')
        if root and methods.IsA(root, 'BasePart') then
            error('relative floor velocity requires unsupported floor physics', 2)
        end
        return deps.roblox.Vector3.new(0, 0, 0)
    end
    function methods:GetMoveVelocity()
        assert(objects[self] == 'Humanoid', 'GetMoveVelocity requires a Humanoid')
        return properties[self].MoveDirection * properties[self].WalkSpeed * (humanoidMoveInputs[self] or 0)
    end
    function methods:MoveTo(location, part)
        assert(environment.typeof(location) == 'Vector3', 'MoveTo expects a Vector3')
        if methods.IsA(self, 'Model') then
            assert(part == nil, 'Model:MoveTo takes one argument')
            -- Obstacle avoidance requires engine collision geometry, including terrain.
            -- Do not silently pretend to solve it when the model is in the world.
            if services.Workspace and methods.IsDescendantOf(self, services.Workspace) then
                error('Model:MoveTo obstacle avoidance is unavailable in Workspace', 2)
            end
            local root = properties[self].PrimaryPart
            if not root then
                for _, item in ipairs(methods.GetDescendants(self)) do
                    if methods.IsA(item, 'BasePart') then root = item; break end
                end
            end
            if root then
                local old = properties[root].CFrame
                local target = deps.roblox.CFrame.new(location)
                local transform = target * old:Inverse()
                for _, item in ipairs(methods.GetDescendants(self)) do
                    if methods.IsA(item, 'BasePart') then item.CFrame = transform * properties[item].CFrame end
                end
                modelPivots[self] = target
            end
            emit(names[self] .. ':MoveTo(' .. quote(location) .. ')')
            return
        end
        assert(objects[self] == 'Humanoid', 'MoveTo requires a Humanoid or Model')
        assert(part == nil or (objects[part] and methods.IsA(part, 'BasePart')), 'MoveTo part must be a BasePart or nil')
        if humanoidWalks[self] then scheduler.task.cancel(humanoidWalks[self]); humanoidWalks[self] = nil end
        emit(names[self] .. ':MoveTo(' .. args(location, part) .. ')')
        self.WalkToPoint, self.WalkToPart = location, part
        local offset = part and part.CFrame:PointToObjectSpace(location) or nil
        local function reached()
            local parent = parents[self]
            local root = parent and methods.FindFirstChild(parent, 'HumanoidRootPart')
            if not root or not methods.IsA(root, 'BasePart') then return false end
            local target = part and part.CFrame:PointToWorldSpace(offset) or location
            return (root.Position - target).Magnitude <= 1
        end
        -- No locomotion engine exists. Detect an already-reached goal, or
        -- report a timeout instead of inventing motion or a successful path.
        humanoidWalks[self] = scheduler.task.delay(reached() and 1/30 or 8, function()
            humanoidWalks[self] = nil
            if not destroyed[self] and connections[self].MoveToFinished then fireSignal(connections[self].MoveToFinished, reached()) end
        end)
    end
    function methods:TakeDamage(amount)
        assert(objects[self] == 'Humanoid', 'TakeDamage is only available on Humanoid')
        assert(type(amount) == 'number', 'damage must be a number')
        local parent = parents[self]
        if parent then
            for _, child in ipairs(children[parent]) do
                if methods.IsA(child, 'ForceField') then return end
            end
        end
        -- Go through the property setter so HealthChanged, Died and clamping
        -- follow the same path as direct assignments.
        self.Health = self.Health - amount
    end
    function methods:Fire(...)
        assert(objects[self] == 'BindableEvent', 'Fire is only available on BindableEvent')
        emit(names[self] .. ':Fire(' .. args(...) .. ')')
        fireSignal(self.Event, ...)
    end
    function methods:FireServer(...)
        assert(objects[self] == 'RemoteEvent' or objects[self] == 'UnreliableRemoteEvent',
               'FireServer is only available on RemoteEvent')
        -- Record the call; never send an actual network request.
        emit(names[self] .. ':FireServer(' .. args(...) .. ')')
    end
    game = make('DataModel', 'game')
    properties[game].PlaceId, properties[game].GameId = 0, 0
    properties[game].PlaceVersion, properties[game].JobId = 0, ''
    createService = function(name, propertyAccess)
        if not services[name] then
            local obj = make(name)
            services[name] = obj
            parents[obj] = game
            table.insert(children[game], obj)
            local expression = propertyAccess and ('game.' .. name) or ('game:GetService(' .. quote(name) .. ')')
            emit('local ' .. names[obj] .. ' = ' .. expression)
            if name == 'Players' and options.serverMode then
                for _, entry in ipairs(options.serverPlayers or {}) do
                    local player = make('Player')
                    properties[player].Name, properties[player].UserId = entry.name, entry.userId
                    properties[player].LocaleId = entry.localeId or 'en-us'
                    parents[player] = obj
                    table.insert(children[obj], player)
                    emit('local ' .. names[player] .. ' = ' .. names[obj] .. ':GetPlayerByUserId(' .. quote(entry.userId) .. ')')
                end
            end
        end
        return services[name]
    end
    function methods:GetService(name)
        assert(self == game and type(name) == 'string', 'invalid GetService call')
        return createService(name, false)
    end
    function methods:FindService(name) return services[name] end
    function methods:IsLoaded()
        assert(self == game, 'IsLoaded is only available on DataModel')
        return true
    end
    function methods:BindToSimulation(callback, frequency, priority)
        assert(objects[self] == 'RunService' and fixedSimulation, 'fixed simulation is not enabled by the host')
        frequency = frequency or deps.roblox.Enum.StepFrequency.Hz30
        if priority == nil then priority = 2000 end
        local connection = fixedSimulation.bind(callback, frequency, priority)
        emit('local ' .. names[self] .. '_simulation = ' .. names[self] .. ':BindToSimulation(' .. args(callback, frequency, priority) .. ')')
        return connection
    end
    function methods:SetPredictionMode(context, mode)
        assert(objects[self] == 'RunService' and objects[context] and not destroyed[context], 'SetPredictionMode expects a live Instance')
        inputEnum(mode, deps.roblox.Enum.PredictionMode)
        if mode == deps.roblox.Enum.PredictionMode.On then
            error('prediction and rollback are not implemented in the standalone mock', 2)
        end
        predictionModes[context] = mode
        emit(names[self] .. ':SetPredictionMode(' .. args(context, mode) .. ')')
    end
    function methods:GetPredictionStatus(context)
        assert(objects[self] == 'RunService' and objects[context] and not destroyed[context], 'GetPredictionStatus expects a live Instance')
        return deps.roblox.Enum.PredictionStatus.None -- no server-authority replication or rollback
    end
    function methods:BindToRenderStep(name, priority, callback)
        assert(objects[self] == 'RunService', 'BindToRenderStep requires RunService')
        assert(type(name) == 'string' and type(priority) == 'number' and priority == priority
            and math.abs(priority) < math.huge and type(callback) == 'function', 'invalid render binding')
        renderOrder += 1
        renderBindings[name] = {callback=callback, priority=priority, order=renderOrder}
        emit(names[self] .. ':BindToRenderStep(' .. args(name, priority, callback) .. ')')
    end
    function methods:UnbindFromRenderStep(name)
        assert(objects[self] == 'RunService' and type(name) == 'string', 'UnbindFromRenderStep requires a name')
        renderBindings[name] = nil
        emit(names[self] .. ':UnbindFromRenderStep(' .. quote(name) .. ')')
    end
    function methods:JoinToOutsiders(parts, mode)
        assert(objects[self] == 'Workspace' and type(parts) == 'table' and deps.roblox.Enum and joints,
            'JoinToOutsiders expects a list of parts')
        inputEnum(mode, deps.roblox.Enum.JointCreationMode)
        local selected, selectedSet, serialized, outsiders = {}, {}, {}, {}
        for _, part in ipairs(parts) do
            assert(objects[part] and methods.IsA(part, 'BasePart') and not destroyed[part], 'list must contain live BaseParts')
            if not selectedSet[part] then
                selectedSet[part] = true
                table.insert(serialized, quote(part))
                local ancestor = parents[part]
                while ancestor and ancestor ~= self do ancestor = parents[ancestor] end
                if ancestor == self then table.insert(selected, part) end
            end
        end
        if mode ~= deps.roblox.Enum.JointCreationMode.None and #selected > 0 then
            for _, part in ipairs(methods.GetDescendants(self)) do
                if methods.IsA(part, 'BasePart') and not selectedSet[part] then
                    assert(objects[part] ~= 'Terrain', 'surface joining with Terrain is unsupported')
                    table.insert(outsiders, part)
                end
            end
            local planned = PlanarJoin.plan(selected, outsiders, {
                objects=objects, properties=properties, enum=deps.roblox.Enum,
                connected=function(a, b)
                    for _, joint in ipairs(joints.getJoints(a)) do
                        local p = properties[joint]
                        if (p.Part0 == a and p.Part1 == b) or (p.Part0 == b and p.Part1 == a) then return true end
                    end
                    return false
                end,
            })
            emit(names[self] .. ':JoinToOutsiders({' .. table.concat(serialized, ', ') .. '}, ' .. quote(mode) .. ')')
            for _, pair in ipairs(planned) do
                local weld = make('Weld')
                emit('local ' .. names[weld] .. ' = Instance.new("Weld")')
                weld.Part0, weld.Part1 = pair[1], pair[2]
                weld.C0, weld.C1 = pair[1].CFrame:ToObjectSpace(pair[2].CFrame), deps.roblox.CFrame.new()
                weld.Parent = pair[1]
            end
        else
            emit(names[self] .. ':JoinToOutsiders({' .. table.concat(serialized, ', ') .. '}, ' .. quote(mode) .. ')')
        end
    end
    function methods:UnjoinFromOutsiders(parts)
        assert(objects[self] == 'Workspace' and type(parts) == 'table', 'UnjoinFromOutsiders expects a list of parts')
        local selected, serialized = {}, {}
        for i, part in ipairs(parts) do
            assert(objects[part] and methods.IsA(part, 'BasePart'), 'list must contain BaseParts')
            selected[part] = true; serialized[i] = quote(part)
        end
        local toDestroy = {}
        for _, item in ipairs(methods.GetDescendants(self)) do
            if methods.IsA(item, 'JointInstance') or methods.IsA(item, 'WeldConstraint') then
                local a, b = properties[item].Part0, properties[item].Part1
                if a and b and (not not selected[a]) ~= (not not selected[b]) then table.insert(toDestroy, item) end
            end
        end
        emit(names[self] .. ':UnjoinFromOutsiders({' .. table.concat(serialized, ', ') .. '})')
        for _, item in ipairs(toDestroy) do destroyRecursive(item) end
    end
    function methods:SetTextureOffset(offset)
        assert(objects[self] == 'Beam', 'SetTextureOffset requires Beam')
        if offset == nil then offset = 0 end
        assert(type(offset) == 'number' and offset == offset and math.abs(offset) < math.huge,
            'texture offset must be finite')
        -- With no texture the documented operation has no effect. A textured
        -- beam would require an animation/rendering backend, which is absent.
        assert(properties[self].Texture == nil or properties[self].Texture == '', 'textured beam animation is unavailable')
        emit(names[self] .. ':SetTextureOffset(' .. quote(offset) .. ')')
    end
    function methods:GetMixerTime()
        assert(objects[self] == 'SoundService' and deps.audioMixerTime, 'host audio mixer is unavailable')
        local value = deps.audioMixerTime()
        assert(type(value) == 'number' and value == value and math.abs(value) < math.huge,
            'host returned an invalid mixer time')
        assert(lastMixerTime == nil or value >= lastMixerTime, 'host mixer clock moved backwards')
        lastMixerTime = value
        return value
    end
    function methods:GetRealPhysicsFPS()
        assert(objects[self] == 'Workspace' and deps.physicsMetrics, 'host physics metrics are unavailable')
        local metrics = deps.physicsMetrics()
        local value = type(metrics) == 'table' and metrics.fps
        assert(type(value) == 'number' and value == value and value >= 0 and value < math.huge, 'invalid host physics FPS')
        return value
    end
    function methods:GetPhysicsThrottling()
        assert(objects[self] == 'Workspace' and deps.physicsMetrics, 'host physics metrics are unavailable')
        local metrics = deps.physicsMetrics()
        local value = type(metrics) == 'table' and metrics.throttling
        assert(type(value) == 'number' and value == value and value >= 0 and value <= 100 and value % 1 == 0,
            'invalid host physics throttling')
        return value
    end
    function methods:GetNumAwakeParts()
        assert(objects[self] == 'Workspace' and deps.physicsMetrics, 'host physics metrics are unavailable')
        local metrics = deps.physicsMetrics()
        local value = type(metrics) == 'table' and metrics.awakeParts
        assert(type(value) == 'number' and value == value and value >= 0 and value < math.huge and value % 1 == 0,
            'invalid host awake part count')
        return value
    end
    function methods:GetServerTimeNow()
        assert(objects[self] == 'Workspace', 'GetServerTimeNow requires Workspace')
        assert(options.serverEpoch ~= nil, 'mock client is not connected to a configured server clock')
        return options.serverEpoch + scheduler.clock()
    end
    function methods:PGSIsEnabled()
        assert(objects[self] == 'Workspace', 'PGSIsEnabled requires Workspace')
        return false -- This implementation has no PGS solver.
    end
    function methods:IsClient()
        assert(objects[self] == 'RunService', 'IsClient is only available on RunService')
        return not options.serverMode
    end
    function methods:IsServer()
        assert(objects[self] == 'RunService', 'IsServer is only available on RunService')
        return options.serverMode == true
    end
    function methods:IsStudio()
        assert(objects[self] == 'RunService', 'IsStudio is only available on RunService')
        return options.studioMode == true
    end
    function methods:IsRunning()
        assert(objects[self] == 'RunService', 'IsRunning is only available on RunService')
        return true -- This headless client is executing a running script.
    end
    function methods:IsRunMode()
        assert(objects[self] == 'RunService', 'IsRunMode is only available on RunService')
        return false -- No Studio Run mode is simulated.
    end
    function methods:IsResimulating()
        assert(objects[self] == 'RunService', 'IsResimulating is only available on RunService')
        return false -- No rollback/resimulation is performed.
    end
    function methods:GetTeams()
        assert(objects[self] == 'Teams', 'GetTeams is only available on Teams')
        local result = {}
        for _, child in ipairs(children[self]) do
            if methods.IsA(child, 'Team') then table.insert(result, child) end
        end
        return result
    end
    function methods:HttpGet(url)
        assert(self == game and type(url) == 'string', 'invalid HttpGet call')
        emit('game:HttpGet(' .. quote(url) .. ')')
        error('network requests are disabled in the experimental mock', 2)
    end
    local instance = {}
    local abstractClasses = {Instance=true, DataModel=true, ServiceProvider=true, PVInstance=true,
        WorldRoot=true, BasePart=true, GuiBase2d=true, GuiObject=true, LayerCollector=true,
        LuaSourceContainer=true, BaseScript=true, ValueBase=true, Workspace=true, Terrain=true,
        DataStore=true, GlobalDataStore=true, OrderedDataStore=true, DataStoreKeyInfo=true, DataStoreService=true,
        Pages=true, DataStorePages=true}
    function instance.new(class, parent)
        assert(type(class) == 'string', 'class name must be a string')
        if abstractClasses[class] then error('instance class is not creatable: ' .. class, 2) end
        if deps.reflection then
            local info = classInfo(class)
            if not info then error('unknown instance class: ' .. class, 2) end
            if info.Tags and table.find(info.Tags, 'NotCreatable') then
                error('instance class is not creatable: ' .. class, 2)
            end
        end
        local obj = make(class)
        emit('local ' .. names[obj] .. ' = Instance.new(' .. quote(class) .. ')')
        if parent ~= nil then obj.Parent = parent end
        return obj
    end
    local function recordCall(name, ...)
        emit(name .. '(' .. args(...) .. ')')
    end
    scheduler = Scheduler.new({
        maxSteps = options.maxSchedulerSteps,
        onWait = function(duration) recordCall('task.wait', duration) end,
        onStep = function()
            -- Flush mirrored events between scheduler steps; a file write
            -- yields, which is only safe here, outside every script thread.
            if not onEvent or #pendingMirror == 0 then return end
            local lines = {}
            for i, text in ipairs(pendingMirror) do
                lines[i] = (string.gsub(text, '.',
                    function(c) return string.format('%02x', string.byte(c)) end))
            end
            pendingMirror = {}
            local ok = pcall(onEvent, table.concat(lines, '\n'))
            if not ok then onEvent = nil end  -- a broken mirror must never kill the trace
        end,
        nextBoundary = function() return fixedSimulation and fixedSimulation.nextTime() end,
        onAdvance = function(delta)
            if ballistics and services.Workspace then ballistics.advance(services.Workspace, delta) end
            if fixedSimulation then fixedSimulation.advance() end
            -- One simulated render step per virtual-clock advance, not a frame loop.
            local snapshot = {}
            for name, binding in pairs(renderBindings) do table.insert(snapshot, {name=name, binding=binding}) end
            table.sort(snapshot, function(a, b)
                if a.binding.priority == b.binding.priority then return a.binding.order < b.binding.order end
                return a.binding.priority < b.binding.priority
            end)
            for _, entry in ipairs(snapshot) do
                if renderBindings[entry.name] == entry.binding then scheduler.invoke(entry.binding.callback, delta) end
            end
        end,
    })
    logging = LogService.new({enum=deps.roblox.Enum, clock=scheduler.clock,
        onMessage=function(message, kind)
            local service = services.LogService
            if service and connections[service].MessageOut then fireSignal(connections[service].MessageOut, message, kind) end
        end})
    local fakeTask = scheduler.task
    local scriptCoroutine = table.clone(coroutine)
    scriptCoroutine.resume = scheduler.resumeManual
    scriptCoroutine.wrap = function(fn)
        local thread = coroutine.create(fn)
        return function(...)
            local result = table.pack(scheduler.resumeManual(thread, ...))
            if not result[1] then error(result[2], 2) end
            return table.unpack(result, 2, result.n)
        end
    end
    -- Explicit allowlist: no host require, process, filesystem or setfenv.
    environment = {
        assert=assert, error=error, ipairs=ipairs, pairs=pairs, next=next,
        pcall=pcall, xpcall=xpcall, select=select, tonumber=tonumber, tostring=tostring,
        type=type, unpack=unpack, rawequal=rawequal, rawget=rawget, rawset=rawset,
        setmetatable=setmetatable, getmetatable=getmetatable,
        math=math, string=string, table=table, coroutine=scriptCoroutine, bit32=bit32,
        utf8=utf8, buffer=buffer, task=fakeTask,
        -- Roblox exposes os.time/date/diff.time and clock; time derives from
        -- the server epoch + virtual clock (never the host wall clock), date
        -- formats that timestamp, and difftime stays a pure subtraction.
        os=setmetatable({
            clock=scheduler.clock,
            time=function(t)
                if type(t) == 'table' and t.year then
                    -- Same fields as Roblox's os.time table form; the epoch is
                    -- fixed so the result stays deterministic.
                    local year, month = t.year or 1970, t.month or 1
                    local day, hour = t.day or 1, t.hour or 0
                    local min, sec = t.min or 0, t.sec or 0
                    local isdst = t.isdst
                    local base = {year=year, month=month, day=day, hour=hour,
                                  min=min, sec=sec, isdst=isdst}
                    return (os_time(base))
                end
                return (options.serverEpoch or 0) + scheduler.clock()
            end,
            date=function(format, instant)
                local stamp = instant or (options.serverEpoch or 0) + scheduler.clock()
                return format_date(format, stamp)
            end,
            difftime=function(a, b) return a - b end,
        }, {__index=function(_t, key) error(("attempt to index os.%s (not available in Roblox)"):format(tostring(key)), 2) end}), game=game, Instance=instance,
        print=function(...) recordCall('print', ...); logging.ordinary('print', ...) end,
        warn=function(...) recordCall('warn', ...); logging.ordinary('warn', ...) end,
    }
    environment.typeof = function(value)
        if objects[value] then return 'Instance' end
        if mockTypes[value] then return mockTypes[value] end
        local detected = deps.typeof(value)
        if detected == 'vector' then return 'Vector3' end
        return detected
    end
    if options.serverMode and deps.roblox.Enum then
        receipts = Receipts.new({enum=deps.roblox.Enum, typeof=environment.typeof, mockTypes=mockTypes})
    end
    if options.studioMode and deps.roblox.Enum then
        webStream = WebStream.new({enum=deps.roblox.Enum, typeof=environment.typeof, mockTypes=mockTypes,
            signal=signal, fire=fireSignal, open=function(kind, requestOptions, notify)
                local adapter = deps.adapters and deps.adapters.webstream
                assert(type(adapter) == 'table' and type(adapter.Open) == 'function', 'web stream host adapter is unavailable')
                return adapter.Open(kind, requestOptions, notify)
            end})
    end
    if options.fixedSimulation == true and deps.roblox.Enum then
        fixedSimulation = FixedSimulation.new({enum=deps.roblox.Enum, typeof=environment.typeof,
            clock=scheduler.clock, invoke=scheduler.invoke, limited=scheduler.limited, exhaust=scheduler.exhaust,
            maxSteps=options.maxSchedulerSteps or 20000,
            connection=function(callback) return signal():Connect(callback) end})
    end
    for _, key in ipairs({'Vector3','Vector2','CFrame','Color3','UDim','UDim2','Enum','BrickColor',
        'NumberRange','NumberSequence','NumberSequenceKeypoint','ColorSequence','ColorSequenceKeypoint',
        'PhysicalProperties','Ray','Rect','Axes','Faces','Font','Content','Region3','Region3int16',
        'Vector2int16','Vector3int16','UniqueId'}) do
        if deps.roblox[key] ~= nil then environment[key] = deps.roblox[key] end
    end
    joints = Joints.new({objects=objects, properties=properties, parents=parents,
        isA=methods.IsA, getDescendants=methods.GetDescendants})
    if deps.roblox.Vector3 and deps.roblox.CFrame then
        ballistics = Ballistics.new(deps, {properties=properties, parents=parents,
            isA=methods.IsA, getDescendants=methods.GetDescendants})
    end
    if deps.roblox.UDim2 and deps.roblox.Vector2 then
        paths2d = Path2D.new(deps, {mockTypes=mockTypes, closed=function(obj) return properties[obj].Closed end})
        environment.Path2DControlPoint = paths2d.Key
    end
    if deps.roblox.Enum and deps.roblox.CFrame then
        rotationCurves = RotationCurve.new(deps, {mockTypes=mockTypes})
        environment.RotationCurveKey = rotationCurves.Key
    end
    if deps.roblox.Enum then
        tween = Tween.new(deps, {
            objects=objects, properties=properties, mockTypes=mockTypes, make=make,
            typeof=environment.typeof, task=scheduler.task, clock=scheduler.clock,
            canTween=function(obj, key)
                local descriptor, known = propertyDescriptor(objects[obj], key)
                if descriptor then
                    return descriptor.Scriptability ~= 'Read' and descriptor.Scriptability ~= 'None'
                        and not (descriptor.Tags and table.find(descriptor.Tags, 'ReadOnly'))
                end
                return not known and properties[obj][key] ~= nil
            end,
            fireProperty=function(obj, key)
                if connections[obj].Changed then fireSignal(connections[obj].Changed, key) end
                local changed = connections[obj]['property:' .. key]
                if changed then fireSignal(changed) end
            end,
            fireCompleted=function(obj, state)
                if connections[obj].Completed then fireSignal(connections[obj].Completed, state) end
            end,
        })
        environment.TweenInfo = tween.TweenInfo
    end
    if deps.roblox.Enum and deps.roblox.Vector3 and deps.roblox.CFrame then
        spatial = Spatial.new(deps, {
            objects=objects, properties=properties, parents=parents, mockTypes=mockTypes,
            isA=methods.IsA, getDescendants=methods.GetDescendants, typeof=environment.typeof,
            collisionGroups=groups,
        })
        environment.RaycastParams = spatial.RaycastParams
        environment.OverlapParams = spatial.OverlapParams
    end
    local workspace = make('Workspace', 'workspace')
    services.Workspace = workspace
    parents[workspace] = game
    table.insert(children[game], workspace)
    environment.workspace = workspace
    datastore = DataStore.new({objects=objects, properties=properties, destroyed=destroyed, make=make,
        serverMode=options.serverMode == true, signal=signal, fire=fireSignal,
        clock=function() return (options.serverEpoch or 0) + scheduler.clock() end,
        recordStore=function(obj, service, storeName, scope, ordered)
            local method = ordered and 'GetOrderedDataStore' or 'GetDataStore'
            emit('local ' .. names[obj] .. ' = ' .. names[service] .. ':' .. method .. '(' .. args(storeName, scope) .. ')')
        end})
    HostBridges.install(methods, restrictedMethods, {
        objects=objects, destroyed=destroyed, properties=properties, isA=methods.IsA,
        typeof=environment.typeof, enum=deps.roblox.Enum,
        localPlayer=function() return createService('Players', false).LocalPlayer end,
        serverMode=options.serverMode == true, internalTest=options.internalTestCapabilities == true,
        serverPlayer=function(player) return parents[player] == createService('Players', false) end,
        record=function(obj, method, ...) emit(names[obj] .. ':' .. method .. '(' .. args(...) .. ')') end,
        propertyChanged=function(obj, key)
            if connections[obj].Changed then fireSignal(connections[obj].Changed, key) end
            local sig = connections[obj]['property:' .. key]
            if sig then fireSignal(sig) end
        end,
    }, deps.adapters)
    environment._G = environment
    environment._ENV = environment
    -- Never return a host frame or a host function environment. The real
    -- getfenv/setfenv/debug functions would defeat this namespace boundary.
    environment.getfenv = function() return environment end
    environment.getgenv = function() return environment end
    environment.debug = {getinfo = function() return {} end}
    -- The globals obfuscator sanity checks probe for. They exist in every
    -- Roblox runtime, so `type(tick) == 'function'` and friends must not be
    -- the thing that makes a dump die on a stock check.
    --   tick: seconds since the Unix epoch (deprecated in Roblox, still
    --         present); derived from the virtual clock, never the host's.
    --   time / elapsedTime: seconds since this run started (elapsedTime is
    --         documented as "since Roblox was started"; for a single-run
    --         trace both are the run's age, which is what checks compare).
    --   wait/spawn/delay: the deprecated scheduling trio; routed to the
    --         scheduler's virtual time exactly like their task.* replacements
    --         so traces advance deterministically.
    --   shared: the cross-script table; one table per logger instance.
    --   script: a real instance (a Script in ServerScriptService) — the
    --         script's own identity, what `script.Name` checks read.
    --   Workspace: the PascalCase alias of the workspace global.
    --   string.dump: Roblox refuses to serialize script functions; it
    --         errors with this fixed message instead of returning bytecode.
    local sharedTable = {}
    environment.tick = function() return (options.serverEpoch or 0) + scheduler.clock() end
    environment.time = scheduler.clock
    environment.elapsedTime = scheduler.clock
    environment.wait = function(duration)
        return fakeTask.wait(duration)
    end
    environment.spawn = function(fn, ...) return fakeTask.spawn(fn, ...) end
    environment.delay = function(t, fn, ...) return fakeTask.delay(t, fn, ...) end
    environment.shared = sharedTable
    environment.Workspace = workspace
    do
        -- The script's own identity. Created off the recording path (bare
        -- make + direct property pokes, no emit) so the trace does not open
        -- with the logger's own bookkeeping; what checks read is
        -- `script.Name`, `script.ClassName` and `script.Parent`, all real.
        local scriptInstance = make('Script', 'CatLogScript')
        properties[scriptInstance].Name = 'LoggerScript'
        local container = services.ServerScriptService
        if not container then
            container = make('ServerScriptService')
            services.ServerScriptService = container
            parents[container] = game
            table.insert(children[game], container)
        end
        parents[scriptInstance] = container
        table.insert(children[container], scriptInstance)
        environment.script = scriptInstance
    end
    environment.string = table.clone(environment.string or string)
    environment.string.dump = function()
        error('unable to dump given function', 2)
    end
    local chunks, chunkBytes = {}, 0
    -- Deterministic civil-time helpers for the os.time/os.date mocks: pure
    -- Luau so no host clock or locale can leak into a trace. The reference
    -- is the Unix epoch; every conversion is the textbook algorithm.
    local function daysFromCivil(y, m, d)
        y = m <= 2 and y - 1 or y
        local era = math.floor(y / 400)
        local yoe = y - era * 400
        local mp = (m + 9) % 12
        local doy = math.floor((153 * mp + 2) / 5) + d - 1
        local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
        return era * 146097 + doe - 719468
    end
    local function civilFromDays(z)
        z = z + 719468
        local era = math.floor(z / 146097)
        local doe = z - era * 146097
        local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524)
                                - math.floor(doe / 146096)) / 365)
        local y = yoe + era * 400
        local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
        local mp = math.floor((5 * doy + 2) / 153)
        local d = doy - math.floor((153 * mp + 2) / 5) + 1
        local m = mp < 10 and mp + 3 or mp - 9
        return (m <= 2 and y + 1 or y), m, d
    end
    os_time = function(t)
        -- os.time table form: fields year/month/day/hour/min/sec/isdst.
        local days = daysFromCivil(t.year or 1970, t.month or 1, t.day or 1)
        return days * 86400 + (t.hour or 0) * 3600 + (t.min or 0) * 60 + (t.sec or 0)
    end
    local WEEKDAYS = {'Sunday','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday'}
    local MONTHS = {'January','February','March','April','May','June','July',
        'August','September','October','November','December'}
    format_date = function(format, stamp)
        if format == nil or format == '*t' then
            local days = math.floor(stamp / 86400)
            local rem = stamp % 86400
            local y, m, d = civilFromDays(days)
            return {year=y, month=m, day=d, hour=math.floor(rem / 3600),
                min=math.floor((rem % 3600) / 60), sec=rem % 60,
                weekday=(days + 4) % 7 + 1, -- 1970-01-01 was a Thursday
                monthname=MONTHS[m], dayname=WEEKDAYS[(days + 4) % 7 + 1]}
        end
        if format == '!*t' then return format_date('*t', stamp) end
        local days = math.floor(stamp / 86400)
        local rem = stamp % 86400
        local y, m, d = civilFromDays(days)
        local hour, min, sec = math.floor(rem / 3600), math.floor((rem % 3600) / 60), rem % 60
        local wd = (days + 4) % 7 + 1
        return (string.gsub(format, '%%[a-zA-Z%%]', function(c)
            local key = string.sub(c, 2, 2)
            local map = {
                Y=string.format('%04d', y), y=string.format('%02d', y % 100),
                m=string.format('%02d', m), d=string.format('%02d', d),
                H=string.format('%02d', hour), M=string.format('%02d', min),
                S=string.format('%02d', math.floor(sec)),
                A=WEEKDAYS[wd], a=WEEKDAYS[wd]:sub(1, 3),
                B=MONTHS[m], b=MONTHS[m]:sub(1, 3),
                p=hour < 12 and 'AM' or 'PM',
                I=string.format('%02d', hour % 12 == 0 and 12 or hour % 12),
                j=string.format('%03d', days - daysFromCivil(y, 1, 1) + 1),
                w=tostring(wd - 1), x='', X='', c='',
            }
            if key == '%' then return '%' end
            return map[key] or c
        end))
    end
    -- Roblox rejects a function with more than 200 locals at compile time
    -- ("Out of local registers when trying to allocate <name>: exceeded
    -- limit 200"); open-source Luau accepts hundreds, so sanity checks that
    -- assert loadstring's error message see nil instead and die on the next
    -- line. Count locals per function before compiling: every declared name
    -- (including for-in control variables and parameters, which Roblox also
    -- counts) is a register slot, and a limit hit anywhere fails the whole
    -- chunk with the same message shape Roblox prints.
    local function countLocals(source)
        -- Tokenize once: words, numbers, strings, comments and operators.
        -- A hand lexer is unavoidable here (Luau exposes no AST from load),
        -- but it only needs to be correct about structure, not semantics:
        -- word boundaries decide what is a declaration and what is not.
        local maxLocals = 0
        local depth = 0
        local counts = {[0] = 0}
        local i, n = 1, #source
        local function word()
            local s = i
            while i <= n and string.match(string.sub(source, i, i), '[%w_]') do i += 1 end
            return string.sub(source, s, i - 1)
        end
        local function skipSpaceAndComments()
            while i <= n do
                local c = string.sub(source, i, i)
                if c == ' ' or c == '\t' or c == '\r' or c == '\n' then
                    i += 1
                elseif c == '-' and string.sub(source, i + 1, i + 1) == '-' then
                    if string.sub(source, i + 2, i + 3) == '--[[' then i = i + 1 end
                    if string.sub(source, i + 2, i + 3) == '[[' then
                        local close = string.find(source, ']]', i + 4, true)
                        i = close and close + 2 or n + 1
                    else
                        local nl = string.find(source, '\n', i + 2)
                        i = nl and nl + 1 or n + 1
                    end
                else
                    break
                end
            end
        end
        local function skipString()
            local q = string.sub(source, i, i)
            if q == '"' or q == "'" then
                i += 1
                while i <= n do
                    if string.sub(source, i, i) == '\\' then i += 2
                    elseif string.sub(source, i, i) == q then i += 1; break
                    else i += 1 end
                end
            elseif q == '[' and (string.sub(source, i + 1, i + 2) == '[['
                                 or string.sub(source, i + 1, i + 2) == '[=') then
                local eqs = string.match(string.sub(source, i + 1, i + 2), '%[=+') or ''
                local close = string.find(source, ']' .. eqs .. ']', i + 2, true)
                i = close and close + #eqs + 2 or n + 1
            end
        end
        local function bump(amount)
            counts[depth] = (counts[depth] or 0) + amount
            if counts[depth] > maxLocals then maxLocals = counts[depth] end
        end
        while i <= n do
            skipSpaceAndComments()
            if i > n then break end
            local c = string.sub(source, i, i)
            if c == '"' or c == "'" or (c == '[' and string.sub(source, i + 1, i + 2) == '[[')
               or (c == '[' and string.sub(source, i + 1, i + 2) == '[=') then
                skipString()
            elseif c:match('[%w_]') then
                local w = word()
                if w == 'local' then
                    -- local a, b = ... / local function f(...) ... end
                    skipSpaceAndComments()
                    local w2 = (i <= n and string.sub(source, i, i):match('[%w_]')) and word() or ''
                    if w2 == 'function' then
                        bump(1)  -- the function's own local name
                        -- fall through to generic function-param handling below
                        -- by faking a '(' immediately after the name
                        skipSpaceAndComments()
                        local fname = (i <= n and string.sub(source, i, i):match('[%w_]')) and word() or ''
                        skipSpaceAndComments()
                        if string.sub(source, i, i) == '(' then
                            i += 1
                            local pc = 0
                            while i <= n and string.sub(source, i, i) ~= ')' do
                                skipSpaceAndComments()
                                if i > n then break end
                                local p = word()
                                if p ~= '' and p ~= '...' then pc += 1 end
                                if string.sub(source, i, i) == ',' then i += 1 end
                            end
                            i += 1
                            depth += 1; counts[depth] = 0
                            -- params belong to the NEW function scope
                            counts[depth] += pc
                            if counts[depth] > maxLocals then maxLocals = counts[depth] end
                        end
                    else
                        -- plain local declaration list
                        local names = 0
                        if w2 ~= '' and string.match(w2, '^[%a_][%w_]*$') then names += 1 end
                        while true do
                            skipSpaceAndComments()
                            local nxt = string.sub(source, i, i)
                            if nxt == ',' then
                                i += 1
                                skipSpaceAndComments()
                                local nm = (i <= n and string.sub(source, i, i):match('[%w_]')) and word() or ''
                                if nm ~= '' and string.match(nm, '^[%a_][%w_]*$') then names += 1 end
                            elseif nxt == '<' then
                                -- attribute: <const> / <type> — skip to '>'
                                while i <= n and string.sub(source, i, i) ~= '>' do i += 1 end
                                i += 1
                            else
                                break
                            end
                        end
                        bump(names)
                    end
                elseif w == 'function' then
                    -- function Name:name(...) or function(...) — the params
                    -- open a new scope; the name (dot chain) is not a local.
                    skipSpaceAndComments()
                    if (i <= n and string.sub(source, i, i):match('[%w_]')) then
                        word()  -- name
                        skipSpaceAndComments()
                        while string.sub(source, i, i) == '.' or string.sub(source, i, i) == ':' do
                            i += 1
                            skipSpaceAndComments()
                            word()
                            skipSpaceAndComments()
                        end
                    end
                    if string.sub(source, i, i) == '(' then
                        i += 1
                        local pc = 0
                        while i <= n and string.sub(source, i, i) ~= ')' do
                            skipSpaceAndComments()
                            if i > n then break end
                            local p = word()
                            if p ~= '' and p ~= '...' then pc += 1 end
                            if string.sub(source, i, i) == ',' then i += 1 end
                        end
                        i += 1
                        depth += 1; counts[depth] = 0
                        counts[depth] += pc
                        if counts[depth] > maxLocals then maxLocals = counts[depth] end
                    end
                elseif w == 'for' then
                    -- for a, b = / for k, v in — all control vars are locals
                    local names = 0
                    while i <= n do
                        skipSpaceAndComments()
                        local nm = (i <= n and string.sub(source, i, i):match('[%w_]')) and word() or ''
                        if nm == '' then break end
                        names += 1
                        skipSpaceAndComments()
                        local nxt = string.sub(source, i, i)
                        if nxt == ',' then i += 1
                        elseif nxt == '=' or string.match(nxt, 'in') then break
                        else break end
                    end
                    bump(names)
                else
                    -- any other word: skip (calls, globals, keywords)
                end
            else
                i += 1
            end
        end
        return maxLocals
    end
    environment.loadstring = function(source)
        if type(source) ~= 'string' then return nil, 'source must be a string' end
        if #source > (options.maxChunkBytes or 1024 * 1024) then return nil, 'chunk too large' end
        if #chunks < 64 and chunkBytes + #source <= 4 * 1024 * 1024 then
            table.insert(chunks, source)
            chunkBytes += #source
        end
        local over = countLocals(source)
        if over > 200 then
            return nil, 'Out of local registers when trying to allocate v' .. math.min(over, 201) ..
                ': exceeded limit 200'
        end
        local ok, result = pcall(deps.load, source, environment)
        if not ok then
            -- Preserve the real compiler's numeric limit without exposing host
            -- paths or stack traces supplied by an embedded loader. Never
            -- invent a limit when the backend actually compiled the chunk.
            local limit = type(result) == 'string' and string.match(result, 'exceeded limit (%d+)')
            if limit and #limit <= 8 then return nil, 'compiler exceeded limit ' .. limit end
            return nil, 'invalid source'
        end
        return result
    end
    local instanceLogger, used = {}, false
    -- Explicit host-only simulated receipt delivery; never exposed to scripts.
    -- No payment is made, and unhandled/errors are reported to the host.
    function instanceLogger.deliverReceipt(receipt)
        assert(receipts and used, 'receipt delivery requires an initialized simulated server')
        return receipts.deliver(receipt)
    end
    function instanceLogger.run(source)
        assert(not used, 'logger instances are single-use')
        used = true
        local ok, closure = pcall(deps.load, source, environment)
        if not ok then return {status='compile_error', events=events, chunks=chunks,
                               error=type(closure) == 'string' and string.sub(closure, 1, 500) or ''} end
        local state, reason, callbackErrors, scheduledCallbacks, pendingTasks = scheduler.run(closure)
        -- A script or callback may catch the stop error; the recording is
        -- still truncated and must not be reported as completed.
        local status = limitExceeded and 'event_limit' or state
        return {status=status, events=events, chunks=chunks,
                error=type(reason) == 'string' and string.sub(reason, 1, 500) or '',
                callback_errors=callbackErrors, unsupported_values=unsupportedValues,
                signal_subscriptions=subscriptions, scheduled_callbacks=scheduledCallbacks,
                pending_tasks=pendingTasks}
    end
    return instanceLogger
end
return Logger
