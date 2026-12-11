-- ts a file that came from discord.gg/tbjBPTRnph & @feariosz0

if getfenv and type(getfenv) == "function" then
    local env = getfenv()
    if env then
        env._VERSION = "Luau"
    end
end
_G._VERSION = "Luau"
local fs = require("@lune/fs")
local _print = print
local proc = require("@lune/process")
local stdio = require("@lune/stdio")
local serde = require("@lune/serde")
local native_roblox = require("@lune/roblox")
local hash_mod = require("./core/io/hash")
-- Load the network module only when an HTTP helper actually needs it.
-- This avoids initializing Lune's network backend during offline Linux startup.
local nett = function()
    return require("@lune/net")
end
local _luau
do
    local ok, mod = pcall(require, "@lune/luau")
    _luau = ok and mod or nil
end
local class_members = {}
local class_superclass = {}
local api_dump_content = fs.readFile("core/io/apidump.json")
local api_dump = serde.decode("json", api_dump_content)
for _, class_data in ipairs(api_dump.Classes) do
    local className = class_data.Name
    class_superclass[className] = class_data.Superclass
    local members = {}
    for _, member in ipairs(class_data.Members) do
        local mtype = member.MemberType
        local mname = member.Name
        local is_readonly = false
        local is_not_scriptable = false
        if member.Tags then
            for _, tag in ipairs(member.Tags) do
                if tag == "ReadOnly" then is_readonly = true end
                if tag == "NotScriptable" then is_not_scriptable = true end
            end
        end
        members[mname] = {
            Type = mtype,
            ReadOnly = is_readonly,
            NotScriptable = is_not_scriptable,
            ValueType = member.ValueType,
            ReturnType = member.ReturnType,
        }
    end
    class_members[className] = members
end
-- real enum data from the dump: EnumItem proxies resolve Name/Value and
-- GetEnumItems/FromName answer from the actual Roblox enum tables
local enum_data = {}
for _, enum_entry in ipairs(api_dump.Enums or {}) do
    local ename = enum_entry.Name
    local items = {}
    local by_name = {}
    for _, item in ipairs(enum_entry.Items or {}) do
        local entry = { Name = item.Name, Value = item.Value }
        items[#items + 1] = entry
        by_name[item.Name] = entry
    end
    enum_data[ename] = { Items = items, ByName = by_name }
end
class_superclass["InternalSyncService"] = class_superclass["InternalSyncService"] or "Instance"
class_members["InternalSyncService"] = class_members["InternalSyncService"] or {}
class_superclass["AuroraHandle"] = class_superclass["AuroraHandle"] or "Object"
class_members["AuroraHandle"] = class_members["AuroraHandle"] or {}
class_superclass["AuroraScript"] = class_superclass["AuroraScript"] or "LuaSourceContainer"
class_members["AuroraScript"] = class_members["AuroraScript"] or {}
class_superclass["AuroraScriptService"] = class_superclass["AuroraScriptService"] or "Instance"
class_members["AuroraScriptService"] = class_members["AuroraScriptService"] or {}
class_superclass["InternalSyncItem"] = class_superclass["InternalSyncItem"] or "Instance"
class_members["InternalSyncItem"] = class_members["InternalSyncItem"] or {}
class_superclass["ConversationalAIAcceptanceService"] = class_superclass["ConversationalAIAcceptanceService"] or "Instance"
class_members["ConversationalAIAcceptanceService"] = class_members["ConversationalAIAcceptanceService"] or {}
class_superclass["AuroraService"] = class_superclass["AuroraService"] or "Instance"
class_members["AuroraService"] = class_members["AuroraService"] or {}
class_superclass["EmotesPages"] = class_superclass["EmotesPages"] or "InventoryPages"
class_members["EmotesPages"] = class_members["EmotesPages"] or {}
class_members["WrapLayer"]["TemporaryReferenceId"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {🛠️AvatarAppearance} {RobloxEngine}" } }
class_members["BevelMesh"]["Bulge"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["BevelMesh"]["Bevel"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["MeshPart"]["RenderFidelityReplicate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "RenderFidelity" } }
class_members["MeshPart"]["MeshID"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["MeshPart"]["InitialSize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Vector3 {🛠️Basic} {RobloxEngine}" } }
class_members["MeshPart"]["AlternateMeshHash"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Basic} {RobloxEngine}" } }
class_members["MeshPart"]["PhysicsData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️Basic} {RobloxEngine}" } }
class_members["MeshPart"]["VertexCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Basic} {RobloxEngine}" } }
class_members["MeshPart"]["SolidMeshHolder"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "NetAssetRef" } }
class_members["RolloutValidation"]["ThirdSharedString"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {RobloxEngine}" } }
class_members["RolloutValidation"]["SecondSharedExpectedValue"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["RolloutValidation"]["GenerationStrategy"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["RolloutValidation"]["FirstSharedString"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {RobloxEngine}" } }
class_members["RolloutValidation"]["AdditionalFluffTwo"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["RolloutValidation"]["FirstBinaryExpectedValue"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["RolloutValidation"]["ThirdBinaryString"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["RolloutValidation"]["ThirdBinaryExpectedValue"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["RolloutValidation"]["CreationVersion"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["RolloutValidation"]["AdditionalFluffOne"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["RolloutValidation"]["ThirdSharedExpectedValue"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["RolloutValidation"]["SecondBinaryExpectedValue"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["RolloutValidation"]["SecondBinaryString"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["RolloutValidation"]["AdditionalFluffThree"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["RolloutValidation"]["FirstBinaryString"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["RolloutValidation"]["SecondSharedString"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {RobloxEngine}" } }
class_members["RolloutValidation"]["FirstSharedExpectedValue"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["WeldConstraint"]["State"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["WeldConstraint"]["CFrame1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["WeldConstraint"]["CFrame0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["WeldConstraint"]["Part0Internal"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BasePart" } }
class_members["WeldConstraint"]["Part1Internal"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BasePart" } }
class_members["Folder"]["ReplicatedGuiInsertionOrder"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["EditableService"]["EditableStatus"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "EditableStatus {RobloxEngine}" } }
class_members["BallSocketConstraint"]["MaxFrictionTorqueXml"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Accoutrement"]["BackendAccoutrementState"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["PartOperationAsset"]["ChildData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["PartOperationAsset"]["MeshData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["LuaSourceContainer"]["CachedRemoteSource"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["LuaSourceContainer"]["isPlayerScript"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["LuaSourceContainer"]["CachedRemoteSourceLoadState"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["LuaSourceContainer"]["HasAssociatedDrafts"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["LuaSourceContainer"]["ScriptGuid"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["LuaSourceContainer"]["SandboxedSource"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["LuaSourceContainer"]["IsDifferentFromFileSystem"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["SkateboardPlatform"]["MoveState"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "MoveState" } }
class_members["AnimationRigData"]["transform"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["AnimationRigData"]["name"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["AnimationRigData"]["label"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["AnimationRigData"]["parent"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["AnimationRigData"]["postTransform"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["AnimationRigData"]["preTransform"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["TextLabel"]["Confidential"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️UI} {RobloxEngine}" } }
class_members["BaseWrap"]["HSRMeshIdData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {🛠️AvatarAppearance} {RobloxEngine}" } }
class_members["BaseWrap"]["HSRData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {🛠️AvatarAppearance} {RobloxEngine}" } }
class_members["BaseWrap"]["ImportInProcess"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["BaseWrap"]["TemporaryCageMeshId"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {🛠️AvatarAppearance} {RobloxEngine}" } }
class_members["TeamCreateData"]["InitialCameraCFrame"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "CFrame {RobloxEngine}" } }
class_members["AudioDeviceInput"]["AccessList"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️Audio | Input} {RobloxEngine}" } }
class_members["MaterialVariant"]["TexturePack"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["MaterialVariant"]["AvgMetalness"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["MaterialVariant"]["AvgRoughness"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Decal"]["TexturePackMetadata"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {🛠️Basic} {RobloxEngine}" } }
class_members["TerrainDetail"]["TexturePack"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["Clothing"]["Outfit2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["Clothing"]["Outfit1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["ScriptDebugger"]["ScriptGuid"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["ScriptDebugger"]["CoreScriptIdentifier"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["Smoke"]["opacity_xml"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Smoke"]["size_xml"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Smoke"]["riseVelocity_xml"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["AvatarAbilityRules"]["EnableStumbling"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["UserGameSettings"]["ComputerMovementChanged"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["UserGameSettings"]["CompletedTutorials"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["UserGameSettings"]["TouchMovementChanged"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["UserGameSettings"]["gaID"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["UserGameSettings"]["ComputerCameraMovementChanged"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["UserGameSettings"]["TouchCameraMovementChanged"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["MetaBreakpointContext"]["ContextDataInternal"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["AudioPlayer"]["IsMutedForCapture"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["HopperBin"]["Command"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["HopperBin"]["TextureName"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["IntConstrainedValue"]["value"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["TextButton"]["Confidential"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️UI} {RobloxEngine}" } }
class_members["ViewportFrame"]["CameraFieldOfView"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["ViewportFrame"]["CameraCFrame"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["VideoPlayer"]["PlayingReplicating"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["AnimationNodeDefinition"]["InputPinData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["TextSource"]["UserIdReplicated"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["NetworkSettings"]["OutboundNetworkMaxDelayMs"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Network} {NotAccessible}" } }
class_members["NetworkSettings"]["OpenCertManagerDialog"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Network} {NotAccessible}" } }
class_members["NetworkSettings"]["NetworkEmulationEnabled"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Network} {NotAccessible}" } }
class_members["NetworkSettings"]["InboundNetworkMaxDelayMs"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Network} {NotAccessible}" } }
class_members["Model"]["NeedsPivotMigration"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Model"]["SlimHash"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {RobloxEngine}" } }
class_members["Model"]["WorldPivotData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["Model"]["ModelMeshCFrame"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["Model"]["SlimAnimationTarget"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SlimAnimationDataEntity" } }
class_members["Model"]["ModelMeshSize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["Model"]["ScaleFactor"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Model"]["ModelMeshData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString" } }
class_members["Model"]["LodEntity"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "LodDataEntity" } }
class_members["DoubleConstrainedValue"]["value"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["AnimationClip"]["GuidBinaryString"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["ValueCurve"]["ValuesAndTimes"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["UnvalidatedAssetService"]["CachedData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["UIListLayout"]["VerticalPadding"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "UDim" } }
class_members["UIListLayout"]["HorizontalPadding"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "UDim" } }
class_members["RocketPropulsion"]["Active"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["TerrainRegion"]["SmoothGrid"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["TerrainRegion"]["ExtentsMax"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Vector3int16" } }
class_members["TerrainRegion"]["GridV3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["TerrainRegion"]["ExtentsMin"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Vector3int16" } }
class_members["TriangleMeshPart"]["AeroMeshData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {🛠️Basic} {RobloxEngine}" } }
class_members["TriangleMeshPart"]["FluidFidelityInternal"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "FluidFidelity {🛠️Basic} {RobloxEngine}" } }
class_members["TriangleMeshPart"]["PhysicalConfigData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {🛠️Basic} {RobloxEngine}" } }
class_members["TriangleMeshPart"]["ConvexDecompHolder"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "NetAssetRef {🛠️Basic} {RobloxEngine}" } }
class_members["TriangleMeshPart"]["InertiaMigrated"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Basic} {RobloxEngine}" } }
class_members["FloatCurve"]["ValuesAndTimes"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["FaceControls"]["InternalOverrideFACSData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️Animation} {RobloxEngine}" } }
class_members["CustomEvent"]["PersistedCurrentValue"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["VideoFrame"]["PlayingReplicating"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["VideoFrame"]["TimePositionReplicating"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["TextChatMessage"]["Verified"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Chat} {RobloxEngine}" } }
class_members["DataModel"]["ForceR15"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["DataModel"]["R15CollisionType"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "R15CollisionType {RobloxEngine}" } }
class_members["DataModel"]["GameAvatarType"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "GameAvatarType {RobloxEngine}" } }
class_members["Workspace"]["MoverConstraintRootBehavior"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "MoverConstraintRootBehaviorMode" } }
class_members["Workspace"]["CollisionGroups"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["Workspace"]["CollisionGroupData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["Workspace"]["ExplicitAutoJoints"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Workspace"]["SignalBehavior2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "SignalBehavior" } }
class_members["Workspace"]["DataModelPlaceVersion"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Workspace"]["TerrainWeldsFixed"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Workspace"]["StreamingPauseMode"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "StreamingPauseMode" } }
class_members["Workspace"]["ConvexDecompCompressed"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["TextBox"]["Confidential"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️UI} {RobloxEngine}" } }
class_members["TextBox"]["LocalizedPlaceholderText"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {🛠️UI} {RobloxEngine}" } }
class_members["Annotation"]["MessageId"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["TrussPart"]["style"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "Style" } }
class_members["ArcHandles"]["MouseDragConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["ArcHandles"]["MouseButton1DownConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["ArcHandles"]["MouseEnterConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["ArcHandles"]["MouseLeaveConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["ArcHandles"]["MouseButton1UpConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["AuroraScriptObject"]["MaxFrequency"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Players"]["ServerGitHash"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {🛠️Players} {RobloxEngine}" } }
class_members["Players"]["ServerLogPrefix"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {🛠️Players} {RobloxEngine}" } }
class_members["Terrain"]["ClusterGridV2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["Terrain"]["SmoothGrid"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["Terrain"]["AcquisitionMethod"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "TerrainAcquisitionMethod" } }
class_members["Terrain"]["ClusterGridV3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["Terrain"]["PhysicsGrid"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["Terrain"]["ClusterGrid"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["StyleDerive"]["Index"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Fire"]["size_xml"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Fire"]["heat_xml"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["StyleRule"]["PropertyTransitionsSerialize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["StyleRule"]["Index"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["StyleRule"]["PropertiesSerialize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["Studio"]["CameraSpeedLockDefault"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["BinaryStringValue"]["Value"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["StarterPlayer"]["AvatarJointUpgrade_SerializedRollout"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "RolloutState" } }
class_members["StarterPlayer"]["LoadCharacterLayeredClothing"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "LoadCharacterLayeredClothing" } }
class_members["GuiBase2d"]["ActiveQueryNames"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["GuiBase2d"]["ReplicatedInsertionOrder"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️UI} {RobloxEngine}" } }
class_members["PartOperation"]["ComponentIndex"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["MeshData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["InitialSize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Vector3 {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["ChildData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["SolidMeshHolder"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "NetAssetRef" } }
class_members["PartOperation"]["MeshData2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["ManifoldMesh_DEPRECATED"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["AssetId"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["PhysicsData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["DCDPropertyData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "CSGPropertyData {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["FormFactor"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "FormFactor {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["SerializedOperationGraph"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString" } }
class_members["PartOperation"]["ChildData2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["PartOperation"]["OffCentered"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["SlimAnimationDataEntity"]["SlimReplicationTimestampSec"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["SlimAnimationDataEntity"]["Handle"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["SlimAnimationDataEntity"]["EntitySource"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Instance? {RobloxEngine}" } }
class_members["SlimAnimationDataEntity"]["NumBones"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["SlimAnimationDataEntity"]["IsSlimEnabled"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["RotationCurve"]["ValuesAndTimes"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["HumanoidDescription"]["EquippedEmotesDataInternal"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["HumanoidDescription"]["EmotesDataInternal"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["EditableMesh"]["MeshData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString {🛠️DynamicGeneration} {RobloxEngine}" } }
class_members["EditableMesh"]["SkinningEnabled"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["EditableMesh"]["IsReplicatedCopy"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️DynamicGeneration} {RobloxEngine}" } }
class_members["MarkerCurve"]["ValuesAndTimes"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["HiddenSurfaceRemovalAsset"]["HSRMeshIdData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["HiddenSurfaceRemovalAsset"]["HSRData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["Motor6D"]["ReplicateCurrentOffset6D"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Vector3 {🛠️Physics} {RobloxEngine}" } }
class_members["Motor6D"]["ReplicateCurrentAngle6D"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Vector3 {🛠️Physics} {RobloxEngine}" } }
class_members["PlayerGui"]["InputBindingMappingsRaw"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["FunctionalTest"]["AllowSleep"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["FunctionalTest"]["PhysicsEnvironmentalThrottle"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["FunctionalTest"]["HasMigratedSettingsToTestService"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["FunctionalTest"]["Timeout"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["FunctionalTest"]["Is30FpsThrottleEnabled"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["BasePart"]["CollisionGroupReplicate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["BasePart"]["ReplicationPV"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "ReplicationPV {RobloxEngine}" } }
class_members["BasePart"]["DraggingV1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["BasePart"]["NetworkOwnershipRule"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "NetworkOwnership" } }
class_members["BasePart"]["LocalSimulationValidation"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["BasePart"]["PhysicsRepRootPart"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BasePart? {RobloxEngine}" } }
class_members["BasePart"]["Color3uint8"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Color3uint8" } }
class_members["BasePart"]["size"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["BasePart"]["siz"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["BasePart"]["MaterialVariantSerialized"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["BasePart"]["NetworkIsSleeping"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["BasePart"]["NetworkOwnerV3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SystemAddress" } }
class_members["Handles"]["MouseDragConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Handles"]["MouseButton1DownConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Handles"]["MouseEnterConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Handles"]["MouseLeaveConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Handles"]["MouseButton1UpConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Path2D"]["PropertiesSerialize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString" } }
class_members["Part"]["shap"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "PartType" } }
class_members["Part"]["shape"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "PartType" } }
class_members["DebuggerBreakpoint"]["line"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Animator"]["FadeTime4"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["IsPlaying2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["PlaybackSpeed0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["TimePosition1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["TimePosition0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightTarget6"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightTarget3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["AnimationId2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["FadeTime7"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["FadeTime2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["FadeTime1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["PlaybackSpeed7"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightTarget2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightCurrent1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["IsPlaying5"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["PlaybackSpeed5"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["PlaybackSpeed6"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Priority4"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "AnimationPriority {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightCurrent0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["AnimationId3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["IsPlaying6"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["PlaybackSpeed4"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["PlaybackSpeed1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["TimePosition6"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Priority1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "AnimationPriority {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["IsPlaying0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Looped7"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Priority5"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "AnimationPriority {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Priority7"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "AnimationPriority {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["FadeTime0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Priority2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "AnimationPriority {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["IsPlaying4"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Looped3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Priority3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "AnimationPriority {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["TimePosition4"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightCurrent2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["TimePosition3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightTarget7"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightCurrent6"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["AnimationId1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["FadeTime3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["AnimationId6"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["AnimationId4"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Looped2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightTarget5"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightTarget4"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightTarget1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["AnimationId0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["IsPlaying7"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Looped6"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightTarget0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["FadeTime6"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["TimePosition5"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightCurrent7"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["FadeTime5"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightCurrent5"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Looped1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightCurrent4"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["WeightCurrent3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["TimePosition7"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["TimePosition2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["AnimationId5"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Priority6"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "AnimationPriority {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Priority0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "AnimationPriority {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["PlaybackSpeed3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["PlaybackSpeed2"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Looped4"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Looped5"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["IsPlaying3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["Looped0"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["IsPlaying1"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["FacsReplicationData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "FacsReplicationData {🛠️Animation} {RobloxEngine}" } }
class_members["Animator"]["AnimationId7"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Animation} {RobloxEngine}" } }
class_members["VersionControlService"]["ScriptCollabVersionHistoryEnabled"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["NegateOperation"]["PreviousOperation"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "NegateOperationHiddenHistory {🛠️Basic | CSG} {RobloxEngine}" } }
class_members["Motor"]["ReplicateCurrentAngle"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {🛠️Physics} {RobloxEngine}" } }
class_members["DragDetector"]["PhysicalDragClickedPart"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Instance" } }
class_members["DragDetector"]["PhysicalDragHitPoint"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["DragDetector"]["PhysicalDragTargetFrame"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["DragDetector"]["PhysicalDragIsInVR"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["ModuleScript"]["Confidential"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["Sound"]["IsMutedForCapture"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Sound"]["TimePositionReplicator"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Sound"]["PlayingReplicator"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Sound"]["xmlRead_MaxDistance_3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Sound"]["xmlRead_MinDistance_3"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["LocalizationService"]["GameSourceLanguageId"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["LocalizationService"]["ShouldUseCloudTable"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["LocalizationService"]["LocaleManifest"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["LocalizationTable"]["Contents"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["LocalizationTable"]["IsExemptFromUGCAnalytics"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["LiveScriptingService"]["ServerLiveEditingMode"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "ServerLiveEditingMode" } }
class_members["GuiButton"]["MouseButton2DownConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiButton"]["MouseButton1ClickConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiButton"]["MouseButton1DownConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiButton"]["MouseButton2UpConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiButton"]["MouseButton2ClickConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiButton"]["MouseButton1UpConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["LodDataEntity"]["EntityData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SharedString" } }
class_members["LodDataEntity"]["EntityPosition"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["LodDataEntity"]["IsSlimEnabled"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["LodDataEntity"]["SlimReplicationTimestampSec"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["LodDataEntity"]["EntitySource"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Instance" } }
class_members["LodDataEntity"]["SlimAnimationSource"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "SlimAnimationDataEntity" } }
class_members["LodDataEntity"]["EntityScale"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["Instance"]["numExpectedDirectChildren"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Instance"]["PropertyStatusStudio"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "PropertyStatus {RobloxEngine}" } }
class_members["Instance"]["Attributes"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["Instance"]["Tags"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["Instance"]["HistoryId"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "UniqueId {RobloxEngine}" } }
class_members["Instance"]["DefinesCapabilities"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["Instance"]["AttributesSerialize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["Instance"]["AttributesReplicate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "string {RobloxEngine}" } }
class_members["HumanoidRigDescription"]["PelvisRangeMin"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["HumanoidRigDescription"]["RightToesRangeMax"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["HumanoidRigDescription"]["RightToesSize"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "number" } }
class_members["HumanoidRigDescription"]["LeftToesTposeAdjustment"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["HumanoidRigDescription"]["LeftToesRangeMin"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["HumanoidRigDescription"]["LeftToesRangeMax"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["HumanoidRigDescription"]["RightToesRangeMin"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["HumanoidRigDescription"]["PelvisRangeMax"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["HumanoidRigDescription"]["RightToesTposeAdjustment"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["HumanoidRigDescription"]["PelvisSize"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "number" } }
class_members["HumanoidRigDescription"]["RightToes"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "Instance" } }
class_members["HumanoidRigDescription"]["Pelvis"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "Instance" } }
class_members["HumanoidRigDescription"]["LeftToesSize"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "number" } }
class_members["HumanoidRigDescription"]["PelvisTposeAdjustment"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["HumanoidRigDescription"]["LeftToes"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "Instance" } }
class_members["InsertService"]["AllowClientInsertModels"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Humanoid"]["JumpReplicate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Humanoid"]["Health_XML"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Humanoid"]["InternalOriginalHipHeight"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Humanoid"]["CameraMode"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "CameraMode" } }
class_members["Humanoid"]["CameraMinDistance"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Humanoid"]["MoveDirectionInternal"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["Humanoid"]["InternalHeadScale"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Humanoid"]["WalkDirection"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["Humanoid"]["CameraMaxDistance"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Humanoid"]["WalkAngleError"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Humanoid"]["Strafe"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Humanoid"]["OverrideDefaultCollisions"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️AvatarAppearance} {RobloxEngine}" } }
class_members["Humanoid"]["RotationType"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "RotationType {🛠️AvatarAppearance} {RobloxEngine}" } }
class_members["Humanoid"]["InternalBodyScale"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "Vector3" } }
class_members["Humanoid"]["NetworkHumanoidState"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "HumanoidStateType" } }
class_members["HapticEffect"]["Waveform"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "FloatCurve" } }
class_members["HapticEffect"]["WaveformData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️Input} {RobloxEngine}" } }
class_members["Player"]["ChatPrivacyMode"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "ChatPrivacyMode" } }
class_members["Player"]["InternalCharacterAppearanceLoaded"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Player"]["FollowUserIdReplicated"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Player"]["CameraFrustumRequested"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Players} {RobloxEngine}" } }
class_members["Player"]["SuperSafeChatReplicate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Player"]["RawJoinData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️Players} {RobloxEngine}" } }
class_members["Player"]["ChararacterRegionId"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "Vector3 {🛠️Players} {RobloxEngine}" } }
class_members["Player"]["CloudEditCameraCoordinateFrame"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "DataType", Name = "CFrame" } }
class_members["Player"]["AccountAgeReplicate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Player"]["MaxSimulationRadius"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["Player"]["CloudEditPlayerActive"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["Player"]["MembershipTypeReplicate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "MembershipType" } }
class_members["Player"]["CountryRegionCodeReplicate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["Player"]["NeedRegionalFallback"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️Players} {RobloxEngine}" } }
class_members["GuiObject"]["MouseMovedConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiObject"]["DragStoppedConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiObject"]["MouseWheelBackwardConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiObject"]["MouseWheelForwardConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiObject"]["DragBeginConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiObject"]["MouseLeaveConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["GuiObject"]["MouseEnterConnectionCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["MaterialService"]["Use2022MaterialsXml"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean" } }
class_members["FormFactorPart"]["formFactorRaw"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Enum", Name = "FormFactor" } }
class_members["StyleQuery"]["ConditionsSerialize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️UI} {RobloxEngine}" } }
class_members["EditableImage"]["ImageData"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {🛠️DynamicGeneration} {RobloxEngine}" } }
class_members["EditableImage"]["IsReplicatedCopy"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {🛠️DynamicGeneration} {RobloxEngine}" } }
class_members["PackageLink"]["VersionIdSerialize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["PackageLink"]["PackageGuid"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number" } }
class_members["PackageLink"]["PackageIdSerialize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Primitive", Name = "string" } }
class_members["PackageLink"]["CanAutoUpdate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "boolean {RobloxEngine}" } }
class_members["StudioService"]["ShowPlaceVersionHistoryDialog"] = { Type = "Function" }
-- Preserve the Studio-derived entry (including NotScriptable) if present.
class_members["DataModel"]["ReportInGoogleAnalytics"] = class_members["DataModel"]["ReportInGoogleAnalytics"] or { Type = "Function" }
class_members["VoiceChatInternal"]["SetSpeakerDevice"] = { Type = "Function" }
class_members["VoiceChatInternal"]["GetSpeakerDevices"] = { Type = "Function" }
class_members["UGCValidationService"]["GetImageTransparencyWithByteString"] = { Type = "Function" }
class_members["UGCValidationService"]["GetSkinnedJointNamesFromMeshId"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateImageTransparencyThresholdTextureID_V2"] = { Type = "Function" }
class_members["UGCValidationService"]["CompareTextureOverlapTextureId"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateUVValuesInReference"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateCageUVTriangleArea"] = { Type = "Function" }
class_members["UGCValidationService"]["GetFacsDrivenJointNamesFromMeshId"] = { Type = "Function" }
class_members["UGCValidationService"]["CompareTextureOverlapByteString"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidatePartBBoxAfterFullFacsFromMeshIds"] = { Type = "Function" }
class_members["UGCValidationService"]["GetMaxNearbyVerticesCollisions"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateFacialExpressiveness"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateTextureAlphaByteString"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateOverlappingVertices"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateSkinnedMesh"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateTextureAlpha"] = { Type = "Function" }
class_members["UGCValidationService"]["GetDynamicHeadMeshInactiveControls"] = { Type = "Function" }
class_members["UGCValidationService"]["GetMeshVertColors"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateMeshVertColors"] = { Type = "Function" }
class_members["UGCValidationService"]["GetCagingRelevancyMetrics"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateImageTransparencyThresholdTextureID"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateImageTransparencyThresholdByteString_V2"] = { Type = "Function" }
class_members["UGCValidationService"]["GetTextureSize"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateCageUVCoincident"] = { Type = "Function" }
class_members["UGCValidationService"]["GetImageTransparencyWithTextureID"] = { Type = "Function" }
class_members["UGCValidationService"]["GetMeshTriCount"] = { Type = "Function" }
class_members["UGCValidationService"]["GetEditableImageData"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateEditableImageSize"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateDynamicHeadMesh"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateCageMeshIntersection"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateImageTransparencyThresholdByteString"] = { Type = "Function" }
class_members["UGCValidationService"]["GetSkinningTransferJointsInfo"] = { Type = "Function" }
class_members["UGCValidationService"]["ValidateFacialBounds"] = { Type = "Function" }
class_members["Humanoid"]["ApplyDescriptionClientServer"] = { Type = "Function" }
class_members["AuroraHandle"]["Destroy"] = { Type = "Function" }
class_members["AuroraHandle"]["ForEach"] = { Type = "Function" }
class_members["AuroraScript"]["Source"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Primitive", Name = "string" } }
class_members["AuroraScript"]["AuroraScriptBindingsSerialize"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "BinaryString {RobloxEngine}" } }
class_members["AuroraScript"]["LODCriticality"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "number" } }
class_members["AuroraScript"]["EnableCulling"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["AuroraScript"]["EnableLOD"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["AuroraScript"]["Priority"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "number" } }
class_members["AuroraScript"]["SignalFired"] = { Type = "Function" }
class_members["AuroraScript"]["AddTo"] = { Type = "Function" }
class_members["AuroraScript"]["GetSchema"] = { Type = "Function" }
class_members["AuroraScript"]["IsOnInstance"] = { Type = "Function" }
class_members["AuroraScript"]["RemoveFrom"] = { Type = "Function" }
class_members["AuroraScriptService"]["GetLocalFrameId"] = { Type = "Function" }
class_members["AuroraScriptService"]["getBehaviorObjects"] = { Type = "Function" }
class_members["AuroraScriptService"]["getInstancesForBehavior"] = { Type = "Function" }
class_members["AuroraScriptService"]["FindBinding"] = { Type = "Function" }
class_members["AuroraScriptService"]["getBehaviors"] = { Type = "Function" }
class_members["AuroraScriptService"]["FindBindings"] = { Type = "Function" }
class_members["AuroraScriptService"]["getBehaviorsForInstance"] = { Type = "Function" }
class_members["AuroraScriptService"]["CreateCollection"] = { Type = "Function" }
class_members["AuroraScriptService"]["SendMessage"] = { Type = "Function" }
class_members["InternalSyncItem"]["Enabled"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["InternalSyncItem"]["Path"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Primitive", Name = "string" } }
class_members["InternalSyncItem"]["Target"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "Instance" } }
class_members["InternalSyncItem"]["AutoSync"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["ConversationalAIAcceptanceService"]["SendMeshGenActivatedTelemetry"] = { Type = "Function" }
class_members["ConversationalAIAcceptanceService"]["SendMeshGenPublishedAssetsTelemetry"] = { Type = "Function" }
class_members["ConversationalAIAcceptanceService"]["SendMeshGenMeshInsertedTelemetry"] = { Type = "Function" }
class_members["ConversationalAIAcceptanceService"]["SendMeshGenCompletedTelemetry"] = { Type = "Function" }
class_members["AuroraService"]["InputDropRate"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["AuroraService"]["OutOfOrderInputCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["AuroraService"]["BufferFullInputCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["AuroraService"]["HashRoundingPoint"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "number" } }
class_members["AuroraService"]["RollbackOffset"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "number" } }
class_members["AuroraService"]["RCCHeartbeatFPS"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["AuroraService"]["IgnoreRotation"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["AuroraService"]["LockStepIdOffset"] = { Type = "Property", ReadOnly = false, ValueType = { Category = "Class", Name = "boolean" } }
class_members["AuroraService"]["TooOldInputCount"] = { Type = "Property", ReadOnly = true, ValueType = { Category = "Class", Name = "number {RobloxEngine}" } }
class_members["AuroraService"]["StepPhysics"] = { Type = "Function" }
class_members["AuroraService"]["SetIncomingReplicationLag"] = { Type = "Function" }
class_members["AuroraService"]["GetRemoteWorldStepId"] = { Type = "Function" }
class_members["AuroraService"]["StopInputRecording"] = { Type = "Function" }
class_members["AuroraService"]["StopPrediction"] = { Type = "Function" }
class_members["AuroraService"]["IsInstancePredicted"] = { Type = "Function" }
class_members["AuroraService"]["GetServerView"] = { Type = "Function" }
class_members["AuroraService"]["StartPrediction"] = { Type = "Function" }
class_members["AuroraService"]["ShowDebugVisualizer"] = { Type = "Function" }
class_members["AuroraService"]["GetWorldStepId"] = { Type = "Function" }
class_members["AuroraService"]["GetPredictedInstances"] = { Type = "Function" }
class_members["AuroraService"]["UpdateProperties"] = { Type = "Function" }
class_members["AuroraService"]["PlayInputRecording"] = { Type = "Function" }
class_members["AuroraService"]["StartInputRecording"] = { Type = "Function" }
-- END API DUMP V2 ADDITIONS

local stats_members = class_members["Stats"] or {}
stats_members.ContactsCount = stats_members.ContactsCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.DataReceiveKbps = stats_members.DataReceiveKbps
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.DataSendKbps = stats_members.DataSendKbps
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.FrameTime = stats_members.FrameTime
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.HeartbeatTime = stats_members.HeartbeatTime
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.HeartbeatTimeMs = stats_members.HeartbeatTimeMs
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.InstanceCount = stats_members.InstanceCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.MemoryTrackingEnabled = stats_members.MemoryTrackingEnabled
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "bool" },
    }
stats_members.MovingPrimitivesCount = stats_members.MovingPrimitivesCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.PhysicsReceiveKbps = stats_members.PhysicsReceiveKbps
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.PhysicsSendKbps = stats_members.PhysicsSendKbps
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.PhysicsStepTime = stats_members.PhysicsStepTime
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.PhysicsStepTimeMs = stats_members.PhysicsStepTimeMs
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.PrimitivesCount = stats_members.PrimitivesCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.RenderCPUFrameTime = stats_members.RenderCPUFrameTime
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.RenderGPUFrameTime = stats_members.RenderGPUFrameTime
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.SceneDrawcallCount = stats_members.SceneDrawcallCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.SceneTriangleCount = stats_members.SceneTriangleCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.ShadowsDrawcallCount = stats_members.ShadowsDrawcallCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.ShadowsTriangleCount = stats_members.ShadowsTriangleCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.UI2DDrawcallCount = stats_members.UI2DDrawcallCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.UI2DTriangleCount = stats_members.UI2DTriangleCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.UI3DDrawcallCount = stats_members.UI3DDrawcallCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.UI3DTriangleCount = stats_members.UI3DTriangleCount
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "double" },
    }
stats_members.GetCpuTimeTime = stats_members.GetCpuTimeTime
    or {
        Type = "Function",
        ReturnType = { Category = "Primitive", Name = "double" },
    }
stats_members.GetMemoryUsageMb = stats_members.GetMemoryUsageMb
    or {
        Type = "Function",
        ReturnType = { Category = "Primitive", Name = "double" },
    }
stats_members.GetTotalMemoryUsageMb = stats_members.GetTotalMemoryUsageMb
    or {
        Type = "Function",
        ReturnType = { Category = "Primitive", Name = "double" },
    }
stats_members.GetValue = stats_members.GetValue
    or {
        Type = "Function",
        ReturnType = { Category = "Primitive", Name = "double" },
    }
stats_members.GetValueString = stats_members.GetValueString
    or {
        Type = "Function",
        ReturnType = { Category = "Primitive", Name = "string" },
    }
stats_members.GetItemTime = stats_members.GetItemTime
    or {
        Type = "Function",
        ReturnType = { Category = "Primitive", Name = "double" },
    }
stats_members.GetGlobalDataPacketLoss = stats_members.GetGlobalDataPacketLoss
    or {
        Type = "Function",
        ReturnType = { Category = "Primitive", Name = "double" },
    }
stats_members.GetGlobalPhysicsPacketLoss = stats_members.GetGlobalPhysicsPacketLoss
    or {
        Type = "Function",
        ReturnType = { Category = "Primitive", Name = "double" },
    }
stats_members.NetworkStats = stats_members.NetworkStats
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Class", Name = "StatsItem" },
    }
stats_members.PhysicsStats = stats_members.PhysicsStats
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Class", Name = "StatsItem" },
    }
stats_members.RenderStats = stats_members.RenderStats
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Class", Name = "StatsItem" },
    }
stats_members.MemoryStats = stats_members.MemoryStats
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Class", Name = "StatsItem" },
    }
class_members["Stats"] = stats_members
local rs_members = class_members["RunService"] or {}
rs_members.RunState = rs_members.RunState
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Enum", Name = "RunState" },
    }
rs_members.ClientGitHash = rs_members.ClientGitHash
    or {
        Type = "Property",
        ReadOnly = true,
        ValueType = { Category = "Primitive", Name = "string" },
    }
class_members["RunService"] = rs_members
local vcs_members = class_members["VoiceChatService"] or {}
vcs_members.GetChannelId = { Type = "Function" }
vcs_members.GetGroupId = { Type = "Function" }
vcs_members.GetParticipants = { Type = "Function" }
vcs_members.GetSessionId = { Type = "Function" }
vcs_members.GetVoiceExperienceId = { Type = "Function" }
vcs_members.IsContextVoiceEnabled = { Type = "Function" }
vcs_members.IsVoiceEnabledForUserIdAsync = { Type = "Function" }
vcs_members.LogPublisherWebRTCStats = { Type = "Function" }
vcs_members.LogSubscriptionWebRTCStats = { Type = "Function" }
vcs_members.SubscribeBlock = { Type = "Function" }
vcs_members.SubscribeRetry = { Type = "Function" }
vcs_members.SubscribeUnblock = { Type = "Function" }
vcs_members.LocalPlayerModerated = { Type = "Event" }
vcs_members.VoiceChatState = {
    Type = "Property",
    ReadOnly = true,
    ValueType = { Category = "Enum", Name = "VoiceChatState" },
}
vcs_members.GetAndClearCallFailureMessage = { Type = "Function" }
vcs_members.GetAudioProcessingSettings = { Type = "Function" }
vcs_members.GetMicDevices = { Type = "Function" }
vcs_members.GetSpeakerDevices = { Type = "Function" }
vcs_members.GetVoiceChatApiVersion = { Type = "Function" }
vcs_members.GetVoiceChatAvailable = { Type = "Function" }
vcs_members.IsPublishPaused = { Type = "Function" }
vcs_members.IsSubscribePaused = { Type = "Function" }
vcs_members.JoinByGroupId = { Type = "Function" }
vcs_members.JoinByGroupIdToken = { Type = "Function" }
vcs_members.Leave = { Type = "Function" }
vcs_members.PublishPause = { Type = "Function" }
vcs_members.SetMicDevice = { Type = "Function" }
vcs_members.SetSpeakerDevice = { Type = "Function" }
vcs_members.SubscribePause = { Type = "Function" }
vcs_members.SubscribePauseAll = { Type = "Function" }
vcs_members.ParticipantsStateChanged = { Type = "Event" }
vcs_members.PlayerMicActivitySignalChange = { Type = "Event" }
vcs_members.StateChanged = { Type = "Event" }
vcs_members.TempSetMicMutedToggleMic = { Type = "Function" }
class_members["VoiceChatService"] = vcs_members
local vci_members = class_members["VoiceChatInternal"] or {}
vci_members.DefaultDistanceAttenuation = {
    Type = "Property",
    ReadOnly = false,
    ValueType = { Category = "Enum", Name = "VoiceChatDistanceAttenuationType" },
}
vci_members.EnableDefaultVoice = {
    Type = "Property",
    ReadOnly = false,
    ValueType = { Category = "Primitive", Name = "bool" },
}
vci_members.UseAudioApi = {
    Type = "Property",
    ReadOnly = false,
    ValueType = { Category = "Enum", Name = "AudioApiRollout" },
}
vci_members.UseNewAudioApi = {
    Type = "Property",
    ReadOnly = false,
    ValueType = { Category = "Primitive", Name = "bool" },
}
vci_members.UseNewControlPaths = {
    Type = "Property",
    ReadOnly = false,
    ValueType = { Category = "Primitive", Name = "bool" },
}
vci_members.UseNewJoinFlow = {
    Type = "Property",
    ReadOnly = false,
    ValueType = { Category = "Primitive", Name = "bool" },
}
vci_members.UseStreamSwitching = {
    Type = "Property",
    ReadOnly = false,
    ValueType = { Category = "Primitive", Name = "bool" },
}
vci_members.VoiceChatEnabledForPlaceOnRcc = {
    Type = "Property",
    ReadOnly = false,
    ValueType = { Category = "Primitive", Name = "bool" },
}
vci_members.VoiceChatEnabledForUniverseOnRcc = {
    Type = "Property",
    ReadOnly = false,
    ValueType = { Category = "Primitive", Name = "bool" },
}
vci_members.GetChatGroupsAsync = { Type = "Function" }
vci_members.IsVoiceEnabledForUserIdAsync = { Type = "Function" }
vci_members.getInternalChannelId = { Type = "Function" }
vci_members.getInternalGroupId = { Type = "Function" }
vci_members.getInternalPublishPause = { Type = "Function" }
vci_members.getInternalSessionId = { Type = "Function" }
vci_members.getInternalSubscribePause = { Type = "Function" }
vci_members.getInternalSubscribePauseAll = { Type = "Function" }
vci_members.getInternalVoiceChatApiVersion = { Type = "Function" }
vci_members.isInternalPublishPaused = { Type = "Function" }
vci_members.joinVoice = { Type = "Function" }
vci_members.lastVoiceChatStats = { Type = "Function" }
vci_members.leaveVoice = { Type = "Function" }
vci_members.notifyServerACSCleanup = { Type = "Function" }
vci_members.rejoinVoice = { Type = "Function" }
class_members["VoiceChatInternal"] = vci_members

local function find_member(className, memberName)
    local cur = className
    while cur and cur ~= "<<<ROOT>>>" do
        local members = class_members[cur]
        if members and members[memberName] then
            return members[memberName]
        end
        cur = class_superclass[cur]
    end
    return nil
end
local function is_roblox_class(className)
    return class_members[className] ~= nil
end
-- Roblox bit32 uses unsigned 32-bit semantics; keep it separate from LuaJIT bit.
local _native_buffer = buffer
local _native_vector = vector
local _native_bit32 = bit32
local _cor = coroutine
local get_event_mock_args
local get_default_property_value
local task_queue = {}
local cancelled_threads = {}
local c_functions = {}
local writefile_store = {}
local _require = require
local _newproxy = newproxy
local _type = type
local _typeof = typeof
local _tostring = tostring
local _tonumber = tonumber
local _pairs = pairs
local _ipairs = ipairs
local _next = next
local _select = select
local _unpack = table.unpack or unpack
local _pack = table.pack
    or function(...)
        return { n = select("#", ...), ... }
    end
local _getmt = getmetatable
local _setmt = setmetatable
local _rawget = rawget
local hidden_props = {}
local scriptable_props = {}
local _frozen_tables = {}
local _rawset = rawset
local _rawequal = rawequal
local _pcall = pcall
local _raw_error = error
local _xpcall = xpcall
local _err = error
local _load = load
-- Lune exposes neither `load` nor `loadstring`; compile through @lune/luau
-- instead. Signature matches Luau's load(source, chunkname, mode, env):
-- returns the compiled chunk, or nil + error string. The 200-local cap is
-- the compiler's own error (same wording Roblox reports), not a synthetic
-- pre-check, so chunks that legitimately compile still pass through.
local _loadstr = loadstring or load
-- Lune 0.10 exposes global loadstring, but that function ignores the
-- environment argument. Prefer luau.load so scripts receive our sandbox.
if _luau and _type(_luau.load) == "function" then
    _loadstr = function(source, chunkname, _mode, env)
        local options = { debugName = chunkname or "=(load)" }
        if _type(env) == "table" then
            options.environment = env
        end
        local ok, result = _pcall(_luau.load, source, options)
        if ok then
            return result
        end
        -- luau.load raises a CompileError userdata whose tostring embeds
        -- the message plus a stack traceback; Luau's load contract says the
        -- second return is the error *string*. Keep the message part only
        -- so callers can e:find() on it exactly like on Roblox.
        local msg = _tostring(result)
        local first = msg:match("^[^\n]+")
        if _type(first) == "string" then
            msg = first
        end
        return nil, msg
    end
end

-- (removed) the old over_local_register_cap pre-check lived here. It
-- counted declared names and rejected the compile at >200, but Luau's
-- own compiler already enforces the real limit and returns the exact
-- error Roblox would; the synthetic one misclassified chunks that
-- compile fine, so loadstring now hands the code straight to _loadstr.

local _setfenv = setfenv
local _getfenv = getfenv

-- Script HTTP uses a per-job broker, not arbitrary direct network requests.
-- Only bounded public HTTPS GET downloads are enabled. This is NOT an OS sandbox.
local function perform_script_http(opts)
    if (proc.env or {}).CATLOG_HTTP ~= "on" then
        return {Body="", StatusCode=0, StatusMessage="HTTP disabled", Headers={}, Success=false}
    end
    if _type(opts) ~= "table" or _type(opts.Url) ~= "string" then
        return {Body="", StatusCode=0, StatusMessage="Invalid HTTP request", Headers={}, Success=false}
    end
    local env = proc.env or {}
    local broker = env.CATLOG_HTTP_BROKER
    local token = env.CATLOG_HTTP_JOB_TOKEN
    if _type(broker) ~= "string" or not broker:match("^http://127%.0%.0%.1:%d+/fetch$")
        or _type(token) ~= "string" then
        return {Body="", StatusCode=0, StatusMessage="HTTPS broker unavailable", Headers={}, Success=false}
    end
    local runtime_env = _getfenv(0)
    local previous = runtime_env._VERSION
    runtime_env._VERSION = "Lune 0"
    local ok, response = _pcall(function()
        local payload = serde.encode("json", {
            Url=opts.Url, Method=opts.Method or "GET", Body=opts.Body,
        })
        local result = _require("@lune/net").request({url=broker, method="POST",
            headers={["Content-Type"]="application/json", ["X-Catlog-Job"]=token}, body=payload})
        if result.statusCode ~= 200 then return nil end
        return serde.decode("json", result.body)
    end)
    runtime_env._VERSION = previous
    if not ok or _type(response) ~= "table" then
        return {Body="", StatusCode=0, StatusMessage="HTTPS download failed", Headers={}, Success=false}
    end
    return response
end

local dbg = debug or {}
local _getinfo = dbg.getinfo
local _traceback = dbg.traceback
local _sethook = dbg.sethook
local _engine_source = nil
do
    local function _dummy_marker() end
    if dbg.info then
        local ok, src = _pcall(dbg.info, _dummy_marker, "s")
        if ok and src then
            _engine_source = src
        end
    end
end
local function _is_internal_fn(f)
    if _type(f) ~= "function" then
        return false
    end
    if _engine_source and dbg.info then
        local ok, src = _pcall(dbg.info, f, "s")
        if ok and src == _engine_source then
            return true
        end
        if ok and src == "=[C]" then
            return true
        end
    end
    return false
end
local function readbin(path)
    local ok, data = _pcall(function()
        return fs.readFile(path)
    end)
    if not ok then
        return nil, "cant read file"
    end
    if _type(data) ~= "string" then
        local bytes = {}
        for i = 1, #data do
            table.insert(bytes, string.char(data[i]))
        end
        data = table.concat(bytes)
    end
    return data
end
local pargs = proc.args
local inputkey = pargs[3] or "bypcatlog"
local placeid = 8916037983
local px_mark = {}
local uid_mark = {}
local st
local lex
local need_space
local function isproxy(obj)
    if _type(obj) ~= "table" then
        return false
    end
    local ok, r = _pcall(function()
        return rawget(obj, px_mark) == true
    end)
    return ok and r
end
local spied_names = {
    ["Name"] = true,
    ["Parent"] = true,
    ["Enabled"] = true,
    ["Visible"] = true,
    ["Active"] = true,
    ["Health"] = true,
    ["MaxHealth"] = true,
    ["WalkSpeed"] = true,
    ["JumpPower"] = true,
    ["UserId"] = true,
    ["DisplayName"] = true,
    ["Character"] = true,
    ["LocalPlayer"] = true,
    ["Humanoid"] = true,
    ["HumanoidRootPart"] = true,
    ["IsLoaded"] = true,
    ["PlaceId"] = true,
    ["GameId"] = true,
    ["Connected"] = true,
    ["Value"] = true,
    ["Text"] = true,
    ["Position"] = true,
    ["CFrame"] = true,
    ["Size"] = true,
    ["Archivable"] = true,
    ["RootPart"] = true,
    ["PrimaryPart"] = true,
    ["TeamColor"] = true,
    ["Transparency"] = true,
    ["Anchored"] = true,
    ["CanCollide"] = true,
    ["IsA"] = true,
    ["isA"] = true,
    ["FindFirstChild"] = true,
    ["WaitForChild"] = true,
    ["IsDescendantOf"] = true,
    ["IsAncestorOf"] = true,
    ["FindFirstChildOfClass"] = true,
    ["FindFirstChildWhichIsA"] = true,
    ["FindFirstAncestorOfClass"] = true,
    ["FindFirstAncestorWhichIsA"] = true,
    ["GetService"] = true,
    ["IsClient"] = true,
    ["IsServer"] = true,
    ["IsStudio"] = true,
    ["IsEdit"] = true,
    ["IsRunning"] = true,
    ["HasTag"] = true,
    ["GetAttribute"] = true,
    ["IsInGroup"] = true,
    ["GetRankInGroup"] = true,
    ["UserOwnsGamePassAsync"] = true,
}
_G.spied_names = spied_names
local function is_spied(val)
    if not isproxy(val) then
        return false
    end
    local name = st.propstore[val] and st.propstore[val].Name
    local class = st.propstore[val] and st.propstore[val].ClassName
    local reg = st.reg[val]
    local function check(str)
        if not str then
            return false
        end
        if spied_names[str] then
            return true
        end
        for k, v in _pairs(spied_names) do
            if v == str or (_type(k) == "string" and str:find(k, 1, true)) then
                return true
            end
        end
        return false
    end
    --[[if check(name) then
        return true
    end
    if check(class) then
        return true
    end    
    if check(reg) then
        return true
    end]]
    return false
end
local function add_line_numbers_to_tokens(tokens, code)
    local line = 1
    local char_idx = 1
    for _, tok in _ipairs(tokens) do
        local pos = code:find(tok.value, char_idx, true)
        if pos then
            local sub = code:sub(char_idx, pos - 1)
            for _ in sub:gmatch("\n") do
                line = line + 1
            end
            tok.line = line
            for _ in tok.value:gmatch("\n") do
                line = line + 1
            end
            char_idx = pos + #tok.value
        else
            tok.line = line
        end
    end
end
local function parse_blocks(tokens)
    local blocks = {}
    local stack = {}
    local i = 1
    while i <= #tokens do
        local tok = tokens[i]
        if tok.type == "keyword" then
            if tok.value == "if" then
                local cond_parts = {}
                i = i + 1
                while i <= #tokens do
                    if
                        tokens[i].type == "keyword"
                        and tokens[i].value == "then"
                    then
                        break
                    end
                    table.insert(cond_parts, tokens[i])
                    i = i + 1
                end
                table.insert(
                    stack,
                    { type = "if", start_line = tok.line, cond = cond_parts }
                )
            elseif tok.value == "elseif" then
                local prev = table.remove(stack)
                if prev then
                    prev.end_line = tok.line - 1
                    table.insert(blocks, prev)
                end
                local cond_parts = {}
                i = i + 1
                while i <= #tokens do
                    if
                        tokens[i].type == "keyword"
                        and tokens[i].value == "then"
                    then
                        break
                    end
                    table.insert(cond_parts, tokens[i])
                    i = i + 1
                end
                table.insert(
                    stack,
                    { type = "if", start_line = tok.line, cond = cond_parts }
                )
            elseif tok.value == "else" then
                local prev = table.remove(stack)
                if prev then
                    prev.end_line = tok.line - 1
                    table.insert(blocks, prev)
                end
                local cond = prev and prev.cond
                table.insert(
                    stack,
                    { type = "else", start_line = tok.line, cond = cond }
                )
            elseif tok.value == "while" then
                local cond_parts = {}
                i = i + 1
                while i <= #tokens do
                    if
                        tokens[i].type == "keyword"
                        and tokens[i].value == "do"
                    then
                        break
                    end
                    table.insert(cond_parts, tokens[i])
                    i = i + 1
                end
                table.insert(
                    stack,
                    { type = "while", start_line = tok.line, cond = cond_parts }
                )
            elseif tok.value == "for" then
                local cond_parts = {}
                i = i + 1
                while i <= #tokens do
                    if
                        tokens[i].type == "keyword"
                        and tokens[i].value == "do"
                    then
                        break
                    end
                    table.insert(cond_parts, tokens[i])
                    i = i + 1
                end
                table.insert(
                    stack,
                    { type = "for", start_line = tok.line, cond = cond_parts }
                )
            elseif tok.value == "do" or tok.value == "function" then
                table.insert(stack, { type = "other", start_line = tok.line })
            elseif tok.value == "end" then
                local prev = table.remove(stack)
                if prev then
                    prev.end_line = tok.line
                    table.insert(blocks, prev)
                end
            end
        end
        i = i + 1
    end
    while #stack > 0 do
        local prev = table.remove(stack)
        prev.end_line = tokens[#tokens] and tokens[#tokens].line or 9999
        table.insert(blocks, prev)
    end
    return blocks
end
local function translate_tokens(tokens)
    local parts = {}
    for _, t in _ipairs(tokens) do
        if t.type == "ident" then
            local val = t.value
            if st.var_map and st.var_map[val] then
                table.insert(parts, st.var_map[val])
            else
                table.insert(parts, val)
            end
        else
            table.insert(parts, t.value)
        end
    end
    local result = {}
    for idx = 1, #parts do
        local part = parts[idx]
        local tok = tokens[idx]
        if idx > 1 then
            local prev_tok = tokens[idx - 1]
            local mock_prev = { value = result[#result], type = prev_tok.type }
            local mock_curr = { value = part, type = tok.type }
            if need_space(mock_prev, mock_curr) then
                table.insert(result, " ")
            end
        end
        table.insert(result, part)
    end
    return table.concat(result)
end
local function get_active_spied_blocks(line_num)
    local active = {}
    if not st.parsed_blocks then
        return active
    end
    for _, b in _ipairs(st.parsed_blocks) do
        if line_num >= b.start_line and line_num <= b.end_line then
            if b.cond and is_spied(b.cond) then
                table.insert(active, b)
            end
        end
    end
    table.sort(active, function(x, y)
        return x.start_line < y.start_line
    end)
    return active
end
local function get_current_script_line()
    if not dbg or not dbg.info then
        return nil, nil
    end
    for depth = 2, 20 do
        local ok, info_line = _pcall(dbg.info, depth, "l")
        if ok and info_line then
            local ok2, info_src = _pcall(dbg.info, depth, "s")
            if
                ok2
                and (
                    info_src == "script"
                    or info_src == '[string "script"]'
                    or info_src == "=@script"
                    or info_src == "=script"
                    or info_src:match("script")
                    or info_src:match("str_input")
                    or info_src:match("load")
                    or info_src:match("string")
                    or info_src == "=(load)"
                )
            then
                if st.source_lines and st.source_lines[info_line] then
                    return info_line, st.source_lines[info_line]
                end
            end
        end
    end
    return nil, nil
end
local last_block_cond = nil
function emit_statement(condition_str, body_str)
    if last_block_cond == condition_str then
        if st.out:sub(-4) == "\nend" or st.out:sub(-3) == "end" then
            st.out = st.out:gsub("%s*end$", "")
        end
        out(body_str)
        out("end")
    else
        last_block_cond = condition_str
        out("if " .. condition_str .. " then")
        out(body_str)
        out("end")
    end
end
local function getpxid(obj)
    if not isproxy(obj) then
        return nil
    end
    return rawget(obj, "__pxid")
end
local function isuid(obj)
    if _type(obj) ~= "table" then
        return false
    end
    local ok, r = _pcall(function()
        return rawget(obj, uid_mark) == true
    end)
    return ok and r
end
st = {
    out = {},
    ind = 0,
    reg = {},
    revreg = {},
    names = {},
    parentmap = {},
    propstore = {},
    callgraph = {},
    vartypes = {},
    strrefs = {},
    pxid = 0,
    cbdepth = 0,
    pending_iter = 0,
    last_url = nil,
    last_line = nil,
    rep_count = 0,
    cur_size = 0,
    lctr = 0,
    getdesc_pending = nil,
    getchldrn_pending = nil,
    limit_hit = false,
    loopctr = 0,
    cap_consts = {},
    cap_strings = {},
    sandbox = nil,
    vm_type = nil,
    t_start = 0,
    cf_depth = 0,
    in_cb = false,
    cb_stack = {},
    gassigns = {},
}
local cfg = {
    maxdepth = 25,
    maxtable = 150,
    outfile = "core/io/dumped_output.lua",
    verbose = false,
    trace_cbs = true,
    -- The launcher can allow more time on slower devices, while still keeping
    -- an outer wall-clock limit. Standalone runs keep the historical default.
    timeout = math.clamp(tonumber((proc.env or {}).CATMIO_ENGINE_TIMEOUT) or 30, 1, 1800),
    repeat_limit = math.clamp(tonumber((proc.env or {}).CATMIO_REPEAT_LIMIT) or 1024, 128, 1000000),
    mindeobf = 150,
    maxsize = 10 * 1024 * 1024,
    cap_str = true,
    cap_vm = true,
    cap_cf = true,
}
-- Compatibility names kept separately from services declared by the API dump.
local all_services = {
    "AuroraScriptService",
    "AuroraService",
    "ChatService",
    "ConversationalAIAcceptanceService",
    "CoreGuiService",
    "DebrisService",
    "EngineService",
    "FacialAnimationStreamingServiceStats",
    "InternalSyncService",
    "LSPFileSyncService",
    "LegacyHopperService",
    "PersonalServerService",
    "PlatformService",
    "RenderHooksService",
    "ServiceProvider",
    "StarterGuiService",
    "StarterPackService",
    "StarterPlayerService",
    "StatsService",
    "StreamingService",
}
local service_catalog = {}
for _, name in _ipairs(all_services) do service_catalog[name] = "legacy-compatibility" end
for _, class in _ipairs(api_dump.Classes) do
    for _, tag in _ipairs(class.Tags or {}) do
        if tag == "Service" then
            if not service_catalog[class.Name] then table.insert(all_services, class.Name) end
            service_catalog[class.Name] = "api-dump"
        end
    end
end
table.sort(all_services)
local all_events = {
    "ACSCleanup",
    "ActionActivatedSignal",
    "Activated",
    "ActiveUserSignedOut",
    "AdEvent",
    "AdTeleportEnded",
    "AdTeleportInitiated",
    "AllNotificationsReadFromRibbon",
    "AllowedGearTypeChanged",
    "AncestryChanged",
    "AnimationPlayed",
    "AnimationPlayedCoreScript",
    "AnimationStreamTrackPlayed",
    "AnnotationAdded",
    "AnnotationDeleted",
    "AnnotationEdited",
    "AnnotationResolved",
    "ApplyDescriptionFinished",
    "AssetFetchFailed",
    "AssetImported",
    "AssetImportedSignal",
    "AssetTypePurchased",
    "AttributeChanged",
    "AudioInstanceAdded",
    "AudioMetadataFailedResponse",
    "AudioMetadataRequest",
    "AudioMetadataResponse",
    "AuthCookieCopiedToEngine",
    "AutoTranslateWillRun",
    "AvatarAssetModerationCompleted",
    "AvatarModerationCompleted",
    "AxisChanged",
    "BadgeAwarded",
    "BeginEdit",
    "BenefitStatusReceived",
    "Blocked",
    "BoundActionAdded",
    "BoundActionChanged",
    "BoundActionRemoved",
    "BreakpointAdded",
    "BreakpointChanged",
    "BreakpointRemoved",
    "BroadcastMessage",
    "BroadcastRemoteCursorPositions",
    "BroadcastScriptChangesSubmitted",
    "BrowserWindowClosed",
    "BrowserWindowWillNavigate",
    "BubbleChatSettingsChanged",
    "BubbleDisplayed",
    "BugReportRequested",
    "BulkImportFinished",
    "BulkImportStarted",
    "Button1Down",
    "Button1Up",
    "Button2Down",
    "Button2Up",
    "ButtonChanged",
    "ButtonHoldBeganActionReplicated",
    "ButtonHoldEndedActionReplicated",
    "CallInviteStateChanged",
    "CaptureBegan",
    "CaptureEnded",
    "CaptureObjectSavedInternal",
    "CaptureSaved",
    "CaptureSavedInternal",
    "ChallengeAbandonedEvent",
    "ChallengeCompletedEvent",
    "ChallengeInvalidatedEvent",
    "ChallengeLoadedEvent",
    "ChallengeRequiredEvent",
    "Changed",
    "ChangedThisFrame",
    "CharacterAdded",
    "CharacterAppearanceLoaded",
    "CharacterRemoving",
    "Chatted",
    "ChildAdded",
    "ChildRemoved",
    "Click",
    "ClientLoggedEvent",
    "ClientLuaDialogRequested",
    "ClientPurchaseSuccess",
    "ClientRetryJoin",
    "ClientRetryJoinWithConfig",
    "ClientStreamSwitchAck",
    "ClientToServerFilterMessageSignalV2",
    "ClientToServerMessageReplicateSignalV2",
    "ClientToServerMessageReplicateSignalV3",
    "ClientToServerReportUnfilteredSignal",
    "Climbing",
    "Close",
    "CloseInspectMenuRequest",
    "CloseLate",
    "Closed",
    "CloudEditApplyEditsMessage",
    "CloudEditSelectionChanged",
    "ClusterCompositionFinished",
    "CollaboratorIdleUpdate",
    "CollaboratorInstanceCreatedSignal",
    "CollaboratorInstanceDestroyedSignal",
    "CollaboratorStatusUpdateRequestedSignal",
    "CollaboratorStatusUpdatedSignal",
    "CollisionGroupCollidableChanged",
    "ColormapHasUnknownPixels",
    "CommandSentFromStudio",
    "CommitRejectedInfo",
    "CommitStatusChanged",
    "Completed",
    "ComputerCameraMovementModeRegistered",
    "ComputerMovementModeRegistered",
    "ConfigurationChanged",
    "ConfirmPlayerMembership",
    "ConfirmUserSubscriptionPurchase",
    "ConnectionAccepted",
    "ConnectionEnded",
    "ConnectionFailed",
    "ConnectionStarted",
    "ControlPointChanged",
    "CoreGuiChangedSignal",
    "CoreGuiRenderOverflowed",
    "CurrentDataModelTypeAboutToChange",
    "CurrentDataModelTypeChanged",
    "CurrentDeviceIdChanged",
    "CustomStatusAdded",
    "CustomStatusRemoved",
    "DataModelSessionEnded",
    "DataModelSessionStarted",
    "Deactivated",
    "Deactivation",
    "DebuggerAdded",
    "DebuggerRemoved",
    "DefaultLoadingGuiRemoved",
    "DescendantAdded",
    "DescendantRemoving",
    "Deselected",
    "Destroying",
    "DeviceAccelerationChanged",
    "DeviceGravityChanged",
    "DeviceListChanged",
    "DeviceRotationChanged",
    "DevicesChanged",
    "DialogChoiceSelected",
    "DidEnd",
    "DidLoop",
    "Died",
    "DiscardRequested",
    "DraftAdded",
    "DraftRemoved",
    "DraftStatusChanged",
    "DragBegin",
    "DragContinue",
    "DragContinueReplicate",
    "DragEnd",
    "DragEndReplicate",
    "DragEnter",
    "DragStart",
    "DragStartReplicate",
    "DragStopped",
    "DropdownClick",
    "DynamicTranslationServerToClientResponse",
    "EditorsListChanged",
    "EmoteTriggered",
    "EmotesChanged",
    "EmotesMenuOpenChanged",
    "EncounteredBreak",
    "EndEdit",
    "Ended",
    "Equipped",
    "EquippedEmotesChanged",
    "Error",
    "ErrorDetailed",
    "ErrorMessageChanged",
    "Event",
    "EventConnected",
    "EventDisconnected",
    "ExpressionAdded",
    "ExpressionsCleared",
    "FSTriggeredSignal",
    "FailedToOpen",
    "FallingDown",
    "FeatureTimeoutAttempt",
    "FeatureTimeoutRestored",
    "FetchReceipt",
    "FetchUserTurnAuthOperationFailed",
    "FinishedReplicating",
    "FirstPersonTransition",
    "FixedRateTick",
    "FlagCaptured",
    "Flushed",
    "FocusChanged",
    "FocusLost",
    "FocusStateChanged",
    "Focused",
    "FreeFalling",
    "FriendRequestEvent",
    "FriendStatusChanged",
    "FriendsUpdated",
    "FullscreenChanged",
    "GameAnnounce",
    "GameInvitePromptClosed",
    "GameNameUpdated",
    "GamePublishCancelled",
    "GamePublishFinished",
    "GamepadConnected",
    "GamepadDisconnected",
    "GamepadThumbstick1Changed",
    "GenerationNotificationSignal",
    "GetActionButtonEvent",
    "GettingUp",
    "GraphicsQualityChangeRequest",
    "GuiVisibilityChangedSignal",
    "GuidLineContentsChanged",
    "GuidNameChanged",
    "HealthChanged",
    "Heartbeat",
    "Hit",
    "HttpResultOut",
    "Idle",
    "Idled",
    "ImageImportedSignal",
    "ImportSessionFinished",
    "ImportSessionStarted",
    "InExperienceBrowserRequested",
    "IndicatorHidden",
    "IndicatorShown",
    "InputActionsChanged",
    "InputBegan",
    "InputBindingsChanged",
    "InputChanged",
    "InputContextsChanged",
    "InputEnded",
    "InputPinsChanged",
    "InspectMenuEnabledChangedSignal",
    "InspectPlayerFromHumanoidDescriptionRequest",
    "InspectPlayerFromUserIdWithCtxRequest",
    "InstancePinned",
    "InstanceUnpinned",
    "InternalDelete",
    "InternalFacsOverrideChanged",
    "InterpolationFinished",
    "IrisInviteInitiated",
    "ItemAdded",
    "ItemChanged",
    "ItemRemoved",
    "ItemSelectedInCaptureMode",
    "ItemWasSet",
    "JavaScriptCallback",
    "JoinedVoice",
    "JumpRequest",
    "Jumping",
    "KeyDown",
    "KeyPressed",
    "KeyUp",
    "KeyframeReached",
    "KickFromEdit",
    "Kill",
    "LaserPointerTriggered",
    "LastInputTypeChanged",
    "LightingChanged",
    "LiveEditingClientConfiguration",
    "Loaded",
    "LocalGamesFromRegistryUpdatedSignal",
    "LocalPlayerArrivedFromTeleport",
    "LocalPlayerModerated",
    "LocalSimulationTouched",
    "LocalToolEquipped",
    "LocalToolUnequipped",
    "LockedScriptBatchCommit",
    "LoginFailed",
    "LoginSucceeded",
    "Looped",
    "LuaDialogCallbackSignal",
    "MagicLoginEvent",
    "MaterialFillToolEnabledChanged",
    "MenuClosed",
    "MenuOpened",
    "MenuTeleportAttempt",
    "MessageOut",
    "MessageReceived",
    "MetaBreakpointAdded",
    "MetaBreakpointChanged",
    "MetaBreakpointRemoved",
    "MetaBreakpointSetChanged",
    "Misprediction",
    "MockConfirmUserSubscriptionPurchase",
    "MockPurchasePremium",
    "ModerationModeEnabledChanged",
    "MouseActionReplicated",
    "MouseButton1Click",
    "MouseButton1Down",
    "MouseButton1Up",
    "MouseButton2Click",
    "MouseButton2Down",
    "MouseButton2Up",
    "MouseClick",
    "MouseDrag",
    "MouseEnter",
    "MouseEnterStudioViewport",
    "MouseHoverEnter",
    "MouseHoverLeave",
    "MouseLeave",
    "MouseLeaveStudioViewport",
    "MouseMoved",
    "MouseWheelBackward",
    "MouseWheelForward",
    "Move",
    "MoveStateChanged",
    "MoveToFinished",
    "MultiGetCanCollaborateRetrieved",
    "NativeClose",
    "NativePurchaseFinished",
    "NativePurchaseFinishedWithLocalPlayer",
    "NavigationRequested",
    "NetworkOwnerChanged",
    "NetworkPausedEnabledChanged",
    "NewNotificationFromRibbon",
    "NotificationReadFromRibbon",
    "NotifyStreamingUnpinned",
    "OnBadgeAwarded",
    "OnBecomeActive",
    "OnBrowserTrackerLayerLoadingStatusChanged",
    "OnCaptureAndMetadataSignatureResult",
    "OnClearRequested",
    "OnClientEvent",
    "OnClientFeatures",
    "OnCombinedUpdate",
    "OnContextRegistered",
    "OnContextUnregistered",
    "OnConvertToPackageResult",
    "OnCreatorLayerLoadingStatusChanged",
    "OnCrossExperienceStarted",
    "OnCrossExperienceStopped",
    "OnDeafenVoiceAudio",
    "OnDetach",
    "OnEmitRequested",
    "OnGameLeft",
    "OnHide",
    "OnHttpResultApproved",
    "OnImportFromRoblox",
    "OnIncomingMessageEvent",
    "OnJavaScriptCall",
    "OnLuaThemeUpdated",
    "OnLuaUrl",
    "OnMouseCaptureBegin",
    "OnMouseCaptureEnd",
    "OnNewData",
    "OnNewJoinAttempt",
    "OnOpenConvertToPackagePlugin",
    "OnOpenGameSettings",
    "OnOpenManagePackagePlugin",
    "OnPluginInstalledFromToolbox",
    "OnPluginInstalledFromWeb",
    "OnPolo",
    "OnPromptSaveInstanceToRobloxAsync",
    "OnPublishAsPlugin",
    "OnPublishAttempt",
    "OnPublishPackageResult",
    "OnRecordingFinished",
    "OnRecordingStarted",
    "OnRedo",
    "OnRemoteServerEvent",
    "OnResignActive",
    "OnSaveOrPublishPlaceToRoblox",
    "OnSaveToRoblox",
    "OnSensorOutputChanged",
    "OnServerEvent",
    "OnStart",
    "OnStreamingUpdated2",
    "OnTeleport",
    "OnTeleportInternal",
    "OnUGCSubmitCompleted",
    "OnUndeafenVoiceAudio",
    "OnUndo",
    "OnUnhide",
    "OnUserLayerLoadingStatusChanged",
    "OnWindowClosed",
    "OneshotCommandErrorFromRcc",
    "OneshotCommandResultFromRcc",
    "OneshotCommandSentFromStudio",
    "Open9SliceEditor",
    "OpenAllowInventoryReadAccess",
    "OpenAttenuationCurveEditorSignal",
    "OpenAudioCompressorEditorSignal",
    "OpenAudioEqualizerEditorSignal",
    "OpenAuthPrompt",
    "OpenCapturePermissionsPrompt",
    "OpenCreateResultModal",
    "OpenDirectionalCurveEditorSignal",
    "OpenExperienceDetailsPrompt",
    "OpenPromptCreateOufit",
    "OpenPromptDeleteOutfit",
    "OpenPromptRenameOutfit",
    "OpenPromptSaveAvatar",
    "OpenPromptSetFavorite",
    "OpenPromptUpdateOutfit",
    "OpenPublishResultModal",
    "OpenSaveCapturesPrompt",
    "OpenSelfieConsent",
    "OpenSelfieQRCode",
    "OpenShareCapturePrompt",
    "OpenShareSheetWithLink",
    "OpenStyleEditor",
    "Opened",
    "OpenedWithSource",
    "OptInPromptClosed",
    "OrientationChanged",
    "OutfitChanged",
    "OverrideStatusChanged",
    "OverrideStreamRadii",
    "PageEnter",
    "PageLeave",
    "ParticipantsStateChanged",
    "Paused",
    "PerformanceStatsVisibleChanged",
    "PersistentLoaded",
    "PhoneBookPromptClosed",
    "PlatformStanding",
    "PlayFailed",
    "PlaybackCompleted",
    "PlaybackReport",
    "PlaybackStatusUpdated",
    "Played",
    "PlayerAdded",
    "PlayerCharacterLoaded",
    "PlayerChatAvailabilityStatusChanged",
    "PlayerChatTranslationSettingsLocaleSetFromLua",
    "PlayerChatted",
    "PlayerConnecting",
    "PlayerDisconnecting",
    "PlayerExperienceSettingsLocaleSetFromLua",
    "PlayerHydration",
    "PlayerMembershipChanged",
    "PlayerMicActivitySignalChange",
    "PlayerPartyDataChanged",
    "PlayerRejoining",
    "PlayerRemoved",
    "PlayerRemoving",
    "PlayingUpdatedFromClient",
    "PlayingUpdatedFromServer",
    "PluginDragDropped",
    "PluginDragEntered",
    "PluginDragLeft",
    "PluginDragMoved",
    "PointFocused",
    "PointerAction",
    "PointsAwarded",
    "PortalPrompt",
    "PostSimulation",
    "PreAnimation",
    "PreRender",
    "PreSimulation",
    "PrepareCollectiblesPurchaseRequested",
    "Pressed",
    "PreviewNotificationSignal",
    "ProgressUpdate",
    "PromptAllowInventoryReadAccessCompleted",
    "PromptBulkPurchaseFinished",
    "PromptBulkPurchaseRequested",
    "PromptBundlePurchaseFinished",
    "PromptBundlePurchaseRequested",
    "PromptButtonHoldBegan",
    "PromptButtonHoldEnded",
    "PromptCancelSubscriptionRequested",
    "PromptCollectibleBundlePurchaseRequested",
    "PromptCollectiblesPurchaseRequested",
    "PromptCommerceProductPurchaseFinished",
    "PromptCommerceProductPurchaseRequested",
    "PromptCreateOutfitCompleted",
    "PromptDeleteOutfitCompleted",
    "PromptGamePassPurchaseFinished",
    "PromptGamePassPurchaseRequested",
    "PromptGameServerAvatarReportEnrichment",
    "PromptGameServerReportEnrichment",
    "PromptGameServerTargetedChatReportEnrichment",
    "PromptHidden",
    "PromptInviteRequested",
    "PromptIrisInviteRequested",
    "PromptNativePurchaseRequested",
    "PromptNativePurchaseRequestedWithLocalPlayer",
    "PromptOptInRequested",
    "PromptPremiumPurchaseFinished",
    "PromptPremiumPurchaseRequested",
    "PromptProductPurchaseFinished",
    "PromptProductPurchaseRequested",
    "PromptPurchaseFinished",
    "PromptPurchaseRequested",
    "PromptPurchaseRequestedV2",
    "PromptRenameOutfitCompleted",
    "PromptReportServerEnrichmentAndScan",
    "PromptRobloxPurchaseRequested",
    "PromptSaveAvatarCompleted",
    "PromptSaveAvatarThumbnailCustomizationCompleted",
    "PromptSetFavoriteCompleted",
    "PromptShown",
    "PromptSubscriptionPurchaseFinished",
    "PromptSubscriptionPurchaseRequested",
    "PromptThirdPartyPurchaseRequested",
    "PromptTransformPluginCheckEnable",
    "PromptTriggerEnded",
    "PromptTriggered",
    "PromptUpdateOutfitCompleted",
    "PublishStateChange",
    "Published",
    "PublishingHandshakeAcked",
    "PublishingHandshakeAckedWithBothSdp",
    "PublishingHandshakeAckedWithCompressedSdp",
    "PublishingHandshakeCompleted",
    "PublishingHandshakeInitiated",
    "PublishingHandshakeInitiatedWithBothSdp",
    "PublishingHandshakeInitiatedWithCompressedSdp",
    "PurchaseBrowserClosed",
    "PurchasePromptShown",
    "RCCProfilerDataComplete",
    "RagDoll",
    "Ragdoll",
    "RccConnectionChanged",
    "RccEventReceived",
    "ReJoinedVoice",
    "ReachedTarget",
    "Ready",
    "Received",
    "ReceivedUpdate",
    "ReceiverConnected",
    "ReceiverDisconnected",
    "RecentApiGamesFromRegistryUpdatedSignal",
    "ReconcileCommunicationAccessCompleted",
    "ReconcileCommunicationAccessSignal",
    "ReconnectTeleportInitFailed",
    "RecordingCompleted",
    "RefreshClientFeatures",
    "RefreshFeatureRestrictions",
    "RefreshPluginState",
    "RelayCandidatesGathered",
    "Released",
    "RemoteCreateMotor6D",
    "RemoteCreateSeatWeld",
    "RemoteDestroyMotor6D",
    "RemoteDestroySeatWeld",
    "RemoteFriendEventSignal",
    "RemoteFriendRequestSignal",
    "RemoteFriendStatusSignal",
    "RemoteInsert",
    "RemoteOnInvokeClient",
    "RemoteOnInvokeError",
    "RemoteOnInvokeServer",
    "RemoteOnInvokeSuccess",
    "RemoteRequireRequest",
    "RemoteRequireResponse",
    "RemoveDefaultLoadingGuiSignal",
    "RenderStepped",
    "ReplicateAvatarGenerationImageId",
    "ReplicateAvatarModel",
    "ReplicateAvatarPreviewUrl",
    "ReplicateGeneration",
    "ReplicatedSelected",
    "ReportImpressionSignal",
    "ReportIsSubscribedToVideoCompletion",
    "ReportTeleportSignal",
    "RequestAllEditorsSignal",
    "RequestAllRemoteCursorPositionForScript",
    "RequestAvatarGenerationImage",
    "RequestAvatarModel",
    "RequestAvatarPreviewUrl",
    "RequestCaptureAndMetadataSignature",
    "RequestCloudEditKick",
    "RequestCloudEditShutdown",
    "RequestCompleted",
    "RequestData",
    "RequestGenerationReplication",
    "RequestHttpResultApprovedSignal",
    "RequestInitiated",
    "RequestScriptExecutionSignal",
    "RequestServerHttpResultSignal",
    "RequestServerOutputSignal",
    "RequestSettingsChange",
    "RequestStreamingPin",
    "RequestStreamingPinByUniqueId",
    "RestartPhysicalDragReplicate",
    "Resumed",
    "Resuming",
    "ReturnPressedFromOnScreenKeyboard",
    "RewardedVideoAdEnded",
    "RewardedVideoAdStarted",
    "RightMouseClick",
    "Roblox17sConnectionChanged",
    "Roblox17sEventReceived",
    "RobloxConnectionChanged",
    "RobloxEventReceived",
    "RobloxGuiFocusedChanged",
    "Rollback",
    "RomarkEndOfTest",
    "Running",
    "RuntimeContentFail",
    "RuntimeContentLRCleanup",
    "RuntimeContentQuery",
    "RuntimeContentShare",
    "SafeZoneOffsetsChanged",
    "SaveLocallyAsComplete",
    "ScopeCheckInitiated",
    "ScopeCheckResult",
    "ScreenshotContentReady",
    "ScreenshotReady",
    "ScreenshotSavedToAlbum",
    "ScreenshotUploaded",
    "ScriptAdded",
    "ScriptBatchCommit",
    "ScriptBeingRemoved",
    "ScriptChanged",
    "ScriptChangesSubmitted",
    "ScriptEditorAdded",
    "ScriptEditorRemoved",
    "ScriptFullNameChanged",
    "ScriptSecurityError",
    "ScriptSourceChanged",
    "ScriptStartEdit",
    "ScriptStopEdit",
    "Seated",
    "SecondaryActivated",
    "Selected",
    "SelectionChanged",
    "SelectionChangedThisFrame",
    "SelectionGained",
    "SelectionLost",
    "SelfViewHidden",
    "SelfViewVisible",
    "SendAtomicOperation",
    "SendAtomicUpdateResponse",
    "SendCameraFrustum",
    "SendCreateInstanceFromStudio",
    "SendDeleteInstanceFromStudio",
    "SendMaxClientBandwidthBps",
    "SendOperation",
    "SendReparentInstanceFromStudio",
    "SendServerTime",
    "SendTerrainChangeFromStudio",
    "SendVIPData",
    "SendingMessage",
    "SequentialCommandsFinished",
    "ServeAdResponseSignal",
    "ServeAdSignal",
    "ServerApplyDescription",
    "ServerBreakJoints",
    "ServerCollectConditionalResult",
    "ServerCollectResult",
    "ServerEquipAccoutrement",
    "ServerEquipTool",
    "ServerHttpResultOut",
    "ServerLoadAnnotationReplies",
    "ServerLoadAnnotations",
    "ServerLoadResolvedAnnotations",
    "ServerMessageOut",
    "ServerMultiGetCanCollaborateRequested",
    "ServerPurchaseVerification",
    "ServerToClientMessageReplicateSignal",
    "ServerToClientMessageReplicateSignalV2",
    "ServerToClientUnderOver13FilteredResponseSignal",
    "ServerToClientUnfilteredChatReplicate",
    "ServerUnequipAccoutrement",
    "ServerUpdateEntities",
    "ServerUpdatedHead",
    "ServerVariantMessageOut",
    "ServiceAdded",
    "ServiceRemoving",
    "ServiceVisibilityChanged",
    "SetProfilingState",
    "SetShutdownMessage",
    "ShareSheetClosed",
    "ShowCameraSpeed",
    "ShowDynamicEudsaDisclosure",
    "ShowFeatureInterventionDetails",
    "ShowFeatureInterventionDetailsV2",
    "ShowJoinPrompt",
    "ShowLeaveConfirmation",
    "ShowPromptFeedbackSubmission",
    "ShowPromptFeedbackUnavailable",
    "ShowPromptRsvpToEvent",
    "ShowReportAdPopup",
    "SimulationRadiusChanged",
    "SourceValueChanged",
    "SpecialKeyPressed",
    "SsrcUserIdMappingUpdate",
    "StandardOutMessageFromRcc",
    "StartSingleMeshImport",
    "Started",
    "StateChanged",
    "StateEnabledChanged",
    "StatsAvailable",
    "StatsReceived",
    "Status",
    "StatusAdded",
    "StatusBarTapped",
    "StatusChanged",
    "StatusRemoved",
    "StatusReported",
    "Step",
    "Stepped",
    "StopSentFromStudio",
    "Stopped",
    "StoppedTouching",
    "StoreWasCleared",
    "Strafing",
    "StreamSyncRequest",
    "StreamingPinComplete",
    "StudioModeChanged",
    "StyleRulePropertyChanged",
    "StyleRulesChanged",
    "StyledPropertiesChanged",
    "SubscribeStateChange",
    "SubscriptionFeedStarted",
    "SubscriptionHandshakeAcked",
    "SubscriptionHandshakeAckedWithBothSdp",
    "SubscriptionHandshakeAckedWithCompressedSdp",
    "SubscriptionHandshakeCompleted",
    "SubscriptionHandshakeInitiated",
    "SubscriptionHandshakeInitiatedWithBothSdp",
    "SubscriptionHandshakeInitiatedWithCompressedSdp",
    "SubscriptionReset",
    "Swimming",
    "SyncStatusChanged",
    "SynchronizeState",
    "TagAdded",
    "TagRemoved",
    "TeamCreateErrorStatus",
    "TeamCreatePlaceUploadRequest",
    "TeamCreatePlaceUploadResponse",
    "TeamCreateServerMessage",
    "TeleportInProgress",
    "TeleportInitFailed",
    "TeleportInitFailedInternal",
    "TempSetMicMutedToggleMic",
    "TextBoxFocusReleased",
    "TextBoxFocused",
    "TextDocumentDidChange",
    "TextDocumentDidClose",
    "TextDocumentDidOpen",
    "TextScraperClientMessageWithPlayerSignal",
    "ThemeChanged",
    "ThirdPartyPurchaseFinished",
    "TimePositionUpdatedFromClient",
    "TimePositionUpdatedFromServer",
    "TimeoutChatAttempt",
    "ToggleNotificationTray",
    "ToggleSelectionHighlightsSignal",
    "TopbarTransparencyChangedSignal",
    "TouchCameraMovementModeRegistered",
    "TouchDrag",
    "TouchEnded",
    "TouchInBoundsChanged",
    "TouchLongPress",
    "TouchMoved",
    "TouchMovementModeRegistered",
    "TouchPan",
    "TouchPinch",
    "TouchPositionsChanged",
    "TouchRotate",
    "TouchStarted",
    "TouchSwipe",
    "TouchTap",
    "TouchTapInWorld",
    "Touched",
    "TouchpadModeChanged",
    "TrackerError",
    "TrackerPrompt",
    "TriggerEnded",
    "TriggerEndedActionReplicated",
    "Triggered",
    "TriggeredActionReplicated",
    "TriggeredCaptureUpload",
    "UgcValidationFailure",
    "UgcValidationSuccess",
    "UiMessageChanged",
    "Unblocked",
    "Unequipped",
    "UniverseMetadataLoaded",
    "Unloading",
    "UnpinStreaming",
    "UpdateAvailable",
    "UpdateChatTimeout",
    "UpdateClientFeatureTimeout",
    "UpdateClientRemoteCursorPosition",
    "UpdateExperienceChatTimeout",
    "UpdateFeatureTimeout",
    "UpdateSentFromRcc",
    "UpdateSentFromStudio",
    "UpdateState",
    "UpdateStatusChanged",
    "UpdateTurnAuthInfoRequest",
    "UpdateUI",
    "UploadComplete",
    "UploadProgress",
    "UserCFrameChanged",
    "UserCFrameEnabled",
    "UserCaptureSaved",
    "UserGuiRenderingChanged",
    "UserMessageIntentSent",
    "UserMessageIntentSentRemote",
    "UserSubscriptionStatusChanged",
    "UserTurnAuth",
    "UserVideoCaptureFailed",
    "UserVideoCaptureStartFailed",
    "VRLaserPointerClicked",
    "VerticesModified",
    "VideoAdClosed",
    "VideoCaptureInProgress",
    "VideoRecordingChangeRequest",
    "ViewportChanged",
    "VoiceChatClientVoiceCapability",
    "VoiceChatClientVoiceCapabilityWithConfig",
    "VoiceChatPlayerMuteStateChangedClientToServer",
    "VoiceChatPlayerMuteStateChangedServerToClient",
    "VoiceChatSampleTaggedEventClientToServer",
    "VoiceChatSampleTaggedEventServerToClient",
    "VoiceChatStatsCollected",
    "VoiceChatSubscriptionInitialBatchEmpty",
    "VoiceChatplayerMuteStatusChangedEvent",
    "VoiceMigration",
    "VoiceSetupFailed",
    "WatchAdded",
    "WatchRemoved",
    "WheelBackward",
    "WheelForward",
    "WindowFocusReleased",
    "WindowFocused",
    "WiringChanged",
    "WriteActivityHistoryEventFromStudio",
    "adGuiRegisterUI",
    "adGuiStateChanged",
    "changed",
    "childAdded",
    "equipped",
    "keyDown",
    "mouseClick",
    "playbackActionSync",
    "rewardedVideoAdPlayServerToClient",
    "rewardedVideoAdPlayServerToClientWithPlacement",
    "rewardedVideoAdResultClientToServer",
    "unequipped",
}
local all_brickcolors = {
    "White",
    "Grey",
    "Light yellow",
    "Brick yellow",
    "Light green (Mint)",
    "Light reddish violet",
    "Pastel Blue",
    "Light orange brown",
    "Nougat",
    "Bright red",
    "Med. reddish violet",
    "Bright blue",
    "Bright yellow",
    "Earth orange",
    "Black",
    "Dark grey",
    "Dark green",
    "Medium green",
    "Bright green",
    "Dark orange",
    "Light blue",
    "Light red",
    "Medium red",
    "Medium blue",
    "Light grey",
    "Bright violet",
    "Br. yellowish orange",
    "Bright orange",
    "Br. yellowish green",
    "Dark red",
    "Medium stone grey",
    "Light orange",
    "Bright yellowish green",
    "Warm yellowish orange",
    "Cool yellow",
    "Medium lilac",
    "Deep blue",
    "Sand blue",
    "Sand green",
    "Dark blue",
    "Dark brown",
    "Dark flesh",
    "Sand rose",
    "Reddish brown",
    "Sand red",
    "Dark azure",
    "Medium azure",
    "Aqua",
    "Medium lavender",
    "Lavender",
    "Light nougat",
    "Bright bluish green",
    "Lime green",
    "Slime green",
    "Smoky grey",
    "Dark tangerine",
    "Teal",
    "Sea green",
    "Shamrock",
    "Fossil",
    "Mulberry",
    "Forest green",
    "Really red",
    "Deep orange",
    "Salmon",
    "Gold",
    "Daisy orange",
    "Pearl",
    "Fog",
    "Cocoa",
    "Seaweed",
    "Burgundy",
    "Plum",
    "Currant",
    "Pine Cone",
    "Fawn brown",
    "Hurricane grey",
    "Cloudy grey",
    "Linen",
    "Copper",
    "Dirt brown",
    "Bronze",
    "Flint",
    "Dark taupe",
    "Burnt Sienna",
    "Pearl Dark Grey",
    "Navy blue",
    "Dusty Rose",
    "Olive",
    "Sand yellow",
    "Earth yellow",
    "Institutional white",
    "Mid gray",
    "Really black",
    "Alder",
    "New Yeller",
    "Really blue",
    "Cyan",
    "CGA brown",
    "Magenta",
    "Pink",
    "Toothpaste",
    "Camo",
    "Grime",
    "Pastel light blue",
    "Pastel orange",
    "Pastel violet",
    "Pastel blue-green",
    "Pastel green",
    "Pastel yellow",
    "Pastel brown",
    "Royal purple",
    "Hot pink",
    "Eggplant",
    "Turquoise",
    "Fossil",
    "Electric blue",
    "Tr. Blue",
    "Tr. Yellow",
    "Tr. Flu. Reddish orange",
    "Tr. Green",
    "Tr. Flu. Green",
    "Phosph. White",
    "Light blue violet",
    "Tr. Orange",
    "Glitter trans-Dark Pink",
    "Glitter trans-Clear",
    "Tr. Medium Reddish Violet",
    "Glitter trans-Dark Turquoise",
    "Glitter trans-Light Blue",
    "Tr. Flu. Blue",
    "Tr. Flu. Yellow",
    "Tr. Flu. White",
    "Glitter trans-Orange",
    "Tr. Very Lt Blue",
    "Tr. Med. Blue",
    "Tr. Flu. Orange",
    "Tr. Bright Green",
    "Tr. Br. Bl. Violet",
    "Glitter trans-Pink",
    "Earth Blue",
    "Earth Green",
    "Sand Blue Metallic",
    "Sand Yellow Metallic",
    "Sand Green Metallic",
    "Sand Red Metallic",
    "Neon orange",
    "Neon green",
    "Neon yellow",
    "Neon red",
    "Neon pink",
    "Light stone grey",
    "Medium stone grey",
    "Dark stone grey",
    "Light flesh",
    "Fabuland Orange",
    "Fabuland Brown",
    "Light Salmon",
    "Sand yellow",
    "Sienna Brown",
    "Light brick yellow",
    "Warm Gold",
    "Vibrant Coral",
    "Vibrant Yellow",
}
local all_creatable = {
    "AccessoryDescription",
    "Accoutrement",
    "Accessory",
    "AdPortal",
    "AdvancedDragger",
    "Animation",
    "CurveAnimation",
    "KeyframeSequence",
    "AnimationController",
    "AnimationRigData",
    "Animator",
    "Annotation",
    "Atmosphere",
    "Attachment",
    "Bone",
    "AudioAnalyzer",
    "AudioEmitter",
    "AudioListener",
    "AudioPlayer",
    "Backpack",
    "RemoteEvent",
    "UnreliableRemoteEvent",
    "WrapDeformer",
    "WrapLayer",
    "WrapTarget",
    "Beam",
    "BindableEvent",
    "BindableFunction",
    "BodyPartDescription",
    "Breakpoint",
    "BodyColors",
    "CharacterMesh",
    "Pants",
    "Shirt",
    "ShirtGraphic",
    "ClickDetector",
    "DragDetector",
    "Clouds",
    "Configuration",
    "AlignOrientation",
    "AlignPosition",
    "AngularVelocity",
    "BallSocketConstraint",
    "HingeConstraint",
    "LineForce",
    "LinearVelocity",
    "PlaneConstraint",
    "RigidConstraint",
    "RodConstraint",
    "RopeConstraint",
    "CylindricalConstraint",
    "PrismaticConstraint",
    "SpringConstraint",
    "Torque",
    "TorsionSpringConstraint",
    "UniversalConstraint",
    "VectorForce",
    "ControllerManager",
    "CustomLog",
    "BlockMesh",
    "FileMesh",
    "SpecialMesh",
    "DataStoreGetOptions",
    "Dialog",
    "DialogChoice",
    "Dragger",
    "EulerRotationCurve",
    "Explosion",
    "FaceControls",
    "Decal",
    "Texture",
    "Fire",
    "FloatCurve",
    "Folder",
    "ForceField",
    "GetTextBoundsParams",
    "CanvasGroup",
    "Frame",
    "ImageButton",
    "TextButton",
    "ImageLabel",
    "TextLabel",
    "ScrollingFrame",
    "TextBox",
    "VideoFrame",
    "ViewportFrame",
    "BillboardGui",
    "ScreenGui",
    "SurfaceGui",
    "SelectionBox",
    "BoxHandleAdornment",
    "ConeHandleAdornment",
    "CylinderHandleAdornment",
    "ImageHandleAdornment",
    "LineHandleAdornment",
    "SphereHandleAdornment",
    "WireframeHandleAdornment",
    "SelectionSphere",
    "ArcHandles",
    "Handles",
    "SurfaceSelection",
    "Path2D",
    "Highlight",
    "Humanoid",
    "HumanoidDescription",
    "HumanoidRigDescription",
    "IKControl",
    "InputAction",
    "InputBinding",
    "InputContext",
    "Motor",
    "Motor6D",
    "VelocityMotor",
    "Weld",
    "Keyframe",
    "KeyframeMarker",
    "PointLight",
    "SpotLight",
    "SurfaceLight",
    "LocalizationTable",
    "Script",
    "LocalScript",
    "ModuleScript",
    "MarkerCurve",
    "MaterialVariant",
    "NoCollisionConstraint",
    "Noise",
    "CornerWedgePart",
    "Part",
    "Seat",
    "SpawnLocation",
    "WedgePart",
    "MeshPart",
    "PartOperation",
    "IntersectOperation",
    "NegateOperation",
    "UnionOperation",
    "TrussPart",
    "VehicleSeat",
    "Camera",
    "Model",
    "Actor",
    "Tool",
    "WorldModel",
    "ParticleEmitter",
    "PathfindingLink",
    "PathfindingModifier",
    "Player",
    "PluginAction",
    "NumberPose",
    "Pose",
    "BloomEffect",
    "BlurEffect",
    "ColorCorrectionEffect",
    "DepthOfFieldEffect",
    "SunRaysEffect",
    "ProximityPrompt",
    "ProximityPromptService",
    "ReflectionMetadata",
    "RemoteFunction",
    "Sky",
    "Smoke",
    "Sound",
    "ChorusSoundEffect",
    "CompressorSoundEffect",
    "DistortionSoundEffect",
    "EchoSoundEffect",
    "EqualizerSoundEffect",
    "FlangeSoundEffect",
    "PitchShiftSoundEffect",
    "ReverbSoundEffect",
    "TremoloSoundEffect",
    "SoundGroup",
    "Sparkles",
    "StarterGear",
    "StyleRule",
    "StyleSheet",
    "SurfaceAppearance",
    "Team",
    "TeleportOptions",
    "TerrainDetail",
    "TerrainRegion",
    "TestService",
    "TextChannel",
    "TextChatCommand",
    "TextChatMessageProperties",
    "Trail",
    "Tween",
    "UIAspectRatioConstraint",
    "UISizeConstraint",
    "UITextSizeConstraint",
    "UICorner",
    "UIDragDetector",
    "UIFlexItem",
    "UIGradient",
    "UIGridLayout",
    "UIListLayout",
    "UIPageLayout",
    "UITableLayout",
    "UIPadding",
    "UIScale",
    "UIStroke",
    "BinaryStringValue",
    "BoolValue",
    "BrickColorValue",
    "CFrameValue",
    "Color3Value",
    "IntValue",
    "NumberValue",
    "ObjectValue",
    "RayValue",
    "StringValue",
    "Vector3Value",
    "Vector3Curve",
    "VideoPlayer",
    "WeldConstraint",
    "Wire",
    "AudioChordData",
    "AudioFader",
    "AudioPitchShifter",
    "AudioReverb",
    "EditableImage",
    "EditableMesh",
    "DataModelMesh",
    "AdGui",
    "BlockScript",
    "DraftsPropertyOptions",
    "ExperienceNotificationProfile",
    "MemoryStoreQueue",
    "StandalonePluginGui",
    "StudioData",
    "SurfaceControl",
    "TrackerControl",
    "AudioWire",
    "AudioPolyphonicMixer",
    "UIFlexLayout",
    "AudioChannelMixer",
    "AudioChannelSplitter",
    "AudioChorus",
    "AudioCompressor",
    "AudioDeviceInput",
    "AudioDeviceOutput",
    "AudioDistortion",
    "AudioEcho",
    "AudioFilter",
    "AudioFlanger",
    "AudioGate",
    "AudioLimiter",
    "AudioRecorder",
    "AudioTremolo",
    "BlockMesh",
    "CharacterMesh",
    "DataModelMesh",
    "FileMesh",
    "BevelMesh",
    "CylinderMesh",
    "PyramidHandleAdornment",
    "WorkspaceAnnotation",
    "PathfindingModifier",
    "TerrainDetail",
    "TextChatCommand",
    "TextLabel",
    "CanvasGroup",
    "CylinderMesh",
    "FloorWire",
    "HumanoidController",
    "SkateboardController",
    "VehicleController",
    "AirController",
    "ClimbController",
    "GroundController",
    "SwimController",
    "IntersectOperation",
    "NegateOperation",
    "UnionOperation",
    "BodyAngularVelocity",
    "BodyForce",
    "BodyGyro",
    "BodyPosition",
    "BodyThrust",
    "BodyVelocity",
    "RocketPropulsion",
    "ManualGlue",
    "ManualWeld",
    "RotateP",
    "RotateV",
    "Glue",
    "Snap",
}
local all_datatypes = {
    "Axes",
    "BrickColor",
    "CatalogSearchParams",
    "CFrame",
    "Color3",
    "ColorSequence",
    "ColorSequenceKeypoint",
    "Content",
    "DateTime",
    "DockWidgetPluginGuiInfo",
    "Enum",
    "EnumItem",
    "Enums",
    "Faces",
    "FloatCurveKey",
    "Font",
    "Instance",
    "NumberRange",
    "NumberSequence",
    "NumberSequenceKeypoint",
    "OverlapParams",
    "Path2DControlPoint",
    "PathWaypoint",
    "PhysicalProperties",
    "Random",
    "Ray",
    "RaycastParams",
    "RaycastResult",
    "RBXScriptConnection",
    "RBXScriptSignal",
    "Rect",
    "Region3",
    "Region3int16",
    "RotationCurveKey",
    "Secret",
    "SecurityCapabilities",
    "SharedTable",
    "TweenInfo",
    "UDim",
    "UDim2",
    "ValueCurveKey",
    "Vector2",
    "Vector2int16",
    "Vector3",
    "Vector3int16",
    "Buffer",
    "AudioSearchParams",
    "AdReward",
    "ClipEvaluator",
    "CollectionHandle",
    "ContentId",
    "OpenCloudModel",
    "OptionalCoordinateFrame",
    "ProtectedString",
    "QDir",
    "QFont",
    "ScopedInstanceIdentity",
    "UniqueId",
    "User",
    "buffer",
}
local all_globals = {
    "game",
    "workspace",
    "script",
    "shared",
    "_G",
    "PluginManager",
    "settings",
    "Game",
    "Workspace",
    "ElapsedTime",
    "elapsedTime",
    "print",
    "warn",
    "error",
    "delay",
    "Spawn",
    "spawn",
    "Tick",
    "tick",
    "Time",
    "time",
    "TypeOf",
    "typeof",
    "UserSettings",
    "version",
    "Version",
    "Wait",
    "wait",
    "Require",
    "require",
    "plugin",
    "utf8",
    "bit32",
    "buffer",
    "task",
    "assert",
    "collectgarbage",
    "gcinfo",
    "getfenv",
    "getmetatable",
    "ipairs",
    "loadstring",
    "newproxy",
    "next",
    "pairs",
    "pcall",
    "rawequal",
    "rawget",
    "rawlen",
    "rawset",
    "select",
    "setfenv",
    "setmetatable",
    "tonumber",
    "tostring",
    "type",
    "unpack",
    "xpcall",
    "_VERSION",
    "printidentity",
}
local all_libraries = {
    "bit32",
    "buffer",
    "coroutine",
    "debug",
    "math",
    "os",
    "string",
    "table",
    "task",
    "utf8",
}
local all_enums = {
    "ActionRole",
    "ActuatorType",
    "AdCoreEnums",
    "AdEventType",
    "AdMarker",
    "AlignType",
    "AlphaMode",
    "AnimationPriority",
    "AntialiasingMode",
    "AppShellActionType",
    "AspectType",
    "AssetType",
    "AttachmentGesture",
    "AudioApiRolloffMode",
    "AudioSubmixType",
    "AvatarJoint",
    "AvatarPromptResult",
    "Axis",
    "BaseSizeHint",
    "BeamLightInfluence",
    "BillboardMode",
    "BinType",
    "BlendMode",
    "BloximeterCustomCapType",
    "BodyPart",
    "BodyPartR15",
    "CameraMode",
    "CameraType",
    "Capacitance",
    "CenterDialogType",
    "ChatColor",
    "ChatMode",
    "ChatPrivacySetting",
    "ChatStyle",
    "ClientAnimatorThrottlingMode",
    "CollisionFidelity",
    "ColorAlignment",
    "ContextActionPriority",
    "ControlMode",
    "ControllerActivationType",
    "CoosState",
    "CreatorType",
    "CurrencyType",
    "CustomCameraType",
    "CuttingStyle",
    "DataStoreRequestType",
    "DeviceType",
    "DialogBehaviorType",
    "DialogChoiceStyle",
    "DialogPurpose",
    "DialogTone",
    "DigitalButton",
    "Direction",
    "DominantAxis",
    "DraftsSubmitResult",
    "DragDetectorResponseStyle",
    "EasingDirection",
    "EasingStyle",
    "ElasticityBasis",
    "EnviromentType",
    "ExplosionType",
    "ExpressionState",
    "FaceControlsFilter",
    "FillDirection",
    "FilterResult",
    "FontDirection",
    "FontSize",
    "FontStyle",
    "FontWeight",
    "FrameStyle",
    "FriendStatus",
    "FunctionalTestResult",
    "GameAvatarType",
    "GameplayPausedReason",
    "GearGenreSetting",
    "GearType",
    "Genre",
    "GeoComplianceType",
    "GraphicsMode",
    "HandlesStyle",
    "HapticFeedbackType",
    "HorizontalAlignment",
    "HttpContentType",
    "HttpRequestMethod",
    "HumanoidDisplayDistanceType",
    "HumanoidHealthDisplayType",
    "HumanoidRigType",
    "HumanoidStateType",
    "InGameAdRequirements",
    "InfoType",
    "InitialDockState",
    "InputType",
    "IntentType",
    "ItemType",
    "JointCreationMode",
    "KeyCode",
    "KeyframeAnimationGradientSpace",
    "LanguagePreference",
    "LeftRight",
    "LevelOfDetailSetting",
    "LightingMode",
    "Limb",
    "ListDisplayMode",
    "ListenerType",
    "LiveScriptingStatus",
    "LocalSaveState",
    "LocationType",
    "LogType",
    "MarketplaceBulkPurchaseResult",
    "Material",
    "MaterialPattern",
    "MembershipType",
    "MeshType",
    "MessageType",
    "ModifierTarget",
    "ModifierType",
    "MouseBehavior",
    "MoveState",
    "NameOcclusion",
    "NetworkOwnership",
    "NormalId",
    "OutputAuthMode",
    "PackagePermissionLevel",
    "PacketPriority",
    "PacketReliability",
    "PartType",
    "PathStatus",
    "PathfindingLinkUpdateType",
    "PerformanceAssetType",
    "PermissionLevel",
    "Platform",
    "PlaybackState",
    "PlayerActions",
    "PlayerChatType",
    "PlayerConnectionState",
    "PlayerFeature",
    "PlayerInterpolationMode",
    "PlaylistLoadStatus",
    "PluginMouseBehavior",
    "PoisonGroup",
    "PoseEasingDirection",
    "PoseEasingStyle",
    "PositionAlignment",
    "PositionTarget",
    "PrivilegeLevel",
    "ProductPurchaseDecision",
    "PropertyStatus",
    "ProximityPromptClickablePromptStyle",
    "ProximityPromptExclusivity",
    "ProximityPromptGamepadKeycode",
    "ProximityPromptInputType",
    "R15ArtistIntentLimb",
    "RatingType",
    "RaycastFilterType",
    "ReadyState",
    "RenderFidelity",
    "RenderingMode",
    "ReplicationFocusType",
    "ResamplerMode",
    "ReturnKeyType",
    "RibbonTool",
    "RollOffMode",
    "RotationOrder",
    "RuntimeUndoBehavior",
    "SafeZoneBaseClip",
    "SaveFilter",
    "SavedQualitySetting",
    "ScaleType",
    "ScreenOrientation",
    "ScrollBarType",
    "ScrollbarVerticleAlignment",
    "SearchCategory",
    "SelectionBehavior",
    "SensorType",
    "ServerStatus",
    "SevereError",
    "SizeConstraint",
    "SkinTopology",
    "SkyboxGenerationStatus",
    "SortOrder",
    "SoundCategory",
    "SoundFilterType",
    "SoundServiceStatus",
    "SpecialKey",
    "StartupFormat",
    "Status",
    "StreamingBehavior",
    "StyleRuleType",
    "SurfaceGuiSizingMode",
    "SurfaceType",
    "SystemCursor",
    "TableLayoutAlignment",
    "Technology",
    "TeleportResult",
    "TeleportType",
    "TerrainCalculationSpace",
    "TextAlignment",
    "TextFilterContext",
    "TextInputType",
    "TextTruncate",
    "TextureMode",
    "TextureQueryType",
    "Theme",
    "ThreadPriority",
    "ThreadPoolType",
    "ThumbnailSize",
    "ThumbnailType",
    "TopBottom",
    "TouchCameraMovementMode",
    "TouchMovementMode",
    "TouchTriggerType",
    "TrackType",
    "TrackerDeviceType",
    "TrackerType",
    "TrackingStatus",
    "TransactionStatus",
    "TransitionType",
    "TranslationContext",
    "TransmissionRateExponent",
    "TweenStatus",
    "UIFlexAlignment",
    "UIFlexBasisType",
    "UIFlexDirection",
    "UIFlexJustifyContent",
    "UIFlexWrap",
    "UIKey",
    "UIOrientation",
    "UiKind",
    "UnjoinableReason",
    "UploadSetting",
    "UsageContext",
    "UserCFrame",
    "UserInputState",
    "UserInputType",
    "UserNetworkCondition",
    "UserProfilingState",
    "UserSecurityType",
    "VREffectType",
    "VRNavigationMode",
    "VerticalAlignment",
    "VideoPlayerState",
    "VideoQuality",
    "VirtualCursorMode",
    "VoiceChatState",
    "VoiceEnvironmentType",
    "VolumeUnit",
    "WaterDirection",
    "WaypointAction",
    "WeaponType",
    "WeldConstraintState",
    "WidgetEnabledState",
    "WindowFocusState",
    "ZoneShape",
    "AutomaticSize",
    "FlexAlignContent",
    "FlexAlignItems",
    "IKControlTargetType",
    "TextChatBehavior",
    "TopBarItem",
    "AdMarkerStyle",
    "AppShellWindowType",
    "AssetCreatorType",
    "AudioDeviceDirection",
    "AudioLinearLinkType",
    "AvatarAssetType",
    "CallState",
    "CellBlockType",
    "ChatPrivacySettings",
    "Color3Universe",
    "CompositorCurveType",
    "ConnectionState",
    "CoreGuiType",
    "DataStoreKeyVersionFilter",
    "DraftsStatus",
    "EnrollmentState",
    "ExperienceNotificationStatus",
    "FormFactor",
    "FramerateManagerMode",
    "HSRStatus",
    "HardwareKeyboardType",
    "HttpError",
    "InGameDataStoreRequestType",
    "InputContextPriority",
    "LayoutCycleExceptionHandling",
    "LocalizationTableSource",
    "LocalStoreStatus",
    "LogTypeDetail",
    "MarketplaceItemType",
    "MaterialPatternType",
    "NetworkAdPlacementType",
    "NotificationType",
    "OpenCloudPermissionType",
    "PacketReliabilityType",
    "PaulType",
    "PipeAlignment",
    "PlatformType",
    "PlayerFeatureStatus",
    "PrimalState",
    "R15ArtistIntentType",
    "RenderingTechnology",
    "RibbonToolType",
    "ScaleTypeKind",
    "SelectionDirection",
    "StudioStyleGuideColor",
    "StudioStyleGuideModifier",
    "SurfaceGuiApplyType",
    "UIFlexItemGrow",
    "VerticalSizingMode",
    "VideoState",
    "VoiceChannelState",
    "VRDeviceType",
    "XRAnchorState",
    "XRSessionType",
}
local function cleanpath(txt)
    if _type(txt) ~= "string" then
        return txt
    end
    if txt:find("stack traceback:") or txt:find("during definition of") then
        return ""
    end
    local env = proc.env or {}
    local cwd = proc.cwd or ""
    local userprofile_nodrive = env.USERPROFILE
        and env.USERPROFILE:gsub("^[a-zA-Z]:", "")
    local cwd_nodrive = cwd and cwd:gsub("^[a-zA-Z]:", "")
    local targets = {
        { from = cwd, to = "root" },
        { from = cwd_nodrive, to = "root" },
        { from = env.USERPROFILE, to = "user" },
        { from = userprofile_nodrive, to = "user" },
        { from = env.HOME, to = "user" },
    }
    local function esc(s)
        if not s then
            return ""
        end
        return s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
    end
    for _, v in _pairs(targets) do
        if v.from and #v.from > 0 then
            txt = txt:gsub(esc(v.from), v.to)
            local sw = v.from:gsub("\\", "/")
            if sw ~= v.from then
                txt = txt:gsub(esc(sw), v.to)
            end
        end
    end
    -- Avoid quadratic backtracking over a large minified loadstring. First
    -- check for the literal suffix, then match once per whitespace token.
    local function strip_token_pattern(text, marker, pattern)
        if not text:find(marker, 1, true) then return text end
        return (text:gsub('[^%s"]+', function(token)
            return (token:gsub(pattern, ""))
        end))
    end
    txt = strip_token_pattern(txt, ".luau:", '^[^%s"]+%.luau:%d+:?')
    txt = strip_token_pattern(txt, ".lua:", '^[^%s"]+%.lua:%d+:?')
    txt = strip_token_pattern(txt, "catlog:", '^[^%s"]+catlog:%d+:?')
    txt = txt:gsub('rootcatlog:%d+:?', "")
    if txt:find("Aspect", 1, true) or txt:find("aspect", 1, true) then
        txt = strip_token_pattern(txt, "spect", '^[^%s"]+[Aa]spect[^%s"]*:%d+:?')
    end
    if txt:find("Isolates/", 1, true) then txt = txt:gsub("Isolates/.*:%d+:?", "") end
    return txt
end
local function clean_traceback(tb)
    if _type(tb) ~= "string" then
        return tb
    end
    local lines = {}
    for line in tb:gmatch("[^\r\n]+") do
        if
            not line:find("catlog.luau")
            and not line:find("lune")
            and not line:find("=[C]: in function 'traceback'")
            and not line:find("=[C]: in function 'info'")
        then
            local cleaned =
                line:gsub('"[^"]-[/\\]catlog.luau"', '"catlog.luau"')
            table.insert(lines, cleaned)
        end
    end
    return table.concat(lines, "\n")
end
-- A yielding scheduler cannot interrupt a tight Luau loop on runtimes that
-- lack debug.sethook. Keep an explicitly incomplete checkpoint so the outer
-- process timeout can recover observations already made.
local function flush_captured_stages()
    -- Lune filesystem writes are asynchronous: only the host scheduler may
    -- perform them, never a manually resumed upload coroutine.
    local pending = st._pending_stages
    if not pending or #pending == 0 then return end
    st._pending_stages = {}
    for _, item in _ipairs(pending) do
        local ok = _pcall(fs.writeFile, item.path, item.source)
        if not ok then _print("STAGE CAPTURE WRITE FAILED") end
    end
end
local function checkpoint_trace(force)
    if st._executing_script then return end
    flush_captured_stages()
    if not st._checkpoint_path then return end
    local now = os.clock()
    if not force and st._checkpoint_time and now - st._checkpoint_time < 0.5 then return end
    st._checkpoint_time = now
    if st._flush_buffer_trace then st._flush_buffer_trace() end
    _pcall(function()
        local header = "-- this file was generated by catmio | https://discord.gg/2aDSEyhcq\n"
        fs.writeFile(st._checkpoint_path, header .. table.concat(st.out, "\n") .. "\n")
    end)
end
local function out(str, noind)
    if st._flush_buffer_trace then st._flush_buffer_trace() end
    if st.limit_hit then
        return
    end
    if str == nil or str == "" then
        return
    end
    local clean = cleanpath(_tostring(str))
    if clean == "" then
        return
    end
    -- is_spied currently always returns false; the old stack walk and
    -- parsed-block loop could not wrap any line and was purely overhead.
    local pfx = noind and "" or string.rep("    ", st.ind)
    local lines = {}
    for line in clean:gmatch("[^\r\n]+") do
        table.insert(lines, pfx .. line)
    end
    for _, ln in _ipairs(lines) do
        -- Only compact simple repeated statements, never discard calls.
        -- The bounded loop replays exactly the observed count; arbitrary Lua
        -- statements and calls with complex arguments are left untouched.
        local body = ln:match("^%s*(.-)%s*$")
        local is_wait = body:match("^task%.wait%([%d%.%+%-eE]*%)$") ~= nil
        -- A repeating multi-statement loop may never emit two adjacent equal
        -- lines. Cap selected observed call statements across the trace too.
        -- Reaching the cap is a partial observation, never a claimed bypass.
        local callname = #body <= 256 and body:match("^([%a_][%w_%.]*)%(") or nil
        if callname == "print" or callname == "warn" or callname == "rconsoleprint"
            or callname == "consoleprint" or callname == "debug.setupvalue" or is_wait then
            st._trace_frequency = st._trace_frequency or {}
            local freq = st._trace_frequency
            if freq[body] then
                freq[body] = freq[body] + 1
            elseif (st._trace_frequency_keys or 0) < 4096 then
                freq[body] = 1
                st._trace_frequency_keys = (st._trace_frequency_keys or 0) + 1
            end
            if freq[body] and freq[body] > cfg.repeat_limit then
                _print("REPEAT LIMIT REACHED: trace is incomplete")
                error("DUMP_LIMIT_EXCEEDED: repeated observed calls")
            end
        end
        local is_setup = body:match("^debug%.setupvalue%([%w_,%.%s%-]+%)$") ~= nil
            and not body:find("__catmio_repeat", 1, true)
        local eligible = is_wait or is_setup
        local r = st._trace_repeat
        if eligible and r and r.line == ln then
            r.count = r.count + 1
        elseif eligible then
            r = {line = ln, count = 1, wait = is_wait}
            st._trace_repeat = r
        else
            r = nil
            st._trace_repeat = nil
        end
        -- A long, uninterrupted wait-only trace is probably a spinning loop.
        -- Stop honestly and label it incomplete rather than forging a bypass.
        if r and r.wait and r.count > cfg.repeat_limit then
            _print("REPEAT LIMIT REACHED: trace is incomplete")
            error("DUMP_LIMIT_EXCEEDED: repeated task.wait calls")
        end
        local llen = #ln + 1
        if st.cur_size + llen > cfg.maxsize and not (r and r.count >= 4) then
            st.limit_hit = true
            local msg = "-- file size limit reached; trace is incomplete"
            table.insert(st.out, msg)
            st.cur_size = st.cur_size + #msg
            error("DUMP_LIMIT_EXCEEDED")
        end
        if ln == st.last_line then st.rep_count = st.rep_count + 1
        else st.last_line = ln; st.rep_count = 0 end
        if r and r.count == 4 then
            local ind = ln:match("^(%s*)") or ""
            local pos = #st.out - 2
            local header = ind .. "for __catmio_repeat = 1, 4 do"
            local nested = "    " .. ln
            local finish = ind .. "end"
            st.cur_size = st.cur_size - 3 * llen + #header + #nested + #finish + 3
            st.out[pos], st.out[pos + 1], st.out[pos + 2] = header, nested, finish
            r.header, r.ind = pos, ind
        elseif r and r.count > 4 then
            local header = r.ind .. "for __catmio_repeat = 1, " .. r.count .. " do"
            st.cur_size = st.cur_size + #header - #st.out[r.header]
            st.out[r.header] = header
        else
            table.insert(st.out, ln)
            st.cur_size = st.cur_size + llen
        end
        if cfg.verbose and st.rep_count <= 1 then print(ln) end
    end
    -- Filesystem writes yield in Lune. Checkpoint from the host scheduler,
    -- never inside a manually resumed script coroutine; otherwise an async
    -- HTTP wait can cause the script coroutine to resume prematurely.
    if st._executing_script then
        -- __index / __newindex and some C callbacks cannot yield. Leave the
        -- checkpoint pending until a yieldable observation or scheduler turn.
        if _cor.isyieldable and _cor.isyieldable() and
            (not st._checkpoint_time or os.clock() - st._checkpoint_time >= 0.5
                or (st._pending_stages and #st._pending_stages > 0)) then
            _cor.yield("catlog_checkpoint")
        end
    else
        checkpoint_trace(false)
    end
end
local function note(str)
    out("-- " .. _tostring(str or ""))
end
local function gap()
    if st._flush_buffer_trace then st._flush_buffer_trace() end
    st._trace_repeat = nil
    st.last_line = nil
    table.insert(st.out, "")
end
local function getout()
    if st._flush_buffer_trace then st._flush_buffer_trace() end
    return table.concat(st.out, "\n")
end
local beautify
local function saveout(fname)
    flush_captured_stages()
    local raw = getout()
    if st.verbatim then
        -- verbatim mode: the file is the script's own source, byte for
        -- byte. No beautify (it would re-indent), no cleanpath (the
        -- source never contains host paths).
        local ok = _pcall(function()
            fs.writeFile(fname or cfg.outfile, raw)
        end)
        return ok
    end
    local clean = cleanpath(raw)
    local pretty = beautify(clean)
    local ok = _pcall(function()
        fs.writeFile(fname or cfg.outfile, pretty)
    end)
    return ok
end
lex = function(code)
    local tokens = {}
    local i = 1
    local n = #code
    while i <= n do
        local char = code:sub(i, i)
        local next2 = code:sub(i, i + 1)
        if char == "\r" and code:sub(i + 1, i + 1) == "\n" then
            table.insert(tokens, { type = "newline", value = "\n" })
            i = i + 2
        elseif char == "\n" or char == "\r" then
            table.insert(tokens, { type = "newline", value = "\n" })
            i = i + 1
        elseif char == " " or char == "\t" or char == "\f" or char == "\v" then
            i = i + 1
        elseif next2 == "--" then
            local start = i
            i = i + 2
            if code:sub(i, i) == "[" then
                local eqs = 0
                i = i + 1
                while code:sub(i, i) == "=" do
                    eqs = eqs + 1
                    i = i + 1
                end
                if code:sub(i, i) == "[" then
                    i = i + 1
                    local close = "]" .. string.rep("=", eqs) .. "]"
                    local ci = code:find(close, i, true)
                    if ci then
                        i = ci + #close
                    else
                        i = n + 1
                    end
                else
                    while
                        i <= n
                        and code:sub(i, i) ~= "\n"
                        and code:sub(i, i) ~= "\r"
                    do
                        i = i + 1
                    end
                end
            else
                while
                    i <= n
                    and code:sub(i, i) ~= "\n"
                    and code:sub(i, i) ~= "\r"
                do
                    i = i + 1
                end
            end
            table.insert(
                tokens,
                { type = "comment", value = code:sub(start, i - 1) }
            )
        elseif
            next2 == "[[" or (char == "[" and code:sub(i + 1, i + 1) == "=")
        then
            local eqs = 0
            if next2 == "[[" then
                i = i + 2
            else
                i = i + 1
                while code:sub(i, i) == "=" do
                    eqs = eqs + 1
                    i = i + 1
                end
                i = i + 1
            end
            local close = "]" .. string.rep("=", eqs) .. "]"
            local close_idx = code:find(close, i, true)
            local val
            if close_idx then
                val = code:sub(i - eqs - 2, close_idx + eqs + 1)
                i = close_idx + eqs + 2
            else
                val = code:sub(i - eqs - 2)
                i = n + 1
            end
            table.insert(tokens, { type = "string", value = val })
        elseif char == '"' or char == "'" then
            local quote = char
            i = i + 1
            local start = i
            while i <= n do
                local c = code:sub(i, i)
                if c == "\\" then
                    local nxt = code:sub(i + 1, i + 1)
                    if nxt == "x" then
                        i = i + 4
                    elseif nxt == "u" and code:sub(i + 2, i + 2) == "{" then
                        i = i + 3
                        while i <= n and code:sub(i, i) ~= "}" do
                            i = i + 1
                        end
                        i = i + 1
                    elseif nxt == "z" then
                        i = i + 2
                        while i <= n and code:sub(i, i):match("%s") do
                            i = i + 1
                        end
                    else
                        i = i + 2
                    end
                elseif c == quote then
                    break
                else
                    i = i + 1
                end
            end
            table.insert(
                tokens,
                { type = "string", value = code:sub(start - 1, i) }
            )
            i = i + 1
        elseif
            char:match("%d")
            or (char == "." and code:sub(i + 1, i + 1):match("%d"))
        then
            local start = i
            if char == "." then
                i = i + 1
            end
            while i <= n and code:sub(i, i):match("[%d%.]") do
                i = i + 1
            end
            if code:sub(i, i):match("[eE]") then
                i = i + 1
                if code:sub(i, i):match("[%-%+]") then
                    i = i + 1
                end
                while i <= n and code:sub(i, i):match("%d") do
                    i = i + 1
                end
            end
            table.insert(
                tokens,
                { type = "number", value = code:sub(start, i - 1) }
            )
        elseif char:match("[%a_]") then
            local start = i
            while i <= n and code:sub(i, i):match("[%w_]") do
                i = i + 1
            end
            local word = code:sub(start, i - 1)
            local keywords = {
                ["and"] = true,
                ["break"] = true,
                ["do"] = true,
                ["else"] = true,
                ["elseif"] = true,
                ["end"] = true,
                ["false"] = true,
                ["for"] = true,
                ["function"] = true,
                ["if"] = true,
                ["in"] = true,
                ["local"] = true,
                ["nil"] = true,
                ["not"] = true,
                ["or"] = true,
                ["repeat"] = true,
                ["return"] = true,
                ["then"] = true,
                ["true"] = true,
                ["until"] = true,
                ["while"] = true,
                ["continue"] = true,
                ["export"] = true,
                ["type"] = true,
                ["typeof"] = true,
            }
            table.insert(
                tokens,
                { type = keywords[word] and "keyword" or "ident", value = word }
            )
        elseif
            char == "."
            and code:sub(i + 1, i + 1) == "."
            and code:sub(i + 2, i + 2) == "."
        then
            table.insert(tokens, { type = "punct", value = "..." })
            i = i + 3
        elseif
            char == "."
            and code:sub(i + 1, i + 1) == "."
            and code:sub(i + 2, i + 2) == "="
        then
            table.insert(tokens, { type = "op", value = "..=" })
            i = i + 3
        elseif char == "." and code:sub(i + 1, i + 1) == "." then
            table.insert(tokens, { type = "op", value = ".." })
            i = i + 2
        elseif char == ":" and code:sub(i + 1, i + 1) == ":" then
            table.insert(tokens, { type = "punct", value = "::" })
            i = i + 2
        elseif char == "+" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "+=" })
            i = i + 2
        elseif char == "-" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "-=" })
            i = i + 2
        elseif char == "*" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "*=" })
            i = i + 2
        elseif
            char == "/"
            and code:sub(i + 1, i + 1) == "/"
            and code:sub(i + 2, i + 2) == "="
        then
            table.insert(tokens, { type = "op", value = "//=" })
            i = i + 3
        elseif char == "/" and code:sub(i + 1, i + 1) == "/" then
            table.insert(tokens, { type = "op", value = "//" })
            i = i + 2
        elseif char == "/" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "/=" })
            i = i + 2
        elseif char == "%" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "%=" })
            i = i + 2
        elseif char == "^" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "^=" })
            i = i + 2
        elseif char == "&" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "&=" })
            i = i + 2
        elseif char == "&" then
            table.insert(tokens, { type = "op", value = "&" })
            i = i + 1
        elseif char == "|" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "|=" })
            i = i + 2
        elseif char == "|" then
            table.insert(tokens, { type = "op", value = "|" })
            i = i + 1
        elseif
            char == "<"
            and code:sub(i + 1, i + 1) == "<"
            and code:sub(i + 2, i + 2) == "="
        then
            table.insert(tokens, { type = "op", value = "<<=" })
            i = i + 3
        elseif char == "<" and code:sub(i + 1, i + 1) == "<" then
            table.insert(tokens, { type = "op", value = "<<" })
            i = i + 2
        elseif char == "<" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "<=" })
            i = i + 2
        elseif char == "<" then
            table.insert(tokens, { type = "punct", value = "<" })
            i = i + 1
        elseif
            char == ">"
            and code:sub(i + 1, i + 1) == ">"
            and code:sub(i + 2, i + 2) == "="
        then
            table.insert(tokens, { type = "op", value = ">>=" })
            i = i + 3
        elseif char == ">" and code:sub(i + 1, i + 1) == ">" then
            table.insert(tokens, { type = "op", value = ">>" })
            i = i + 2
        elseif char == ">" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = ">=" })
            i = i + 2
        elseif char == ">" then
            table.insert(tokens, { type = "punct", value = ">" })
            i = i + 1
        elseif char == "=" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "==" })
            i = i + 2
        elseif char == "~" and code:sub(i + 1, i + 1) == "=" then
            table.insert(tokens, { type = "op", value = "~=" })
            i = i + 2
        elseif char == "~" then
            table.insert(tokens, { type = "op", value = "~" })
            i = i + 1
        elseif
            char == "#"
            and code:sub(i + 1, i + 1) == "!"
            and #tokens == 0
        then
            while
                i <= n
                and code:sub(i, i) ~= "\n"
                and code:sub(i, i) ~= "\r"
            do
                i = i + 1
            end
        else
            local ops = {
                ["+"] = true,
                ["-"] = true,
                ["*"] = true,
                ["/"] = true,
                ["%"] = true,
                ["^"] = true,
                ["#"] = true,
                ["="] = true,
            }
            local puncts = {
                ["("] = true,
                [")"] = true,
                ["{"] = true,
                ["}"] = true,
                ["["] = true,
                ["]"] = true,
                [";"] = true,
                [","] = true,
                ["."] = true,
                [":"] = true,
            }
            if ops[char] then
                table.insert(tokens, { type = "op", value = char })
            elseif puncts[char] then
                table.insert(tokens, { type = "punct", value = char })
            else
                table.insert(tokens, { type = "unknown", value = char })
            end
            i = i + 1
        end
    end
    return tokens
end
need_space = function(a, b)
    if not a or not b then
        return false
    end
    local av, at = a.value, a.type
    local bv, bt = b.value, b.type
    if at == "punct" and (av == "(" or av == "[" or av == "{") then
        return false
    end
    if
        bt == "punct"
        and (bv == ")" or bv == "]" or bv == "}" or bv == "," or bv == ";")
    then
        return false
    end
    if at == "punct" and (av == "," or av == ";") then
        return true
    end
    if av == "::" or bv == "::" then
        return false
    end
    if av == ":" or bv == ":" then
        if at == "ident" and bv == ":" then
            return false
        end
        if av == ":" and bt == "ident" then
            return false
        end
        return true
    end
    if av == "." or bv == "." then
        if
            bv == "."
            and (
                at == "ident"
                or av == ")"
                or av == "]"
                or av == "}"
                or at == "string"
            )
        then
            return false
        end
        if av == "." and (bt == "ident" or bt == "keyword") then
            return false
        end
        if av == "..." or bv == "..." then
            return false
        end
        return true
    end
    if at == "op" or bt == "op" then
        return true
    end
    if at == "keyword" then
        if av == "function" and bv == "(" then
            return false
        end
        if av == "not" or av == "function" then
            return true
        end
        if bv == "local" or bv == "return" or bv == "not" or bv == "function"
        or bv == "if" or bv == "while" or bv == "for" or bv == "repeat"
        or bv == "until" or bv == "end" or bv == "break" or bv == "continue" then
            return true
        end
    end
    if
        bt == "keyword"
        and (
            bv == "in"
            or bv == "then"
            or bv == "do"
            or bv == "and"
            or bv == "or"
            or bv == "else"
            or bv == "elseif"
        )
    then
        return true
    end
    if av == "}" and bt == "ident" then
        return true
    end
    if at == "ident" and bt == "ident" then
        return true
    end
    if at == "ident" and bt == "keyword" then
        return true
    end
    if at == "keyword" and bt == "ident" then
        return true
    end
    if at == "keyword" and bt == "keyword" then
        return true
    end
    if at == "string" and bt == "string" then
        return true
    end
    if at == "number" and bt == "number" then
        return true
    end
    return false
end
beautify = function(code)
    local tokens = lex(code)
    local out_parts = {}
    local indent = 0
    local MAX_INDENT = 8
    local prev = nil
    local at_line_start = true
    local blank_run = 0
    local block_open = {
        ["do"] = true,
        ["then"] = true,
        ["else"] = true,
        ["elseif"] = true,
        ["repeat"] = true,
    }
    local block_close =
        { ["end"] = true, ["until"] = true, ["else"] = true, ["elseif"] = true }
    local function emit(s)
        table.insert(out_parts, s)
    end
    for _, tok in _ipairs(tokens) do
        local val = tok.value
        local typ = tok.type
        if typ == "newline" then
            blank_run = blank_run + 1
            if blank_run <= 2 then
                emit("\n")
                at_line_start = true
                prev = nil
            end
        elseif typ == "comment" then
            blank_run = 0
            if at_line_start then
                emit(string.rep("    ", indent))
                at_line_start = false
            elseif prev then
                emit(" ")
            end
            emit(val)
            prev = tok
        else
            blank_run = 0
            if block_close[val] and typ == "keyword" then
                indent = math.max(0, indent - 1)
            end
            if at_line_start then
                emit(string.rep("    ", math.min(indent, MAX_INDENT)))
                at_line_start = false
            else
                if prev and need_space(prev, tok) then
                    emit(" ")
                end
            end
            emit(val)
            prev = tok
            if block_open[val] and typ == "keyword" then
                indent = indent + 1
            end
            if indent > MAX_INDENT + 2 then
                indent = MAX_INDENT + 2
            end
        end
    end
    local result = table.concat(out_parts)
    result = result:gsub("\n\n\n+", "\n\n")
    while result:sub(-1) == "\n" or result:sub(-1) == " " do
        result = result:sub(1, -2)
    end
    return result
end
local function safestr(val)
    if val == nil then
        return "nil"
    end
    if _type(val) == "string" then
        return val
    end
    if _type(val) == "number" or _type(val) == "boolean" then
        return _tostring(val)
    end
    if _type(val) == "table" then
        if st.reg[val] then
            return st.reg[val]
        end
        if isproxy(val) then
            local id = getpxid(val)
            return id and ("proxy_" .. id) or "proxy"
        end
    end
    local ok, s = _pcall(_tostring, val)
    return ok and s or "unknown"
end
local function q(val)
    local s = safestr(val)
    local e = s:gsub("\\", "\\\\")
        :gsub('"', '\\"')
        :gsub("\n", "\\n")
        :gsub("\r", "\\r")
        :gsub("\t", "\\t")
    return '"' .. e .. '"'
end
local tctr = {}
local function nextctr(t)
    tctr[t] = (tctr[t] or 0) + 1
    return tctr[t]
end
local function mkvar(obj, hint, thint, mname)
    if st.reg[obj] then
        return st.reg[obj]
    end
    st.lctr = (st.lctr or 0) + 1
    local sfv = hint or _tostring(obj)
    local nm
    if _type(sfv) == "string" then
        -- first use gets the clean name (Players, HttpService); a numbered
        -- suffix only appears when the name is taken again (Part, Part_2)
        st.hctr = st.hctr or {}
        st.hctr[sfv] = (st.hctr[sfv] or 0) + 1
        nm = st.hctr[sfv] == 1 and sfv or (sfv .. "_" .. st.hctr[sfv])
    else
        nm = "CL_" .. st.lctr
    end
    st.names[nm] = true
    st.reg[obj] = nm
    st.revreg[nm] = obj
    st.vartypes[nm] = thint or _type(obj)

    local line_num, line_content = get_current_script_line()
    if line_num and line_content then
        local var_name = line_content:match("^%s*local%s+([%w_]+)%s*=%s*")
            or line_content:match("^%s*([%w_]+)%s*=%s*")
        if var_name then
            st.var_map[var_name] = nm
        end
    end

    if isproxy(obj) and is_spied(obj) then
        st.spied_vars = st.spied_vars or {}
        st.spied_vars[nm] = true
    end

    return nm
end
local function ser(val, depth, seen, inline)
    if st._flush_buffer_trace then st._flush_buffer_trace() end
    depth = depth or 0
    seen = seen or {}
    if depth > cfg.maxdepth then
        return "{ -- to many tables }"
    end
    if isproxy(val) then
        if st.propstore[val] and st.propstore[val]._bufstr ~= nil then
            local reg = st.reg[val]
            if reg then return reg end
        end
    end
    local t = _type(val)
    if t == "nil" then
        return "nil"
    elseif t == "string" then
        if #val > 100 and val:match("^[A-Za-z0-9+/=]+$") then
            table.insert(st.strrefs, {
                value = val:sub(1, 50) .. "...",
                hint = "base64",
                full_length = #val,
            })
        elseif val:match("https?://") then
            table.insert(st.strrefs, { value = val, hint = "url" })
        elseif val:match("rbxasset://") or val:match("rbxassetid://") then
            table.insert(st.strrefs, { value = val, hint = "asset" })
        end
        -- %q can emit literal control bytes, physical newlines and non-UTF-8
        -- bytes. The bot reads UTF-8, so encode unsafe strings using fixed
        -- three-digit decimal escapes (also unambiguous before a digit).
        if not utf8.len(val) or val:find("[%z\1-\31\127]") then
            return '"' .. val:gsub('[%z\1-\31\127-\255\\"]', function(ch)
                return string.format("\\%03d", string.byte(ch))
            end) .. '"'
        end
        return string.format("%q", val)
    elseif t == "number" then
        if val ~= val then
            return "0/0"
        end
        if val == math.huge then
            return "math.huge"
        end
        if val == -math.huge then
            return "-math.huge"
        end
        if val == math.floor(val) then
            return _tostring(math.floor(val))
        end
        return string.format("%.6g", val)
    elseif t == "boolean" then
        return _tostring(val)
    elseif t == "function" then
        if depth > 0 then
            -- Table members are data, not callbacks to invoke while printing.
            -- Running them changes script state and can create fake tasks.
            if not st.function_body_unobserved then
                st.function_body_unobserved = true
                _print("FUNCTION BODY NOT OBSERVED: trace is incomplete")
            end
            return "function(...) --[[ body not observed ]] end"
        end
        local saved_len = #st.out
        _pcall(val)
        local new_lines = {}
        for i = saved_len + 1, #st.out do
            table.insert(new_lines, table.remove(st.out, saved_len + 1))
        end
        if #new_lines > 0 then
            local indented = {}
            for _, line in _ipairs(new_lines) do
                table.insert(indented, "    " .. line)
            end
            return "function(...)\n" .. table.concat(indented, "\n") .. "\nend"
        else
            return "function(...)\nend"
        end
    elseif t == "table" then
        if isproxy(val) then
            local reg = st.reg[val]
            if reg then
                return reg
            end
            local mt = _getmt(val)
            local tv = mt and mt.__typeof
            if not tv then
                local stored = rawget(val, "__stored")
                if stored then
                    if
                        stored.X
                        and stored.Y
                        and rawget(stored.X, "__stored")
                    then
                        tv = "UDim2"
                    elseif stored.Scale ~= nil and stored.Offset ~= nil then
                        tv = "UDim"
                    elseif stored.X and stored.Y and stored.Z ~= nil then
                        tv = "Vector3"
                    elseif stored.X and stored.Y then
                        tv = "Vector2"
                    elseif stored.R and stored.G and stored.B then
                        tv = "Color3"
                    end
                end
            end
            if tv == "UDim2" then
                local s = rawget(val, "__stored") or {}
                local xs = rawget(s.X, "__stored") or {}
                local ys = rawget(s.Y, "__stored") or {}
                return string.format(
                    "UDim2.new(%s, %s, %s, %s)",
                    ser(xs.Scale or 0),
                    ser(xs.Offset or 0),
                    ser(ys.Scale or 0),
                    ser(ys.Offset or 0)
                )
            elseif tv == "UDim" then
                local s = rawget(val, "__stored") or {}
                return string.format(
                    "UDim.new(%s, %s)",
                    ser(s.Scale or 0),
                    ser(s.Offset or 0)
                )
            elseif tv == "Vector3" then
                local s = rawget(val, "__stored") or {}
                return string.format(
                    "Vector3.new(%s, %s, %s)",
                    ser(s.X or 0),
                    ser(s.Y or 0),
                    ser(s.Z or 0)
                )
            elseif tv == "Vector2" then
                local s = rawget(val, "__stored") or {}
                return string.format(
                    "Vector2.new(%s, %s)",
                    ser(s.X or 0),
                    ser(s.Y or 0)
                )
            elseif tv == "Color3" then
                local s = rawget(val, "__stored") or {}
                return string.format(
                    "Color3.new(%s, %s, %s)",
                    ser(s.R or 0),
                    ser(s.G or 0),
                    ser(s.B or 0)
                )
            elseif tv == "ColorSequence" then
                local s = rawget(val, "__stored") or {}
                if s.Keypoints then
                    local kps = {}
                    for _, kp in _ipairs(s.Keypoints) do
                        local ks = (isproxy(kp) and rawget(kp, "__stored"))
                            or {}
                        local color = ks.Value
                        table.insert(
                            kps,
                            string.format(
                                "ColorSequenceKeypoint.new(%s, %s)",
                                ser(ks.Time or 0),
                                ser(color)
                            )
                        )
                    end
                    return "ColorSequence.new({"
                        .. table.concat(kps, ", ")
                        .. "})"
                end
                return "ColorSequence.new(Color3.new(1,1,1))"
            elseif tv == "ColorSequenceKeypoint" then
                local s = rawget(val, "__stored") or {}
                return string.format(
                    "ColorSequenceKeypoint.new(%s, %s)",
                    ser(s.Time or 0),
                    ser(s.Value)
                )
            elseif tv == "NumberSequence" then
                local s = rawget(val, "__stored") or {}
                if s.Keypoints then
                    local kps = {}
                    for _, kp in _ipairs(s.Keypoints) do
                        local ks = (isproxy(kp) and rawget(kp, "__stored"))
                            or {}
                        local t_val = ks.Time or 0
                        local v_val = ks.Value or 0
                        local env = ks.Envelope or 0
                        if env ~= 0 then
                            table.insert(
                                kps,
                                string.format(
                                    "NumberSequenceKeypoint.new(%s, %s, %s)",
                                    ser(t_val),
                                    ser(v_val),
                                    ser(env)
                                )
                            )
                        else
                            table.insert(
                                kps,
                                string.format(
                                    "NumberSequenceKeypoint.new(%s, %s)",
                                    ser(t_val),
                                    ser(v_val)
                                )
                            )
                        end
                    end
                    return "NumberSequence.new({"
                        .. table.concat(kps, ", ")
                        .. "})"
                end
                return "NumberSequence.new(1)"
            elseif tv == "NumberSequenceKeypoint" then
                local s = rawget(val, "__stored") or {}
                local env = s.Envelope or 0
                if env ~= 0 then
                    return string.format(
                        "NumberSequenceKeypoint.new(%s, %s, %s)",
                        ser(s.Time or 0),
                        ser(s.Value or 0),
                        ser(env)
                    )
                else
                    return string.format(
                        "NumberSequenceKeypoint.new(%s, %s)",
                        ser(s.Time or 0),
                        ser(s.Value or 0)
                    )
                end
            elseif tv then
                return tv .. ".new()"
            end
            return "nil"
        end
        if st.reg[val] then
            return st.reg[val]
        end
        local mt = _getmt(val)
        if mt then
            local typeof_val = mt.__typeof
                or (
                    rawget(val, "__stored") and rawget(val, "__stored").__typeof
                )
            if not typeof_val and isproxy(val) then
                local reg = st.reg[val] or ""
                if reg:match("^ColorSequence") then
                    typeof_val = "ColorSequence"
                end
                if reg:match("^ColorSequenceKeypoint") then
                    typeof_val = "ColorSequenceKeypoint"
                end
                if reg:match("^NumberSequence") then
                    typeof_val = "NumberSequence"
                end
                if reg:match("^NumberSequenceKeypoint") then
                    typeof_val = "NumberSequenceKeypoint"
                end
            end
            if typeof_val == "ColorSequence" then
                local stored = rawget(val, "__stored")
                if stored and stored.Keypoints then
                    local kps = {}
                    for _, kp in _ipairs(stored.Keypoints) do
                        local kp_stored = (
                            isproxy(kp) and rawget(kp, "__stored")
                        ) or {}
                        local t_val = kp_stored.Time or 0
                        local color = kp_stored.Value
                        table.insert(
                            kps,
                            string.format(
                                "ColorSequenceKeypoint.new(%s, %s)",
                                ser(t_val),
                                ser(color)
                            )
                        )
                    end
                    return "ColorSequence.new({"
                        .. table.concat(kps, ", ")
                        .. "})"
                end
                if st.reg[val] then
                    return st.reg[val]
                end
                return "ColorSequence.new(Color3.new(1,1,1))"
            elseif typeof_val == "ColorSequenceKeypoint" then
                local stored = rawget(val, "__stored") or {}
                local t_val = stored.Time or 0
                local color = stored.Value
                if color then
                    return string.format(
                        "ColorSequenceKeypoint.new(%s, %s)",
                        ser(t_val),
                        ser(color)
                    )
                end
                if st.reg[val] then
                    return st.reg[val]
                end
                return string.format(
                    "ColorSequenceKeypoint.new(%s, Color3.new(1,1,1))",
                    ser(t_val)
                )
            elseif typeof_val == "NumberSequence" then
                local stored = rawget(val, "__stored")
                if stored and stored.Keypoints then
                    local kps = {}
                    for _, kp in _ipairs(stored.Keypoints) do
                        local kp_stored = (
                            isproxy(kp) and rawget(kp, "__stored")
                        ) or {}
                        local t_val = kp_stored.Time or 0
                        local v_val = kp_stored.Value or 0
                        local env = kp_stored.Envelope or 0
                        if env ~= 0 then
                            table.insert(
                                kps,
                                string.format(
                                    "NumberSequenceKeypoint.new(%s, %s, %s)",
                                    ser(t_val),
                                    ser(v_val),
                                    ser(env)
                                )
                            )
                        else
                            table.insert(
                                kps,
                                string.format(
                                    "NumberSequenceKeypoint.new(%s, %s)",
                                    ser(t_val),
                                    ser(v_val)
                                )
                            )
                        end
                    end
                    return "NumberSequence.new({"
                        .. table.concat(kps, ", ")
                        .. "})"
                end
                if st.reg[val] then
                    return st.reg[val]
                end
                return "NumberSequence.new(1)"
            elseif typeof_val == "NumberSequenceKeypoint" then
                local stored = rawget(val, "__stored") or {}
                local t_val = stored.Time or 0
                local v_val = stored.Value or 0
                local env = stored.Envelope or 0
                if env ~= 0 then
                    return string.format(
                        "NumberSequenceKeypoint.new(%s, %s, %s)",
                        ser(t_val),
                        ser(v_val),
                        ser(env)
                    )
                else
                    return string.format(
                        "NumberSequenceKeypoint.new(%s, %s)",
                        ser(t_val),
                        ser(v_val)
                    )
                end
            end
        end
        if seen[val] then
            return "{ --[[circular]] }"
        end
        seen[val] = true
        local count = 0
        for k, v in _pairs(val) do
            if k ~= px_mark and k ~= "__pxid" and k ~= "__enumitem" then
                count = count + 1
            end
        end
        if count == 0 then
            return "{}"
        end
        local isarr = true
        local maxidx = 0
        for k, v in _pairs(val) do
            if k ~= px_mark and k ~= "__pxid" and k ~= "__enumitem" then
                if _type(k) ~= "number" or k < 1 or k ~= math.floor(k) then
                    isarr = false
                    break
                else
                    maxidx = math.max(maxidx, k)
                end
            end
        end
        isarr = isarr and maxidx == count
        if isarr and count <= 5 and inline ~= false then
            local parts = {}
            for i = 1, count do
                local v = val[i]
                if _type(v) ~= "table" or isproxy(v) then
                    table.insert(parts, ser(v, depth + 1, seen, true))
                else
                    isarr = false
                    break
                end
            end
            if isarr and #parts == count then
                return "{" .. table.concat(parts, ", ") .. "}"
            end
        end
        local lines = {}
        local idx = 0
        local ind1 = string.rep("    ", st.ind + depth + 1)
        local ind0 = string.rep("    ", st.ind + depth)
        for k, v in _pairs(val) do
            if k ~= px_mark and k ~= "__pxid" and k ~= "__enumitem" then
                idx = idx + 1
                if idx > cfg.maxtable then
                    table.insert(
                        lines,
                        ind1 .. "-- ..." .. (count - idx + 1) .. " more"
                    )
                    break
                end
                local ks
                if isarr then
                    ks = nil
                elseif _type(k) == "string" and k:match("^[%a_][%w_]*$") then
                    ks = k
                else
                    ks = "[" .. ser(k, depth + 1, seen) .. "]"
                end
                local vs = ser(v, depth + 1, seen)
                if ks then
                    table.insert(lines, ind1 .. ks .. " = " .. vs)
                else
                    table.insert(lines, ind1 .. vs)
                end
            end
        end
        if #lines == 0 then
            return "{}"
        end
        return "{\n" .. table.concat(lines, ",\n") .. "\n" .. ind0 .. "}"
    elseif t == "userdata" then
        if st.reg[val] then
            return st.reg[val]
        end
        local ok, s = _pcall(_tostring, val)
        return ok and s or "userdata"
    elseif t == "thread" then
        return "coroutine.create(function() end)"
    else
        local ok, s = _pcall(_tostring, val)
        return ok and s or "nil"
    end
end
local blib = {}
local function tobit(x)
    x = (x or 0) % 4294967296
    if x >= 2147483648 then
        x = x - 4294967296
    end
    return math.floor(x)
end
local function tobitu(x)
    return (x or 0) % 4294967296
end
blib.tobit = tobit
blib.tohex = function(x, n)
    return string.format("%0" .. (n or 8) .. "x", tobitu(x))
end
blib.bnot = function(x)
    return tobit(bit32.bnot(tobitu(x)))
end
blib.band = function(a, b, ...)
    local r = bit32.band(tobitu(a or 0), tobitu(b or 0))
    local args = { ... }
    for i = 1, #args do
        r = bit32.band(r, tobitu(args[i] or 0))
    end
    return tobit(r)
end
blib.bor = function(a, b, ...)
    local r = bit32.bor(tobitu(a or 0), tobitu(b or 0))
    local args = { ... }
    for i = 1, #args do
        r = bit32.bor(r, tobitu(args[i] or 0))
    end
    return tobit(r)
end
blib.bxor = function(a, b, ...)
    local r = bit32.bxor(tobitu(a or 0), tobitu(b or 0))
    local args = { ... }
    for i = 1, #args do
        r = bit32.bxor(r, tobitu(args[i] or 0))
    end
    return tobit(r)
end
blib.lshift = function(x, n)
    return tobit(bit32.lshift(tobitu(x or 0), (n or 0) % 32))
end
blib.rshift = function(x, n)
    return tobit(bit32.rshift(tobitu(x or 0), (n or 0) % 32))
end
blib.arshift = function(x, n)
    return tobit(bit32.arshift(tobitu(x or 0), (n or 0) % 32))
end
blib.rol = function(x, n)
    return tobit(bit32.lrotate(tobitu(x or 0), (n or 0) % 32))
end
blib.ror = function(x, n)
    return tobit(bit32.rrotate(tobitu(x or 0), (n or 0) % 32))
end
blib.lrotate = blib.rol
blib.rrotate = blib.ror
blib.bswap = function(x)
    x = tobitu(x or 0)
    local a = bit32.band(bit32.rshift(x, 24), 0xFF)
    local b = bit32.band(bit32.rshift(x, 8), 0xFF00)
    local c = bit32.band(bit32.lshift(x, 8), 0xFF0000)
    local d = bit32.band(bit32.lshift(x, 24), 0xFF000000)
    return tobit(bit32.bor(a, b, c, d))
end
blib.btest = function(a, b)
    return bit32.btest(tobitu(a or 0), tobitu(b or 0))
end
blib.extract = function(n, f, w)
    w = w or 1
    return bit32.extract(tobitu(n or 0), f or 0, w)
end
blib.replace = function(n, v, f, w)
    w = w or 1
    return tobit(bit32.replace(tobitu(n or 0), tobitu(v or 0), f or 0, w))
end
local _sc = string.char
local _sb = string.byte
local _ss = string.sub
local _sg = string.gsub
local _su = string.unpack
local _sp = string.pack
local _sr = string.rep
local _sv = string.reverse
local _sm = string.match
local _sf = string.find
local _sfo = string.format
local _sl = string.len
local _slo = string.lower
local _sup2 = string.upper
local hstr = {}
for k, v in _pairs(string) do
    hstr[k] = v
end
hstr.char = function(...)
    local ok, r = _pcall(_sc, ...)
    if not ok then
        _err(r, 0)
    end
    if cfg.cap_str then
        local args = { ... }
        local all_nums = true
        for _, v in _ipairs(args) do
            if type(v) ~= "number" then
                all_nums = false
                break
            end
        end
        if all_nums and #args >= 3 then
            st.cap_strings[r] = true
        end
    end
    if #r >= 4 and cfg.cap_str then
        local pc = 0
        local cl = math.min(#r, 100)
        for i = 1, cl do
            local b = _sb(r, i)
            if b and b >= 32 and b <= 126 then
                pc = pc + 1
            end
        end
        if pc / cl > 0.6 then
            local prev = _ss(r, 1, 200)
            if not st.cap_strings[prev] then
                st.cap_strings[prev] = true
            end
        end
    end
    return r
end
hstr.dump = function(f, strip)
    error("unable to dump given function")
end
hstr.byte = _sb
hstr.sub = _ss
hstr.gsub = _sg
hstr.getn = function(s)
    return #s
end
hstr.unpack = _su
hstr.pack = _sp
hstr.rep = _sr
hstr.reverse = _sv
hstr.match = _sm
hstr.find = _sf
hstr.format = function(fmt, ...)
    local ok, r = _pcall(_sfo, fmt, ...)
    if not ok then
        return fmt
    end
    if cfg.cap_str and _type(r) == "string" and #r >= 6 then
        if
            r:match("https?://")
            or r:match("rbxasset")
            or r:match("rbxassetid")
        then
            table.insert(st.strrefs, { value = r, hint = "url_fmt" })
        end
        st.cap_strings[r] = true
    end
    return r
end
hstr.len = _sl
hstr.lower = function(s)
    local lwrd = _slo(s)
    local v = mkvar(s, "lower")
    out(string.format('local %s = string.lower(%s)', v, ser(s)))
    return lwrd
end
hstr.upper = function(s)
    local uppe = _sup2(s)
    local v = mkvar(s, "upper")
    out(string.format('local %s = string.upper(%s)', v, ser(s)))
    return uppe
end
hstr.gmatch = string.gmatch
local htbl = {}
for k, v in _pairs(table) do
    htbl[k] = v
end
local function wrap_table_func(fname, f)
    return function(t, ...)
        if type(t) ~= "table" or isproxy(t) then
            error(
                "invalid argument #1 to '"
                    .. fname
                    .. "' (table expected, got "
                    .. (isproxy(t) and (st.reg[t] or "userdata") or type(t))
                    .. ")",
                2
            )
        end
        return f(t, ...)
    end
end
htbl.concat = wrap_table_func("concat", function(t, sep, i, j)
    -- Preserve optional range arguments and propagate invalid-element errors.
    local r = table.concat(t, sep, i, j)
    if _type(r) == "string" then
        local rl = #r
        if rl > 100 then
            local cpats = {
                "function",
                "local%s",
                "return%s",
                "end[%s;)]",
                "if%s",
                "then%s",
                "for%s",
                "while%s",
                "repeat%s",
            }
            local isc = false
            for _, p in _ipairs(cpats) do
                if r:find(p) then
                    isc = true
                    break
                end
            end
            if isc then
                local ok2 = _pcall(function()
                    fs.writeFile("core/io/dumped_output.lua", r)
                end)
            end
        end
        if r:match("https?://") or r:match("rbxasset") then
            table.insert(
                st.strrefs,
                { value = r:sub(1, 200), hint = "concat_url" }
            )
        end
    end
    return r
end)
htbl.insert = wrap_table_func("insert", table.insert)
htbl.remove = wrap_table_func("remove", table.remove)
htbl.sort = wrap_table_func("sort", table.sort)
htbl.unpack = wrap_table_func("unpack", table.unpack)
htbl.move = wrap_table_func("move", table.move)
htbl.find = wrap_table_func("find", table.find or function(t, v, init)
    for i = init or 1, #t do
        if t[i] == v then
            return i
        end
    end
    return nil
end)
htbl.clear = wrap_table_func("clear", table.clear or function(t)
    for k in _pairs(t) do
        t[k] = nil
    end
end)
htbl.clone = wrap_table_func("clone", table.clone or function(t)
    local n = {}
    for k, v in _pairs(t) do
        n[k] = v
    end
    return n
end)
htbl.getn = function(t)
    return #t
end
htbl.pack = table.pack
htbl.create = table.create
    or function(n, v)
        local t = {}
        if v ~= nil then
            for i = 1, n do
                t[i] = v
            end
        end
        return t
    end
htbl.freeze = wrap_table_func("freeze", function(t)
    _frozen_tables[t] = true
    local mt = _getmt(t) or {}
    rawset(mt, "__newindex", function()
        error("attempt to modify a readonly table")
    end)
    _setmt(t, mt)
    return t
end)
htbl.isfrozen = wrap_table_func("isfrozen", function(t)
    return _frozen_tables[t] == true
end)
local mkpx, mkmethodpx, mktblpx
mktblpx = function()
    local px = {}
    local mt = {}
    _setmt(px, mt)
    rawset(px, px_mark, true)
    st.pxid = st.pxid + 1
    rawset(px, "__pxid", st.pxid)
    return px, mt
end
mkmethodpx = function(mname, parent)
    local pname = st.reg[parent] or "obj"
    local ms = safestr(mname)
    local func_px = parent
    return function(first, ...)
        if first ~= func_px then
            local args = { first, ... }
            local r = mkpx(ms, false, func_px)
            local v = mkvar(r, ms, nil, ms)
            local sargs = {}
            for _, a in _ipairs(args) do
                table.insert(sargs, ser(a))
            end
            out(
                string.format(
                    "local %s = %s.%s(%s)",
                    v,
                    pname,
                    ms,
                    table.concat(sargs, ", ")
                )
            )
            return r
        end
        local args = { ... }
        local r = mkpx(ms, false, func_px)
        local v = mkvar(r, ms, nil, ms)
        local sargs = {}
        for _, a in _ipairs(args) do
            table.insert(sargs, ser(a))
        end
        out(
            string.format(
                "local %s = %s:%s(%s)",
                v,
                pname,
                ms,
                table.concat(sargs, ", ")
            )
        )
        return r
    end
end
local env_functions = {}
local function reg_c_func(f)
    if _type(f) == "function" then
        env_functions[f] = true
    end
    return f
end
local function get_children_of(parent_proxy, allow_dummy)
    local children, seen = {}, {}
    local ordered = st.propstore[parent_proxy] and st.propstore[parent_proxy].__ordered_children
    if ordered then
        for _, child in _ipairs(ordered) do
            if rawequal(st.parentmap[child], parent_proxy) and not rawget(child, "__signal")
                and not rawget(child, "__connection")
                and not (st.propstore[child] and st.propstore[child].__destroyed) then
                table.insert(children, child); seen[child] = true
            end
        end
    end
    local others = {}
    for child, parent in _pairs(st.parentmap) do
        if rawequal(parent, parent_proxy) and not seen[child]
            and not rawget(child, "__signal") and not rawget(child, "__connection")
            and not (st.propstore[child] and st.propstore[child].__destroyed) then
            table.insert(others, child)
        end
    end
    table.sort(others, function(a, b)
        return (st._parent_sequence and st._parent_sequence[a] or math.huge)
            < (st._parent_sequence and st._parent_sequence[b] or math.huge)
    end)
    for _, child in _ipairs(others) do table.insert(children, child) end
    -- no DummyChild fabrication: a parent with zero children must answer
    -- an empty list (#GetChildren() == 0). Callers that need a non-empty
    -- demo tree (game) build it explicitly in methods.GetChildren.
    return children
end
local function find_first_child_helper(parent_proxy, name, recursive)
    local pending, seen = {parent_proxy}, {}
    while #pending > 0 do
        local parent = table.remove(pending)
        if not seen[parent] then
            seen[parent] = true
            local children = get_children_of(parent)
            for _, child in _ipairs(children) do
                local props = st.propstore[child]
                if (props and props.Name or st.reg[child]) == name then return child end
            end
            if recursive then
                for i = #children, 1, -1 do table.insert(pending, children[i]) end
            end
        end
    end
    return nil
end
local function queue_task(type, dur, f, ...)
    local thread
    if _type(f) == "thread" then
        thread = f
    elseif _type(f) == "function" then
        thread = _cor.create(f)
    else
        thread = _cor.create(function() end)
    end
    local item = {
        type = type,
        fn = f,
        args = { ... },
        time = type == "delay" and (st.virtual_time + (dur or 0)) or nil,
        thread = thread,
    }
    table.insert(st.task_queue, item)
    return thread
end
local function run_task_item(item)
    if cancelled_threads[item.thread] then
        return
    end
    st.task_exec_count = (st.task_exec_count or 0) + 1
    if st.task_exec_count > 50 then
        if not st.task_limit_reported then
            st.task_limit_reported = true
            _print("TASK LIMIT REACHED: trace is incomplete")
        end
        return
    end
    local thread = item.thread
    local args = item.args
    if _type(item.fn) == "function" then
        thread = _cor.create(item.fn)
        args = item.args
    end
    if item.type == "defer" then
        out("task.defer(function()")
    elseif item.type == "delay" then
        out(
            string.format(
                "task.delay(%s, function()",
                ser(item.time - st.virtual_time)
            )
        )
    end
    st.ind = st.ind + 1
    st.in_cb = true
    local opending = st.pending_iter
    st.pending_iter = 0
    local od = st.cf_depth
    st.cf_depth = 0
    st._executing_script = true
    local res = { _cor.resume(thread, _unpack(args)) }
    st._executing_script = false
    while res[1] and (res[2] == "catlog_http" or res[2] == "catlog_checkpoint") do
        local value = nil
        if res[2] == "catlog_http" then value = perform_script_http(res[3]) else checkpoint_trace(false) end
        st._executing_script = true
        res = { _cor.resume(thread, value) }
        st._executing_script = false
    end
    st.cf_depth = od
    while st.pending_iter and st.pending_iter > 0 do
        st.ind = st.ind - 1
        out("end")
        st.pending_iter = st.pending_iter - 1
    end
    while st.cf_depth > 0 do
        st.ind = st.ind - 1
        out("end")
        st.cf_depth = st.cf_depth - 1
    end
    st.pending_iter = opending
    st.ind = st.ind - 1
    out("end)")
    st.in_cb = false
    local ok = res[1]
    if not ok then
        _print("TASK COROUTINE ERROR:", res[2])
    end
    if ok then
        if _cor.status(thread) == "suspended" then
            local yield_type = res[2]
            local yield_val = res[3]
            local wait_dur = (yield_type == "wait" and yield_val) or 0.03
            local new_item = {
                type = "delay",
                fn = thread,
                args = {},
                time = st.virtual_time + wait_dur,
                thread = thread,
            }
            table.insert(st.task_queue, new_item)
        end
    end
end
local function advance_virtual_time(step)
    local target_time = st.virtual_time + step
    while true do
        local next_item = nil
        local next_idx = nil
        for idx, item in _ipairs(st.task_queue) do
            if item.type == "delay" and item.time <= target_time then
                if not next_item or item.time < next_item.time then
                    next_item = item
                    next_idx = idx
                end
            end
        end
        local debris_time = st._debris_next and st._debris_next() or nil
        local frame_time = st._run_next and st._run_next() or nil
        local has_defer = false
        for idx, item in _ipairs(st.task_queue) do
            if item.type == "defer" then
                has_defer = true
                table.remove(st.task_queue, idx)
                run_task_item(item)
                break
            end
        end
        if has_defer then
        elseif debris_time and debris_time <= target_time and (not next_item or debris_time <= next_item.time)
            and (not frame_time or debris_time <= frame_time) then
            local due = math.max(st.virtual_time, debris_time)
            local step = due - st.virtual_time
            st.virtual_time = due
            if st._advance_physics then st._advance_physics(step) end
            if st._update_tweens then st._update_tweens(st.virtual_time) end
            st._debris_flush()
        elseif frame_time and frame_time <= target_time and (not next_item or frame_time <= next_item.time) then
            local step = frame_time - st.virtual_time
            st.virtual_time = frame_time
            if not st._run_tick(step) then
                if st._advance_physics then st._advance_physics(step) end
                if st._update_tweens then st._update_tweens(st.virtual_time) end
            end
        elseif next_item then
            table.remove(st.task_queue, next_idx)
            local step = next_item.time - st.virtual_time
            st.virtual_time = next_item.time
            if st._advance_physics then st._advance_physics(step) end
            if st._update_tweens then st._update_tweens(st.virtual_time) end
            run_task_item(next_item)
        else
            break
        end
    end
    local step = target_time - st.virtual_time
    st.virtual_time = target_time
    if st._advance_physics then st._advance_physics(step) end
    if st._update_tweens then st._update_tweens(st.virtual_time) end
    if st._debris_flush then st._debris_flush() end
end
local methods = {}

methods.GetPropertiesOfClass = function(self, className, ...)
    local cs = safestr(className)
    local list = {}
    local members = class_members[cs]
    if members then
        for name, mdata in pairs(members) do
            if mdata.Type == "Property" then
                table.insert(list, { Name = name })
            end
        end
    end
    local parent = class_superclass[cs]
    while parent and parent ~= "<<<ROOT>>>" do
        local pm = class_members[parent]
        if pm then
            for name, mdata in pairs(pm) do
                if mdata.Type == "Property" then
                    local found = false
                    for _, item in ipairs(list) do
                        if item.Name == name then
                            found = true
                            break
                        end
                    end
                    if not found then
                        table.insert(list, { Name = name })
                    end
                end
            end
        end
        parent = class_superclass[parent]
    end
    return list
end

methods.GetMethodsOfClass = function(self, className, ...)
    local cs = safestr(className)
    local list = {}
    local members = class_members[cs]
    if members then
        for name, mdata in pairs(members) do
            if mdata.Type == "Function" then
                table.insert(list, { Name = name })
            end
        end
    end
    local parent = class_superclass[cs]
    while parent and parent ~= "<<<ROOT>>>" do
        local pm = class_members[parent]
        if pm then
            for name, mdata in pairs(pm) do
                if mdata.Type == "Function" then
                    local found = false
                    for _, item in ipairs(list) do
                        if item.Name == name then
                            found = true
                            break
                        end
                    end
                    if not found then
                        table.insert(list, { Name = name })
                    end
                end
            end
        end
        parent = class_superclass[parent]
    end
    return list
end
local function resolve_buf_name(buf)
    if isproxy(buf) and st.reg[buf] then
        return st.reg[buf]
    elseif isproxy(buf) then
        return mkvar(buf, "buf")
    else
        return ser(buf)
    end
end
local function get_buf_str(buf)
    if isproxy(buf) and st.propstore[buf] and st.propstore[buf]._bufstr then
        local props = st.propstore[buf]
        if props._bufnative then return _native_buffer.tostring(props._bufnative) end
        return props._bufstr
    elseif _type(buf) == "string" then
        return buf
    end
    return ""
end
methods.Base64Encode = function(self, buf)
    local pn = st.reg[self] or "EncodingService"
    local r = mkpx("base64Encoded", false)
    local v = mkvar(r, "base64Encoded")
    local buf_name = resolve_buf_name(buf)
    out(string.format("local %s = %s:Base64Encode(%s)", v, pn, buf_name))
    st.propstore[r] = st.propstore[r] or {}
    local src = get_buf_str(buf)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local result = {}
    for i = 1, #src, 3 do
        local b1, b2, b3 = src:byte(i), src:byte(i+1) or 0, src:byte(i+2) or 0
        local n = b1 * 65536 + b2 * 256 + b3
        table.insert(result, b64chars:sub(math.floor(n/262144)%64+1, math.floor(n/262144)%64+1))
        table.insert(result, b64chars:sub(math.floor(n/4096)%64+1, math.floor(n/4096)%64+1))
        table.insert(result, b64chars:sub(math.floor(n/64)%64+1, math.floor(n/64)%64+1))
        table.insert(result, b64chars:sub(n%64+1, n%64+1))
    end
    local rem = #src % 3
    if rem == 1 then result[#result] = "="; result[#result-1] = "="
    elseif rem == 2 then result[#result] = "=" end
    st.propstore[r]._bufstr = table.concat(result)
    return r
end
methods.Base64Decode = function(self, buf)
    local pn = st.reg[self] or "EncodingService"
    local r = mkpx("base64Decoded", false)
    local v = mkvar(r, "base64Decoded")
    local buf_name = resolve_buf_name(buf)
    out(string.format("local %s = %s:Base64Decode(%s)", v, pn, buf_name))
    st.propstore[r] = st.propstore[r] or {}
    local encoded = get_buf_str(buf)
    local b64chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local lookup = {}
    for i = 1, #b64chars do lookup[b64chars:sub(i,i)] = i-1 end
    local result = {}
    if #encoded % 4 ~= 0 or encoded:find("[^A-Za-z0-9+/=]") then
        _err("invalid base64", 2)
    end
    local pad = encoded:match("(=+)$") or ""
    if #pad > 2 or encoded:sub(1, #encoded - #pad):find("=", 1, true) then
        _err("invalid base64 padding", 2)
    end
    if #pad > 0 then
        local final = lookup[encoded:sub(#encoded - #pad, #encoded - #pad)]
        if not final or (#pad == 2 and final % 16 ~= 0) or (#pad == 1 and final % 4 ~= 0) then
            _err("invalid base64 padding bits", 2)
        end
    end
    for i = 1, #encoded, 4 do
        local c1 = lookup[encoded:sub(i,i)] or 0
        local c2 = lookup[encoded:sub(i+1,i+1)] or 0
        local c3 = lookup[encoded:sub(i+2,i+2)] or 0
        local c4 = lookup[encoded:sub(i+3,i+3)] or 0
        local n = c1*262144 + c2*4096 + c3*64 + c4
        table.insert(result, string.char(math.floor(n/65536)%256))
        if encoded:sub(i+2,i+2) ~= "=" then
            table.insert(result, string.char(math.floor(n/256)%256))
        end
        if encoded:sub(i+3,i+3) ~= "=" then
            table.insert(result, string.char(n%256))
        end
    end
    st.propstore[r]._bufstr = table.concat(result)
    return r
end
-- Delegate actual zstd frames to Lune when available. Older Lune builds
-- lack zstd and report an error rather than returning uncompressed bytes.
local function require_zstd(algo)
    if typeof(algo) ~= "EnumItem" or algo.EnumType ~= Enum.CompressionAlgorithm or algo.Name ~= "Zstd" then
        _err("unsupported compression algorithm", 2)
    end
end
methods.CompressBuffer = function(self, buf, algo, lvl)
    require_zstd(algo)
    if typeof(buf) ~= "buffer" then _err("buffer expected", 2) end
    local ok, result = _pcall(serde.compress, "zstd", get_buf_str(buf))
    if not ok then _err("zstd compression unavailable: " .. _tostring(result), 2) end
    local r = mkpx("CompressedBuffer", false)
    st.propstore[r] = { _bufstr = result }
    local v = mkvar(r, "cbuf")
    out(string.format("local %s = %s:CompressBuffer(%s, %s)", v, st.reg[self] or "EncodingService", resolve_buf_name(buf), ser(algo)))
    return r
end
methods.DecompressBuffer = function(self, buf, algo)
    require_zstd(algo)
    if typeof(buf) ~= "buffer" then _err("buffer expected", 2) end
    local ok, result = _pcall(serde.decompress, "zstd", get_buf_str(buf))
    if not ok then _err("invalid zstd data or zstd unavailable", 2) end
    local r = mkpx("DecompressedBuffer", false)
    st.propstore[r] = { _bufstr = result }
    local v = mkvar(r, "dbuf")
    out(string.format("local %s = %s:DecompressBuffer(%s, %s)", v, st.reg[self] or "EncodingService", resolve_buf_name(buf), ser(algo)))
    return r
end
methods.GetDecompressedBufferSize = function(self, buf, algo)
    require_zstd(algo)
    if typeof(buf) ~= "buffer" then _err("buffer expected", 2) end
    local ok, result = _pcall(serde.decompress, "zstd", get_buf_str(buf))
    if not ok then return nil end
    return #result
end
methods.ComputeStringHash = function(self, input, algorithm)
    local pn = st.reg[self] or "EncodingService"
    local algo_name = ""
    if isproxy(algorithm) and st.propstore[algorithm] then
        algo_name = st.propstore[algorithm].Name or ""
    elseif _type(algorithm) == "string" then
        algo_name = algorithm
    end
    out(string.format("local stringHash = %s:ComputeStringHash(%s, Enum.HashAlgorithm.%s)", pn, q(safestr(input)), safestr(algo_name)))
    local data = _type(input) == "string" and input or safestr(input)
    if algo_name == "Md5" or algo_name == "MD5" then
        return hash_mod.md5(data)
    elseif algo_name == "Sha1" or algo_name == "SHA1" then
        return hash_mod.sha1(data)
    elseif algo_name == "Sha256" or algo_name == "SHA256" then
        return hash_mod.sha256(data)
    elseif algo_name == "Blake2b" then
        return hash_mod.blake2b(data, 32)
    elseif algo_name == "Blake3" then
        return hash_mod.blake3(data, 32)
    end
    _err("unsupported hash algorithm", 2)
end
methods.ComputeBufferHash = function(self, buf, algo)
    local pn = st.reg[self] or "EncodingService"
    local algo_name = ""
    if isproxy(algo) and st.propstore[algo] then
        algo_name = st.propstore[algo].Name or ""
    elseif _type(algo) == "string" then
        algo_name = algo
    end
    local buf_name = resolve_buf_name(buf)
    out(string.format("local %s = %s:ComputeBufferHash(%s, Enum.HashAlgorithm.%s)", "bufferHash", pn, buf_name, safestr(algo_name)))
    local data = get_buf_str(buf)
    local digest
    if algo_name == "Md5" or algo_name == "MD5" then
        digest = hash_mod.md5(data)
    elseif algo_name == "Sha1" or algo_name == "SHA1" then
        digest = hash_mod.sha1(data)
    elseif algo_name == "Sha256" or algo_name == "SHA256" then
        digest = hash_mod.sha256(data)
    elseif algo_name == "Blake2b" then
        digest = hash_mod.blake2b(data, 32)
    elseif algo_name == "Blake3" then
        digest = hash_mod.blake3(data, 32)
    else
        _err("unsupported hash algorithm", 2)
    end
    local r = mkpx("bufferHash", false)
    st.propstore[r] = st.propstore[r] or {}
    st.propstore[r]._bufstr = digest
    return r

end
methods.DefineFastFlag = function(self, name, default)
    local pn = st.reg[self] or "Instance"
    out(
        string.format(
            "%s:DefineFastFlag(%s, %s)",
            pn,
            q(safestr(name)),
            ser(default)
        )
    )
    return default
end
methods.GetFFlag = function(self, name)
    _err("Unknown FFlag " .. safestr(name), 2)
end
methods.GetFVariable = function(self, name)
    _err("Unknown FVariable " .. safestr(name), 2)
end
methods.GetFastFlag = function(self, name)
    local pn = st.reg[self] or "Instance"
    out(string.format("%s:GetFastFlag(%s)", pn, q(safestr(name))))
    return false
end
methods.IsAvailable = function(self)
    local pn = st.reg[self] or "Instance"
    out(string.format("%s:IsAvailable()", pn))
    return true
end
methods.Button1Down = function(self, pos, modKeys)
    local pn = st.reg[self] or "VirtualUser"
    out(string.format("%s:Button1Down(%s)", pn, ser(pos)))
    return nil
end
methods.Button1Up = function(self, pos, modKeys)
    local pn = st.reg[self] or "VirtualUser"
    out(string.format("%s:Button1Up(%s)", pn, ser(pos)))
    return nil
end
methods.TypeText = function(self, text)
    local pn = st.reg[self] or "VirtualUser"
    out(string.format("%s:TypeText(%s)", pn, ser(text)))
    return nil
end
methods.GetDeviceCameraCFrameForSelfView = function(self)
    local pn = st.reg[self] or "UserInputService"
    out(
        string.format(
            "local selfViewCFrame = %s:GetDeviceCameraCFrameForSelfView()",
            pn
        )
    )
    return CFrame.new()
end
methods.GetCorescriptLocalizations = function(self)
    local pn = st.reg[self] or "LocalizationService"
    local r = mkpx("localizations", false)
    local v = mkvar(r, "localizations")
    out(string.format("local %s = %s:GetCorescriptLocalizations()", v, pn))
    local loc = mkpx("LocalizationTable", false)
    st.propstore[loc] = { ClassName = "LocalizationTable", Name = "CoreTable" }
    return { loc }
end
methods.GetNetworkPing = function(self)
    local pn = st.reg[self] or "Players"
    out(string.format("local ping = %s:GetNetworkPing()", pn))
    return -1
end
methods.IsVibrationSupported = function(self, gamepad)
    local pn = st.reg[self] or "HapticService"
    out(
        string.format(
            "local vibSupported = %s:IsVibrationSupported(%s)",
            pn,
            ser(gamepad)
        )
    )
    return false
end
methods.GetRealPhysicsFPS = function(self)
    local pn = st.reg[self] or "workspace"
    out(string.format("local physicsFPS = %s:GetRealPhysicsFPS()", pn))
    return 60
end
methods.GetMemStats = function(self)
    local pn = st.reg[self] or "Stats"
    local r = mkpx("memStats", false)
    local v = mkvar(r, "memStats")
    out(string.format("local %s = %s:GetMemStats()", v, pn))
    return {
        AllocatedPages = 10,
        FreePages = 2,
    }
end
methods.GetCharacterAppearanceInfoAsync = function(self, userId)
    local pn = st.reg[self] or "Players"
    local r = mkpx("appearanceInfo", false)
    local v = mkvar(r, "appearanceInfo")
    out(
        string.format(
            "local %s = %s:GetCharacterAppearanceInfoAsync(%s)",
            v,
            pn,
            ser(userId)
        )
    )
    return {
        assets = {
            {
                id = 123456,
                name = "Asset1",
                assetType = {
                    name = "Hat",
                },
            },
        },
        bodyColors = {
            leftArmColorId = 1,
            torsoColorId = 1,
            rightArmColorId = 1,
            headColorId = 1,
            leftLegColorId = 1,
            rightLegColorId = 1,
        },
        scales = {
            bodyType = 1,
            head = 1,
            height = 1,
            proportion = 1,
            depth = 1,
            width = 1,
        },
    }
end
methods.GetHumanoidDescriptionFromUserId = function(self, userId)
    local pn = st.reg[self] or "Players"
    local hd = mkpx("HumanoidDescription", false)
    st.propstore[hd] =
        { ClassName = "HumanoidDescription", Name = "HumanoidDescription" }
    local v = mkvar(hd, "humanoidDesc")
    out(
        string.format(
            "local %s = %s:GetHumanoidDescriptionFromUserId(%s)",
            v,
            pn,
            ser(userId)
        )
    )
    return hd
end
methods.AddEmote = function(self, name, id)
    if _type(name) ~= "string" or _type(id) ~= "number" then _err("invalid emote", 2) end
    local props = st.propstore[self]
    props._emotes = props._emotes or {}
    props._emotes[name] = props._emotes[name] or {}
    table.insert(props._emotes[name], id)
end
methods.RemoveEmote = function(self, name)
    local props = st.propstore[self]
    if props._emotes then props._emotes[name] = nil end
end
methods.GetEmotes = function(self)
    local result = {}
    for name, ids in _pairs(st.propstore[self]._emotes or {}) do result[name] = table.clone(ids) end
    return result
end
methods.SetItem = function(self, key, value)
    local pn = st.reg[self] or "obj"
    local k = safestr(key)
    local v = safestr(value)
    out(string.format("%s:SetItem(%s, %s)", pn, q(k), q(v)))
    st.propstore[self] = st.propstore[self] or {}
    st.propstore[self]._store = st.propstore[self]._store or {}
    st.propstore[self]._store[k] = v
end
methods.GetItem = function(self, key)
    local pn = st.reg[self] or "obj"
    local k = safestr(key)
    local r = mkpx("item", false)
    local v = mkvar(r, "item")
    out(string.format("local %s = %s:GetItem(%s)", v, pn, q(k)))
    st.propstore[self] = st.propstore[self] or {}
    st.propstore[self]._store = st.propstore[self]._store or {}
    return st.propstore[self]._store[k] or ""
end
methods.ReadVoxels = function(self, region, resolution)
    local pn = st.reg[self] or "Terrain"
    out(
        string.format(
            "local %s = %s:ReadVoxels(%s, %s)",
            pn,
            pn,
            ser(region),
            ser(resolution)
        )
    )
    return { { { Enum.Material.Air } } }
end
methods.UrlEncode = function(self, value)
    if _type(value) ~= "string" then _err("UrlEncode expects a string", 2) end
    local escaped = value:gsub("([^%w%-%._~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    return escaped
end
methods.GetService = function(self, sname)
    if not methods.IsA(self, "ServiceProvider") then _err("expected a ServiceProvider", 2) end
    if _type(sname) ~= "string" then _err("service name must be a string", 2) end
    local ss = sname
    if ss == "DebuggerManager" then
        error("DebuggerManager cannot be retrieved using GetService")
    end
    if not service_catalog[ss] then error(ss .. " is not a valid Service name") end
    st.services = st.services or {}
    -- Workspace is the existing DataModel child, not a new service proxy.
    if self == game and ss == "Workspace" then st.services[ss] = workspace end
    if st.services[ss] then
        local obj = st.services[ss]
        local v = mkvar(obj, ss)
        local pn = st.reg[self] or "game"
        out(string.format("local %s = game:GetService(%s)", v, q(ss)))
        return obj
    end
    local obj = mkpx(ss, false, self)
    st.propstore[obj] = { ClassName = ss, Name = ss }
    st.services[ss] = obj
    st.parentmap[obj] = self
    local v = mkvar(obj, ss)
    local pn = st.reg[self] or "game"
    out(string.format("local %s = game:GetService(%s)", v, q(ss)))
    if ss == "CoreGui" then
        -- Representative client UI shells, informed by Studio CoreScripts;
        -- no widgets, rendering, or claims about a live player's CoreGui.
        local screens = {
            { name = "RobloxGui", order = 0, inset = false, reset = true },
            { name = "PlayerList", order = 1, inset = true, reset = true },
            { name = "ExperienceChat", order = -1, inset = false, reset = false },
            { name = "RobloxPromptGui", order = 9, inset = false, reset = true },
        }
        for _, spec in _ipairs(screens) do
            local screen = mkpx(spec.name, false, obj)
            st.propstore[screen] = { ClassName = "ScreenGui", Name = spec.name,
                Enabled = true, ResetOnSpawn = spec.reset, IgnoreGuiInset = spec.inset,
                DisplayOrder = spec.order, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }
            st.parentmap[screen] = obj
        end
    end
    if ss == "Players" then
        local lp = mkpx("LocalPlayer", false, obj)
        st.propstore[lp] = {
            ClassName = "Player",
            Name = "vole7vin",
            UserId = 123456789,
            CharacterAppearanceId = 123456789,
            MembershipType = Enum.MembershipType.None,
            DisplayName = "vole7vin",
        }
        st.parentmap[lp] = obj
        st.propstore[obj].LocalPlayer = lp
        st.propstore[obj].MaxPlayers = 16
        local playergui = mkpx("PlayerGui", false, lp)
        st.propstore[playergui] =
            { ClassName = "PlayerGui", Name = "PlayerGui" }
        st.parentmap[playergui] = lp
        local backpack = mkpx("Backpack", false, lp)
        st.propstore[backpack] = { ClassName = "Backpack", Name = "Backpack" }
        st.parentmap[backpack] = lp
        local playerscripts = mkpx("PlayerScripts", false, lp)
        st.propstore[playerscripts] =
            { ClassName = "PlayerScripts", Name = "PlayerScripts" }
        st.parentmap[playerscripts] = lp
        local pm = mkpx("PlayerModule", false, playerscripts)
        st.propstore[pm] = { ClassName = "ModuleScript", Name = "PlayerModule" }
        st.parentmap[pm] = playerscripts
        local rcs = mkpx("RbxCharacterSounds", false, playerscripts)
        st.propstore[rcs] =
            { ClassName = "ModuleScript", Name = "RbxCharacterSounds" }
        st.parentmap[rcs] = playerscripts
        local char = mkpx("Character", false, lp)
        st.propstore[char] = { ClassName = "Model", Name = "Character" }
        st.parentmap[char] = lp
        st.propstore[lp].Character = char
        local head = mkpx("Head", false, char)
        st.propstore[head] = { ClassName = "Part", Name = "Head" }
        st.parentmap[head] = char
        local hrp2 = mkpx("HumanoidRootPart", false, char)
        st.propstore[hrp2] = {
            ClassName = "Part",
            Name = "HumanoidRootPart",
            Position = Vector3.new(0, 5, 0),
        }
        st.parentmap[hrp2] = char
        local hum2 = mkpx("Humanoid", false, char)
        st.propstore[hum2] = {
            ClassName = "Humanoid",
            Name = "Humanoid",
            Health = 100,
            MaxHealth = 100,
        }
        st.parentmap[hum2] = char
    end
    if ss == "Lighting" then
        st.propstore[obj].ClockTime = 12
        st.propstore[obj].TimeOfDay = "12:00:00"
        st.propstore[obj].GeographicLatitude = 41.7
        st.propstore[obj].FogEnd = 100000
        st.propstore[obj].Ambient = Color3.new(0.78, 0.78, 0.78)
        st.propstore[obj].OutdoorAmbient = Color3.new(0.78, 0.78, 0.78)
        st.propstore[obj].Brightness = 2
        st.propstore[obj].ColorShift_Top = Color3.new(0, 0, 0)
        st.propstore[obj].ColorShift_Bottom = Color3.new(0, 0, 0)
        st.propstore[obj].ShadowMap = true
        st.propstore[obj].EnvironmentDiffuseScale = 1
        st.propstore[obj].EnvironmentSpecularScale = 1
        st.propstore[obj].ExposureCompensation = 0
        local blur = mkpx("Blur", false, obj)
        st.propstore[blur] = {
            ClassName = "BlurEffect",
            Name = "Blur",
            Enabled = true,
            Size = 10,
        }
        st.parentmap[blur] = obj
        local cc = mkpx("ColorCorrection", false, obj)
        st.propstore[cc] = {
            ClassName = "ColorCorrectionEffect",
            Name = "ColorCorrection",
            Enabled = true,
            Brightness = 0,
            Contrast = 0,
            Saturation = 0,
            Tiny = 0,
        }
        st.parentmap[cc] = obj
    end
    if ss == "HttpService" then
        st.propstore[obj].HttpEnabled = true
    end
    if ss == "Stats" then
        local sc = {
            { "NetworkStats", "StatsItem" },
            { "PhysicsStats", "StatsItem" },
            { "RenderStats", "StatsItem" },
            { "MemoryStats", "StatsItem" },
            { "SoundStats", "StatsItem" },
        }
        local oc = {}
        for _, v in _ipairs(sc) do
            local c = mkpx(v[1], false, obj)
            st.propstore[c] = { ClassName = v[2], Name = v[1] }
            st.parentmap[c] = obj
            local go = {}
            for j = 1, 3 do
                local gk = mkpx(v[1] .. "_" .. j, false, c)
                st.propstore[gk] = { ClassName = v[2], Name = v[1] .. "_" .. j }
                st.parentmap[gk] = c
                table.insert(go, gk)
            end
            st.propstore[c].__ordered_children = go
            table.insert(oc, c)
        end
        st.propstore[obj].__ordered_children = oc
    end
    if ss == "SoundService" then
        st.propstore[obj].RespectFilteringEnabled = true
        st.propstore[obj].RolloffScale = 1
        st.propstore[obj].AmbientReverb = Enum.ReverbType.NoReverb
        st.propstore[obj].DistanceFactor = 3.33
    end
    if ss == "TextService" then
        st.propstore[obj].TextFilteringEnabled = true
    end
    if ss == "GuiService" then
        st.propstore[obj].IsTenFootInterface = false
        st.propstore[obj].IsTouchControlsAvailable = true
    end
    if ss == "ContentProvider" then
        st.propstore[obj].BaseUrl = "https://www.roblox.com/"
    end
    if ss == "TweenService" then
        st.propstore[obj].TweenInfoNumber = 0
    end
    if ss == "MarketplaceService" then
        st.propstore[obj].DevProductPurchase = mkpx("DevProductPurchase", false)
        st.propstore[obj].ProductPurchase = mkpx("ProductPurchase", false)
    end
    if ss == "StarterPlayer" then
        st.propstore[obj].CharacterMaxSlopeAngle = 89
        st.propstore[obj].CharacterWalkSpeed = 16
        st.propstore[obj].CharacterJumpPower = 50
        st.propstore[obj].CharacterHipHeight = 2
        local sps = mkpx("StarterPlayerScripts", false, obj)
        st.propstore[sps] =
            { ClassName = "PlayerScripts", Name = "StarterPlayerScripts" }
        st.parentmap[sps] = obj
        local scs = mkpx("StarterCharacterScripts", false, obj)
        st.propstore[scs] = {
            ClassName = "StarterCharacterScripts",
            Name = "StarterCharacterScripts",
        }
        st.parentmap[scs] = obj
        local default1 = mkpx("PlayerModule", false, sps)
        st.propstore[default1] =
            { ClassName = "ModuleScript", Name = "PlayerModule" }
        st.parentmap[default1] = sps
        local default2 = mkpx("ChatScript", false, sps)
        st.propstore[default2] =
            { ClassName = "LocalScript", Name = "ChatScript" }
        st.parentmap[default2] = sps
        st.propstore[sps].__ordered_children = { default1, default2 }
        st.propstore[obj].__ordered_children = { sps, scs }
    end
    if ss == "LocalizationService" then
        st.propstore[obj].RobloxLocaleId = "en-us"
        st.propstore[obj].SystemLocaleId = "en-us"
    end
    return obj
end
methods.FindService = function(self, name)
    if not methods.IsA(self, "ServiceProvider") then _err("expected a ServiceProvider", 2) end
    if _type(name) ~= "string" then _err("service name must be a string", 2) end
    if not service_catalog[name] then _err("invalid Service name", 2) end
    if name == "Workspace" then return workspace end
    return st.services and st.services[name] or nil
end
methods.WaitForChild = function(self, cname, timeout)
    local cs = safestr(cname)
    if timeout ~= nil then
        local child = find_first_child_helper(self, cs, false)
        if not child then
            local pn = st.reg[self] or "obj"
            if pn == "LocalPlayer" then
                pn = "game.Players.LocalPlayer"
            end
            out(
                string.format(
                    "local wfc_nil = %s:WaitForChild(%s, %s)",
                    pn,
                    q(cs),
                    ser(timeout)
                )
            )
            return nil
        end
    end
    local child = find_first_child_helper(self, cs, false)
    if child then
        if is_spied(child) and not st.reg[child] then
            local v = mkvar(child, cs)
            local pn = st.reg[self] or "obj"
            if pn == "LocalPlayer" then
                pn = "game.Players.LocalPlayer"
            end
            if timeout then
                out(
                    string.format(
                        "local %s = %s:WaitForChild(%s, %s)",
                        v,
                        pn,
                        q(cs),
                        ser(timeout)
                    )
                )
            else
                out(
                    string.format(
                        "local %s = %s:WaitForChild(%s)",
                        v,
                        pn,
                        q(cs)
                    )
                )
            end
        end
        return child
    end
    local obj = mkpx(cs, false, self)
    st.propstore[obj] = { Name = cs }
    local v = mkvar(obj, cs)
    local pn = st.reg[self] or "obj"
    if pn == "LocalPlayer" then
        pn = "game.Players.LocalPlayer"
    end
    if timeout then
        out(
            string.format(
                "local %s = %s:WaitForChild(%s, %s)",
                v,
                pn,
                q(cs),
                ser(timeout)
            )
        )
    else
        out(string.format("local %s = %s:WaitForChild(%s)", v, pn, q(cs)))
    end
    return obj
end
methods.FindFirstChild = function(self, cname, rec)
    local cs = safestr(cname)
    if
        st.reg[self] == "game"
        or (st.propstore[self] and st.propstore[self].ClassName == "DataModel")
    then
        if cs == "Workspace" then
            return workspace
        end
        if st.services and st.services[cs] then
            return st.services[cs]
        end
    end
    local child = find_first_child_helper(self, cs, rec == true)
    if child and is_spied(child) then
        if not st.reg[child] then
            local v = mkvar(child, cs)
            local pn = st.reg[self] or "obj"
            out(string.format("local %s = %s:FindFirstChild(%s)", v, pn, q(cs)))
        end
    end
    return child
end
methods.FindFirstChildOfClass = function(self, cls)
    local cs = safestr(cls)
    if cs == "Workspace" and (st.reg[self] == "game") then
        return workspace
    end
    if cs == "Camera" and st.reg[self] == "workspace" then
        return st.propstore[workspace] and st.propstore[workspace].CurrentCamera
    end
    if st.reg[self] == "game" and st.services then
        for _, svc in _pairs(st.services) do
            if st.propstore[svc] and st.propstore[svc].ClassName == cs then
                return svc
            end
        end
    end
    local children = get_children_of(self)
    for _, child in _ipairs(children) do
        local cn = st.propstore[child] and st.propstore[child].ClassName
        if cn == cs then
            return child
        end
    end
    return nil
end
methods.FindFirstChildWhichIsA = function(self, cls, recursive)
    if _type(cls) ~= "string" then _err("class name must be a string", 2) end
    local pending, seen = {self}, {}
    while #pending > 0 do
        local parent = table.remove(pending)
        if not seen[parent] then
            seen[parent] = true
            local children = get_children_of(parent)
            for _, child in _ipairs(children) do
                if methods.IsA(child, cls) then return child end
            end
            if recursive then
                for i = #children, 1, -1 do table.insert(pending, children[i]) end
            end
        end
    end
    return nil
end
methods.FindFirstAncestorOfClass = function(self, cls)
    local cs = safestr(cls)
    if
        cs == "DataModel"
        and (
            st.reg[self] == "workspace"
            or (
                st.propstore[self]
                and st.propstore[self].ClassName == "Workspace"
            )
        )
    then
        return game
    end
    local cur = st.parentmap[self]
    while cur do
        local cn = st.propstore[cur] and st.propstore[cur].ClassName
        if cn == cs then
            return cur
        end
        cur = st.parentmap[cur]
    end
    return nil
end
methods.FindFirstAncestor = function(self, name)
    if _type(name) ~= "string" then _err("ancestor name must be a string", 2) end
    local current = st.parentmap[self]
    while current do
        if st.propstore[current] and st.propstore[current].Name == name then return current end
        current = st.parentmap[current]
    end
    return nil
end
methods.FindFirstAncestorWhichIsA = function(self, cls)
    if _type(cls) ~= "string" then _err("class name must be a string", 2) end
    local current = st.parentmap[self]
    while current do
        if methods.IsA(current, cls) then return current end
        current = st.parentmap[current]
    end
    return nil
end
methods.FindFirstDescendant = function(self, name)
    if _type(name) ~= "string" then _err("descendant name must be a string", 2) end
    return find_first_child_helper(self, name, true)
end
methods.GetActor = function(self)
    local current = self
    while current do
        if st.propstore[current] and st.propstore[current].ClassName == "Actor" then return current end
        current = st.parentmap[current]
    end
    return nil
end

-- Path2D geometry helpers: control points live in
-- st.propstore[path].__path2d_points as UDim2 proxy instances.
local function p2d_points(self)
    local ps = st.propstore[self]
    return ps and ps.__path2d_points
end
local function p2d_ensure(self)
    st.propstore[self] = st.propstore[self] or {}
    st.propstore[self].__path2d_points =
        st.propstore[self].__path2d_points or {}
    return st.propstore[self].__path2d_points
end
local function udim2_offset(v)
    local s = _type(v) == "table" and rawget(v, "__stored") or v
    if _type(s) ~= "table" then
        return 0, 0
    end
    local x = rawget(s, "X") or s.X
    local y = rawget(s, "Y") or s.Y
    local xo, yo = 0, 0
    if _type(x) == "table" then
        local xs = rawget(x, "__stored") or x
        xo = (xs and xs.Offset) or 0
    end
    if _type(y) == "table" then
        local ys = rawget(y, "__stored") or y
        yo = (ys and ys.Offset) or 0
    end
    return xo, yo
end
local function p2d_position_of(point)
    if _type(point) == "table" then
        local p = rawget(point, "__pcp")
        if p then
            return p.Position
        end
        local s = rawget(point, "__stored")
        if s and s.Position then
            return s.Position
        end
    end
    return point
end
local function p2d_require_gui_parent(self)
    local p = st.parentmap[self]
    local cn = p and st.propstore[p] and st.propstore[p].ClassName
    local gui = {
        Frame = true, ScreenGui = true, GuiObject = true,
        TextLabel = true, TextButton = true, ImageButton = true,
        ImageLabel = true, TextBox = true, ScrollingFrame = true,
        CanvasGroup = true, ScrollFrame = true, BillBoardGui = true,
        SurfaceGui = true, BillboardGui = true, Folder = false,
    }
    if not cn or not gui[cn] then
        error("Path2D curve queries require a GUI parent", 2)
    end
end
local function p2d_curve_state(self)
    p2d_require_gui_parent(self)
    local pts = p2d_points(self)
    if not pts or #pts < 1 then
        error("Path2D has no control points", 2)
    end
    return pts
end

methods.GetChildren = function(self)
    local pn = st.reg[self] or (st.propstore[self] and st.propstore[self].Name) or (st.propstore[self] and st.propstore[self].ClassName) or "obj"
    st.propstore[self] = st.propstore[self] or {}
    local ch = get_children_of(self, false)
    if #ch == 0 and not (st.reg[self] == "game" or pn == "game") then
        -- a plain Instance with no children reports zero children;
        -- DummyChild placeholders would break #GetChildren() == 0
        st.propstore[self].__cc = ch
        st.getchldrn_pending =
            { parent = pn, call = pn .. ":GetChildren()", objects = ch }
        return ch
    end
    st.propstore[self].__cc = ch
    st.getchldrn_pending =
        { parent = pn, call = pn .. ":GetChildren()", objects = ch }
    return ch
end


-- ================= Path2D (real spline-over-polyline semantics) ======



-- ================= real model/physics methods =========================
-- Critically damped spring, for scalar and vector inputs. CFrame and other
-- types are not supported by this approximation and fail explicitly.
methods.SmoothDamp = function(self, current, target, velocity, smoothTime, maxSpeed, dt)
    local kind = typeof(current)
    if kind ~= typeof(target) or kind ~= typeof(velocity) or
        (kind ~= "number" and kind ~= "Vector2" and kind ~= "Vector3") then
        _err("SmoothDamp expects matching number, Vector2 or Vector3 values", 2)
    end
    if _type(smoothTime) ~= "number" or smoothTime <= 0 then _err("smoothTime must be positive", 2) end
    maxSpeed = maxSpeed or math.huge
    dt = dt or 1/60
    if _type(maxSpeed) ~= "number" or maxSpeed < 0 or _type(dt) ~= "number" or dt < 0 then
        _err("invalid maxSpeed or dt", 2)
    end
    local omega = 2/smoothTime
    local x = omega*dt
    local decay = 1/(1+x+0.48*x*x+0.235*x*x*x)
    local change = current-target
    local cap = maxSpeed*smoothTime
    if kind == "number" then change = math.clamp(change, -cap, cap)
    elseif change.Magnitude > cap then change = change.Unit*cap end
    local adjusted = current-change
    local temp = (velocity + change*omega)*dt
    local nextVelocity = (velocity-temp*omega)*decay
    local value = adjusted + (change+temp)*decay
    local overshoot
    if kind == "number" then overshoot = (target-current)*(value-target) > 0
    else overshoot = (target-current):Dot(value-target) > 0 end
    if overshoot then value = target; nextVelocity = velocity*0 end
    return value, nextVelocity
end
methods.GetScale = function(self)
    local pn = st.reg[self] or "Model"
    out(string.format("local scale = %s:GetScale()", pn))
    return st.propstore[self] and st.propstore[self].Scale or 1
end
methods.GetPivot = function(self)
    local pn = st.reg[self] or "Model"
    out(string.format("local pivot = %s:GetPivot()", pn))
    local props = st.propstore[self]
    if methods.IsA(self, "BasePart") then return self.CFrame end
    if props.PrimaryPart then return props.PrimaryPart.CFrame end
    return props.__model_pivot or CFrame.new()
end
-- Rigid model translation/rotation for BasePart descendants. Does not model
-- joints, attachments or Model.WorldPivot initialization in every edge case.
methods.PivotTo = function(self, target)
    if typeof(target) ~= "CFrame" then _err("PivotTo expects a CFrame", 2) end
    local old = methods.GetPivot(self)
    local delta = target * old:Inverse()
    local queue = get_children_of(self, false)
    local i = 1
    while i <= #queue do
        local child = queue[i]; i += 1
        for _, sub in _ipairs(get_children_of(child, false)) do table.insert(queue, sub) end
        if methods.IsA(child, "BasePart") then child.CFrame = delta * child.CFrame end
    end
    if methods.IsA(self, "BasePart") then self.CFrame = target
    else st.propstore[self].__model_pivot = target end
    out(string.format("%s:PivotTo(%s)", st.reg[self] or "Model", ser(target)))
end
methods.ScaleTo = function(self, factor)
    if _type(factor) ~= "number" or factor <= 0 then _err("scale must be positive", 2) end
    local old = st.propstore[self].Scale or 1
    local ratio = factor / old
    local pivot = methods.GetPivot(self).Position
    local queue = get_children_of(self, false)
    local i = 1
    while i <= #queue do
        local child = queue[i]; i += 1
        for _, sub in _ipairs(get_children_of(child, false)) do table.insert(queue, sub) end
        if methods.IsA(child, "BasePart") then
            child.Size = child.Size * ratio
            child.Position = pivot + (child.Position - pivot) * ratio
        end
    end
    st.propstore[self].Scale = factor
    out(string.format("%s:ScaleTo(%s)", st.reg[self] or "Model", ser(factor)))
end
-- Axis-aligned approximation in world space over nested BaseParts. Roblox
-- can orient a model box around its pivot; that case is not simulated here.
local function model_bounds(self)
    local queue, i = get_children_of(self, false), 1
    local minx, miny, minz, maxx, maxy, maxz
    while i <= #queue do
        local child = queue[i]; i = i + 1
        for _, sub in _ipairs(get_children_of(child, false)) do table.insert(queue, sub) end
        if methods.IsA(child, "BasePart") then
            local size = child.Size
            local cf = child.CFrame
            local pos = child.Position
            if st.propstore[child].CFrame and typeof(cf) == "CFrame" then pos = cf.Position end
            if typeof(size) == "Vector3" and typeof(pos) == "Vector3" then
                local rot = typeof(cf) == "CFrame" and (rawget(cf, "__stored") or {}).Rot or nil
                rot = rot or {1,0,0,0,1,0,0,0,1}
                local ex = (math.abs(rot[1])*size.X + math.abs(rot[2])*size.Y + math.abs(rot[3])*size.Z)/2
                local ey = (math.abs(rot[4])*size.X + math.abs(rot[5])*size.Y + math.abs(rot[6])*size.Z)/2
                local ez = (math.abs(rot[7])*size.X + math.abs(rot[8])*size.Y + math.abs(rot[9])*size.Z)/2
                minx = math.min(minx or math.huge, pos.X-ex); maxx = math.max(maxx or -math.huge, pos.X+ex)
                miny = math.min(miny or math.huge, pos.Y-ey); maxy = math.max(maxy or -math.huge, pos.Y+ey)
                minz = math.min(minz or math.huge, pos.Z-ez); maxz = math.max(maxz or -math.huge, pos.Z+ez)
            end
        end
    end
    if not minx then return CFrame.new(), Vector3.new() end
    return CFrame.new((minx+maxx)/2, (miny+maxy)/2, (minz+maxz)/2), Vector3.new(maxx-minx, maxy-miny, maxz-minz)
end
methods.GetBoundingBox = function(self)
    local pn = st.reg[self] or "Model"
    out(string.format("local cf, size = %s:GetBoundingBox()", pn))
    return model_bounds(self)
end
methods.GetExtentsSize = function(self)
    local pn = st.reg[self] or "Model"
    out(string.format("local ext = %s:GetExtentsSize()", pn))
    local _, size = model_bounds(self)
    return size
end
methods.GetStateEnabled = function(self, state)
    if typeof(state) ~= "EnumItem" or state.EnumType ~= Enum.HumanoidStateType then
        _err("expected HumanoidStateType", 2)
    end
    local stateMap = st.propstore[self]._state_enabled or {}
    return stateMap[state.Name] ~= false
end
methods.SetStateEnabled = function(self, state, enabled)
    if typeof(state) ~= "EnumItem" or state.EnumType ~= Enum.HumanoidStateType or _type(enabled) ~= "boolean" then
        _err("expected HumanoidStateType and boolean", 2)
    end
    st.propstore[self]._state_enabled = st.propstore[self]._state_enabled or {}
    st.propstore[self]._state_enabled[state.Name] = enabled
    local pn = st.reg[self] or "Humanoid"
    out(string.format("%s:SetStateEnabled(%s, %s)", pn, ser(state), ser(enabled)))
end
local function add_typed_child(self, child, childClass)
    if not isproxy(child) or not methods.IsA(child, childClass) then _err("expected " .. childClass, 2) end
    child.Parent = self
end
local function remove_typed_child(self, child, childClass)
    if not isproxy(child) or not methods.IsA(child, childClass) then _err("expected " .. childClass, 2) end
    if st.parentmap[child] == self then child.Parent = nil end
end
local function typed_children(self, childClass)
    local result = {}
    for _, child in _ipairs(get_children_of(self, false)) do
        if methods.IsA(child, childClass) then table.insert(result, child) end
    end
    return result
end
methods.AddMarker = function(self, child) add_typed_child(self, child, "KeyframeMarker") end
methods.RemoveMarker = function(self, child) remove_typed_child(self, child, "KeyframeMarker") end
methods.GetMarkers = function(self) return typed_children(self, "KeyframeMarker") end
methods.AddKeyframe = function(self, child) add_typed_child(self, child, "Keyframe") end
methods.RemoveKeyframe = function(self, child) remove_typed_child(self, child, "Keyframe") end
methods.GetKeyframes = function(self) return typed_children(self, "Keyframe") end
methods.GetPlayingAnimationTracks = function(self)
    local playing = {}
    for _, track in _ipairs(st.propstore[self].__animation_tracks or {}) do
        if st.propstore[track] and st.propstore[track].IsPlaying then table.insert(playing, track) end
    end
    return playing
end
methods.AddSubPose = function(self, child) add_typed_child(self, child, "PoseBase") end
methods.RemoveSubPose = function(self, child) remove_typed_child(self, child, "PoseBase") end
methods.GetSubPoses = function(self) return typed_children(self, "PoseBase") end
-- RotationCurve supports constant and linear rotation interpolation only.
-- Cubic tangents intentionally raise rather than returning made-up values.
methods.InsertKey = function(self, key)
    if st.propstore[self].ClassName ~= "RotationCurve" or typeof(key) ~= "RotationCurveKey" then _err("expected RotationCurveKey",2) end
    local keys = st.propstore[self].__curve_keys or {}
    st.propstore[self].__curve_keys = keys
    local index = #keys+1
    for i, existing in _ipairs(keys) do
        if existing.Time == key.Time then keys[i]=key; return {i}
        elseif existing.Time > key.Time then index=i; break end
    end
    table.insert(keys,index,key)
    return {index}
end
methods.GetKeys = function(self)
    if st.propstore[self].ClassName ~= "RotationCurve" then _err("GetKeys not implemented for this curve",2) end
    return table.clone(st.propstore[self].__curve_keys or {})
end
methods.GetKeyAtIndex = function(self, i)
    local keys = methods.GetKeys(self)
    if _type(i) ~= "number" or i%1 ~= 0 or not keys[i] then _err("key index out of range",2) end
    return keys[i]
end
methods.GetKeyIndicesAtTime = function(self, time)
    local matches = {}
    for i, key in _ipairs(methods.GetKeys(self)) do if key.Time == time then table.insert(matches,i) end end
    return matches
end
methods.RemoveKeyAtIndex = function(self, index, count)
    if st.propstore[self].ClassName ~= "RotationCurve" then _err("unsupported curve",2) end
    local keys = st.propstore[self].__curve_keys or {}
    count = count or 1
    if _type(index) ~= "number" or index%1~=0 or index<1 or _type(count)~="number" or count%1~=0 or count<0 then _err("invalid range",2) end
    local removed=0
    while removed<count and index<=#keys do table.remove(keys,index); removed+=1 end
    return removed
end
methods.GetValueAtTime = function(self, time)
    if _type(time) ~= "number" then _err("time must be a number",2) end
    local keys = methods.GetKeys(self)
    if #keys==0 then return nil end
    if time<=keys[1].Time then return keys[1].Value end
    if time>=keys[#keys].Time then return keys[#keys].Value end
    for i=1,#keys-1 do
        local a,b=keys[i],keys[i+1]
        if time>=a.Time and time<=b.Time then
            local interpolation=a.Interpolation.Name
            if interpolation=="Constant" then return a.Value end
            if interpolation~="Linear" then _err("cubic rotation curve interpolation is not implemented",2) end
            local ast=rawget(a.Value,"__stored");local bst=rawget(b.Value,"__stored")
            local an=native_roblox.CFrame.new(ast.X,ast.Y,ast.Z,_unpack(ast.Rot))
            local bn=native_roblox.CFrame.new(bst.X,bst.Y,bst.Z,_unpack(bst.Rot))
            local result=an:Lerp(bn,(time-a.Time)/(b.Time-a.Time))
            return CFrame.new(result:GetComponents())
        end
    end
end
-- Analytic free-fall for independent, unanchored, non-colliding BaseParts
-- in Workspace. Collision resolution, forces, assemblies and humanoids are
-- not simulated. Connected assemblies are deliberately skipped.
methods._advance_physics = function(dt)
    if dt <= 0 then return end
    local attached = {}
    for joint, parent in _pairs(st.parentmap) do
        local props = st.propstore[joint]
        if parent and props and (props.ClassName == "Weld" or props.ClassName == "WeldConstraint" or
            props.ClassName == "Motor6D") and props.Enabled ~= false then
            if props.Part0 then attached[props.Part0] = true end
            if props.Part1 then attached[props.Part1] = true end
        end
    end
    local gravity = st.propstore[workspace].Gravity or 196.2
    for part, parent in _pairs(st.parentmap) do
        local props = st.propstore[part]
        if parent and props and not props.__destroyed and props.Anchored ~= true and
            props.CanCollide == false and not attached[part] and methods.IsA(part,"BasePart") then
            local cur, inWorld = parent, false
            while cur do
                if cur == workspace then inWorld=true; break end
                cur = st.parentmap[cur]
            end
            if inWorld then
                local velocity = props.AssemblyLinearVelocity or Vector3.new(0,0,0)
                if typeof(velocity)=="Vector3" then
                    local acceleration = Vector3.new(0,-gravity,0)
                    local position = part.Position + velocity*dt + acceleration*(0.5*dt*dt)
                    props.AssemblyLinearVelocity = velocity + acceleration*dt
                    part.Position = position
                end
            end
        end
    end
end
methods.GetTouchingParts = function(self)
    local pn = st.reg[self] or "Part"
    out(string.format("local touching = %s:GetTouchingParts()", pn))
    -- no physical simulation: a real empty table
    return {}
end
methods.GetConnectedParts = function(self, recursive)
    local pn = st.reg[self] or "Part"
    out(string.format("local connected = %s:GetConnectedParts(%s)", pn, ser(recursive)))
    local result, visited, queue = {}, {[self]=true}, {self}
    local i = 1
    while i <= #queue do
        local part = queue[i]; i += 1
        for joint, parent in _pairs(st.parentmap) do
            local props = st.propstore[joint]
            if parent and props and not props.__destroyed and
                (methods.IsA(joint, "JointInstance") or props.ClassName == "WeldConstraint") and props.Enabled ~= false then
                local other = props.Part0 == part and props.Part1 or props.Part1 == part and props.Part0
                if other and not visited[other] then
                    visited[other] = true; table.insert(result, other)
                    if recursive then table.insert(queue, other) end
                end
            end
        end
    end
    return result
end
methods.GetJoints = function(self)
    local pn = st.reg[self] or "Part"
    out(string.format("local joints = %s:GetJoints()", pn))
    return {}
end



-- ================= VoiceChat services (real returns) ==================
methods.GetVoiceChatApiVersion = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local ver = %s:GetVoiceChatApiVersion()", pn))
    return 4
end
methods.GetVoiceExperienceId = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local vid = %s:GetVoiceExperienceId()", pn))
    return "voice-experience-id"
end
methods.GetChannelId = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local cid = %s:GetChannelId()", pn))
    return "channel-id"
end
methods.GetGroupId = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local gid = %s:GetGroupId()", pn))
    return "group-id"
end
methods.GetParticipants = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local parts = %s:GetParticipants()", pn))
    -- no participants joined: a real empty table
    return {}
end
methods.GetMicDevices = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local devices = %s:GetMicDevices()", pn))
    return nil
end
methods.IsPublishPaused = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local paused = %s:IsPublishPaused()", pn))
    return false
end
methods.IsSubscribePaused = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local paused = %s:IsSubscribePaused()", pn))
    return false
end
methods.IsVoiceEnabledForUserIdAsync = function(self, userid)
    local pn = st.reg[self] or "VoiceChatService"
    out(string.format("local ok = %s:IsVoiceEnabledForUserIdAsync(%s)", pn, ser(userid)))
    return false
end
methods.GetChatGroupsAsync = function(self)
    local pn = st.reg[self] or "VoiceChatService"
    out(string.format("local groups = %s:GetChatGroupsAsync()", pn))
    return {}
end

methods.GetMaxControlPoints = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local maxCP = %s:GetMaxControlPoints()", pn))
    return 100
end
methods.SetControlPoints = function(self, points)
    local pn = st.reg[self] or "Path2D"
    out(string.format("%s:SetControlPoints({ ... })", pn))
    local store = p2d_ensure(self)
    local clean = {}
    for i, p in _ipairs(points or {}) do
        clean[i] = p
    end
    -- replace wholesale
    for i = #store, 1, -1 do
        store[i] = nil
    end
    for i, p in _ipairs(clean) do
        store[i] = p
    end
    return nil
end
methods.GetControlPoints = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local cps = %s:GetControlPoints()", pn))
    local pts = p2d_points(self)
    local out_t = {}
    if pts then
        for i, p in _ipairs(pts) do
            out_t[i] = p
        end
    end
    return out_t
end
methods.GetControlPoint = function(self, idx)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local cp = %s:GetControlPoint(%s)", pn, ser(idx)))
    local pts = p2d_curve_state(self)
    local i = _tonumber(idx)
    if not i or i < 1 or i > #pts or i ~= math.floor(i) then
        error("GetControlPoint: index out of range", 2)
    end
    return pts[i]
end
methods.GetSegmentCount = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local segs = %s:GetSegmentCount()", pn))
    local pts = p2d_points(self)
    local n = pts and #pts or 0
    if n <= 1 then
        return 0
    end
    return n - 1
end
methods.GetLength = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local len = %s:GetLength()", pn))
    -- zero points is legal here: an empty path has length 0
    local pts = p2d_points(self)
    if not pts or #pts < 2 then
        return 0
    end
    local total = 0
    for i = 1, #pts - 1 do
        local x1, y1 = udim2_offset(p2d_position_of(pts[i]))
        local x2, y2 = udim2_offset(p2d_position_of(pts[i + 1]))
        total = total + math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end
    return total
end
local function p2d_eval(self, t)
    local pts = p2d_curve_state(self)
    if #pts == 1 then
        local x, y = udim2_offset(p2d_position_of(pts[1]))
        return x, y, 0, 0, x, y
    end
    local tt = math.max(0, math.min(1, _tonumber(t) or 0))
    local nseg = #pts - 1
    local segf = tt * nseg
    local seg = math.min(nseg, math.floor(segf) + 1)
    if seg > nseg then seg = nseg end
    local frac = segf - (seg - 1)
    if tt >= 1 then
        seg = nseg
        frac = 1
    end
    local x1, y1 = udim2_offset(p2d_position_of(pts[seg]))
    local x2, y2 = udim2_offset(p2d_position_of(pts[seg + 1]))
    local px = x1 + (x2 - x1) * frac
    local py = y1 + (y2 - y1) * frac
    return px, py, (x2 - x1), (y2 - y1), x1, y1
end
methods.GetPositionOnCurve = function(self, t)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local pos = %s:GetPositionOnCurve(%s)", pn, ser(t)))
    local px, py = p2d_eval(self, t)
    return UDim2.fromOffset(px, py)
end
methods.GetPositionOnCurveArcLength = function(self, s)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local pos = %s:GetPositionOnCurveArcLength(%s)", pn, ser(s)))
    -- parameter t = s / total length (uniform speed on a polyline with
    -- equal-length segments; the fixture's segment is uniform anyway)
    local pts = p2d_curve_state(self)
    if #pts < 2 then
        return UDim2.fromOffset(0, 0)
    end
    local total = 0
    for i = 1, #pts - 1 do
        local x1, y1 = udim2_offset(p2d_position_of(pts[i]))
        local x2, y2 = udim2_offset(p2d_position_of(pts[i + 1]))
        total = total + math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end
    local tt = total > 0 and (math.max(0, math.min(1, _tonumber(s) or 0) * total) / total) or 0
    local px, py = p2d_eval(self, tt)
    return UDim2.fromOffset(px, py)
end
methods.GetTangentOnCurve = function(self, t)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local tan = %s:GetTangentOnCurve(%s)", pn, ser(t)))
    local _, _, dx, dy = p2d_eval(self, t)
    return Vector2.new(dx, dy)
end
methods.GetTangentOnCurveArcLength = function(self, s)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local tan = %s:GetTangentOnCurveArcLength(%s)", pn, ser(s)))
    local pts = p2d_curve_state(self)
    if #pts < 2 then
        return Vector2.new(0, 0)
    end
    local total = 0
    for i = 1, #pts - 1 do
        local x1, y1 = udim2_offset(p2d_position_of(pts[i]))
        local x2, y2 = udim2_offset(p2d_position_of(pts[i + 1]))
        total = total + math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end
    local tt = total > 0 and (math.max(0, math.min(1, _tonumber(s) or 0) * total) / total) or 0
    local _, _, dx, dy = p2d_eval(self, tt)
    return Vector2.new(dx, dy)
end
methods.GetBoundingRect = function(self)
    local pn = st.reg[self] or "Path2D"
    out(string.format("local rect = %s:GetBoundingRect()", pn))
    -- allow the empty path: a single degenerate rect at origin
    local pts = p2d_points(self)
    local minx, miny, maxx, maxy
    for i = 1, (pts and #pts or 0) do
        local x, y = udim2_offset(p2d_position_of(pts[i]))
        if minx == nil or x < minx then minx = x end
        if miny == nil or y < miny then miny = y end
        if maxx == nil or x > maxx then maxx = x end
        if maxy == nil or y > maxy then maxy = y end
    end
    if minx == nil then minx, miny, maxx, maxy = 0, 0, 0, 0 end
    -- engine pads the control-point hull by 1 in every direction
    local rect = {}
    local rectmt = {}
    rectmt.__typeof = "Rect"
    rectmt.__index = function(tt, k)
        if k == "Min" then
            return Vector2.new(minx - 1, miny - 1)
        elseif k == "Max" then
            return Vector2.new(maxx + 1, maxy + 1)
        elseif k == "Width" then
            return (maxx + 1) - (minx - 1)
        elseif k == "Height" then
            return (maxy + 1) - (miny - 1)
        end
        return nil
    end
    rectmt.__tostring = function()
        return string.format("Rect.new(%d, %d, %d, %d)", minx - 1, miny - 1, maxx + 1, maxy + 1)
    end
    _setmt(rect, rectmt)
    return rect
end
methods.InsertControlPoint = function(self, idx, point)
    local pn = st.reg[self] or "Path2D"
    out(string.format("%s:InsertControlPoint(%s, point)", pn, ser(idx)))
    local pts = p2d_ensure(self)
    local i = _tonumber(idx)
    if not i or i < 1 or i > #pts + 1 or i ~= math.floor(i) then
        error("InsertControlPoint: index out of range", 2)
    end
    -- 1-based slot the new point occupies (InsertControlPoint(1, p) makes
    -- p the FIRST point)
    table.insert(pts, i, point)
    return nil
end
methods.RemoveControlPoint = function(self, idx)
    local pn = st.reg[self] or "Path2D"
    out(string.format("%s:RemoveControlPoint(%s)", pn, ser(idx)))
    local pts = p2d_points(self)
    if not pts or #pts == 0 then
        error("RemoveControlPoint: no control points", 2)
    end
    local i = _tonumber(idx)
    if not i or i < 1 or i > #pts or i ~= math.floor(i) then
        error("RemoveControlPoint: index out of range", 2)
    end
    table.remove(pts, i)
    return nil
end
methods.UpdateControlPoint = function(self, idx, point)
    local pn = st.reg[self] or "Path2D"
    out(string.format("%s:UpdateControlPoint(%s, point)", pn, ser(idx)))
    local pts = p2d_points(self)
    if not pts or #pts == 0 then
        error("UpdateControlPoint: no control points", 2)
    end
    local i = _tonumber(idx)
    if not i or i < 1 or i > #pts or i ~= math.floor(i) then
        error("UpdateControlPoint: index out of range", 2)
    end
    pts[i] = point
    return nil
end

methods.GetDescendants = function(self)
    local pn = st.reg[self] or (st.propstore[self] and st.propstore[self].Name) or "obj"
    local result, seen = {}, {[self] = true}
    local queue = get_children_of(self)
    local index = 1
    while index <= #queue do
        local node = queue[index]; index += 1
        if not seen[node] then
            seen[node] = true
            table.insert(result, node)
            for _, child in _ipairs(get_children_of(node)) do table.insert(queue, child) end
        end
    end
    st.getdesc_pending = {parent = pn, objects = result}
    return result
end
methods.IsLoaded = function(self)
    return true
end
methods._tag_target = function(self, inst, tag)
    local collection = st.propstore[self] and st.propstore[self].ClassName == "CollectionService"
    local target = self
    if collection then target = inst else tag = inst end
    if not isproxy(target) or not st.propstore[target] or not st.propstore[target].ClassName then
        _err("expected an Instance", 3)
    end
    if _type(tag) ~= "string" then _err("tag must be a string", 3) end
    return target, tag, collection
end
methods.GetTags = function(self, inst)
    local target = self
    if st.propstore[self] and st.propstore[self].ClassName == "CollectionService" then target = inst end
    if not isproxy(target) or not st.propstore[target] then _err("expected an Instance", 2) end
    local result = {}
    for tag in _pairs(st.propstore[target].tags or {}) do table.insert(result, tag) end
    table.sort(result)
    return result
end
methods.HasTag = function(self, inst, tag)
    local target, name = methods._tag_target(self, inst, tag)
    return (st.propstore[target].tags or {})[name] == true
end
methods.AddTag = function(self, inst, tag)
    local target, name, collection = methods._tag_target(self, inst, tag)
    local props = st.propstore[target]
    if props.__destroyed then _err("cannot tag a destroyed instance", 2) end
    local pn = st.reg[self] or "inst"
    if collection then out(string.format("%s:AddTag(%s, %s)", pn, st.reg[target] or ser(target), q(name)))
    else out(string.format("%s:AddTag(%s)", pn, q(name))) end
    props.tags = props.tags or {}
    if props.tags[name] then return end
    props.tags[name] = true
    if methods._is_descendant(target, game) then methods._tag_emit("GetInstanceAddedSignal", target, name) end
end
methods.RemoveTag = function(self, inst, tag)
    local target, name, collection = methods._tag_target(self, inst, tag)
    local props = st.propstore[target]
    local pn = st.reg[self] or "inst"
    if collection then out(string.format("%s:RemoveTag(%s, %s)", pn, st.reg[target] or ser(target), q(name)))
    else out(string.format("%s:RemoveTag(%s)", pn, q(name))) end
    if not props.tags or not props.tags[name] then return end
    props.tags[name] = nil
    if methods._is_descendant(target, game) then methods._tag_emit("GetInstanceRemovedSignal", target, name) end
end
-- Instance lifecycle uses the same parent graph for searches, predicates,
-- cloning and destruction. This models an immediate-signal subset, not the
-- deferred signal modes or native lifetime management of the Roblox engine.
methods._cached_event = function(obj, name, ...)
    local signals = st.signal_cache and st.signal_cache[obj]
    if signals then methods._emit_signal(signals[name], ...) end
end
methods._subtree = function(root)
    local result, pending, seen = {}, {root}, {}
    while #pending > 0 do
        local obj = table.remove(pending)
        if not seen[obj] then
            seen[obj] = true
            table.insert(result, obj)
            local children = get_children_of(obj)
            for i = #children, 1, -1 do table.insert(pending, children[i]) end
        end
    end
    return result
end
methods._set_parent = function(obj, parent)
    local previous = st.parentmap[obj]
    if rawequal(previous, parent) then return end
    local previousTeam = methods._team_active and methods._team_active(obj)
    local nodes = methods._subtree(obj)
    local oldAncestors, newAncestors = {}, {}
    local current = previous
    while current do oldAncestors[current] = true; current = st.parentmap[current] end
    current = parent
    while current do newAncestors[current] = true; current = st.parentmap[current] end
    for ancestor in _pairs(oldAncestors) do
        if not newAncestors[ancestor] then
            for _, node in _ipairs(nodes) do methods._cached_event(ancestor, "DescendantRemoving", node) end
        end
    end
    local oldList = previous and st.propstore[previous] and st.propstore[previous].__ordered_children
    if oldList then
        for i = #oldList, 1, -1 do if rawequal(oldList[i], obj) then table.remove(oldList, i) end end
    end
    st._parent_counter = (st._parent_counter or 0) + 1
    st._parent_sequence = st._parent_sequence or {}
    st._parent_sequence[obj] = st._parent_counter
    local newList = parent and st.propstore[parent] and st.propstore[parent].__ordered_children
    if newList then table.insert(newList, obj) end
    st.parentmap[obj] = parent
    st.propstore[obj].Parent = parent
    if oldAncestors[game] ~= newAncestors[game] then
        local signalName = newAncestors[game] and "GetInstanceAddedSignal" or "GetInstanceRemovedSignal"
        for _, node in _ipairs(nodes) do
            for tag in _pairs(st.propstore[node].tags or {}) do methods._tag_emit(signalName, node, tag) end
        end
    end
    local propertySignals = st.propstore[obj].__property_signals
    if propertySignals then methods._emit_signal(propertySignals.Parent) end
    local className = st.propstore[obj].ClassName or "Instance"
    if not className:match("Value$") then methods._cached_event(obj, "Changed", "Parent") end
    if previous then methods._cached_event(previous, "ChildRemoved", obj) end
    if parent then methods._cached_event(parent, "ChildAdded", obj) end
    for _, node in _ipairs(nodes) do
        methods._cached_event(node, "AncestryChanged", node, st.parentmap[node])
    end
    for ancestor in _pairs(newAncestors) do
        if not oldAncestors[ancestor] then
            for _, node in _ipairs(nodes) do methods._cached_event(ancestor, "DescendantAdded", node) end
        end
    end
    if methods._team_transition then methods._team_transition(obj, previousTeam) end
end
methods._disconnect_instance = function(obj)
    local props = st.propstore[obj] or {}
    local function disconnect(sig)
        local state = sig and st.propstore[sig]
        if not state then return end
        for _, entry in _ipairs(state.__connections or {}) do
            if st.propstore[entry.connection] then st.propstore[entry.connection].Connected = false end
        end
        state.callbacks = {}
        state.__signal_destroyed = true
    end
    for _, signal in _pairs((st.signal_cache and st.signal_cache[obj]) or {}) do disconnect(signal) end
    for _, signal in _pairs(props.__property_signals or {}) do disconnect(signal) end
    for _, signal in _pairs(props.__attribute_signals or {}) do disconnect(signal) end
    for _, signals in _pairs(props.__collection_signals or {}) do
        for _, signal in _pairs(signals) do disconnect(signal) end
    end
end
methods.Clone = function(self)
    local pn = st.reg[self] or "obj"
    local cn = st.propstore[self] and st.propstore[self].ClassName or "Instance"
    if self == game or self == workspace then error("Instance cannot be cloned") end
    for _, service in _pairs(st.services or {}) do
        if rawequal(service, self) then error("Instance cannot be cloned") end
    end
    if st.propstore[self] and st.propstore[self].Archivable == false then
        out(string.format("local cloneNil = %s:Clone()", pn))
        return nil
    end
    local copies, originals, pending = {}, {}, {{original = self}}
    while #pending > 0 do
        local item = table.remove(pending)
        local original, parent = item.original, item.parent
        local props = st.propstore[original] or {}
        if props.Archivable ~= false and not copies[original] then
            local copy = mkpx(props.ClassName or "Instance", false)
            copies[original] = copy
            table.insert(originals, original)
            st.parentmap[copy] = parent
            st._parent_counter = (st._parent_counter or 0) + 1
            st._parent_sequence = st._parent_sequence or {}
            st._parent_sequence[copy] = st._parent_counter
            local children = get_children_of(original)
            for i = #children, 1, -1 do table.insert(pending, {original = children[i], parent = copy}) end
        end
    end
    for _, original in _ipairs(originals) do
        local copy, props = copies[original], st.propstore[original]
        local target = st.propstore[copy]
        for key, value in _pairs(props or {}) do
            if key ~= "Parent" and key ~= "callbacks" and key ~= "tags"
                and not (_type(key) == "string" and key:sub(1, 2) == "__") then
                target[key] = copies[value] or value
            end
        end
        if props.tags then target.tags = table.clone(props.tags) end
        target.Parent = st.parentmap[copy]
    end
    local obj = copies[self]
    local v = mkvar(obj, cn .. "Clone")
    out(string.format("local %s = %s:Clone()", v, pn))
    return obj
end
methods._destroy_tree = function(self)
    local props = st.propstore[self] or {}
    st.propstore[self] = props
    if props.__destroyed or props.__destroying then return end
    props.__destroying = true
    methods._cached_event(self, "Destroying")
    -- Lock the complete subtree before detaching: callbacks may inspect it,
    -- but must not reparent a descendant out of an in-progress destruction.
    local nodes = methods._subtree(self)
    for _, node in _ipairs(nodes) do st.propstore[node].__parent_locked = true end
    methods._set_parent(self, nil)
    for i = #nodes, 1, -1 do
        local node = nodes[i]
        if node ~= self then methods._cached_event(node, "Destroying") end
        methods._set_parent(node, nil)
        st.propstore[node].__destroyed = true
        st.propstore[node].__destroying = nil
        methods._disconnect_instance(node)
    end
end
-- Debris uses a bounded engine-owned timer list, not the user task quota.
methods._debris_next = function()
    local pending, earliest = st.__debris_pending or {}, nil
    for i = #pending, 1, -1 do
        local entry = pending[i]
        local props = st.propstore[entry.object]
        if not props or props.__destroyed then table.remove(pending, i)
        elseif earliest == nil or entry.time < earliest then earliest = entry.time end
    end
    return earliest
end
methods._debris_flush = function()
    while true do
        local pending = st.__debris_pending or {}
        local selected, earliest
        for i, entry in _ipairs(pending) do
            if entry.time <= (st.virtual_time or 0) and (earliest == nil or entry.time < earliest) then
                selected, earliest = i, entry.time
            end
        end
        if not selected then return end
        local entry = table.remove(pending, selected)
        methods._destroy_tree(entry.object)
    end
end
methods._debris_add = function(self, method, object, lifetime)
    local props = st.propstore[self]
    if not props or props.ClassName ~= "Debris" then _err("expected Debris service", 3) end
    if not isproxy(object) or typeof(object) ~= "Instance" or not st.propstore[object]
        or not is_roblox_class(st.propstore[object].ClassName or "") then _err("Debris expects an Instance", 3) end
    if object == game or object == workspace then _err("cannot schedule protected service destruction", 3) end
    for _, service in _pairs(st.services or {}) do
        if rawequal(service, object) then _err("cannot schedule protected service destruction", 3) end
    end
    if lifetime == nil then lifetime = 10 end
    if _type(lifetime) ~= "number" or lifetime ~= lifetime or lifetime == math.huge or lifetime == -math.huge then
        _err("Debris lifetime must be a finite number", 3)
    end
    out(string.format("%s:%s(%s, %s)", st.reg[self] or "Debris", method, ser(object), ser(lifetime)))
    if st.propstore[object].__destroyed then return end
    methods._debris_next()
    st.__debris_pending = st.__debris_pending or {}
    local pending = st.__debris_pending
    table.insert(pending, {object = object, time = (st.virtual_time or 0) + math.max(0, lifetime)})
    while #pending > 1000 do
        local oldest = table.remove(pending, 1)
        methods._destroy_tree(oldest.object)
    end
end
methods.AddItem = function(self, object, lifetime)
    return methods._debris_add(self, "AddItem", object, lifetime)
end
methods.addItem = function(self, object, lifetime)
    return methods._debris_add(self, "addItem", object, lifetime)
end
methods.Destroy = function(self)
    local pn = st.reg[self] or "obj"
    out(string.format("%s:Destroy()", pn))
    methods._destroy_tree(self)
end
methods.Remove = function(self)
    local pn = st.reg[self] or "obj"
    out(string.format("%s:Remove()", pn))
    -- Deprecated Remove detaches the tree without locking Parent or
    -- disconnecting subscriptions, unlike Destroy.
    methods._set_parent(self, nil)
end
methods.ClearAllChildren = function(self)
    local pn = st.reg[self] or "obj"
    out(string.format("%s:ClearAllChildren()", pn))
    for _, child in _ipairs(get_children_of(self)) do methods._destroy_tree(child) end
    if st.propstore[self] then st.propstore[self].__cc = {} end
end
-- Functional signals have real subscriptions. Other event families retain the
-- older trace-only approximation; they are not a client event loop.
methods._emit_signal = function(sig, ...)
    local callbacks = sig and st.propstore[sig] and st.propstore[sig].callbacks
    if not callbacks then return end
    local args = _pack(...)
    local snapshot = table.clone(callbacks)
    for _, cb in _ipairs(snapshot) do
        local ok = _pcall(cb, _unpack(args, 1, args.n))
        if not ok then
            _print("SIGNAL CALLBACK ERROR: observed event callback failed; trace is incomplete")
        end
    end
end
methods.Connect = function(self, cb)
    if _type(cb) ~= "function" then _err("Connect expects a function", 2) end
    local pn = st.reg[self] or "signal"
    local conn = mkpx("conn", false)
    rawset(conn, "__connection", true)
    local cv = mkvar(conn, "conn")
    st.propstore[conn] = { Connected = not (st.propstore[self] and st.propstore[self].__signal_destroyed) }
    st.reg[conn] = cv
    local evname = pn:match("%.([^%.]+)$") or pn
    local anames = { "..." }
    if evname:match("InputBegan") or evname:match("InputEnded") then
        anames = { "input", "gameProcessed" }
    elseif evname:match("InputChanged") then
        anames = { "input", "gameProcessed" }
    elseif evname:match("CharacterAdded") then
        anames = { "character" }
        local char = mkpx("Model", false)
        st.propstore[char] = { ClassName = "Model", Name = "Character" }
        local head = mkpx("Head", false, char)
        st.propstore[head] = { ClassName = "Part", Name = "Head" }
        st.parentmap[head] = char
        local hrp = mkpx("HumanoidRootPart", false, char)
        st.propstore[hrp] = { ClassName = "Part", Name = "HumanoidRootPart" }
        st.parentmap[hrp] = char
        local hum = mkpx("Humanoid", false, char)
        st.propstore[hum] =
            { ClassName = "Humanoid", Name = "Humanoid", Health = 100 }
        st.parentmap[hum] = char
        local lp = st.services
            and st.services["Players"]
            and st.propstore[st.services["Players"]]
            and st.propstore[st.services["Players"]].LocalPlayer
        if lp then
            st.propstore[lp] = st.propstore[lp] or {}
            st.propstore[lp].Character = char
        end
    elseif evname:match("CharacterRemoving") then
        anames = { "character" }
    elseif evname:match("PlayerAdded") then
        anames = { "player" }
    elseif evname:match("PlayerRemoving") then
        anames = { "player" }
    elseif evname:match("Touched") then
        anames = { "hit" }
    elseif evname:match("TouchEnded") then
        anames = { "hit" }
    elseif evname:match("Heartbeat") then
        anames = { "dt" }
    elseif evname:match("RenderStepped") then
        anames = { "dt" }
    elseif evname:match("Stepped") then
        anames = { "t", "dt" }
    elseif
        evname:match("Button1Click")
        or evname:match("MouseButton1Click")
        or evname:match("Activated")
    then
        anames = {}
    elseif evname:match("MouseButton2Click") then
        anames = {}
    elseif evname:match("FocusLost") then
        anames = { "enterPressed", "input" }
    elseif evname:match("DescendantAdded") then
        anames = { "desc" }
    elseif evname:match("DescendantRemoving") then
        anames = { "desc" }
    elseif evname:match("ChildAdded") then
        anames = { "child" }
    elseif evname:match("ChildRemoved") then
        anames = { "child" }
    elseif evname:match("Changed") then
        anames = { "prop" }
    elseif evname:match("StateChanged") then
        anames = { "old", "new" }
    elseif evname:match("OnClientEvent") then
        anames = { "..." }
    elseif evname:match("OnServerEvent") then
        anames = { "player", "..." }
    elseif evname:match("MouseMoved") or evname:match("MouseHover") then
        anames = { "x", "y" }
    elseif evname:match("MessageOut") then
        anames = { "message", "messageType" }
    end
    out(
        string.format(
            "local %s = %s:Connect(function(%s)",
            cv,
            pn,
            table.concat(anames, ", ")
        )
    )
    st.ind = st.ind + 1
    st.in_cb = true
    table.insert(st.cb_stack, { name = evname, depth = st.ind })
    local opending = st.pending_iter
    st.pending_iter = 0
    if _type(cb) == "function" then
        st.propstore[self] = st.propstore[self] or {}
        st.propstore[self].callbacks = st.propstore[self].callbacks or {}
        local registered = function(...)
            if st.propstore[conn] and st.propstore[conn].Connected and st.propstore[conn].__enabled ~= false then
                return cb(...)
            end
        end
        table.insert(st.propstore[self].callbacks, registered)
        st.propstore[self].__connections = st.propstore[self].__connections or {}
        table.insert(st.propstore[self].__connections, {connection = conn, fn = cb})
        local immediate_block = rawget(self, "__functional_signal") == true
            or st.propstore[self].__signal_destroyed == true
        if
            evname == "MouseClick"
            or evname:match("MouseHover")
            or evname:match("RightMouseClick")
        then
            immediate_block = true
        end
        if not immediate_block then
            local od = st.cf_depth
            st.cf_depth = 0
            local mock_args = get_event_mock_args(evname)
            _xpcall(function()
                cb(_unpack(mock_args))
            end, function(e) end)
            st.cf_depth = od
        end
    end
    while st.pending_iter and st.pending_iter > 0 do
        st.ind = st.ind - 1
        out("end")
        st.pending_iter = st.pending_iter - 1
    end
    while st.cf_depth > 0 do
        st.ind = st.ind - 1
        out("end")
        st.cf_depth = st.cf_depth - 1
    end
    st.pending_iter = opending
    st.ind = st.ind - 1
    out("end)")
    st.in_cb = false
    table.remove(st.cb_stack)
    if
        st.propstore[self]
        and st.propstore[self].ClassName == "BindableEvent"
    then
        st.propstore[self] = st.propstore[self] or {}
        st.propstore[self].callbacks = st.propstore[self].callbacks or {}
        table.insert(st.propstore[self].callbacks, cb)
    end
    return conn
end
methods.Once = function(self, cb)
    if _type(cb) ~= "function" then _err("Once expects a function", 2) end
    local pn = st.reg[self] or "signal"
    local conn = mkpx("conn", false)
    rawset(conn, "__connection", true)
    local cv = mkvar(conn, "conn")
    st.propstore[conn] = { Connected = not (st.propstore[self] and st.propstore[self].__signal_destroyed) }
    st.reg[conn] = cv
    local evname = pn:match("%.([^%.]+)$") or pn
    out(string.format("local %s = %s:Once(function(...)", cv, pn))
    st.ind = st.ind + 1
    local opending = st.pending_iter
    st.pending_iter = 0
    if _type(cb) == "function" then
        st.propstore[self] = st.propstore[self] or {}
        st.propstore[self].callbacks = st.propstore[self].callbacks or {}
        local called = false
        local wrapper = function(...)
            if called or not (st.propstore[conn] and st.propstore[conn].Connected)
                or st.propstore[conn].__enabled == false then
                return
            end
            called = true
            st.propstore[conn].Connected = false
            return cb(...)
        end
        table.insert(st.propstore[self].callbacks, wrapper)
        st.propstore[self].__connections = st.propstore[self].__connections or {}
        table.insert(st.propstore[self].__connections, {connection = conn, fn = cb})
        local immediate_block = rawget(self, "__functional_signal") == true
            or st.propstore[self].__signal_destroyed == true
        if
            evname == "MouseClick"
            or evname:match("MouseHover")
            or evname:match("RightMouseClick")
        then
            immediate_block = true
        end
        if not immediate_block then
            local od = st.cf_depth
            st.cf_depth = 0
            local mock_args = get_event_mock_args(evname)
            _xpcall(function()
                wrapper(_unpack(mock_args))
            end, function() end)
            st.cf_depth = od
        end
    end
    while st.pending_iter and st.pending_iter > 0 do
        st.ind = st.ind - 1
        out("end")
        st.pending_iter = st.pending_iter - 1
    end
    st.pending_iter = opending
    st.ind = st.ind - 1
    out("end)")
    return conn
end
methods.Wait = function(self)
    local pn = st.reg[self] or "signal"
    out(string.format("%s:Wait()", pn))
    local evname = pn:match("%.([^%.]+)$") or pn
    local name_lower = evname:lower()
    local parent = st.parentmap[self]
    if parent and st.propstore[parent] and st.propstore[parent].ClassName == "RunService" and methods._rs_event(evname) then
        return methods._rs_wait(self)
    end
    local wait_dur = 0.016
    if
        name_lower:match("heartbeat")
        or name_lower:match("renderstepped")
        or name_lower:match("stepped")
    then
        st.heartbeat_counter = (st.heartbeat_counter or 0) + 1
        wait_dur = 0.016 + (st.heartbeat_counter % 10) * 0.0001
    end
    _cor.yield("wait", wait_dur)
    return wait_dur, os.clock()
end
methods.Disconnect = function(self)
    local pn = st.reg[self] or "conn"
    out(string.format("%s:Disconnect()", pn))
    if st.propstore[self] then
        st.propstore[self].Connected = false
    end
end
methods.FireServer = function(self, ...)
    local pn = st.reg[self] or "remote"
    local args = { ... }
    local sargs = {}
    for _, v in _ipairs(args) do
        table.insert(sargs, ser(v))
    end
    out(string.format("%s:FireServer(%s)", pn, table.concat(sargs, ", ")))
    table.insert(st.callgraph, { t = "RemoteEvent", name = pn, args = args })
end
methods.FireClient = function(self, player, ...)
    local pn = st.reg[self] or "remote"
    local args = { ... }
    local sargs = { ser(player) }
    for _, v in _ipairs(args) do
        table.insert(sargs, ser(v))
    end
    out(string.format("%s:FireClient(%s)", pn, table.concat(sargs, ", ")))
end
methods.FireAllClients = function(self, ...)
    local pn = st.reg[self] or "remote"
    local args = { ... }
    local sargs = {}
    for _, v in _ipairs(args) do
        table.insert(sargs, ser(v))
    end
    out(string.format("%s:FireAllClients(%s)", pn, table.concat(sargs, ", ")))
end
methods.InvokeServer = function(self, ...)
    local pn = st.reg[self] or "remote"
    local args = { ... }
    local sargs = {}
    for _, v in _ipairs(args) do
        table.insert(sargs, ser(v))
    end
    local r = mkpx("invokeres", false)
    local v = mkvar(r, "res")
    out(
        string.format(
            "local %s = %s:InvokeServer(%s)",
            v,
            pn,
            table.concat(sargs, ", ")
        )
    )
    table.insert(st.callgraph, { t = "RemoteFunction", name = pn, args = args })
    return r
end
methods.InvokeClient = function(self, player, ...)
    local pn = st.reg[self] or "remote"
    local args = { ... }
    local sargs = { ser(player) }
    for _, v in _ipairs(args) do
        table.insert(sargs, ser(v))
    end
    local r = mkpx("invokeres", false)
    local v = mkvar(r, "res")
    out(
        string.format(
            "local %s = %s:InvokeClient(%s)",
            v,
            pn,
            table.concat(sargs, ", ")
        )
    )
    return r
end
methods.IsA = function(self, cn)
    local cs = safestr(cn)
    local className = st.propstore[self] and st.propstore[self].ClassName or cs
    local cur = className
    while cur and cur ~= "<<<ROOT>>>" do
        if cur == cs then
            return true
        end
        cur = class_superclass[cur]
    end
    return false
end
methods._is_descendant = function(self, ancestor)
    if ancestor == nil then return false end
    if not isproxy(ancestor) then _err("Expected Instance or nil", 3) end
    local current, seen = st.parentmap[self], {}
    while current and not seen[current] do
        if rawequal(current, ancestor) then return true end
        seen[current] = true
        current = st.parentmap[current]
    end
    return false
end
methods.IsDescendantOf = function(self, anc)
    local pn = st.reg[self] or "obj"
    out(string.format("local isDescOf = %s:IsDescendantOf(%s)", pn, st.reg[anc] or ser(anc)))
    return methods._is_descendant(self, anc)
end
methods.IsAncestorOf = function(self, desc)
    local pn = st.reg[self] or "obj"
    out(string.format("local isAncOf = %s:IsAncestorOf(%s)", pn, st.reg[desc] or ser(desc)))
    if desc == nil then return false end
    if not isproxy(desc) then _err("Expected Instance or nil", 2) end
    return methods._is_descendant(desc, self)
end
methods.IsClient = function(self)
    local pn = st.reg[self] or "RunService"
    out(string.format("local isClient = %s:IsClient()", pn))
    return true
end
methods.IsServer = function(self)
    local pn = st.reg[self] or "RunService"
    out(string.format("local isServer = %s:IsServer()", pn))
    return false
end
methods.IsRunning = function(self)
    local pn = st.reg[self] or "RunService"
    out(string.format("local isRunning = %s:IsRunning()", pn))
    return true
end
methods.IsStudio = function(self)
    local pn = st.reg[self] or "RunService"
    out(string.format("local isStudio = %s:IsStudio()", pn))
    return false
end
methods.IsEdit = function(self)
    local pn = st.reg[self] or "RunService"
    out(string.format("local isEdit = %s:IsEdit()", pn))
    return false
end
methods.IsRunMode = function(self)
    local pn = st.reg[self] or "RunService"
    out(string.format("local isRunMode = %s:IsRunMode()", pn))
    -- live game servers report false (they run, not "run mode")
    return false
end
methods.GetAttribute = function(self, an)
    if _type(an) ~= "string" then _err("attribute name must be a string", 2) end
    st.propstore[self] = st.propstore[self] or {}
    return st.propstore[self]["attr_" .. an]
end
methods.SetAttribute = function(self, an, val)
    if _type(an) ~= "string" or #an == 0 or #an > 100 then _err("invalid attribute name", 2) end
    local kind = _type(val)
    if kind ~= "nil" and kind ~= "string" and kind ~= "number" and kind ~= "boolean" then
        local supported = {Vector2=true, Vector3=true, CFrame=true, Color3=true,
            UDim=true, UDim2=true, BrickColor=true, NumberRange=true,
            NumberSequence=true, ColorSequence=true, Rect=true, Font=true}
        if not supported[typeof(val)] then _err("unsupported attribute value type", 2) end
    end
    local pn = st.reg[self] or "inst"
    out(string.format("%s:SetAttribute(%s, %s)", pn, q(an), ser(val)))
    st.propstore[self] = st.propstore[self] or {}
    local old = st.propstore[self]["attr_" .. an]
    st.propstore[self]["attr_" .. an] = val
    if old ~= val then
        local sigs = st.propstore[self].__attribute_signals
        if sigs then methods._emit_signal(sigs[an]) end
        local events = st.signal_cache and st.signal_cache[self]
        if events then methods._emit_signal(events.AttributeChanged, an) end
    end
end
methods.GetAttributes = function(self)
    local pn = st.reg[self] or "inst"
    local r = {}
    st.propstore[self] = st.propstore[self] or {}
    for k, v in _pairs(st.propstore[self]) do
        if _type(k) == "string" and k:sub(1, 5) == "attr_" then
            r[k:sub(6)] = v
        end
    end
    local rv = mkvar(r, "attrs")
    out(string.format("local %s = %s:GetAttributes()", rv, pn))
    return r
end
methods.GetFullName = function(self)
    local pn = st.reg[self] or "Instance"
    out(string.format("local fullName = %s:GetFullName()", pn))
    local parts = {}
    local cur = self
    while cur do
        local props = st.propstore[cur]
        local name = (props and props.Name) or st.reg[cur] or "Instance"
        if props and props.ClassName == "DataModel" then
            break
        end
        if name == "game" or name == "Game" then
            break
        end
        table.insert(parts, 1, name)
        cur = st.parentmap[cur]
    end
    return table.concat(parts, ".")
end
methods.GetDebugId = function(self)
    local pn = st.reg[self] or "obj"
    out(string.format("local debugId = %s:GetDebugId()", pn))
    return "0"
end
methods.GetPropertyChangedSignal = function(self, prop)
    if _type(prop) ~= "string" then _err("property name must be a string") end
    local pn = st.reg[self] or "inst"
    local props = st.propstore[self]
    local member = props and props.ClassName and find_member(props.ClassName, prop)
    if not member or member.Type ~= "Property" then _err("expected a valid property name", 2) end
    props.__property_signals = props.__property_signals or {}
    if not props.__property_signals[prop] then
        local sig = mkpx(pn .. ".GetPropertyChangedSignal(" .. prop .. ")", false, self)
        rawset(sig, "__signal", true)
        rawset(sig, "__functional_signal", true)
        st.propstore[sig].__signal_destroyed = props.__destroyed == true
        st.reg[sig] = pn .. ":GetPropertyChangedSignal(" .. q(prop) .. ")"
        props.__property_signals[prop] = sig
    end
    return props.__property_signals[prop]
end
methods.GetAttributeChangedSignal = function(self, name)
    if _type(name) ~= "string" then _err("attribute name must be a string") end
    local pn = st.reg[self] or "inst"
    local props = st.propstore[self]
    props.__attribute_signals = props.__attribute_signals or {}
    if not props.__attribute_signals[name] then
        local sig = mkpx(pn .. ".GetAttributeChangedSignal(" .. name .. ")", false, self)
        rawset(sig, "__signal", true)
        rawset(sig, "__functional_signal", true)
        st.propstore[sig].__signal_destroyed = props.__destroyed == true
        st.reg[sig] = pn .. ":GetAttributeChangedSignal(" .. q(name) .. ")"
        props.__attribute_signals[name] = sig
    end
    return props.__attribute_signals[name]
end
methods.GetChildrenOfClass = function(self, cls)
    local pn = st.reg[self] or "obj"
    out(
        string.format(
            "for _, child in %s:GetChildrenOfClass(%s) do",
            pn,
            q(cls)
        )
    )
    st.ind = st.ind + 1
    st.pending_iter = (st.pending_iter or 0) + 1
    return {}
end
methods.GetDescendantsOfClass = function(self, cls)
    local pn = st.reg[self] or "obj"
    local descs = {}
    for i = 1, 3 do
        table.insert(descs, mkpx("Descendant" .. cls, false, self))
    end
    st.getdesc_pending = {
        parent = pn .. '["GetDescendantsOfClass"](' .. q(cls) .. ")",
        objects = descs,
    }
    return descs
end
-- Job-local DataStore simulation. Values are isolated copies; no cloud
-- credentials, network requests, persistence, budgets or concurrency claims.
methods._backend_note = function(name)
    st.simulated_backend_apis = st.simulated_backend_apis or {}
    if not st.simulated_backend_apis[name] then
        st.simulated_backend_apis[name] = true
        _print("SIMULATED BACKEND API: " .. name .. "; local state only; trace is incomplete")
    end
end
methods._ds_copy = function(value)
    local active, count, bytes = {}, 0, 0
    local function copy(v, depth)
        count += 1
        if count > 10000 or depth > 32 then _err("DataStore value exceeds local simulation limits", 3) end
        local kind = _type(v)
        if kind == "nil" or kind == "boolean" then return v end
        if kind == "number" then
            if v ~= v or v == math.huge or v == -math.huge then _err("DataStore numbers must be finite", 3) end
            return v
        end
        if kind == "string" then
            bytes += #v
            if bytes > 1024 * 1024 then _err("DataStore strings exceed local aggregate limit", 3) end
            local valid = utf8.len(v)
            if not valid then _err("DataStore strings must be valid UTF-8", 3) end
            return v
        end
        if kind ~= "table" or isproxy(v) then _err("unsupported DataStore value type", 3) end
        if active[v] then _err("cyclic DataStore values are not supported", 3) end
        active[v] = true
        local result, numeric, stringKeys, length = {}, false, false, 0
        for key, child in _pairs(v) do
            if _type(key) == "number" and key % 1 == 0 and key >= 1 then numeric = true
            elseif _type(key) == "string" then stringKeys = true; copy(key, depth + 1)
            else _err("DataStore keys must be strings or array indices", 3) end
            length += 1
            result[key] = copy(child, depth + 1)
        end
        if numeric and (stringKeys or #result ~= length) then _err("mixed or sparse DataStore arrays are not supported", 3) end
        active[v] = nil
        return result
    end
    local result = copy(value, 0)
    local ok, encoded = _pcall(serde.encode, "json", result)
    if not ok or #encoded > 1024 * 1024 then _err("DataStore value exceeds local serialization limit", 3) end
    return result, #encoded
end
methods._ds_key = function(key)
    if _type(key) ~= "string" or #key == 0 or #key > 50 then _err("DataStore key must be a string of 1 to 50 bytes", 3) end
    return key
end
methods._ds_state = function(self)
    local props = st.propstore[self]
    if not props or not props.__ds_records then _err("expected a simulated DataStore", 3) end
    methods._backend_note("DataStore")
    return props, props.__ds_records
end
methods._ds_open = function(self, name, scope, kind)
    if _type(name) ~= "string" or #name == 0 or #name > 50 then _err("invalid DataStore name", 3) end
    scope = scope == nil and "global" or scope
    if _type(scope) ~= "string" or #scope == 0 or #scope > 50 then _err("invalid DataStore scope", 3) end
    methods._backend_note("DataStore")
    local props = st.propstore[self]
    props.__ds_handles = props.__ds_handles or {}
    local identity = kind .. ":" .. #name .. ":" .. name .. ":" .. scope
    if props.__ds_handles[identity] then return props.__ds_handles[identity] end
    local object = mkpx(kind, false)
    st.propstore[object] = {ClassName = kind, Name = name, __ds_records = {}, __ds_scope = scope}
    props.__ds_handles[identity] = object
    return object
end
methods.GetDataStore = function(self, name, scope, options)
    if options ~= nil then _err("DataStore options are not implemented by the local simulation", 2) end
    local object = methods._ds_open(self, name, scope, "DataStore")
    local var = mkvar(object, "dataStore")
    out(string.format("local %s = %s:GetDataStore(%s, %s)", var, st.reg[self] or "DataStoreService", q(name), ser(scope)))
    return object
end
methods.GetGlobalDataStore = function(self)
    local object = methods._ds_open(self, "global", "global", "GlobalDataStore")
    local var = mkvar(object, "globalDataStore")
    out(string.format("local %s = %s:GetGlobalDataStore()", var, st.reg[self] or "DataStoreService"))
    return object
end
methods.GetOrderedDataStore = function(self, name, scope)
    local object = methods._ds_open(self, name, scope, "OrderedDataStore")
    local var = mkvar(object, "orderedDataStore")
    out(string.format("local %s = %s:GetOrderedDataStore(%s, %s)", var, st.reg[self] or "DataStoreService", q(name), ser(scope)))
    return object
end
methods._ds_commit = function(self, key, value, previous)
    local props, records = methods._ds_state(self)
    previous = records[key]
    local copied, encodedBytes = methods._ds_copy(value)
    local totalBytes = (st.__ds_total_bytes or 0) - (previous and previous.bytes or 0) + encodedBytes
    local totalRecords = (st.__ds_total_records or 0) + (previous and 0 or 1)
    if totalBytes > 8 * 1024 * 1024 or totalRecords > 4096 then _err("job-local DataStore budget exceeded", 3) end
    if props.ClassName == "OrderedDataStore" and (_type(copied) ~= "number" or copied % 1 ~= 0) then
        _err("OrderedDataStore values must be finite integers", 3)
    end
    st.__ds_version = (st.__ds_version or 0) + 1
    local now = math.floor((st.virtual_time or 0) * 1000)
    local entry = {value = copied, version = "mock-" .. st.__ds_version, bytes = encodedBytes,
        created = previous and previous.created or now, updated = now}
    records[key] = entry
    st.__ds_total_bytes, st.__ds_total_records = totalBytes, totalRecords
    return entry
end
methods._ds_info = function(entry, expression)
    if not entry then return nil end
    local info = mkpx("DataStoreKeyInfo", false)
    st.propstore[info] = {ClassName = "DataStoreKeyInfo", Version = entry.version,
        CreatedTime = entry.created, UpdatedTime = entry.updated, __ds_info = true}
    if expression then st.reg[info] = expression end
    return info
end
methods.GetMetadata = function(self)
    local props = st.propstore[self]
    if props and props.__ds_info then return {} end
    _err("metadata is not implemented for this receiver", 2)
end
methods.GetUserIds = function(self)
    local props = st.propstore[self]
    if props and props.__ds_info then return {} end
    _err("user ID metadata is not implemented for this receiver", 2)
end
methods.SetAsync = function(self, key, value, userIds, options)
    if st.propstore[self] and st.propstore[self].__ms_records then return methods._ms_set(self, key, value, userIds, options) end
    local _, records = methods._ds_state(self)
    key = methods._ds_key(key)
    if value == nil then _err("SetAsync cannot store nil", 2) end
    if userIds ~= nil or options ~= nil then _err("DataStore metadata writes are not implemented locally", 2) end
    local entry = methods._ds_commit(self, key, value, records[key])
    out(string.format("%s:SetAsync(%s, %s)", st.reg[self] or "dataStore", q(key), ser(value)))
    return entry.version
end
methods._ds_get = function(self, key, options)
    local _, records = methods._ds_state(self)
    key = methods._ds_key(key)
    if options ~= nil then _err("DataStore read options are not implemented locally", 2) end
    local holder = mkpx("dataValue", false)
    local valueVar = mkvar(holder, "dataValue")
    local infoHolder = mkpx("keyInfo", false)
    local infoVar = mkvar(infoHolder, "keyInfo")
    out(string.format("local %s, %s = %s:GetAsync(%s)", valueVar, infoVar, st.reg[self] or "dataStore", q(key)))
    local entry = records[key]
    if not entry then return nil, nil end
    return methods._ds_copy(entry.value), methods._ds_info(entry, infoVar)
end
methods.RemoveAsync = function(self, key)
    if st.propstore[self] and st.propstore[self].__ms_queue then return methods._mq_remove(self, key) end
    if st.propstore[self] and st.propstore[self].__ms_records then return methods._ms_remove(self, key) end
    local _, records = methods._ds_state(self)
    key = methods._ds_key(key)
    local previous = records[key]
    records[key] = nil
    if previous then
        st.__ds_total_bytes = math.max(0, (st.__ds_total_bytes or 0) - previous.bytes)
        st.__ds_total_records = math.max(0, (st.__ds_total_records or 0) - 1)
    end
    out(string.format("%s:RemoveAsync(%s)", st.reg[self] or "dataStore", q(key)))
    if not previous then return nil, nil end
    return methods._ds_copy(previous.value), methods._ds_info(previous)
end
methods.UpdateAsync = function(self, key, transform, expiration)
    if st.propstore[self] and st.propstore[self].__ms_records then return methods._ms_update(self, key, transform, expiration) end
    local _, records = methods._ds_state(self)
    key = methods._ds_key(key)
    if _type(transform) ~= "function" then _err("UpdateAsync expects a function", 2) end
    local previous = records[key]
    local before
    if previous then before = methods._ds_copy(previous.value) end
    local info = methods._ds_info(previous)
    local holder = mkpx("updatedValue", false)
    local var = mkvar(holder, "updatedValue")
    out(string.format("local %s = %s:UpdateAsync(%s, function(oldValue, keyInfo)", var, st.reg[self] or "dataStore", q(key)))
    if info then st.reg[info] = "keyInfo" end
    st.ind += 1
    local thread = _cor.create(transform)
    local result = _pack(_cor.resume(thread, before, info))
    local yielded = _cor.status(thread) ~= "dead"
    if yielded and _cor.close then _pcall(_cor.close, thread) end
    if not result[1] or yielded then
        out("error(\"DataStore transform failed\")")
        st.ind -= 1; out("end)")
        if yielded then _err("DataStore transform cannot yield", 2) end
        _err(result[2], 0)
    end
    local value = result[2]
    out("return " .. ser(value))
    st.ind -= 1; out("end)")
    if result[3] ~= nil or result[4] ~= nil then _err("DataStore transform metadata writes are not implemented locally", 2) end
    if value == nil then return nil end
    local entry = methods._ds_commit(self, key, value, previous)
    return methods._ds_copy(entry.value), methods._ds_info(entry)
end
methods.IncrementAsync = function(self, key, delta, userIds, options)
    local _, records = methods._ds_state(self)
    key = methods._ds_key(key)
    delta = delta == nil and 1 or delta
    if _type(delta) ~= "number" or delta % 1 ~= 0 or delta == math.huge or delta == -math.huge then _err("increment must be a finite integer", 2) end
    if userIds ~= nil or options ~= nil then _err("DataStore metadata writes are not implemented locally", 2) end
    local previous = records[key]
    local before = 0
    if previous then before = previous.value end
    if _type(before) ~= "number" or before % 1 ~= 0 then _err("stored value is not an integer", 2) end
    local entry = methods._ds_commit(self, key, before + delta, previous)
    out(string.format("%s:IncrementAsync(%s, %s)", st.reg[self] or "dataStore", q(key), ser(delta)))
    return entry.value, methods._ds_info(entry)
end
methods.GetSortedAsync = function(self, ascending, pageSize, minimum, maximum)
    local props, records = methods._ds_state(self)
    if props.ClassName ~= "OrderedDataStore" then _err("GetSortedAsync expects OrderedDataStore", 2) end
    if _type(ascending) ~= "boolean" then _err("ascending must be a boolean", 2) end
    pageSize = pageSize == nil and 100 or pageSize
    if _type(pageSize) ~= "number" or pageSize % 1 ~= 0 or pageSize < 1 or pageSize > 100 then _err("invalid page size", 2) end
    if minimum ~= nil and (_type(minimum) ~= "number" or minimum ~= minimum) then _err("invalid minimum", 2) end
    if maximum ~= nil and (_type(maximum) ~= "number" or maximum ~= maximum) then _err("invalid maximum", 2) end
    if minimum ~= nil and maximum ~= nil and minimum > maximum then _err("invalid sorted range", 2) end
    local values = {}
    for key, entry in _pairs(records) do
        if (minimum == nil or entry.value >= minimum) and (maximum == nil or entry.value <= maximum) then
            table.insert(values, {key = key, value = entry.value})
        end
    end
    table.sort(values, function(a, b)
        if a.value == b.value then return a.key < b.key end
        if ascending then return a.value < b.value end
        return a.value > b.value
    end)
    local pages = mkpx("DataStorePages", false)
    local var = mkvar(pages, "dataPages")
    st.propstore[pages] = {ClassName = "DataStorePages", IsFinished = #values <= pageSize,
        __ds_pages = values, __ds_page_size = pageSize, __ds_page_start = 1}
    out(string.format("local %s = %s:GetSortedAsync(%s, %s, %s, %s)", var,
        st.reg[self] or "orderedStore", ser(ascending), ser(pageSize), ser(minimum), ser(maximum)))
    return pages
end
methods.GetCurrentPage = function(self)
    local props = st.propstore[self]
    if not props or not props.__ds_pages then _err("pages for this receiver are not implemented", 2) end
    local result = {}
    for i = props.__ds_page_start, math.min(#props.__ds_pages, props.__ds_page_start + props.__ds_page_size - 1) do
        if props.__ms_snapshot then
            local copy = methods._ds_copy(props.__ds_pages[i])
            table.insert(result, copy)
        else table.insert(result, table.clone(props.__ds_pages[i])) end
    end
    return result
end
methods.AdvanceToNextPageAsync = function(self)
    local props = st.propstore[self]
    if not props or not props.__ds_pages then _err("pages for this receiver are not implemented", 2) end
    if props.IsFinished then _err("no more pages", 2) end
    props.__ds_page_start += props.__ds_page_size
    props.IsFinished = props.__ds_page_start + props.__ds_page_size > #props.__ds_pages
    out(string.format("%s:AdvanceToNextPageAsync()", st.reg[self] or "dataPages"))
end
-- MemoryStore is a bounded, job-local simulation. Expiration is lazy and
-- uses virtual time; it does not contact Roblox or implement distributed CAS.
methods._ms_state = function(self)
    local props = st.propstore[self]
    if not props or not props.__ms_records then _err("expected a simulated MemoryStore map", 3) end
    methods._backend_note("MemoryStore")
    return props, props.__ms_records
end
methods._ms_open = function(self, name, kind)
    if _type(name) ~= "string" or #name == 0 or #name > 128 then _err("invalid local MemoryStore name", 3) end
    methods._backend_note("MemoryStore")
    local props = st.propstore[self]
    if not props or props.ClassName ~= "MemoryStoreService" then _err("expected MemoryStoreService", 3) end
    props.__ms_handles = props.__ms_handles or {}
    local key = kind .. ":" .. name
    if not props.__ms_handles[key] then
        local object = mkpx(kind, false)
        st.propstore[object] = {ClassName = kind, Name = name, __ms_records = {}}
        props.__ms_handles[key] = object
    end
    return props.__ms_handles[key]
end
methods.GetHashMap = function(self, name)
    local object = methods._ms_open(self, name, "MemoryStoreHashMap")
    local var = mkvar(object, "hashMap")
    out(string.format("local %s = %s:GetHashMap(%s)", var, st.reg[self] or "MemoryStoreService", q(name)))
    return object
end
methods.GetSortedMap = function(self, name)
    local object = methods._ms_open(self, name, "MemoryStoreSortedMap")
    local var = mkvar(object, "sortedMap")
    out(string.format("local %s = %s:GetSortedMap(%s)", var, st.reg[self] or "MemoryStoreService", q(name)))
    return object
end
methods._ms_key = function(key)
    if _type(key) ~= "string" or #key == 0 or #key > 128 then _err("invalid local MemoryStore key", 3) end
    return key
end
methods._ms_ttl = function(expiration)
    if _type(expiration) ~= "number" or expiration ~= expiration or expiration % 1 ~= 0
        or expiration < 0 or expiration > 3888000 then _err("invalid MemoryStore expiration", 3) end
    return expiration
end
methods._ms_sort_key = function(value)
    if value == nil or _type(value) == "string" then return end
    if _type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then return end
    _err("sort key must be nil, a finite number, or a string", 3)
end
methods._ms_drop = function(records, key)
    local entry = records[key]
    if entry then
        records[key] = nil
        st.__ms_total_bytes = math.max(0, (st.__ms_total_bytes or 0) - entry.bytes)
        st.__ms_total_records = math.max(0, (st.__ms_total_records or 0) - 1)
    end
end
methods._ms_expire = function(records)
    local now = st.virtual_time or 0
    local expired = {}
    for key, entry in _pairs(records) do if entry.expires <= now then table.insert(expired, key) end end
    for _, key in _ipairs(expired) do methods._ms_drop(records, key) end
end
methods._ms_put = function(self, key, value, expiration, sortKey)
    local props, records = methods._ms_state(self)
    key = methods._ms_key(key)
    methods._ms_ttl(expiration)
    if value == nil then _err("MemoryStore cannot store nil", 3) end
    if props.ClassName == "MemoryStoreHashMap" and sortKey ~= nil then _err("hash maps do not have sort keys", 3) end
    methods._ms_sort_key(sortKey)
    local copied, bytes = methods._ds_copy(value)
    if _type(sortKey) == "string" then bytes += #sortKey end
    if bytes > 32768 then _err("local MemoryStore item exceeds 32 KiB", 3) end
    methods._ms_expire(records)
    local previous = records[key]
    local totalBytes = (st.__ms_total_bytes or 0) - (previous and previous.bytes or 0) + bytes
    local totalRecords = (st.__ms_total_records or 0) + (previous and 0 or 1)
    if totalBytes > 8 * 1024 * 1024 or totalRecords > 4096 then _err("job-local MemoryStore budget exceeded", 3) end
    local entry = {value = copied, sortKey = sortKey, expires = (st.virtual_time or 0) + expiration, bytes = bytes}
    records[key] = entry
    st.__ms_total_bytes, st.__ms_total_records = totalBytes, totalRecords
    return entry, previous ~= nil
end
methods._ms_set = function(self, key, value, expiration, sortKey)
    local _, overwritten = methods._ms_put(self, key, value, expiration, sortKey)
    out(string.format("%s:SetAsync(%s, %s, %s, %s)", st.reg[self] or "memoryMap", q(key), ser(value), ser(expiration), ser(sortKey)))
    return overwritten
end
methods._ms_get = function(self, key)
    local props, records = methods._ms_state(self)
    key = methods._ms_key(key)
    methods._ms_expire(records)
    local holder = mkpx("memoryValue", false)
    local var = mkvar(holder, "memoryValue")
    out(string.format("local %s = %s:GetAsync(%s)", var, st.reg[self] or "memoryMap", q(key)))
    local entry = records[key]
    if props.ClassName == "MemoryStoreHashMap" then
        if not entry then return nil end
        local value = methods._ds_copy(entry.value)
        return value
    end
    if not entry then return nil, nil end
    return methods._ds_copy(entry.value), entry.sortKey
end
methods._ms_remove = function(self, key)
    local _, records = methods._ms_state(self)
    key = methods._ms_key(key)
    methods._ms_expire(records)
    methods._ms_drop(records, key)
    out(string.format("%s:RemoveAsync(%s)", st.reg[self] or "memoryMap", q(key)))
end
methods._ms_update = function(self, key, transform, expiration)
    local props, records = methods._ms_state(self)
    key = methods._ms_key(key)
    methods._ms_ttl(expiration)
    if _type(transform) ~= "function" then _err("MemoryStore update expects a function", 3) end
    methods._ms_expire(records)
    local previous, before, sortKey = records[key], nil, nil
    if previous then before = methods._ds_copy(previous.value); sortKey = previous.sortKey end
    local holder = mkpx("memoryUpdated", false)
    local var = mkvar(holder, "memoryUpdated")
    out(string.format("local %s = %s:UpdateAsync(%s, function(oldValue, oldSortKey)", var, st.reg[self] or "memoryMap", q(key)))
    st.ind += 1
    local thread = _cor.create(transform)
    local result
    if props.ClassName == "MemoryStoreHashMap" then result = _pack(_cor.resume(thread, before))
    else result = _pack(_cor.resume(thread, before, sortKey)) end
    local yielded = _cor.status(thread) ~= "dead"
    if yielded and _cor.close then _pcall(_cor.close, thread) end
    if not result[1] or yielded then
        out("error(\"MemoryStore transform failed\")")
        st.ind -= 1; out("end, " .. ser(expiration) .. ")")
        if yielded then _err("MemoryStore transform cannot yield", 3) end
        _err(result[2], 0)
    end
    local value, newSortKey = result[2], result[3]
    out("return " .. ser(value, 1) .. ", " .. ser(newSortKey, 1))
    st.ind -= 1; out("end, " .. ser(expiration) .. ")")
    if value == nil then
        if props.ClassName == "MemoryStoreHashMap" then return nil end
        return nil, nil
    end
    if props.ClassName == "MemoryStoreHashMap" then newSortKey = nil end
    local entry = methods._ms_put(self, key, value, expiration, newSortKey)
    local copy = methods._ds_copy(entry.value)
    if props.ClassName == "MemoryStoreHashMap" then return copy end
    return copy, entry.sortKey
end
methods._ms_compare = function(a, b)
    local function rank(value)
        if _type(value) == "number" then return 1 end
        if _type(value) == "string" then return 2 end
        return 3
    end
    local ar, br = rank(a.sortKey), rank(b.sortKey)
    if ar ~= br then return ar < br and -1 or 1 end
    if a.sortKey ~= b.sortKey then return a.sortKey < b.sortKey and -1 or 1 end
    if a.key == b.key then return 0 end
    return a.key < b.key and -1 or 1
end
methods._ms_bound = function(bound)
    if bound == nil then return end
    if _type(bound) ~= "table" or isproxy(bound) then _err("MemoryStore bounds must be tables", 3) end
    if bound.key == nil and bound.sortKey == nil then _err("empty MemoryStore bound", 3) end
    if bound.key ~= nil then methods._ms_key(bound.key) end
    methods._ms_sort_key(bound.sortKey)
end
methods.GetRangeAsync = function(self, direction, count, lower, upper)
    local props, records = methods._ms_state(self)
    if props.ClassName ~= "MemoryStoreSortedMap" then _err("expected MemoryStoreSortedMap", 2) end
    if direction ~= Enum.SortDirection.Ascending and direction ~= Enum.SortDirection.Descending then _err("invalid sort direction", 2) end
    if _type(count) ~= "number" or count % 1 ~= 0 or count < 1 or count > 200 then _err("invalid range count", 2) end
    methods._ms_bound(lower); methods._ms_bound(upper)
    methods._ms_expire(records)
    local function compareBound(item, bound)
        if bound.key ~= nil then return methods._ms_compare(item, bound) end
        -- Sort-key-only bounds exclude the entire group of tied sort keys.
        local fake = {key = item.key, sortKey = bound.sortKey}
        return methods._ms_compare(item, fake)
    end
    local items = {}
    for key, entry in _pairs(records) do
        local item = {key = key, value = entry.value, sortKey = entry.sortKey}
        if (not lower or compareBound(item, lower) > 0) and (not upper or compareBound(item, upper) < 0) then
            table.insert(items, item)
        end
    end
    local ascending = direction == Enum.SortDirection.Ascending
    table.sort(items, function(a,b)
        local order = methods._ms_compare(a,b)
        if ascending then return order < 0 end
        return order > 0
    end)
    local result = {}
    for i = 1, math.min(count, #items) do
        local item = items[i]
        local copied = methods._ds_copy(item.value)
        result[i] = {key = item.key, value = copied, sortKey = item.sortKey}
    end
    local var = mkvar(result, "memoryRange")
    out(string.format("local %s = %s:GetRangeAsync(%s, %s, %s, %s)", var,
        st.reg[self] or "sortedMap", ser(direction), ser(count), ser(lower), ser(upper)))
    return result
end
methods.GetSizeAsync = function(self, excludeInvisible)
    if st.propstore[self] and st.propstore[self].__ms_queue then return methods._mq_size(self, excludeInvisible) end
    local props, records = methods._ms_state(self)
    if props.ClassName ~= "MemoryStoreSortedMap" then _err("expected MemoryStoreSortedMap", 2) end
    methods._ms_expire(records)
    local count = 0
    for _ in _pairs(records) do count += 1 end
    out(string.format("local memorySize = %s:GetSizeAsync()", st.reg[self] or "sortedMap"))
    return count
end
methods.ListItemsAsync = function(self, count)
    local props, records = methods._ms_state(self)
    if props.ClassName ~= "MemoryStoreHashMap" then _err("expected MemoryStoreHashMap", 2) end
    if _type(count) ~= "number" or count % 1 ~= 0 or count < 1 or count > 200 then _err("invalid page size", 2) end
    methods._ms_expire(records)
    local items = {}
    for key, entry in _pairs(records) do
        local copy = methods._ds_copy(entry.value)
        table.insert(items, {key = key, value = copy})
    end
    -- Deterministic local order, not an ordering guarantee for live hash maps.
    table.sort(items, function(a,b) return a.key < b.key end)
    local pages = mkpx("MemoryStoreHashMapPages", false)
    local var = mkvar(pages, "memoryPages")
    st.propstore[pages] = {ClassName = "MemoryStoreHashMapPages", IsFinished = #items <= count,
        __ds_pages = items, __ds_page_size = count, __ds_page_start = 1, __ms_snapshot = true}
    out(string.format("local %s = %s:ListItemsAsync(%s)", var, st.reg[self] or "hashMap", ser(count)))
    return pages
end
-- Local priority queues. Receipts and timers are simulation-only, not backend IDs.
methods._mq_state = function(self)
    local props = st.propstore[self]
    if not props or not props.__ms_queue then _err("expected a simulated MemoryStoreQueue", 3) end
    methods._backend_note("MemoryStore")
    return props, props.__ms_queue
end
methods.GetQueue = function(self, name, invisibilityTimeout)
    if invisibilityTimeout == nil then invisibilityTimeout = 30 end
    methods._ms_ttl(invisibilityTimeout)
    if _type(name) ~= "string" or #name == 0 or #name > 128 then _err("invalid local MemoryStore queue name", 2) end
    local props = st.propstore[self]
    if not props or props.ClassName ~= "MemoryStoreService" then _err("expected MemoryStoreService", 2) end
    methods._backend_note("MemoryStore")
    props.__ms_queues = props.__ms_queues or {}
    local queue = props.__ms_queues[name]
    if not queue then
        if (st.__ms_queue_handle_count or 0) >= 256 then _err("local queue handle limit exceeded", 2) end
        queue = {items = {}, batches = {}, handles = {}, sequence = 0}
        props.__ms_queues[name] = queue
    end
    local object = queue.handles[invisibilityTimeout]
    if not object then
        if (st.__ms_queue_handle_count or 0) >= 256 then _err("local queue handle limit exceeded", 2) end
        st.__ms_queue_handle_count = (st.__ms_queue_handle_count or 0) + 1
        object = mkpx("MemoryStoreQueue", false)
        st.propstore[object] = {ClassName = "MemoryStoreQueue", Name = name,
            __ms_queue = queue, __ms_invisibility = invisibilityTimeout}
        queue.handles[invisibilityTimeout] = object
    end
    local var = mkvar(object, "memoryQueue")
    out(string.format("local %s = %s:GetQueue(%s, %s)", var, st.reg[self] or "MemoryStoreService", q(name), ser(invisibilityTimeout)))
    return object
end
methods._mq_prune = function(queue)
    local now = st.virtual_time or 0
    methods._ms_expire(queue.items)
    for id, batch in _pairs(queue.batches) do
        if batch.expires <= now then queue.batches[id] = nil
        else
            local live = {}
            for _, entry in _ipairs(batch.items) do
                if queue.items[entry.sequence] == entry and entry.receipt == id then table.insert(live, entry) end
            end
            if #live == 0 then queue.batches[id] = nil else batch.items = live end
        end
    end
end
methods.AddAsync = function(self, value, expiration, priority)
    local _, queue = methods._mq_state(self)
    methods._ms_ttl(expiration)
    if priority == nil then priority = 0 end
    if _type(priority) ~= "number" or priority ~= priority or priority == math.huge or priority == -math.huge then
        _err("queue priority must be a finite number", 2)
    end
    if value == nil then _err("MemoryStoreQueue cannot store nil", 2) end
    local copied, bytes = methods._ds_copy(value)
    if bytes > 32768 then _err("local MemoryStore queue item exceeds 32 KiB", 2) end
    methods._mq_prune(queue)
    local totalBytes = (st.__ms_total_bytes or 0) + bytes
    local totalRecords = (st.__ms_total_records or 0) + 1
    if totalBytes > 8 * 1024 * 1024 or totalRecords > 4096 then _err("job-local MemoryStore budget exceeded", 2) end
    queue.sequence += 1
    queue.items[queue.sequence] = {value = copied, bytes = bytes, priority = priority,
        sequence = queue.sequence, expires = (st.virtual_time or 0) + expiration, visibleAt = 0}
    st.__ms_total_bytes, st.__ms_total_records = totalBytes, totalRecords
    out(string.format("%s:AddAsync(%s, %s, %s)", st.reg[self] or "memoryQueue", ser(value), ser(expiration), ser(priority)))
end
methods._mq_size = function(self, excludeInvisible)
    local _, queue = methods._mq_state(self)
    if excludeInvisible == nil then excludeInvisible = false end
    if _type(excludeInvisible) ~= "boolean" then _err("excludeInvisible must be a boolean", 3) end
    methods._mq_prune(queue)
    local count = 0
    for _, entry in _pairs(queue.items) do
        if not excludeInvisible or entry.visibleAt <= (st.virtual_time or 0) then count += 1 end
    end
    out(string.format("local queueSize = %s:GetSizeAsync(%s)", st.reg[self] or "memoryQueue", ser(excludeInvisible)))
    return count
end
methods.ReadAsync = function(self, count, allOrNothing, waitTimeout)
    local props, queue = methods._mq_state(self)
    if _type(count) ~= "number" or count % 1 ~= 0 or count < 1 or count > 100 then _err("queue count must be 1..100", 2) end
    if allOrNothing == nil then allOrNothing = false end
    if _type(allOrNothing) ~= "boolean" then _err("allOrNothing must be a boolean", 2) end
    if waitTimeout == nil then waitTimeout = -1 end
    if _type(waitTimeout) ~= "number" or waitTimeout ~= waitTimeout or waitTimeout == math.huge
        or (waitTimeout < 0 and waitTimeout ~= -1) or waitTimeout > 60 then
        _err("local queue waitTimeout must be -1 or 0..60 seconds", 2)
    end
    local result = {}
    local resultVar = mkvar(result, "queueItems")
    local receiptHolder = mkpx("queueReceipt", false)
    local receiptVar = mkvar(receiptHolder, "queueReceipt")
    out(string.format("local %s, %s = %s:ReadAsync(%s, %s, %s)", resultVar, receiptVar,
        st.reg[self] or "memoryQueue", ser(count), ser(allOrNothing), ser(waitTimeout)))
    local started = st.virtual_time or 0
    local candidates
    while true do
        methods._mq_prune(queue)
        candidates = {}
        for _, entry in _pairs(queue.items) do
            if entry.visibleAt <= (st.virtual_time or 0) then table.insert(candidates, entry) end
        end
        if #candidates >= count or (not allOrNothing and #candidates > 0) then break end
        if waitTimeout == 0 or (waitTimeout > 0 and (st.virtual_time or 0) - started >= waitTimeout) then
            return result, nil
        end
        if waitTimeout == -1 then
            _err("unbounded MemoryStoreQueue wait is not implemented locally; pass a finite waitTimeout", 2)
        end
        if not st._scheduler_running then _err("queue waits require the virtual scheduler", 2) end
        _cor.yield("wait", math.min(2, waitTimeout - ((st.virtual_time or 0) - started)))
    end
    table.sort(candidates, function(a, b)
        if a.priority ~= b.priority then return a.priority > b.priority end
        return a.sequence < b.sequence
    end)
    st.__ms_receipt_sequence = (st.__ms_receipt_sequence or 0) + 1
    local id = "mock-queue-receipt-" .. st.__ms_receipt_sequence
    local batch = {items = {}, expires = (st.virtual_time or 0) + props.__ms_invisibility, var = receiptVar}
    -- Copy every value before reserving anything: failed reads cannot hide items.
    for i = 1, math.min(count, #candidates) do
        local copied = methods._ds_copy(candidates[i].value)
        result[i] = copied
        batch.items[i] = candidates[i]
    end
    for _, entry in _ipairs(batch.items) do entry.visibleAt = batch.expires; entry.receipt = id end
    if props.__ms_invisibility > 0 then queue.batches[id] = batch end
    return result, id
end
methods._mq_remove = function(self, id)
    local _, queue = methods._mq_state(self)
    if _type(id) ~= "string" then _err("queue receipt must be a string", 3) end
    methods._mq_prune(queue)
    local batch = queue.batches[id]
    out(string.format("%s:RemoveAsync(%s)", st.reg[self] or "memoryQueue", batch and batch.var or q(id)))
    if not batch then return end
    queue.batches[id] = nil
    for _, entry in _ipairs(batch.items) do
        if queue.items[entry.sequence] == entry and entry.receipt == id then
            methods._ms_drop(queue.items, entry.sequence)
        end
    end
end
-- Team/player queries use the represented Instance graph, never fabricate users.
methods._player_list = function(service)
    if not st.propstore[service] or st.propstore[service].ClassName ~= "Players" then _err("expected Players", 3) end
    local result = {}
    for _, child in _ipairs(get_children_of(service)) do
        if st.propstore[child] and st.propstore[child].ClassName == "Player" then table.insert(result, child) end
    end
    return result
end
methods.GetTeams = function(self)
    if not st.propstore[self] or st.propstore[self].ClassName ~= "Teams" then _err("expected Teams", 2) end
    local result = {}
    for _, child in _ipairs(get_children_of(self)) do
        if st.propstore[child] and st.propstore[child].ClassName == "Team" then table.insert(result, child) end
    end
    local var = mkvar(result, "teams")
    out(string.format("local %s = %s:GetTeams()", var, st.reg[self] or "Teams"))
    return result
end
methods._team_active = function(player)
    local props = st.propstore[player]
    if not props or props.ClassName ~= "Player" or props.__destroyed or props.Neutral ~= false then return nil end
    local parent, team = st.parentmap[player], props.Team
    if not parent or not st.propstore[parent] or st.propstore[parent].ClassName ~= "Players" then return nil end
    local teamProps = team and st.propstore[team]
    local teamParent = team and st.parentmap[team]
    if not teamProps or teamProps.__destroyed or not teamParent or not st.propstore[teamParent]
        or st.propstore[teamParent].ClassName ~= "Teams" then return nil end
    return team
end
methods._team_transition = function(player, before)
    local after = methods._team_active(player)
    if before ~= after then
        if before then methods._cached_event(before, "PlayerRemoved", player) end
        if after and methods._team_active(player) == after then methods._cached_event(after, "PlayerAdded", player) end
    end
end
methods._player_team_write = function(player, key, value)
    local props = st.propstore[player]
    local before = methods._team_active(player)
    local oldTeam, oldNeutral, oldColor = props.Team, props.Neutral ~= false, props.TeamColor or BrickColor.new("White")
    if key == "Team" then
        if value ~= nil and (not isproxy(value) or not st.propstore[value] or st.propstore[value].ClassName ~= "Team" or st.propstore[value].__destroyed) then
            _err("Player.Team expects a live Team or nil", 3)
        end
        props.Team, props.Neutral = value, value == nil
        if value then props.TeamColor = value.TeamColor end
    elseif key == "Neutral" then
        if _type(value) ~= "boolean" then _err("Neutral expects a boolean", 3) end
        props.Neutral = value
    else
        if typeof(value) ~= "BrickColor" then _err("TeamColor expects BrickColor", 3) end
        local chosen
        local teams = st.services and st.services.Teams
        if teams then
            for _, team in _ipairs(get_children_of(teams)) do
                if st.propstore[team].ClassName == "Team" and team.TeamColor == value then chosen = team; break end
            end
        end
        props.TeamColor, props.Team, props.Neutral = value, chosen, chosen == nil
    end
    out(string.format("%s.%s = %s", st.reg[player] or "player", key, ser(value)))
    local changes = {Team = oldTeam ~= props.Team, Neutral = oldNeutral ~= (props.Neutral ~= false),
        TeamColor = oldColor ~= (props.TeamColor or BrickColor.new("White"))}
    for _, property in _ipairs({"Team", "TeamColor", "Neutral"}) do
        if changes[property] then
            local signals = props.__property_signals
            if signals then methods._emit_signal(signals[property]) end
            methods._cached_event(player, "Changed", property)
        end
    end
    methods._team_transition(player, before)
end
methods.GetPlayers = function(self)
    local props, result = st.propstore[self], {}
    if props and props.ClassName == "Players" then result = methods._player_list(self)
    elseif props and props.ClassName == "Team" then
        local players = st.services and st.services.Players
        if players then
            for _, player in _ipairs(methods._player_list(players)) do
                if methods._team_active(player) == self then table.insert(result, player) end
            end
        end
    else _err("expected Players or Team", 2) end
    local var = mkvar(result, "players")
    out(string.format("local %s = %s:GetPlayers()", var, st.reg[self] or "Players"))
    return result
end
methods.GetPlayerByUserId = function(self, id)
    if _type(id) ~= "number" or id ~= id or id % 1 ~= 0 then _err("user ID must be an integer", 2) end
    local players = methods._player_list(self)
    out(string.format("local player = %s:GetPlayerByUserId(%s)", st.reg[self] or "Players", ser(id)))
    for _, player in _ipairs(players) do if player.UserId == id then return player end end
    return nil
end
methods.GetPlayerFromCharacter = function(self, character)
    local players = methods._player_list(self)
    if not isproxy(character) or not st.propstore[character] or not methods.IsA(character, "Model") then
        _err("character must be a Model", 2)
    end
    out(string.format("local player = %s:GetPlayerFromCharacter(%s)", st.reg[self] or "Players", ser(character)))
    for _, player in _ipairs(players) do
        if st.propstore[player].Character == character then return player end
    end
    return nil
end
-- Deterministic single-job messaging, not delivery to Roblox servers.
methods._message_state = function(self, topic)
    local props = st.propstore[self]
    if not props or props.ClassName ~= "MessagingService" then _err("expected MessagingService", 3) end
    if _type(topic) ~= "string" or #topic == 0 or #topic > 80 or not utf8.len(topic) then
        _err("local message topic must be 1..80 UTF-8 bytes", 3)
    end
    methods._backend_note("MessagingService")
    props.__messages = props.__messages or {subscriptions = {}, pending = {}, publishes = 0, deliveries = 0, epoch = os.time()}
    return props.__messages
end
methods._message_prune = function(state)
    for i = #state.subscriptions, 1, -1 do
        local entry = state.subscriptions[i]
        if not st.propstore[entry.connection] or not st.propstore[entry.connection].Connected then
            table.remove(state.subscriptions, i)
        end
    end
end
methods.SubscribeAsync = function(self, topic, callback)
    local state = methods._message_state(self, topic)
    if _type(callback) ~= "function" then _err("message callback must be a function", 2) end
    methods._message_prune(state)
    if #state.subscriptions >= 128 then _err("local messaging subscription limit exceeded", 2) end
    local connection = mkpx("messageConnection", false)
    rawset(connection, "__connection", true)
    st.propstore[connection] = {Connected = true}
    local var = mkvar(connection, "messageConnection")
    table.insert(state.subscriptions, {topic = topic, callback = callback, connection = connection})
    out(string.format("local %s = %s:SubscribeAsync(%s, %s)", var,
        st.reg[self] or "MessagingService", q(topic), ser(callback, 1)))
    return connection
end
methods.PublishAsync = function(self, topic, value)
    local state = methods._message_state(self, topic)
    if value == nil then _err("nil messages are not supported by the local model", 2) end
    local copy, bytes = methods._ds_copy(value)
    if bytes > 1024 then _err("local message exceeds 1024 serialized bytes", 2) end
    methods._message_prune(state)
    if state.publishes >= 1024 or #state.pending >= 128 then _err("local messaging publish limit exceeded", 2) end
    local recipients = {}
    for _, entry in _ipairs(state.subscriptions) do
        if entry.topic == topic then table.insert(recipients, entry) end
    end
    state.publishes += 1
    table.insert(state.pending, {value = copy, recipients = recipients, sent = state.epoch + math.floor(st.virtual_time or 0)})
    out(string.format("%s:PublishAsync(%s, %s)", st.reg[self] or "MessagingService", q(topic), ser(value)))
    if state.dispatching then return end
    state.dispatching = true
    while #state.pending > 0 do
        local message = table.remove(state.pending, 1)
        for _, entry in _ipairs(message.recipients) do
            local props = st.propstore[entry.connection]
            if props and props.Connected then
                if state.deliveries >= 4096 then
                    state.pending = {}; state.dispatching = false
                    _err("local messaging delivery limit exceeded", 2)
                end
                state.deliveries += 1
                local data = methods._ds_copy(message.value)
                local thread = _cor.create(entry.callback)
                local result = _pack(_cor.resume(thread, {Data = data, Sent = message.sent}))
                local yielded = _cor.status(thread) ~= "dead"
                if yielded and _cor.close then _pcall(_cor.close, thread) end
                if not result[1] or yielded then
                    _print("SIGNAL CALLBACK ERROR: local message callback failed or yielded; trace is incomplete")
                end
            end
        end
    end
    state.dispatching = false
end
methods.GetLogHistory = function(self)
    local pn = st.reg[self] or "LogService"
    local r = mkpx("logs", false)
    local v = mkvar(r, "logs")
    out(string.format("local %s = %s:GetLogHistory()", v, pn))
    return {}
end
methods.GetNameFromUserIdAsync = function(self, id)
    local pn = st.reg[self] or "Players"
    local r = mkpx("PlayerName", false)
    local v = mkvar(r, "playerName")
    st.reg[r] = '"Player"'
    out(
        string.format(
            "local %s = %s:GetNameFromUserIdAsync(%s)",
            v,
            pn,
            ser(id)
        )
    )
    return r
end
methods.GetUserIdFromNameAsync = function(self, name)
    local pn = st.reg[self] or "Players"
    out(
        string.format(
            "local userId = %s:GetUserIdFromNameAsync(%s)",
            pn,
            q(safestr(name))
        )
    )
    return 123456789
end
methods.RequestAsync = function(self, requestDict)
    local pn = st.reg[self] or "HttpService"
    local r = mkpx("HttpResponse", false)
    local v = mkvar(r, "httpResp")
    local url = ""
    if _type(requestDict) == "table" and requestDict.Url then
        url = safestr(requestDict.Url)
    elseif isproxy(requestDict) then
        url = st.reg[requestDict] or ""
    end
    out(string.format('local %s = %s:RequestAsync({Url = "%s"})', v, pn, url))
    st.propstore[r] = {
        Success = true,
        StatusCode = 200,
        StatusMessage = "OK",
        Headers = {},
        Body = "{}",
    }
    local response = request({Url=url,
        Method=_type(requestDict) == "table" and requestDict.Method or "GET",
        Body=_type(requestDict) == "table" and requestDict.Body or nil,
        _CatlogWrapped=true})
    st.propstore[r].Body = response.Body
    st.propstore[r].StatusCode = response.StatusCode
    st.propstore[r].StatusMessage = response.StatusMessage
    st.propstore[r].Success = response.Success
    st.propstore[r].Headers = response.Headers
    return r
end
methods.GetAsync = function(self, url, nocache, headers)
    if st.propstore[self] and st.propstore[self].__ms_records then return methods._ms_get(self, url) end
    if st.propstore[self] and st.propstore[self].__ds_records then
        return methods._ds_get(self, url, nocache)
    end
    local pn = st.reg[self] or "HttpService"
    local r = mkpx("GetResult", false)
    local v = mkvar(r, "getResult")
    out(string.format('local %s = %s:GetAsync("%s")', v, pn, safestr(url)))
    st.reg[r] = v
    local response = request({Url=safestr(url), Method="GET", _CatlogWrapped=true})
    if response.Success then return response.Body end
    error("GetAsync failed: " .. _tostring(response.StatusMessage), 2)
end
methods.PostAsync = function(self, url, data, contentType, compress, headers)
    local pn = st.reg[self] or "HttpService"
    local r = mkpx("PostResult", false)
    local v = mkvar(r, "postResult")
    out(
        string.format(
            'local %s = %s:PostAsync("%s", %s)',
            v,
            pn,
            safestr(url),
            ser(data)
        )
    )
    st.reg[r] = v
    return r
end
methods.GetSecret = function(self, key)
    local pn = st.reg[self] or "HttpService"
    error(pn .. ':GetSecret("' .. safestr(key) .. '") - Secret does not exist')
end
methods.GenerateGUID = function(self, wrap)
    if wrap == nil then wrap = true end
    if _type(wrap) ~= "boolean" then _err("GenerateGUID expects a boolean", 2) end
    out(string.format("%s:GenerateGUID(%s)", st.reg[self] or "HttpService", ser(wrap)))
    -- UUID v4 representation using the runtime PRNG, not a cryptographic
    -- entropy guarantee. Used for inspection, not authentication tokens.
    local nibbles = {}
    for i = 1, 32 do nibbles[i] = string.format("%x", math.random(0, 15)) end
    nibbles[13] = "4"
    nibbles[17] = string.format("%x", math.random(8, 11))
    local raw = table.concat(nibbles)
    local guid = raw:sub(1,8) .. "-" .. raw:sub(9,12) .. "-" .. raw:sub(13,16)
        .. "-" .. raw:sub(17,20) .. "-" .. raw:sub(21,32)
    return wrap and ("{" .. guid .. "}") or guid
end
methods._json_validate = function(value)
    local active, count, bytes = {}, 0, 0
    local function visit(v, depth)
        count += 1
        if count > 100000 or depth > 64 then _err("JSON value exceeds local traversal limits", 3) end
        local kind = _type(v)
        if kind == "string" then
            bytes += #v
            if bytes > 8 * 1024 * 1024 then _err("JSON strings exceed local aggregate limit", 3) end
            return
        end
        if kind == "nil" or kind == "number" or kind == "boolean" then return end
        if kind ~= "table" or isproxy(v) then _err("value type is not supported by the local JSON serializer", 3) end
        if active[v] then _err("cyclic JSON tables are not supported", 3) end
        active[v] = true
        for key, child in _pairs(v) do
            if _type(key) ~= "number" and _type(key) ~= "string" then _err("unsupported local JSON key type", 3) end
            visit(key, depth + 1)
            visit(child, depth + 1)
        end
        active[v] = nil
    end
    visit(value, 0)
end
methods.JSONEncode = function(self, value)
    methods._json_validate(value)
    out(string.format("%s:JSONEncode(%s)", st.reg[self] or "HttpService", ser(value)))
    local ok, encoded = _pcall(serde.encode, "json", value)
    if not ok then _err("JSONEncode cannot serialize the provided value", 2) end
    return encoded
end
methods.JSONDecode = function(self, text)
    if _type(text) ~= "string" then _err("JSONDecode expects a string", 2) end
    local silent = st._silent_json
    st._silent_json = false
    if not silent then out(string.format("%s:JSONDecode(%s)", st.reg[self] or "HttpService", q(text))) end
    local ok, value = _pcall(serde.decode, "json", text)
    if not ok then _err("invalid JSON input", 2) end
    return value
end
methods.GetEnumItems = function(self)
    local pn = st.reg[self] or "Enum"
    local r = {}
    for i = 1, 3 do
        local item = mkpx(pn .. "Item" .. i, false)
        st.reg[item] = pn .. ".Item" .. i
        table.insert(r, item)
    end
    return r
end
methods.GetEnums = function(self)
    local pn = st.reg[self] or "Enum"
    local r = mkpx("enums", false)
    local v = mkvar(r, "enums")
    out(string.format("local %s = %s:GetEnums()", v, pn))
    local items = {}
    for _, ename in _ipairs(all_enums) do
        local ei = Enum[ename]
        table.insert(items, ei)
    end
    return items
end
-- With no simulated keyboard, no keys are pressed. This is not real input.
methods.GetKeysPressed = function(self)
    out(string.format("local keys = %s:GetKeysPressed()", st.reg[self] or "UserInputService"))
    return {}
end
methods.GetWaypoints = function(self)
    if not (st.propstore[self] and st.propstore[self].ClassName == "Path") then
        _err("GetWaypoints expects a Path")
    end
    out(string.format("local waypoints = %s:GetWaypoints()", st.reg[self] or "Path"))
    return {}
end
methods.CreatePath = function(self, params)
    if params ~= nil and _type(params) ~= "table" then _err("path parameters must be a table", 2) end
    local obj = mkpx("Path", false)
    local v = mkvar(obj, "Path")
    local pn = st.reg[self] or "PathfindingService"
    out(string.format("local %s = %s:CreatePath(%s)", v, pn, params and ser(params) or ""))
    st.propstore[obj] = { ClassName = "Path", Name = "Path", Status = Enum.PathStatus.NoPath }
    return obj
end
-- Binding state only: no keyboard/touch delivery is invented by the logger.
methods._cas_state = function(self)
    local props = st.propstore[self]
    if not props or props.ClassName ~= "ContextActionService" then _err("expected ContextActionService", 3) end
    props.__cas_bindings = props.__cas_bindings or {}
    return props, props.__cas_bindings
end
methods._cas_name = function(name)
    if _type(name) ~= "string" then _err("action name must be a string", 3) end
end
methods._cas_info = function(binding)
    if not binding then return {} end
    return {stackOrder = binding.stackOrder, priorityLevel = binding.priorityLevel,
        createTouchButton = binding.createTouchButton, inputTypes = table.clone(binding.inputTypes),
        description = binding.description}
end
methods._cas_bind = function(self, method, name, fn, touch, priority, ...)
    local props, bindings = methods._cas_state(self)
    methods._cas_name(name)
    if _type(fn) ~= "function" then _err("action callback must be a function", 3) end
    if _type(touch) ~= "boolean" then _err("createTouchButton must be a boolean", 3) end
    if _type(priority) ~= "number" or priority ~= priority or priority % 1 ~= 0
        or math.abs(priority) > 2147483647 then _err("invalid action priority", 3) end
    local inputs = _pack(...)
    if inputs.n > 64 then _err("too many local action input types", 3) end
    for i = 1, inputs.n do
        local value = inputs[i]
        if typeof(value) ~= "EnumItem" or (value.EnumType ~= Enum.KeyCode and value.EnumType ~= Enum.UserInputType) then
            _err("action inputs must be KeyCode or UserInputType items", 3)
        end
    end
    local count = 0
    for _ in _pairs(bindings) do count += 1 end
    if not bindings[name] and count >= 512 then _err("local action binding limit exceeded", 3) end
    props.__cas_order = (props.__cas_order or 0) + 1
    local inputTypes = {}
    for i = 1, inputs.n do inputTypes[i] = inputs[i] end
    bindings[name] = {callback = fn, stackOrder = props.__cas_order, priorityLevel = priority,
        createTouchButton = touch, inputTypes = inputTypes}
    local args = {q(name), ser(fn, 1), ser(touch)}
    if method == "BindActionAtPriority" then table.insert(args, ser(priority)) end
    for _, value in _ipairs(inputTypes) do table.insert(args, ser(value)) end
    out(string.format("%s:%s(%s)", st.reg[self] or "ContextActionService", method, table.concat(args, ", ")))
end
methods.BindAction = function(self, name, fn, touch, ...)
    return methods._cas_bind(self, "BindAction", name, fn, touch, 2000, ...)
end
methods.BindActionAtPriority = function(self, name, fn, touch, priority, ...)
    return methods._cas_bind(self, "BindActionAtPriority", name, fn, touch, priority, ...)
end
methods.BindActionToInputTypes = function(self, name, fn, touch, ...)
    return methods._cas_bind(self, "BindActionToInputTypes", name, fn, touch, 2000, ...)
end
methods.UnbindAction = function(self, name)
    local _, bindings = methods._cas_state(self)
    methods._cas_name(name)
    bindings[name] = nil
    out(string.format("%s:UnbindAction(%s)", st.reg[self] or "ContextActionService", q(name)))
end
methods.UnbindAllActions = function(self)
    local props = methods._cas_state(self)
    props.__cas_bindings = {}
    out(string.format("%s:UnbindAllActions()", st.reg[self] or "ContextActionService"))
end
methods.GetBoundActionInfo = function(self, name)
    local _, bindings = methods._cas_state(self)
    methods._cas_name(name)
    local result = methods._cas_info(bindings[name])
    local var = mkvar(result, "actionInfo")
    out(string.format("local %s = %s:GetBoundActionInfo(%s)", var, st.reg[self] or "ContextActionService", q(name)))
    return result
end
methods.GetAllBoundActionInfo = function(self)
    local _, bindings = methods._cas_state(self)
    local result = {}
    for name, binding in _pairs(bindings) do result[name] = methods._cas_info(binding) end
    local var = mkvar(result, "allActionInfo")
    out(string.format("local %s = %s:GetAllBoundActionInfo()", var, st.reg[self] or "ContextActionService"))
    return result
end
methods.GetButton = function(self, name)
    methods._cas_state(self); methods._cas_name(name)
    out(string.format("%s:GetButton(%s)", st.reg[self] or "ContextActionService", q(name)))
    -- Desktop simulation: UserInputService.TouchEnabled is false.
    return nil
end
methods.SetDescription = function(self, name, description)
    local _, bindings = methods._cas_state(self)
    methods._cas_name(name)
    if _type(description) ~= "string" then _err("description must be a string", 2) end
    if bindings[name] then bindings[name].description = description end
    out(string.format("%s:SetDescription(%s, %s)", st.reg[self] or "ContextActionService", q(name), q(description)))
end
methods._cas_touch_edit = function(self, method, name, value, expected)
    methods._cas_state(self); methods._cas_name(name)
    if typeof(value) ~= expected then _err("invalid touch button customization value", 3) end
    out(string.format("%s:%s(%s, %s)", st.reg[self] or "ContextActionService", method, q(name), ser(value)))
end
methods.SetTitle = function(self, name, value)
    return methods._cas_touch_edit(self, "SetTitle", name, value, "string")
end
methods.SetImage = function(self, name, value)
    return methods._cas_touch_edit(self, "SetImage", name, value, "string")
end
methods.SetPosition = function(self, name, value)
    return methods._cas_touch_edit(self, "SetPosition", name, value, "UDim2")
end
-- Pinhole camera model. Screen inset is not simulated; screen and viewport
-- coordinates coincide. Projection/visibility is based on the simulated view.
methods._viewport_projection = function(self, v3)
    if typeof(v3) ~= "Vector3" then _err("expected Vector3", 2) end
    local localPoint = self.CFrame:PointToObjectSpace(v3)
    local viewport = self.ViewportSize
    local height = viewport.Y
    local depth = -localPoint.Z
    local focal = height / (2 * math.tan(math.rad(self.FieldOfView) / 2))
    local d = depth ~= 0 and depth or 1e-12
    local x = viewport.X/2 + localPoint.X*focal/d
    local y = height/2 - localPoint.Y*focal/d
    return Vector3.new(x, y, depth), depth > 0 and x >= 0 and x <= viewport.X and y >= 0 and y <= viewport.Y
end
methods.WorldToScreenPoint = function(self, v3)
    out(string.format("%s:WorldToScreenPoint(%s)", st.reg[self] or "Camera", ser(v3)))
    return methods._viewport_projection(self, v3)
end
methods.WorldToViewportPoint = function(self, v3)
    out(string.format("%s:WorldToViewportPoint(%s)", st.reg[self] or "Camera", ser(v3)))
    return methods._viewport_projection(self, v3)
end
methods.ViewportPointToRay = function(self, x, y, depth)
    if _type(x) ~= "number" or _type(y) ~= "number" or (depth ~= nil and _type(depth) ~= "number") then
        _err("ViewportPointToRay expects numbers", 2)
    end
    local size = self.ViewportSize
    local focal = size.Y/(2*math.tan(math.rad(self.FieldOfView)/2))
    local localdir = Vector3.new((x-size.X/2)/focal, -(y-size.Y/2)/focal, -1).Unit
    local dir = self.CFrame:VectorToWorldSpace(localdir)
    local origin = self.CFrame.Position + dir*(depth or 0)
    return Ray.new(origin, dir)
end
methods.ScreenPointToRay = function(self, x, y, depth)
    return methods.ViewportPointToRay(self, x, y, depth)
end
methods.getInternalSessionId = function(self)
    local pn = st.reg[self] or "VoiceChatService"
    out(
        string.format(
            "local getInternalSessionId = %s:getInternalSessionId()",
            pn
        )
    )
    return "session-id-12345"
end
methods.GetSessionId = function(self)
    local pn = st.reg[self] or "VoiceChatInternal"
    out(string.format("local GetSessionId = %s:GetSessionId()", pn))
    return "session-id-12345"
end
-- Box geometry simulation: BasePart shapes are conservatively represented by
-- oriented bounding boxes; Terrain, collision groups and mesh triangles are
-- not simulated. Ray/overlap filters and nearest-hit ordering are respected.
methods._query_parts = function(root, params)
    local queue = get_children_of(root, false)
    local parts, i = {}, 1
    local filters = params and params.FilterDescendantsInstances or {}
    local include = params and params.FilterType and params.FilterType.Name == "Include"
    local respectCollide = params and params.RespectCanCollide
    while i <= #queue do
        local obj = queue[i]; i += 1
        for _, child in _ipairs(get_children_of(obj, false)) do table.insert(queue, child) end
        local props = st.propstore[obj]
        if props and not props.__destroyed and methods.IsA(obj, "BasePart") then
            local match = false
            for _, filter in _ipairs(filters or {}) do
                local cur = obj
                while cur do if cur == filter then match = true; break end; cur = st.parentmap[cur] end
                if match then break end
            end
            local usable = (respectCollide and props.CanCollide ~= false) or (not respectCollide and props.CanQuery ~= false)
            if usable and (include and match or not include and not match) then table.insert(parts, obj) end
        end
    end
    return parts
end
methods._boxes_intersect = function(a, asize, b, bsize)
    local aa = {a.RightVector, a.UpVector, -a.LookVector}
    local bb = {b.RightVector, b.UpVector, -b.LookVector}
    local ae = {asize.X/2, asize.Y/2, asize.Z/2}
    local be = {bsize.X/2, bsize.Y/2, bsize.Z/2}
    local delta = b.Position-a.Position
    local function separated(axis)
        if axis.Magnitude < 1e-8 then return false end
        local d = math.abs(delta:Dot(axis))
        local ra, rb = 0, 0
        for i=1,3 do ra += ae[i]*math.abs(aa[i]:Dot(axis)); rb += be[i]*math.abs(bb[i]:Dot(axis)) end
        return d > ra+rb+1e-6
    end
    for i=1,3 do if separated(aa[i]) or separated(bb[i]) then return false end end
    for i=1,3 do for j=1,3 do if separated(aa[i]:Cross(bb[j])) then return false end end end
    return true
end
methods.GetPartBoundsInBox = function(self, frame, size, params)
    if typeof(frame) ~= "CFrame" or typeof(size) ~= "Vector3" then _err("expected CFrame and Vector3", 2) end
    local found = {}
    for _, part in _ipairs(methods._query_parts(self, params)) do
        if methods._boxes_intersect(frame, size, part.CFrame, part.Size) then
            table.insert(found, part)
            if params and params.MaxParts and params.MaxParts > 0 and #found >= params.MaxParts then break end
        end
    end
    out(string.format("%s:GetPartBoundsInBox(%s, %s)", st.reg[self] or "workspace", ser(frame), ser(size)))
    return found
end
methods.Raycast = function(self, origin, dir, params)
    if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then _err("Raycast expects Vector3 arguments", 2) end
    out(string.format("%s:Raycast(%s, %s, %s)", st.reg[self] or "workspace", ser(origin), ser(dir), ser(params)))
    if dir.Magnitude == 0 then return nil end
    local best, bestT, bestNormal
    for _, part in _ipairs(methods._query_parts(self, params)) do
        local cf, sz = part.CFrame, part.Size
        local o, d = cf:PointToObjectSpace(origin), cf:VectorToObjectSpace(dir)
        local ov, dv, half = {o.X,o.Y,o.Z}, {d.X,d.Y,d.Z}, {sz.X/2,sz.Y/2,sz.Z/2}
        local near, far, normal = 0, 1, nil
        local hit = true
        for axis=1,3 do
            if math.abs(dv[axis]) < 1e-12 then
                if ov[axis] < -half[axis] or ov[axis] > half[axis] then hit=false; break end
            else
                local t1, t2 = (-half[axis]-ov[axis])/dv[axis], (half[axis]-ov[axis])/dv[axis]
                local sign = -1
                if t1 > t2 then t1,t2=t2,t1; sign=1 end
                if t1 > near then
                    near=t1
                    normal=axis==1 and Vector3.new(sign,0,0) or axis==2 and Vector3.new(0,sign,0) or Vector3.new(0,0,sign)
                end
                far=math.min(far,t2)
                if near > far then hit=false; break end
            end
        end
        if hit and normal and near >= 0 and near <= 1 and (not bestT or near < bestT) then
            best, bestT, bestNormal = part, near, cf:VectorToWorldSpace(normal)
        end
    end
    if not best then return nil end
    local r = mkpx("RaycastResult", false)
    _getmt(r).__typeof = "RaycastResult"
    st.propstore[r] = {Position=origin+dir*bestT, Normal=bestNormal, Distance=dir.Magnitude*bestT,
        Instance=best, Material=best.Material, ClassName="RaycastResult"}
    return r
end
methods.ChangeState = function(self, state)
    local pn = st.reg[self] or "Humanoid"
    out(string.format("%s:ChangeState(%s)", pn, ser(state)))
    st.propstore[self] = st.propstore[self] or {}
    local stateName = ""
    if _type(state) == "number" then
        if state == 15 then
            stateName = "Dead"
        elseif state == 5 then
            stateName = "Climbing"
        end
    elseif isproxy(state) then
        local reg = st.reg[state] or ""
        stateName = reg:match("Enum%.HumanoidStateType%.(.+)$") or ""
    end
    if stateName == "Climbing" then
        st.propstore[self]._lastState = Enum.HumanoidStateType.Running
    elseif stateName == "Flying" then
        st.propstore[self]._lastState = Enum.HumanoidStateType.Running
    else
        if _type(state) == "number" and state == 15 then
            st.propstore[self]._lastState = Enum.HumanoidStateType.Dead
        else
            st.propstore[self]._lastState = state
        end
    end
    if
        state == Enum.HumanoidStateType.Jumping
        or (
            isproxy(state)
            and st.reg[state] == "Enum.HumanoidStateType.Jumping"
        )
    then
        local parent = st.parentmap[self]
        if parent then
            local hrp =
                find_first_child_helper(parent, "HumanoidRootPart", false)
            if hrp then
                st.propstore[hrp] = st.propstore[hrp] or {}
                local pos = st.propstore[hrp].Position or Vector3.new(0, 5, 0)
                local new_pos = pos + Vector3.new(0, 5, 0)
                st.propstore[hrp].Position = new_pos
                local hrp_pn = st.reg[hrp] or "hrp"
                out(string.format("%s.Position = %s", hrp_pn, ser(new_pos)))
            end
        end
    end
end
methods.HttpGet = function(self, url)
    local url_str = safestr(url)
    st.last_url = url_str
    out("local httpres = game:HttpGet(" .. q(url_str) .. ")")
    local res = request({Url=url_str, Method="GET", _CatlogWrapped=true})
    if res.Success then return res.Body end
    error("HttpGet failed: " .. _tostring(res.StatusMessage), 2)
end
methods.HttpPost = function(self, url, data)
    local url_str = safestr(url)
    out("local httpres = game:HttpPost(" .. q(url_str) .. ", " .. ser(data) .. ")")
    local res = request({Url=url_str, Method="POST", Body=data, _CatlogWrapped=true})
    if res.Success then return res.Body end
    error("HttpPost failed: " .. _tostring(res.StatusMessage), 2)
end
methods.PromptProductPurchase = function(
    self,
    player,
    productId,
    equipIfPurchased,
    currencyType
)
    local pn = st.reg[self] or "MarketplaceService"
    out(
        string.format(
            "%s:PromptProductPurchase(%s, %s)",
            pn,
            ser(player),
            ser(productId)
        )
    )
end
methods.PromptPurchase = function(
    self,
    player,
    assetId,
    equipIfPurchased,
    currencyType
)
    local pn = st.reg[self] or "MarketplaceService"
    out(
        string.format(
            "%s:PromptPurchase(%s, %s)",
            pn,
            ser(player),
            ser(assetId)
        )
    )
end
methods.PromptGamePassPurchase = function(self, player, gamePassId)
    local pn = st.reg[self] or "MarketplaceService"
    out(
        string.format(
            "%s:PromptGamePassPurchase(%s, %s)",
            pn,
            ser(player),
            ser(gamePassId)
        )
    )
end
methods.UserOwnsGamePassAsync = function(self, userId, gamePassId)
    local pn = st.reg[self] or "MarketplaceService"
    local r = mkpx("ownsPass", false)
    local v = mkvar(r, "ownsPass")
    out(
        string.format(
            "local %s = %s:UserOwnsGamePassAsync(%s, %s)",
            v,
            pn,
            ser(userId),
            ser(gamePassId)
        )
    )
    return false
end
methods.GetProductInfo = function(self, id, infoType)
    local pn = st.reg[self] or "MarketplaceService"
    local r = mkpx("ProductInfo", false)
    local v = mkvar(r, "info")
    out(string.format("local %s = %s:GetProductInfo(%s)", v, pn, ser(id)))
    st.propstore[r] = {
        Name = "Product",
        PriceInRobux = 0,
        AssetId = id or 0,
        Description = "",
    }
    return r
end
methods.DistanceFromCharacter = function(self, pos)
    local pn = st.reg[self] or "Player"
    out(
        string.format("local dist = %s:DistanceFromCharacter(%s)", pn, ser(pos))
    )
    return 0
end
methods.GetMouse = function(self)
    local lp_proxy = nil
    if st.services and st.services["Players"] then
        local ps = st.propstore[st.services["Players"]]
        if ps then
            lp_proxy = ps.LocalPlayer
        end
    end
    if not rawequal(self, lp_proxy) then
        return nil
    end
    local mouse = mkpx("Mouse", false)
    st.propstore[mouse] = {
        ClassName = "Mouse",
        Name = "Mouse",
        Hit = { X = 0, Y = 0, Z = 0 },
        Origin = { X = 0, Y = 0, Z = 0 },
        Target = nil,
        TargetSurface = Enum.NormalId.Front,
    }
    return mouse
end
methods.Kick = function(self, msg)
    local pn = st.reg[self] or "Player"
    out(string.format("%s:Kick(%s)", pn, ser(msg)))
end
methods.GetRankInGroup = function(self, grp)
    local pn = st.reg[self] or "Player"
    out(string.format("local rank = %s:GetRankInGroup(%s)", pn, ser(grp)))
    return 0
end
methods.GetRoleInGroup = function(self, grp)
    local pn = st.reg[self] or "Player"
    out(string.format("local role = %s:GetRoleInGroup(%s)", pn, ser(grp)))
    return "Guest"
end
methods.IsInGroup = function(self, grp)
    local pn = st.reg[self] or "Player"
    out(string.format("local inGroup = %s:IsInGroup(%s)", pn, ser(grp)))
    return false
end
methods.GetFriendsAsync = function(self, userId)
    local pn = st.reg[self] or "Players"
    local r = mkpx("FriendPages", false)
    local v = mkvar(r, "friendPages")
    out(string.format("local %s = %s:GetFriendsAsync(%s)", v, pn, ser(userId)))
    st.propstore[r] = { ClassName = "FriendPages", IsFinished = true }
    return r
end
-- Bounded client-profile frame clock. This is not the native Roblox scheduler.
methods._rs_state = function(self)
    if not st.propstore[self] or st.propstore[self].ClassName ~= "RunService" then _err("expected RunService", 3) end
    methods._engine_note("RunService virtual frames")
    st.__rs_state = st.__rs_state or {service = self, render = {}, fixed = {}, waiters = {}, sequence = 0, frames = 0, calls = 0}
    return st.__rs_state
end
methods._rs_event = function(name)
    return name == "PreRender" or name == "RenderStepped" or name == "PreAnimation"
        or name == "Stepped" or name == "PreSimulation" or name == "PostSimulation" or name == "Heartbeat"
end
methods._rs_priority = function(priority)
    if _type(priority) ~= "number" or priority ~= priority or priority % 1 ~= 0
        or priority < -2147483648 or priority > 2147483647 then _err("priority must be a signed 32-bit integer", 3) end
end
methods._rs_prune = function(state)
    for i = #state.fixed, 1, -1 do
        if not st.propstore[state.fixed[i].connection].Connected then table.remove(state.fixed, i) end
    end
    for i = #state.waiters, 1, -1 do
        local waiter = state.waiters[i]
        if waiter.done or _cor.status(waiter.thread) == "dead" then table.remove(state.waiters, i) end
    end
end
methods._rs_count = function(state)
    methods._rs_prune(state)
    local count = #state.fixed
    for _ in _pairs(state.render) do count += 1 end
    return count
end
methods.BindToRenderStep = function(self, name, priority, callback)
    local state = methods._rs_state(self)
    if _type(name) ~= "string" or #name == 0 or #name > 128 then _err("invalid local render binding name", 2) end
    methods._rs_priority(priority)
    if _type(callback) ~= "function" then _err("render callback must be a function", 2) end
    if not state.render[name] and methods._rs_count(state) >= 256 then _err("local frame binding limit exceeded", 2) end
    state.sequence += 1
    state.render[name] = {name = name, priority = priority, callback = callback, sequence = state.sequence}
    out(string.format("%s:BindToRenderStep(%s, %s, %s)", st.reg[self] or "RunService", q(name), ser(priority), ser(callback, 1)))
end
methods.UnbindFromRenderStep = function(self, name)
    local state = methods._rs_state(self)
    if _type(name) ~= "string" then _err("binding name must be a string", 2) end
    state.render[name] = nil
    out(string.format("%s:UnbindFromRenderStep(%s)", st.reg[self] or "RunService", q(name)))
end
methods._rs_bind_fixed = function(self, phase, callback, frequency, priority)
    local state = methods._rs_state(self)
    if _type(callback) ~= "function" then _err("fixed-step callback must be a function", 3) end
    if frequency == nil then frequency = Enum.StepFrequency.Hz30 end
    if priority == nil then priority = 2000 end
    methods._rs_priority(priority)
    local rates = {Hz60 = 60, Hz30 = 30, Hz15 = 15, Hz10 = 10, Hz5 = 5, Hz1 = 1}
    if typeof(frequency) ~= "EnumItem" or frequency.EnumType ~= Enum.StepFrequency or not rates[frequency.Name] then
        _err("expected StepFrequency", 3)
    end
    if methods._rs_count(state) >= 256 then _err("local frame binding limit exceeded", 3) end
    local connection = mkpx("stepConnection", false)
    rawset(connection, "__connection", true)
    st.propstore[connection] = {Connected = true}
    local var = mkvar(connection, "stepConnection")
    state.sequence += 1
    local divisor = 60 / rates[frequency.Name]
    table.insert(state.fixed, {phase = phase, callback = callback, priority = priority,
        connection = connection, sequence = state.sequence, divisor = divisor,
        nextFrame = math.floor((st.virtual_time or 0) * 60 + 1e-7) + divisor})
    out(string.format("local %s = %s:BindTo%s(%s, %s, %s)", var, st.reg[self] or "RunService",
        phase, ser(callback, 1), ser(frequency), ser(priority)))
    return connection
end
methods.BindToAnimation = function(self, callback, frequency, priority)
    return methods._rs_bind_fixed(self, "Animation", callback, frequency, priority)
end
methods.BindToSimulation = function(self, callback, frequency, priority)
    return methods._rs_bind_fixed(self, "Simulation", callback, frequency, priority)
end
methods._rs_next = function()
    local state = st.__rs_state
    if not state or state.disabled then return nil end
    methods._rs_prune(state)
    local active = next(state.render) ~= nil or #state.fixed > 0 or #state.waiters > 0
    local signals = st.signal_cache and st.signal_cache[state.service]
    for name, signal in _pairs(signals or {}) do
        if methods._rs_event(name) then
            for _, entry in _ipairs(st.propstore[signal].__connections or {}) do
                local props = st.propstore[entry.connection]
                if props and props.Connected and props.__enabled ~= false then active = true; break end
            end
        end
    end
    if not active then state.nextFrame = nil; return nil end
    if not state.nextFrame then state.nextFrame = math.floor((st.virtual_time or 0) * 60 + 1e-7) + 1 end
    return state.nextFrame / 60
end
methods._rs_limit = function(state)
    if not state.disabled then
        state.disabled = true
        _print("ENGINE STEP LIMIT REACHED: RunService virtual frame/callback budget exhausted; trace is incomplete")
    end
end
methods._rs_invoke = function(state, callback, ...)
    if state.disabled then return end
    if state.calls >= 4096 then methods._rs_limit(state); return end
    state.calls += 1
    local thread = _cor.create(callback)
    state.inCallback = true
    local result = _pack(_cor.resume(thread, ...))
    state.inCallback = false
    local yielded = _cor.status(thread) ~= "dead"
    if yielded and _cor.close then _pcall(_cor.close, thread) end
    if not result[1] or yielded then
        _print("SIGNAL CALLBACK ERROR: virtual frame callback failed or yielded; trace is incomplete")
    end
end
methods._rs_emit = function(state, name, ...)
    local cache = st.signal_cache and st.signal_cache[state.service]
    local signal = cache and cache[name]
    local props = signal and st.propstore[signal]
    if not props then return end
    local callbacks = table.clone(props.callbacks or {})
    local connections = table.clone(props.__connections or {})
    for i, callback in _ipairs(callbacks) do
        local entry = connections[i]
        local connection = entry and st.propstore[entry.connection]
        if connection and connection.Connected and connection.__enabled ~= false then methods._rs_invoke(state, callback, ...) end
    end
end
methods._rs_tick = function(step)
    local state = st.__rs_state
    if not state or state.disabled then return false end
    if state.frames >= 240 then methods._rs_limit(state); return false end
    state.frames += 1
    local frame = state.nextFrame
    state.nextFrame = frame + 1
    local dt = 1 / 60
    local render, fixed = {}, table.clone(state.fixed)
    for _, entry in _pairs(state.render) do table.insert(render, entry) end
    local function order(a, b)
        if a.priority ~= b.priority then return a.priority < b.priority end
        return a.sequence < b.sequence
    end
    table.sort(render, order); table.sort(fixed, order)
    methods._rs_emit(state, "PreRender", dt)
    for _, entry in _ipairs(render) do
        if state.render[entry.name] == entry then methods._rs_invoke(state, entry.callback, dt) end
    end
    methods._rs_emit(state, "RenderStepped", dt)
    methods._rs_emit(state, "PreAnimation", dt)
    local function fixedPhase(phase)
        for _, entry in _ipairs(fixed) do
            if entry.phase == phase and entry.nextFrame <= frame and st.propstore[entry.connection].Connected then
                entry.nextFrame += entry.divisor
                methods._rs_invoke(state, entry.callback, entry.divisor / 60)
            end
        end
    end
    fixedPhase("Animation")
    methods._rs_emit(state, "Stepped", st.virtual_time, dt)
    methods._rs_emit(state, "PreSimulation", dt)
    fixedPhase("Simulation")
    if st._advance_physics then st._advance_physics(step) end
    if st._update_tweens then st._update_tweens(st.virtual_time) end
    methods._rs_emit(state, "PostSimulation", dt)
    methods._rs_emit(state, "Heartbeat", dt)
    for _, waiter in _ipairs(state.waiters) do if waiter.frame <= frame then waiter.done = true end end
    return true
end
methods._rs_wait = function(signal)
    local service = st.parentmap[signal]
    local state = methods._rs_state(service)
    if not st._scheduler_running then _err("RunService waits require the virtual scheduler", 3) end
    if state.inCallback then _err("virtual frame callbacks cannot wait", 3) end
    if state.disabled then _err("RunService virtual step budget exhausted", 3) end
    methods._rs_prune(state)
    if #state.waiters >= 128 then _err("local frame waiter limit exceeded", 3) end
    local frame = state.nextFrame or math.floor((st.virtual_time or 0) * 60 + 1e-7) + 1
    local waiter = {thread = _cor.running(), frame = frame}
    table.insert(state.waiters, waiter)
    _cor.yield("wait", math.max(0, frame / 60 - (st.virtual_time or 0)))
    if not waiter.done then _err("virtual frame was not observed", 3) end
    local name = (st.reg[signal] or ""):match("%.([^%.]+)$")
    if name == "Stepped" then return frame / 60, 1 / 60 end
    return 1 / 60
end
methods.IsResimulating = function(self)
    methods._rs_state(self)
    out(string.format("local resimulating = %s:IsResimulating()", st.reg[self] or "RunService"))
    return false
end
methods.GetRobloxVersion = function(self)
    local pn = st.reg[self] or "RunService"
    out(string.format("local robloxVersion = %s:GetRobloxVersion()", pn))
    return "0.0.0.0"
end
methods.BindToClose = function(self, fn)
    local pn = st.reg[self] or "game"
    out(string.format("%s:BindToClose(function()", pn))
    st.ind = st.ind + 1
    if _type(fn) == "function" then
        local od = st.cf_depth
        st.cf_depth = 0
        local opending = st.pending_iter
        st.pending_iter = 0
        _xpcall(function()
            fn()
        end, function() end)
        while st.pending_iter and st.pending_iter > 0 do
            st.ind = st.ind - 1
            out("end")
            st.pending_iter = st.pending_iter - 1
        end
        st.pending_iter = opending
        st.cf_depth = od
    end
    st.ind = st.ind - 1
    out("end)")
end
methods.GetObjects = function(self, assetId)
    local pn = st.reg[self] or "InsertService"
    local r = mkpx("objects", false)
    local v = mkvar(r, "objects")
    out(string.format("local %s = %s:GetObjects(%s)", v, pn, ser(assetId)))
    return {}
end
methods.Create = function(self, inst, tweenInfo, goals)
    local pn = st.reg[self] or "TweenService"
    if isproxy(inst) and _type(goals) == "table" then
        local target_class = st.propstore[inst] and st.propstore[inst].ClassName
            or "Instance"
        for k, v in _pairs(goals) do
            local member = find_member(target_class, k)
            if member and member.Type == "Property" then
                local expected_category = member.ValueType.Category
                local expected_name = member.ValueType.Name
                local actual_type = typeof(v)
                local match = false
                if expected_category == "Primitive" then
                    if expected_name == "bool" and actual_type == "boolean" then
                        match = true
                    elseif
                        expected_name == "string"
                        and actual_type == "string"
                    then
                        match = true
                    elseif
                        (
                            expected_name == "double"
                            or expected_name == "float"
                            or expected_name == "int"
                            or expected_name == "int64"
                        )
                        and actual_type == "number"
                    then
                        match = true
                    end
                elseif expected_category == "DataType" then
                    if actual_type == expected_name then
                        match = true
                    end
                elseif expected_category == "Enum" then
                    if actual_type == "EnumItem" then
                        match = true
                    end
                end
                if not match then
                    error(
                        "Unable to cast value to "
                            .. (member.ValueType and member.ValueType.Name or "object")
                            .. " for property "
                            .. _tostring(k)
                    )
                end
            end
        end
    end
    local r = mkpx("Tween", false)
    st.propstore[r] = {
        ClassName = "Tween",
        target = inst,
        goals = goals,
        tweenInfo = tweenInfo,
        TweenInfo = tweenInfo,
        PlaybackState = Enum.PlaybackState.Begin,
    }
    local completed = mkpx("Completed", false, r)
    rawset(completed, "__signal", true)
    rawset(completed, "__functional_signal", true)
    st.propstore[completed] =
        { ClassName = "BindableEvent", Name = "Completed" }
    st.parentmap[completed] = r
    st.propstore[r].Completed = completed
    local v = mkvar(r, "tween")
    out(
        string.format(
            "local %s = %s:Create(%s, %s, %s)",
            v,
            pn,
            ser(inst),
            ser(tweenInfo),
            ser(goals)
        )
    )
    return r
end
-- Numeric/vector/color tween approximation driven by the virtual scheduler.
-- CFrame and other unimplemented datatype interpolations are kept unchanged
-- until the endpoint; this is not the Roblox animation engine.
methods._update_one_tween = function(self, now)
    local store = st.propstore[self]
    if not store or store.PlaybackState ~= Enum.PlaybackState.Playing then return end
    local info = rawget(store.tweenInfo, "__stored") or {}
    local duration = math.max(info.Time or 1, 0)
    local delay = math.max(info.DelayTime or 0, 0)
    local elapsed = math.max(0, now-store.__start_time)
    local t = math.max(0, elapsed-delay)
    local repeats = info.RepeatCount or 0
    local span = duration*(info.Reverses and 2 or 1)
    local total = repeats < 0 and math.huge or span*(repeats+1)
    local done = duration == 0 or (t >= total and elapsed >= delay)
    local phase = done and (info.Reverses and 0 or 1) or (duration == 0 and 1 or ((t % span)/duration))
    if phase > 1 then phase=2-phase end
    if elapsed < delay then phase=0 end
    local style = info.EasingStyle or Enum.EasingStyle.Quad
    local direction = info.EasingDirection or Enum.EasingDirection.Out
    local alpha = methods.GetValue(self, phase, style, direction)
    for key, goal in _pairs(store.goals) do
        local initial = store.__initial[key]
        local kind = typeof(initial)
        local value
        if kind == "number" then value = initial+(goal-initial)*alpha
        elseif kind == "Vector3" or kind == "Vector2" or kind == "Color3" or kind == "UDim2" then
            value = initial:Lerp(goal, alpha)
        else value = phase >= 1 and goal or initial end
        store.target[key] = value
    end
    if done then
        store.PlaybackState = Enum.PlaybackState.Completed
        st._active_tweens[self] = nil
        methods._emit_signal(store.Completed, Enum.PlaybackState.Completed)
    end
end
methods.Play = function(self)
    local pn = st.reg[self] or "tween"
    out(string.format("%s:Play()", pn))
    local store = st.propstore[self]
    if not (store and store.target and store.goals) then return end
    if store.PlaybackState == Enum.PlaybackState.Playing then return end
    if store.PlaybackState == Enum.PlaybackState.Paused and store.__initial then
        store.__start_time = st.virtual_time - (store.__elapsed or 0)
    else
        store.__initial = {}
        for key in _pairs(store.goals) do store.__initial[key] = store.target[key] end
        store.__start_time = st.virtual_time
    end
    store.PlaybackState = Enum.PlaybackState.Playing
    st._active_tweens = st._active_tweens or {}
    st._active_tweens[self] = true
    st._update_tweens = function(now)
        local snapshot = {}
        for tween in _pairs(st._active_tweens) do table.insert(snapshot,tween) end
        for _, tween in _ipairs(snapshot) do methods._update_one_tween(tween,now) end
    end
    local info = rawget(store.tweenInfo, "__stored") or {}
    local repeatCount = info.RepeatCount or 0
    if repeatCount >= 0 then
        local duration = math.max(info.Time or 1, 0)*(info.Reverses and 2 or 1)*(repeatCount+1)+math.max(info.DelayTime or 0, 0)
        local expectedStart = store.__start_time
        queue_task("delay", math.max(0, expectedStart+duration-st.virtual_time), function()
            if store.__start_time == expectedStart and store.PlaybackState == Enum.PlaybackState.Playing then
                methods._update_one_tween(self, st.virtual_time)
            end
        end)
    end
end
methods.Pause = function(self)
    local store = st.propstore[self]
    out(string.format("%s:Pause()", st.reg[self] or "tween"))
    if store and store.PlaybackState == Enum.PlaybackState.Playing then
        methods._update_one_tween(self,st.virtual_time)
        if store.PlaybackState == Enum.PlaybackState.Playing then
            store.__elapsed = st.virtual_time-store.__start_time
            store.PlaybackState = Enum.PlaybackState.Paused
            st._active_tweens[self] = nil
        end
    end
end
methods.Cancel = function(self)
    local store = st.propstore[self]
    out(string.format("%s:Cancel()", st.reg[self] or "tween"))
    if store and (store.PlaybackState == Enum.PlaybackState.Playing or store.PlaybackState == Enum.PlaybackState.Paused) then
        if store.PlaybackState == Enum.PlaybackState.Playing then methods._update_one_tween(self,st.virtual_time) end
        store.PlaybackState = Enum.PlaybackState.Cancelled
        if st._active_tweens then st._active_tweens[self] = nil end
        methods._emit_signal(store.Completed, Enum.PlaybackState.Cancelled)
    end
end
methods.TeleportAsync = function(self, placeId, players, options)
    local pn = st.reg[self] or "TeleportService"
    local r = mkpx("TeleportResult", false)
    local v = mkvar(r, "teleResult")
    out(
        string.format(
            "local %s = %s:TeleportAsync(%s, %s)",
            v,
            pn,
            ser(placeId),
            ser(players)
        )
    )
    return r
end
methods.GetLocalPlayerTeleportData = function(self)
    local pn = st.reg[self] or "TeleportService"
    out(string.format("local teleData = %s:GetLocalPlayerTeleportData()", pn))
    return nil
end
methods.TeleportToPlaceInstance = function(self, placeId, instanceId, player)
    local pn = st.reg[self] or "TeleportService"
    out(
        string.format(
            "%s:TeleportToPlaceInstance(%s, %s)",
            pn,
            ser(placeId),
            ser(instanceId)
        )
    )
end
methods.SetTeleportGui = function(self, gui)
    local pn = st.reg[self] or "TeleportService"
    out(string.format("%s:SetTeleportGui(%s)", pn, ser(gui)))
end
methods.GetState = function(self)
    local pn = st.reg[self] or "obj"
    out(string.format("local state = %s:GetState()", pn))
    st.propstore[self] = st.propstore[self] or {}
    local last = st.propstore[self]._lastState
    if last then
        return last
    end
    return Enum.HumanoidStateType.Running
end
methods.TakeDamage = function(self, amount)
    local pn = st.reg[self] or "Humanoid"
    out(string.format("%s:TakeDamage(%s)", pn, ser(amount)))
    st.propstore[self] = st.propstore[self] or {}
    local hp = st.propstore[self].Health or 100
    self.Health = math.max(0, hp - (tonumber(amount) or 0))
end
methods.MoveTo = function(self, pos)
    local pn = st.reg[self] or "Humanoid"
    out(string.format("%s:MoveTo(%s)", pn, ser(pos)))
end
methods.GetChildrenInRadius = function(self, pos, radius)
    local pn = st.reg[self] or "obj"
    local r = mkpx("childrenInRadius", false)
    local v = mkvar(r, "children")
    out(
        string.format(
            "local %s = %s:GetChildrenInRadius(%s, %s)",
            v,
            pn,
            ser(pos),
            ser(radius)
        )
    )
    return {}
end
methods.Fire = function(self, ...)
    local pn = st.reg[self] or "event"
    local args = _pack(...)
    local sargs = {}
    for i = 1, args.n do table.insert(sargs, ser(args[i])) end
    out(string.format("%s:Fire(%s)", pn, table.concat(sargs, ", ")))
    local events = st.signal_cache and st.signal_cache[self]
    if events and events.Event then
        methods._emit_signal(events.Event, _unpack(args, 1, args.n))
    end
    return nil
end
methods.Invoke = function(self, ...)
    local pn = st.reg[self] or "BindableFunction"
    local args = { ... }
    local sargs = {}
    for _, v in _ipairs(args) do
        table.insert(sargs, ser(v))
    end
    out(string.format("local results = %s:Invoke(%s)", pn, table.concat(sargs, ", ")))
    -- run the real OnInvoke handler, return ALL its values
    local handler = st.propstore[self] and st.propstore[self].OnInvoke
    if _type(handler) == "function" then
        return handler(_unpack(args, 1, #args))
    end
    return nil
end
methods.SetCore = function(self, key, val)
    if key ~= "PointsNotificationsActive" and key ~= "BadgesNotificationsActive" then
        _err("SetCore: key not registered", 2)
    end
    if _type(val) ~= "boolean" then _err("SetCore expects a boolean", 2) end
    st.propstore[self]._core_values = st.propstore[self]._core_values or {}
    st.propstore[self]._core_values[key] = val
    out(string.format('%s:SetCore(%s, %s)', st.reg[self] or "StarterGui", ser(key), ser(val)))
end
methods.GetCore = function(self, key)
    if key ~= "PointsNotificationsActive" and key ~= "BadgesNotificationsActive" then
        _err("GetCore: key not registered", 2)
    end
    local values = st.propstore[self]._core_values or {}
    if values[key] == nil then return true end
    return values[key]
end
methods.GetEmotesMenuOpen = function(self)
    return st.propstore[self]._emotes_menu_open == true
end
methods.SetEmotesMenuOpen = function(self, value)
    if _type(value) ~= "boolean" then _err("boolean expected", 2) end
    st.propstore[self]._emotes_menu_open = value
end
methods.GetInspectMenuEnabled = function(self)
    return st.propstore[self]._inspect_menu_enabled == true
end
methods.SetInspectMenuEnabled = function(self, value)
    if _type(value) ~= "boolean" then _err("boolean expected", 2) end
    st.propstore[self]._inspect_menu_enabled = value
end
methods.SetCoreGuiEnabled = function(self, ctype, enabled)
    if typeof(ctype) ~= "EnumItem" or ctype.EnumType ~= Enum.CoreGuiType or _type(enabled) ~= "boolean" then
        _err("expected CoreGuiType and boolean", 2)
    end
    local values = st.propstore[self]._coreGuiEnabled or {}
    st.propstore[self]._coreGuiEnabled = values
    if ctype == Enum.CoreGuiType.All then
        for _, item in _ipairs(Enum.CoreGuiType:GetEnumItems()) do values[item.Name] = enabled end
    else
        values[ctype.Name] = enabled
    end
    out(string.format("%s:SetCoreGuiEnabled(%s, %s)", st.reg[self] or "StarterGui", ser(ctype), ser(enabled)))
end
methods.GetCoreGuiEnabled = function(self, ctype)
    if typeof(ctype) ~= "EnumItem" or ctype.EnumType ~= Enum.CoreGuiType then _err("expected CoreGuiType", 2) end
    local values = st.propstore[self]._coreGuiEnabled or {}
    if ctype == Enum.CoreGuiType.All then
        for _, item in _ipairs(Enum.CoreGuiType:GetEnumItems()) do
            if item.Name ~= "All" and values[item.Name] == false then return false end
        end
        return true
    end
    return values[ctype.Name] ~= false
end
-- CollectionService signals and queries share instance tag state. Only
-- tagged descendants of the DataModel participate in GetTagged/signals.
methods._collection_signal = function(self, name, tag)
    if _type(tag) ~= "string" then _err("tag must be a string", 3) end
    local props = st.propstore[self]
    props.__collection_signals = props.__collection_signals or {}
    props.__collection_signals[name] = props.__collection_signals[name] or {}
    local cache = props.__collection_signals[name]
    if not cache[tag] then
        local signal = mkpx("CollectionSignal", false)
        rawset(signal, "__signal", true)
        rawset(signal, "__functional_signal", true)
        st.reg[signal] = (st.reg[self] or "CollectionService") .. ":" .. name .. "(" .. q(tag) .. ")"
        cache[tag] = signal
    end
    return cache[tag]
end
methods.GetInstanceAddedSignal = function(self, tag)
    return methods._collection_signal(self, "GetInstanceAddedSignal", tag)
end
methods.GetInstanceRemovedSignal = function(self, tag)
    return methods._collection_signal(self, "GetInstanceRemovedSignal", tag)
end
methods._tag_emit = function(name, obj, tag)
    local service = st.services and st.services.CollectionService
    local props = service and st.propstore[service]
    local cache = props and props.__collection_signals
    if cache and cache[name] then methods._emit_signal(cache[name][tag], obj) end
end
methods.GetTagged = function(self, tag)
    if _type(tag) ~= "string" then _err("tag must be a string", 2) end
    local tagged = {}
    for obj, props in _pairs(st.propstore) do
        if props.tags and props.tags[tag] and not props.__destroyed
            and methods._is_descendant(obj, game) then table.insert(tagged, obj) end
    end
    table.sort(tagged, function(a, b)
        return (st._parent_sequence and st._parent_sequence[a] or 0)
            < (st._parent_sequence and st._parent_sequence[b] or 0)
    end)
    return tagged
end
methods.GetAllTags = function(self)
    local result, seen = {}, {}
    for obj, props in _pairs(st.propstore) do
        if not props.__destroyed and methods._is_descendant(obj, game) then
            for tag in _pairs(props.tags or {}) do
                if not seen[tag] then seen[tag] = true; table.insert(result, tag) end
            end
        end
    end
    table.sort(result)
    return result
end
methods.GetTextSize = function(self, text, size, font, frame)
    local pn = st.reg[self] or "TextService"
    out(
        string.format(
            "%s:GetTextSize(%s, %s, %s, %s)",
            pn,
            q(text),
            ser(size),
            ser(font),
            ser(frame)
        )
    )
    local result = mkpx("Vector2", false)
    st.propstore[result] = { X = 100, Y = 20 }
    local mt = _getmt(result)
    mt.__typeof = "Vector2"
    return result
end
methods.GetGuiInset = function(self)
    local pn = st.reg[self] or "GuiService"
    out(string.format("%s:GetGuiInset()", pn))
    local inset = Vector2.new(0, 36)
    local offset = Vector2.new(0, 0)
    return inset, offset
end
-- Approximate the viewport as a single usable rectangle in this headless
-- mock. Studio documents a Rect return; actual insets depend on the device.
methods.GetInsetArea = function(self, screenInsets)
    local pn = st.reg[self] or "GuiService"
    local view = st.propstore[workspace] and st.propstore[workspace].CurrentCamera
    view = view and st.propstore[view] and st.propstore[view].ViewportSize
    local width = view and view.X or 1920
    local height = view and view.Y or 1080
    local area = Rect.new(0, 0, width, height)
    local v = mkvar(area, "insetArea")
    out(string.format("local %s = %s:GetInsetArea(%s)", v, pn, ser(screenInsets)))
    return area
end
methods.GetRequestQueueSize = function(self)
    local pn = st.reg[self] or "ContentProvider"
    out(string.format("%s:GetRequestQueueSize()", pn))
    return 0
end
methods.GetListener = function(self)
    local pn = st.reg[self] or "SoundService"
    out(
        string.format(
            "local listenerType, listenerInstance = %s:GetListener()",
            pn
        )
    )
    return Enum.ListenerType.Camera, nil
end

methods.GetMinutesAfterMidnight = function(self)
    local pn = st.reg[self] or "Lighting"
    out(string.format("local minutes = %s:GetMinutesAfterMidnight()", pn))
    local clockTime = (st.propstore[self] and st.propstore[self].ClockTime)
        or 12
    return clockTime * 60
end

methods.SetMinutesAfterMidnight = function(self, minutes)
    local pn = st.reg[self] or "Lighting"
    out(string.format("%s:SetMinutesAfterMidnight(%s)", pn, ser(minutes)))
    st.propstore[self] = st.propstore[self] or {}
    st.propstore[self].ClockTime = (minutes or 0) / 60
end

methods.GetMass = function(self)
    local pn = st.reg[self] or "Part"
    out(string.format("local mass = %s:GetMass()", pn))
    -- mass = volume * density; default Part 4 x 1.2 x 2 @ 0.7 = 6.72
    local sz = st.propstore[self] and st.propstore[self].Size
    local size = sz or Vector3.new(4, 1.2, 2)
    local ss = _type(size) == "table" and rawget(size, "__stored") or {}
    local sx, sy, szz = ss.X or 4, ss.Y or 1.2, ss.Z or 2
    return sx * sy * szz * 0.7
end

methods.GetValue = function(self, alpha, style, dir)
    local pn = st.reg[self] or "TweenService"
    local a = _tonumber(alpha) or 0
    a = math.max(0, math.min(1, a))
    local style_name = ""
    if isproxy(style) and st.propstore[style] then
        style_name = st.propstore[style].Name or ""
    elseif _type(style) == "string" then
        style_name = style
    end
    local dir_name = "In"
    if isproxy(dir) and st.propstore[dir] then
        dir_name = st.propstore[dir].Name or "In"
    elseif _type(dir) == "string" then
        dir_name = dir
    end
    out(string.format("local value = %s:GetValue(%s, Enum.EasingStyle.%s, Enum.EasingDirection.%s)",
        pn, ser(a), style_name, dir_name))
    -- Piecewise bounce-out; the mirrored form supplies In and InOut.
    local function bounce_out(x)
        local n, d = 7.5625, 2.75
        if x < 1 / d then return n * x * x end
        if x < 2 / d then x = x - 1.5 / d; return n * x * x + 0.75 end
        if x < 2.5 / d then x = x - 2.25 / d; return n * x * x + 0.9375 end
        x = x - 2.625 / d
        return n * x * x + 0.984375
    end
    -- Easing approximations for the simulated TweenService.
    local function ease_in(style, x)
        if style == "Linear" then return x end
        if style == "Quad" then return x * x end
        if style == "Cubic" then return x ^ 3 end
        if style == "Quart" then return x ^ 4 end
        if style == "Quint" then return x ^ 5 end
        if style == "Sine" then return 1 - math.cos(x * math.pi / 2) end
        if style == "Exponential" or style == "Expo" then return x == 0 and 0 or 2 ^ (10 * x - 10) end
        if style == "Circular" or style == "Circ" then return 1 - math.sqrt(1 - x * x) end
        if style == "Back" then
            local c1 = 1.70158
            local c3 = c1 + 1
            return c3 * x ^ 3 - c1 * x * x
        end
        if style == "Elastic" then
            local c4 = 2 * math.pi / 3
            if x == 0 then return 0 end
            if x == 1 then return 1 end
            return 2 ^ (-10 * x) * math.sin((x * 10 - 0.75) * c4) + 1
        end
        if style == "Bounce" then return 1 - bounce_out(1 - x) end
        return x
    end
    local function ease_out(style, x)
        if style == "Linear" then return x end
        if style == "Quad" then return 1 - (1 - x) ^ 2 end
        if style == "Cubic" then return 1 - (1 - x) ^ 3 end
        if style == "Quart" then return 1 - (1 - x) ^ 4 end
        if style == "Quint" then return 1 - (1 - x) ^ 5 end
        if style == "Sine" then return math.sin(x * math.pi / 2) end
        if style == "Exponential" or style == "Expo" then return x == 1 and 1 or 1 - 2 ^ (-10 * x) end
        if style == "Circular" or style == "Circ" then return math.sqrt(1 - (1 - x) ^ 2) end
        if style == "Back" then
            local c1 = 1.70158
            local c3 = c1 + 1
            return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
        end
        if style == "Elastic" then
            local c4 = 2 * math.pi / 3
            if x == 0 then return 0 end
            if x == 1 then return 1 end
            return 2 ^ (-10 * x) * math.sin((x * 10 - 0.75) * c4) + 1
        end
        if style == "Bounce" then return bounce_out(x) end
        return x
    end
    local function ease_inout(style, x)
        if style == "Bounce" then
            return x < 0.5 and (1 - bounce_out(1 - 2*x)) / 2 or (1 + bounce_out(2*x - 1)) / 2
        end
        if style == "Linear" then return x end
        if style == "Quad" then return x < 0.5 and 2 * x * x or 1 - 2 * (1 - x) ^ 2 end
        if style == "Cubic" then return x < 0.5 and 4 * x ^ 3 or 1 - 4 * (1 - x) ^ 3 end
        if style == "Quart" then return x < 0.5 and 8 * x ^ 4 or 1 - 8 * (1 - x) ^ 4 end
        if style == "Quint" then return x < 0.5 and 16 * x ^ 5 or 1 - 16 * (1 - x) ^ 5 end
        if style == "Sine" then return -(math.cos(math.pi * x) - 1) / 2 end
        if style == "Exponential" or style == "Expo" then
            if x == 0 then return 0 end
            if x == 1 then return 1 end
            return x < 0.5 and 2 ^ (20 * x - 10) / 2 or (2 - 2 ^ (-20 * x + 10)) / 2
        end
        if style == "Circular" or style == "Circ" then
            return x < 0.5
                and (1 - math.sqrt(1 - (2 * x) ^ 2)) / 2
                or (math.sqrt(1 - (-2 * x + 2) ^ 2) + 1) / 2
        end
        return x
    end
    local mode = dir_name
    if mode == "Out" then
        return ease_out(style_name, a)
    elseif mode == "InOut" or mode == "InOutQuad" then
        return ease_inout(style_name, a)
    end
    return ease_in(style_name, a)
end

methods.GetUserCFrame = function(self, userCFrame)
    local pn = st.reg[self] or "VRService"
    out(string.format("local userCF = %s:GetUserCFrame(%s)", pn, ser(userCFrame)))
    return CFrame.new(0, 0, 0)
end

methods.GetServerTimeNow = function(self)
    local pn = st.reg[self] or "workspace"
    out(string.format("local serverTime = %s:GetServerTimeNow()", pn))
    return os.clock()
end

-- Job-local collision-group metadata. No broadphase, contacts, or server authority.
methods._engine_note = function(name)
    st.__engine_simulations = st.__engine_simulations or {}
    if not st.__engine_simulations[name] then
        st.__engine_simulations[name] = true
        _print("SIMULATED ENGINE API: " .. name .. "; local state only; trace is incomplete")
    end
end
methods._physics_state = function(self)
    if not st.propstore[self] or st.propstore[self].ClassName ~= "PhysicsService" then _err("expected PhysicsService", 3) end
    methods._engine_note("PhysicsService collision groups")
    if not st.__physics_groups then
        local default = {name = "Default", id = 0, mask = 4294967295}
        st.__physics_groups = {byName = {Default = default}, byId = {[0] = default}}
    end
    return st.__physics_groups
end
methods._physics_name = function(name)
    if _type(name) ~= "string" or #name == 0 or #name > 100 then _err("invalid local collision group name", 3) end
    return name
end
methods._physics_log = function(self, method, args, result)
    local prefix = result and ("local " .. result .. " = ") or ""
    out(prefix .. (st.reg[self] or "PhysicsService") .. ":" .. method .. "(" .. table.concat(args, ", ") .. ")")
end
methods._physics_register = function(self, name, method)
    local state = methods._physics_state(self)
    methods._physics_name(name)
    if state.byName[name] then _err("collision group already registered", 3) end
    local id
    for i = 1, 31 do if not state.byId[i] then id = i; break end end
    if not id then _err("maximum of 32 collision groups reached", 3) end
    local group = {name = name, id = id, mask = 4294967295}
    state.byName[name], state.byId[id] = group, group
    methods._physics_log(self, method, {q(name)}, method == "CreateCollisionGroup" and "collisionGroupId" or nil)
    return id
end
methods.RegisterCollisionGroup = function(self, name)
    methods._physics_register(self, name, "RegisterCollisionGroup")
end
methods.CreateCollisionGroup = function(self, name)
    return methods._physics_register(self, name, "CreateCollisionGroup")
end
methods.IsCollisionGroupRegistered = function(self, name)
    local state = methods._physics_state(self)
    methods._physics_name(name)
    methods._physics_log(self, "IsCollisionGroupRegistered", {q(name)}, "registered")
    return state.byName[name] ~= nil
end
methods.GetMaxCollisionGroups = function(self)
    methods._physics_state(self)
    methods._physics_log(self, "GetMaxCollisionGroups", {}, "maxCollisionGroups")
    return 32
end
methods.GetCollisionGroupId = function(self, name)
    local state = methods._physics_state(self)
    methods._physics_name(name)
    local group = state.byName[name]
    if not group then _err("collision group is not registered", 2) end
    methods._physics_log(self, "GetCollisionGroupId", {q(name)}, "collisionGroupId")
    return group.id
end
methods.GetCollisionGroupName = function(self, id)
    local state = methods._physics_state(self)
    if _type(id) ~= "number" or id % 1 ~= 0 or id < 0 or id > 31 then _err("collision group ID must be 0..31", 2) end
    methods._physics_log(self, "GetCollisionGroupName", {ser(id)}, "collisionGroupName")
    return state.byId[id] and state.byId[id].name or ""
end
methods._physics_list = function(self, legacy)
    local state = methods._physics_state(self)
    local result = {}
    for id = 0, 31 do
        local group = state.byId[id]
        if group then
            local mask = group.mask >= 2147483648 and group.mask - 4294967296 or group.mask
            local entry = {name = group.name, mask = mask}
            if legacy then entry.id = id end
            table.insert(result, entry)
        end
    end
    local var = mkvar(result, "collisionGroups")
    methods._physics_log(self, legacy and "GetCollisionGroups" or "GetRegisteredCollisionGroups", {}, var)
    return result
end
methods.GetRegisteredCollisionGroups = function(self) return methods._physics_list(self, false) end
methods.GetCollisionGroups = function(self) return methods._physics_list(self, true) end
methods.CollisionGroupSetCollidable = function(self, first, second, collidable)
    local state = methods._physics_state(self)
    methods._physics_name(first); methods._physics_name(second)
    if _type(collidable) ~= "boolean" then _err("collidable must be a boolean", 2) end
    local a, b = state.byName[first], state.byName[second]
    if not a or not b then _err("collision group is not registered", 2) end
    local abit, bbit = _native_bit32.lshift(1, a.id), _native_bit32.lshift(1, b.id)
    if collidable then
        a.mask = _native_bit32.bor(a.mask, bbit); b.mask = _native_bit32.bor(b.mask, abit)
    else
        a.mask = _native_bit32.band(a.mask, _native_bit32.bnot(bbit))
        b.mask = _native_bit32.band(b.mask, _native_bit32.bnot(abit))
    end
    methods._physics_log(self, "CollisionGroupSetCollidable", {q(first), q(second), ser(collidable)})
end
methods.CollisionGroupsAreCollidable = function(self, first, second)
    local state = methods._physics_state(self)
    methods._physics_name(first); methods._physics_name(second)
    methods._physics_log(self, "CollisionGroupsAreCollidable", {q(first), q(second)}, "groupsCollidable")
    local a, b = state.byName[first], state.byName[second]
    if not a or not b then return true end
    return _native_bit32.band(a.mask, _native_bit32.lshift(1, b.id)) ~= 0
end
methods._physics_unregister = function(self, name, method)
    local state = methods._physics_state(self)
    methods._physics_name(name)
    if name == "Default" then _err("cannot unregister Default", 3) end
    local group = state.byName[name]
    if group then
        local flag = _native_bit32.lshift(1, group.id)
        for _, other in _pairs(state.byName) do other.mask = _native_bit32.bor(other.mask, flag) end
        state.byName[name], state.byId[group.id] = nil, nil
    end
    methods._physics_log(self, method, {q(name)})
end
methods.UnregisterCollisionGroup = function(self, name) return methods._physics_unregister(self, name, "UnregisterCollisionGroup") end
methods.RemoveCollisionGroup = function(self, name) return methods._physics_unregister(self, name, "RemoveCollisionGroup") end
methods.RenameCollisionGroup = function(self, from, to)
    local state = methods._physics_state(self)
    methods._physics_name(from); methods._physics_name(to)
    if from == "Default" or to == "Default" then _err("cannot rename Default", 2) end
    local group = state.byName[from]
    if group and from ~= to then
        if state.byName[to] then _err("collision group name already registered", 2) end
        state.byName[from] = nil; state.byName[to] = group; group.name = to
    end
    methods._physics_log(self, "RenameCollisionGroup", {q(from), q(to)})
end
methods._physics_part = function(part)
    if not isproxy(part) or not st.propstore[part] or not methods.IsA(part, "BasePart") then
        _err("expected BasePart", 3)
    end
end
methods.CollisionGroupContainsPart = function(self, name, part)
    local state = methods._physics_state(self)
    methods._physics_name(name); methods._physics_part(part)
    if not state.byName[name] then _err("collision group is not registered", 2) end
    methods._physics_log(self, "CollisionGroupContainsPart", {q(name), ser(part)}, "groupContainsPart")
    return part.CollisionGroup == name
end
methods.SetPartCollisionGroup = function(self, part, name)
    local state = methods._physics_state(self)
    methods._physics_name(name); methods._physics_part(part)
    if not state.byName[name] then _err("collision group is not registered", 2) end
    methods._physics_log(self, "SetPartCollisionGroup", {ser(part), q(name)})
    part.CollisionGroup = name
end

methods.GetTranslatorForPlayerAsync = function(self, player)
    local pn = st.reg[self] or "LocalizationService"
    local r = mkpx("Translator", false)
    local v = mkvar(r, "translator")
    st.propstore[r] = { ClassName = "Translator", Name = "Translator" }
    out(string.format("local %s = %s:GetTranslatorForPlayerAsync(%s)", v, pn, ser(player)))
    return r
end

methods.IsTenFootInterface = function(self)
    local pn = st.reg[self] or "GuiService"
    out(string.format("local isTFI = %s:IsTenFootInterface()", pn))
    return false
end

methods.GetLastInputType = function(self)
    local pn = st.reg[self] or "UserInputService"
    out(string.format("local lastInput = %s:GetLastInputType()", pn))
    return Enum.UserInputType.None
end
-- RenderDoc is a host/native operation, not something the Luau mock can do.
-- Record the attempt, then explicitly report that no capture was made.
methods.RenderdocTriggerCapture = function(self)
    local pn = st.reg[self] or "RenderingTest"
    out(string.format("%s:RenderdocTriggerCapture()", pn))
    _err("RenderDoc capture is unavailable in CatLog's simulated environment")
end
-- Audio graph simulation. No audio is rendered or captured. Pin names below
-- follow the documented classes; unknown classes are rejected explicitly.
do
local audio_many_pins = { "Left", "Right", "Center", "SurroundLeft", "SurroundRight",
    "BackLeft", "BackRight", "Sub", "TopLeft", "TopRight", "TopBackLeft", "TopBackRight" }
local audio_pin_shapes = {
    AudioDeviceInput = { false, true }, AudioDeviceOutput = { true, false },
    AudioPlayer = { false, true }, AudioTextToSpeech = { false, true },
    AudioEmitter = { true, false }, AudioListener = { false, true },
    AudioAnalyzer = { true, false }, AudioSpeechToText = { true, false },
    AudioFader = { true, true }, AudioCompressor = { true, true },
    AudioChorus = { true, true }, AudioDistortion = { true, true },
    AudioEcho = { true, true }, AudioEqualizer = { true, true },
    AudioFilter = { true, true }, AudioFlanger = { true, true },
    AudioReverb = { true, true }, AudioChannelSplitter = { true, true },
    AudioChannelMixer = { true, true },
}
local function audio_pins(instance, output)
    local props = st.propstore[instance]
    local class = props and props.ClassName
    local shape = audio_pin_shapes[class]
    if not shape then _err("audio pins unavailable for " .. safestr(class), 2) end
    local pins = {}
    if shape[output and 2 or 1] then pins[1] = output and "Output" or "Input" end
    if class == "AudioCompressor" and not output then table.insert(pins, "Sidechain") end
    if (class == "AudioChannelSplitter" and output) or (class == "AudioChannelMixer" and not output) then
        for _, pin in _ipairs(audio_many_pins) do table.insert(pins, pin) end
    end
    return pins
end
local function audio_endpoint_valid(instance, name, output)
    local props = st.propstore[instance]
    if not props or props.__destroyed or not audio_pin_shapes[props.ClassName] then return false end
    return table.find(audio_pins(instance, output), name) ~= nil
end
local function audio_wire_valid(props)
    return props and props.ClassName == "Wire" and not props.__destroyed
        and audio_endpoint_valid(props.SourceInstance, props.SourceName or "Output", true)
        and audio_endpoint_valid(props.TargetInstance, props.TargetName or "Input", false)
end
methods._audio_wire_connected = function(wire)
    local props = st.propstore[wire]
    if not audio_wire_valid(props) then return false end
    -- Detect cycles in the simulated topology, never report a cyclic connection
    -- as connected. Roblox may resolve simultaneous cycles differently.
    local target, source = props.TargetInstance, props.SourceInstance
    local queue, seen = {target}, { [target] = true }
    local i = 1
    while i <= #queue do
        local node = queue[i]; i = i + 1
        if rawequal(node, source) then return false end
        for other, otherprops in _pairs(st.propstore) do
            if not rawequal(other, wire) and audio_wire_valid(otherprops)
                and rawequal(otherprops.SourceInstance, node) and not seen[otherprops.TargetInstance] then
                seen[otherprops.TargetInstance] = true
                table.insert(queue, otherprops.TargetInstance)
            end
        end
    end
    return true
end
methods.GetInputPins = function(self) return audio_pins(self, false) end
methods.GetOutputPins = function(self) return audio_pins(self, true) end
methods.GetConnectedWires = function(self, pin)
    if _type(pin) ~= "string" then _err("pin must be a string", 2) end
    local result = {}
    for wire, props in _pairs(st.propstore) do
        if methods._audio_wire_connected(wire) and
            ((rawequal(props.SourceInstance, self) and props.SourceName == pin) or
             (rawequal(props.TargetInstance, self) and props.TargetName == pin)) then
            table.insert(result, wire)
        end
    end
    return result
end
methods.SetUserIdAccessList = function(self, ids)
    if _type(ids) ~= "table" then _err("expected a list of user IDs", 2) end
    local copy = {}
    for i, id in _ipairs(ids) do
        if _type(id) ~= "number" or id % 1 ~= 0 then _err("user IDs must be integers", 2) end
        copy[i] = id
    end
    st.propstore[self]._userIdAccessList = copy
end
methods.GetUserIdAccessList = function(self)
    return table.clone(st.propstore[self]._userIdAccessList or {})
end
methods.GetSpectrum = function(self)
    -- A disconnected analyzer has no incoming audio in this simulated runtime.
    -- Connected signal processing is not implemented, so do not invent bins.
    if #methods.GetConnectedWires(self, "Input") ~= 0 then
        _err("audio spectrum unavailable for connected simulated audio", 2)
    end
    return {}
end
-- A limited rich-text projection, not a full rendering or localization engine.
methods._content_text = function(text, rich)
    if not rich then return text end
    local supported = { b=true, i=true, u=true, s=true, font=true, stroke=true,
        smallcaps=true, uppercase=true, sc=true, uc=true }
    text = text:gsub("<([^<>]+)>", function(tag)
        local name = tag:match("^%s*/?%s*([%a]+)")
        name = name and name:lower()
        if name == "br" and tag:match("^%s*[Bb][Rr]%s*/%s*$") then return "\n" end
        if name and supported[name] then return "" end
        return "<" .. tag .. ">"
    end)
    local entities = { lt="<", gt=">", quot='"', apos="'", amp="&" }
    return (text:gsub("&([%a]+);", function(entity) return entities[entity] or ("&"..entity..";") end))
end
end -- audio and rich-text helper scope
for _, f in _pairs(methods) do
    reg_c_func(f)
end
local method_cache = {}
local function wrap_method(mname)
    -- Roblox methods are functions, not callable tables. Cache a real Luau
    -- function per method and dispatch on the receiver at call time.
    if method_cache[mname] then return method_cache[mname] end
    local ms = safestr(mname)
    local f = function(self, ...)
        if not isproxy(self) then
            _err("Expected an Instance when calling " .. ms, 2)
        end
        if methods[mname] then return methods[mname](self, ...) end
        -- Unknown methods remain trace-only approximations, not functional
        -- implementations of the underlying Roblox engine or its privileges.
        local className = st.propstore[self] and st.propstore[self].ClassName or "Instance"
        local apiName = className .. ":" .. ms
        st.unsupported_mock_apis = st.unsupported_mock_apis or {}
        if not st.unsupported_mock_apis[apiName] then
            st.unsupported_mock_apis[apiName] = true
            _print("UNSUPPORTED MOCK API: " .. apiName .. "; trace is incomplete")
        end
        local args = _pack(...)
        local pname = st.reg[self] or "obj"
        local result = mkpx(ms, false)
        local v = mkvar(result, ms, nil, ms)
        local sargs = {}
        for i = 1, args.n do table.insert(sargs, ser(args[i], 1)) end
        out(string.format("local %s = %s:%s(%s)", v, pname, ms, table.concat(sargs, ", ")))
        return result
    end
    reg_c_func(f)
    method_cache[mname] = f
    return f
end
local function wrapshell(target)
    if not isproxy(target) then
        return target
    end
    local shell = {}
    st.reg[shell] = st.reg[target]
    st.propstore[shell] = st.propstore[target]
    st.parentmap[shell] = st.parentmap[target]
    rawset(shell, px_mark, true)
    rawset(shell, "__pxid", rawget(target, "__pxid"))
    _setmt(shell, _getmt(target))
    return shell
end
mkpx = function(hint, isroot, parent)
    local px, mt = mktblpx()
    local hs = safestr(hint)
    st.propstore = st.propstore or {}
    st.propstore[px] = {}
    if isroot then
        st.reg[px] = hs
        st.names[hs] = true
    end
    if parent then
        st.parentmap[px] = parent
    end
    mt.__tostring = function()
        return st.propstore[px] and st.propstore[px].Name or hs or "Instance"
    end
    mt.__index = function(t, k)
        if k == px_mark or k == "__pxid" then
            return rawget(t, k)
        end
        if k == "PlaceId" or k == "GameId" then
            return placeid
        end
        if k == "ClassName" then
            return (st.propstore[px] and st.propstore[px].ClassName)
                or hs
                or "Instance"
        end
        if k == "Name" or k == "name" then
            return (st.propstore[px] and st.propstore[px].Name)
                or hs
                or "Object"
        end
        if k == "Workspace" and (st.reg[px] == "game" or hs == "game") then
            return workspace
        end
        local className = st.propstore[px] and st.propstore[px].ClassName
            or hs
            or "Instance"
        if className == "Debris" and k == "MaxItems" then return 1000 end
        if className == "Player" then
            if k == "Team" then return st.propstore[px].Team end
            if k == "TeamColor" then return st.propstore[px].TeamColor or BrickColor.new("White") end
        elseif className == "Team" and k == "TeamColor" then
            return st.propstore[px].TeamColor or BrickColor.new("White")
        end
        if (k == "CollisionGroup" or k == "CollisionGroupId") and methods.IsA(px, "BasePart") then
            local name = st.propstore[px].CollisionGroup or "Default"
            if k == "CollisionGroup" then return name end
            local group = st.__physics_groups and st.__physics_groups.byName[name]
            return group and group.id or 0
        end
        local child = find_first_child_helper(px, k, false)
        -- Engine members take precedence over children with the same name.
        if child and not (is_roblox_class(className) and find_member(className, k)) then
            return child
        end
        if
            st.reg[px] == "game"
            or (st.propstore[px] and st.propstore[px].ClassName == "DataModel")
        then
            for _, sname in ipairs(all_services) do
                if sname == k then
                    return methods.GetService(px, k)
                end
            end
        end
        local member = nil
        if is_roblox_class(className) then
            member = find_member(className, k)
            if not member then
                if methods[k] then
                    return wrap_method(k)
                end
                if is_roblox_class(className) then
                    return nil
                end
                local newch = mkpx(k, false, px)
                st.propstore[newch] = { Name = k }
                st.parentmap[newch] = px
                return newch
            end
        end
        if member and (member.Type == "Function" or member.Type == "YieldFunction") then
            return wrap_method(k)
        end
        if className == "Wire" and k == "Connected" then
            return methods._audio_wire_connected(px)
        end
        if className == "Wire" and (k == "SourceInstance" or k == "TargetInstance") then
            return st.propstore[px][k]
        end
        if k == "ContentText" and (className == "TextLabel" or className == "TextButton" or className == "TextBox") then
            local props = st.propstore[px]
            return methods._content_text(props.Text or "", props.RichText == true)
        end
        if st.propstore[px] and st.propstore[px][k] ~= nil then
            return st.propstore[px][k]
        end
        if methods[k] then
            return wrap_method(k)
        end
        -- Class metadata must take precedence over same-named defaults of
        -- unrelated classes (e.g. GuiObject.Size vs BasePart.Size).
        if member and member.Type == "Property" and member.ValueType then
            local vt = member.ValueType
            if ((k == "Position" or k == "Size") and vt.Name == "UDim2")
                or (k == "Size" and vt.Category == "Primitive")
                or (k == "Orientation" and vt.Category == "Enum")
                or (k == "Transparency" and vt.Name == "NumberSequence")
                or (k == "CustomPhysicalProperties" and vt.Name == "PhysicalProperties") then
                if k == "CustomPhysicalProperties" then return nil end
                return get_default_property_value(k, vt, className)
            end
        end
        if member and member.Type == "Event" then
            if className == "RunService" and methods._rs_event(k) then methods._rs_state(px) end
            -- A property access should return the same signal for this instance,
            -- without copying signal objects to clones or other instances.
            st.signal_cache = st.signal_cache or {}
            local signals = st.signal_cache[px]
            if not signals then
                signals = {}
                st.signal_cache[px] = signals
            end
            if not signals[k] then
                local pn = st.reg[px] or hs or "obj"
                local sig = mkpx(pn .. "." .. k, false, px)
                rawset(sig, "__signal", true)
                st.propstore[sig].__signal_destroyed = st.propstore[px].__destroyed == true
                if k == "Changed" or k == "AttributeChanged" or k == "ChildAdded" or
                    k == "ChildRemoved" or k == "AncestryChanged" or k == "Destroying" or
                    k == "DescendantAdded" or k == "DescendantRemoving" or
                    (className == "Humanoid" and k == "HealthChanged") or
                    (className == "BindableEvent" and k == "Event") or
                    (className == "Team" and (k == "PlayerAdded" or k == "PlayerRemoved")) or
                    (className == "RunService" and methods._rs_event(k)) then
                    rawset(sig, "__functional_signal", true)
                end
                st.reg[sig] = pn .. "." .. k
                signals[k] = sig
            end
            return signals[k]
        end
        if k == "Parent" then
            return st.parentmap[px] or nil
        end
        if k == "Name" then
            return st.propstore[px] and st.propstore[px].Name or hs or "Object"
        end
        if k == "ClassName" then
            return className
        end
        if k == "Connected" then
            return st.propstore[px]
                    and st.propstore[px].Connected ~= nil
                    and st.propstore[px].Connected
                or true
        end
        if k == "TouchEnabled" then
            return false
        end
        if k == "EnableVoiceVolumeControls" then
            return st.propstore[px] and st.propstore[px].EnableVoiceVolumeControls or true
        end
        -- real per-class property defaults (Roblox documented values)
        if k == "Length" and className == "RotationCurve" then
            return #(st.propstore[px].__curve_keys or {})
        end
        if k == "AbsoluteSize" and methods.IsA(px, "GuiObject") then
            -- Basic layout: UDim2 scales/offsets relative to parent GUI or
            -- simulated viewport. Constraints and automatic sizing omitted.
            local size = px.Size
            local parent = st.parentmap[px]
            local available = Vector2.new(0, 0)
            if parent and methods.IsA(parent, "GuiObject") then available = parent.AbsoluteSize
            elseif parent and methods.IsA(parent, "LayerCollector") then available = workspace.CurrentCamera.ViewportSize end
            return Vector2.new(size.X.Scale*available.X + size.X.Offset, size.Y.Scale*available.Y + size.Y.Offset)
        end
        if k == "FieldOfView" then
            return st.propstore[px] and st.propstore[px].FieldOfView or 70
        end
        if k == "Volume" then
            return st.propstore[px] and st.propstore[px].Volume or 0.5
        end
        if k == "MaxDistance" then
            return st.propstore[px] and st.propstore[px].MaxDistance or 10000
        end
        if k == "EmitterSize" then
            return st.propstore[px] and st.propstore[px].EmitterSize or 10
        end
        if k == "Neutral" then
            return st.propstore[px] and st.propstore[px].Neutral or true
        end
        if k == "AutoButtonColor" then
            return st.propstore[px] and st.propstore[px].AutoButtonColor or true
        end
        if k == "CellSize" then
            return st.propstore[px] and st.propstore[px].CellSize
                or UDim2.new(0, 100, 0, 100)
        end
        if k == "SortOrder" then
            return st.propstore[px] and st.propstore[px].SortOrder
                or Enum.SortOrder.Name
        end
        if k == "MaxActivationDistance" then
            return st.propstore[px] and st.propstore[px].MaxActivationDistance or 10
        end
        if k == "Brightness" then
            return st.propstore[px] and st.propstore[px].Brightness or 1
        end
        if k == "Angle" then
            return st.propstore[px] and st.propstore[px].Angle or 90
        end
        if k == "Density" then
            return st.propstore[px] and st.propstore[px].Density
                or 0.39500001072883606
        end
        if k == "BackgroundColor" then
            return st.propstore[px] and st.propstore[px].BackgroundColor
                or BrickColor.new("Institutional white")
        end
        if k == "FontSize" then
            return st.propstore[px] and st.propstore[px].FontSize
                or Enum.FontSize.Size8
        end
        if k == "Ambient" then
            return Color3.new(0.5, 0.5, 0.5)
        end
        if k == "OutdoorAmbient" then
            return Color3.new(0.5, 0.5, 0.5)
        end
        if k == "MoveDirection" then
            return Vector3.new(0, 0, 0)
        end
        if k == "Position" then
            return st.propstore[px] and st.propstore[px].Position
                or Vector3.new(0, 0, 0)
        end
        if k == "Orientation" then
            return Vector3.new(0, 0, 0)
        end
        if k == "CFrame" then
            return st.propstore[px] and st.propstore[px].CFrame
                or CFrame.new(0, 0, 0)
        end
        if k == "Size" then
            -- real Roblox Part default: 4 x 1.2 x 2 studs
            return st.propstore[px] and st.propstore[px].Size
                or Vector3.new(4, 1.2, 2)
        end
        if k == "Color" then
            -- Medium stone grey (163, 162, 165)
            return Color3.new(163 / 255, 162 / 255, 165 / 255)
        end
        if k == "BrickColor" then
            return BrickColor.new("Medium stone grey")
        end
        if k == "CurrentCamera" then
            if not st.propstore[px].CurrentCamera then
                local cam = mkpx("Camera", false, px)
                st.propstore[cam] = { ClassName = "Camera", Name = "Camera" }
                local pn = st.reg[px] or "workspace"
                local v = mkvar(cam, "Camera")
                out(string.format("local %s = %s.CurrentCamera", v, pn))
                st.propstore[px].CurrentCamera = cam
            end
            return st.propstore[px].CurrentCamera
        end
        if k == "DistributedGameTime" then
            return os.clock()
        end
        if k == "JobId" then
            return "00000000-0000-0000-0000-000000000000"
        end
        if k == "LocalPlayer" then
            local lp = st.propstore[px] and st.propstore[px].LocalPlayer
            if lp then
                local lpv = mkvar(lp, "LocalPlayer")
                out(string.format('local %s = game:GetService("Players").LocalPlayer', lpv))
                return lp
            end
            if not st.propstore[px].LocalPlayer then
                local lp = mkpx("LocalPlayer", false, px)
                local lpv = mkvar(lp, "LocalPlayer")
                local pn2 = st.reg[px] or "Players"
                if
                    (
                        st.propstore[px]
                        and st.propstore[px].ClassName == "Players"
                    ) or pn2:match("^Players_%d*$")
                then
                    pn2 = 'game:GetService("Players")'
                end
                out(string.format('local %s = game:GetService("Players").LocalPlayer', lpv))
                st.propstore[lp] = {
                    UserId = 4352828284,
                    CharacterAppearanceId = 43528282848,
                    Name = "vole7vin",
                    DisplayName = "vole7vin",
                    ClassName = "Player",
                }
                st.propstore[px].LocalPlayer = lp
            end
            return st.propstore[px].LocalPlayer
        end
        if k == "Character" then
            if st.propstore[px] and st.propstore[px].Character ~= nil then
                return st.propstore[px].Character
            end
            local lp_proxy = nil
            if st.services and st.services["Players"] then
                local ps = st.propstore[st.services["Players"]]
                if ps then
                    lp_proxy = ps.LocalPlayer
                end
            end
            if not rawequal(px, lp_proxy) then
                return nil
            end
            if not st.propstore[px].Character then
                local char = mkpx("Character", false, px)
                st.propstore[char] = {
                    ClassName = "Model",
                    Name = st.propstore[px] and st.propstore[px].Name
                        or "Character",
                }
                local pn = st.reg[px] or "Character"
                local v = mkvar(char, "Character")
                out(string.format('local %s = game:GetService("Players").LocalPlayer.Character', v))
                st.propstore[px].Character = char
                local function addchild(cname, cclass, parentpx)
                    local c = mkpx(cname, false, parentpx)
                    st.propstore[c] = { ClassName = cclass, Name = cname }
                    st.parentmap[c] = parentpx
                    return c
                end
                addchild("Animate", "LocalScript", char)
                local hrp = addchild("HumanoidRootPart", "Part", char)
                st.propstore[hrp].CanCollide = true
                st.propstore[hrp].ReceiveAge = 0
                st.propstore[hrp].AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                addchild("Head", "Part", char)
                local torso = addchild("Torso", "Part", char)
                local rootJointR6 = addchild("RootJoint", "Motor6D", torso)
                st.propstore[rootJointR6].C0 = CFrame.new()
                st.propstore[rootJointR6].C1 = CFrame.new()
                local lowerTorso = addchild("LowerTorso", "Part", char)
                local rootJoint = addchild("RootJoint", "Motor6D", lowerTorso)
                st.propstore[rootJoint].C0 = CFrame.new()
                st.propstore[rootJoint].C1 = CFrame.new()
                addchild("Left Arm", "Part", char)
                addchild("Right Arm", "Part", char)
                addchild("Left Leg", "Part", char)
                addchild("Right Leg", "Part", char)
                local hum = addchild("Humanoid", "Humanoid", char)
                st.propstore[hum].Health = 100
                st.propstore[hum].MaxHealth = 100
                st.propstore[hum].WalkSpeed = 16
                st.propstore[hum].JumpPower = 50
                st.propstore[hum].DisplayName = st.propstore[px]
                        and st.propstore[px].DisplayName
                    or "Character"
                st.propstore[hum].RigType = Enum.HumanoidRigType.R15
                st.propstore[hum].MaxSlopeAngle = 89
                st.propstore[hum].HipHeight = 2
                st.propstore[hum].FloorMaterial = Enum.Material.Plastic
            end
            return st.propstore[px].Character
        end
        if k == "Humanoid" then
            if not st.propstore[px].Humanoid then
                local h = mkpx("Humanoid", false, px)
                st.propstore[h] = {
                    Health = 100,
                    MaxHealth = 100,
                    WalkSpeed = 16,
                    JumpPower = 50,
                    JumpHeight = 7.2,
                    HipHeight = 2,
                    AutoRotate = true,
                    MoveDirection = Vector3.new(0, 0, 0),
                    ClassName = "Humanoid",
                    Name = "Humanoid",
                    DisplayName = st.propstore[px]
                            and st.propstore[px].DisplayName
                        or "Humanoid",
                }
                local pn = st.reg[px] or "char"
                local v = mkvar(h, "Humanoid")
                out(
                    string.format(
                        'local %s = game:GetService("Players").LocalPlayer.Character:FindFirstChildOfClass("Humanoid")',
                        v
                    )
                )
                st.propstore[px].Humanoid = h
            end
            return st.propstore[px].Humanoid
        end
        if k == "HumanoidRootPart" then
            if not st.propstore[px].HumanoidRootPart then
                local hrp = mkpx("HumanoidRootPart", false, px)
                st.propstore[hrp] = {
                    Position = Vector3.new(0, 5, 0),
                    CFrame = CFrame.new(0, 5, 0),
                    ClassName = "Part",
                    Name = "HumanoidRootPart",
                }
                local pn = st.reg[px] or "char"
                local v = mkvar(hrp, "HumanoidRootPart")
                out(
                    string.format(
                        'local %s = game:GetService("Players").LocalPlayer.Character:FindFirstChild("HumanoidRootPart")',
                        v
                    )
                )
                st.propstore[px].HumanoidRootPart = hrp
            end
            return st.propstore[px].HumanoidRootPart
        end
        if k == "RootPart" then
            if not st.propstore[px].RootPart then
                local rp = mkpx("RootPart", false, px)
                st.propstore[rp] = { ClassName = "Part", Name = "RootPart" }
                local pn = st.reg[px] or "char"
                local v = mkvar(rp, "RootPart")
                out(
                    string.format(
                        'local %s = %s:FindFirstChild("RootPart")',
                        v,
                        pn
                    )
                )
                st.propstore[px].RootPart = rp
            end
            return st.propstore[px].RootPart
        end
        if k == "PrimaryPart" and className == "Model" then
            return st.propstore[px].PrimaryPart
        end
        if k == "UserId" then
            return st.propstore[px] and st.propstore[px].UserId or 1
        end
        if k == "ClientGitHash" then
            return "abc123def456"
        end
        if k == "DisplayName" then
            if st.propstore[px] and st.propstore[px].DisplayName ~= nil then
                return st.propstore[px].DisplayName
            end
            if className == "Humanoid" then
                local lp = st.propstore[game] and st.propstore[game].LocalPlayer
                if lp and st.propstore[lp] and st.propstore[lp].DisplayName then
                    return st.propstore[lp].DisplayName
                end
            end
            return "vole7vin"
        end
        local pn = st.reg[px] or hs or "obj"
        if pn:match("^Enum") then
            local ep = pn .. "." .. k
            local ev = mkpx(ep, false)
            rawset(ev, "__enumitem", true)
            st.reg[ev] = ep
            return ev
        end
        if member and member.Type == "Property" then
            return get_default_property_value(k, member.ValueType, className)
        end
        return wrap_method(k)
    end
    mt.__newindex = function(t, k, v)
        if k == px_mark or k == "__pxid" then
            rawset(t, k, v)
            return
        end
        if not st.reg[px] then
            local hint_name = (st.propstore[px] and st.propstore[px].Name)
                or hs
                or "obj"
            local v2 = mkvar(px, hint_name)
            local par = st.parentmap[px]
            local pn = (par and st.reg[par]) or "workspace"
            out(
                string.format(
                    'local %s = %s:FindFirstChild("%s")',
                    v2,
                    pn,
                    hint_name
                )
            )
        end
        local pn = st.reg[px] or hs or "obj"
        if k == "Parent" then
            if st.propstore[px] and (st.propstore[px].__destroyed or st.propstore[px].__parent_locked) then
                _err("Parent of destroyed instance is locked")
            end
            if px == game or px == workspace then _err("Parent cannot be set") end
            for _, service in _pairs(st.services or {}) do
                if rawequal(service, px) then _err("Service Parent cannot be set") end
            end
        end
        local className = st.propstore[px] and st.propstore[px].ClassName
            or hs
            or "Instance"
        if className == "Debris" and k == "MaxItems" then _err("Debris.MaxItems cannot be assigned to", 2) end
        if className == "Player" and (k == "Team" or k == "TeamColor" or k == "Neutral") then
            return methods._player_team_write(px, k, v)
        end
        if className == "Team" and k == "TeamColor" and typeof(v) ~= "BrickColor" then
            _err("TeamColor expects BrickColor", 2)
        end
        if k == "CollisionGroupId" and methods.IsA(px, "BasePart") then
            if _type(v) ~= "number" or v % 1 ~= 0 or v < 0 or v > 31 then _err("invalid collision group ID", 2) end
            local group = st.__physics_groups and st.__physics_groups.byId[v]
            if not group and v ~= 0 then _err("collision group is not registered", 2) end
            px.CollisionGroup = group and group.name or "Default"
            return
        end
        if is_roblox_class(className) then
            local member = find_member(className, k)
            if not member then
                _err(
                    tostring(k)
                        .. " is not a valid member of "
                        .. className
                        .. ' "'
                        .. (st.propstore[px].Name or className)
                        .. '"'
                )
            elseif member.Type == "Callback" then
                st.propstore[px] = st.propstore[px] or {}
                st.propstore[px][k] = v
                return
            elseif member.Type ~= "Property" or member.ReadOnly then
                _err(tostring(k) .. " cannot be assigned to")
            end
            if member.ValueType then
                local cat = member.ValueType.Category
                local n = member.ValueType.Name
                if
                    (cat == "Primitive" or (cat == "DataType" and n == "ContentId"))
                    and (n == "string" or n == "Content" or n == "ContentId")
                    and _type(v) ~= "string"
                then
                    _err("Expected string, got " .. typeof(v))
                end
            end
            -- Enforce the documented value categories for these specific
            -- properties; the general property checker is still incomplete.
            if className == "RenderingTest" then
                local expected = ({ CFrame = "CFrame", Position = "Vector3",
                    FieldOfView = "number", QualityLevel = "number" })[k]
                if expected and typeof(v) ~= expected then
                    _err("Expected " .. expected .. ", got " .. typeof(v))
                end
            end
            if k == "Texture" and typeof(v) ~= "string" then
                _err("Expected string, got " .. typeof(v))
            end
        else
            local readonly_props = { ClassName = true }
            if readonly_props[k] then
                return
            end
        end
        if className == "Model" and k == "PrimaryPart" and v ~= nil then
            if not isproxy(v) or typeof(v) ~= "Instance" or not methods.IsA(v, "BasePart") then
                _err("PrimaryPart must be a BasePart or nil")
            end
        end
        if k == "Parent" and v ~= nil and not isproxy(v) then
            _err("Unable to cast value to Object")
        end
        -- GuiService.SelectedObject only accepts GuiObject or nil, not arbitrary Parts from workspace
        if k == "SelectedObject" then
            local cn = st.propstore[px] and st.propstore[px].ClassName
            if cn == "GuiService" then
                if v ~= nil and isproxy(v) then
                    local vpc = st.propstore[v] and st.propstore[v].ClassName
                        or ""
                    local gui_classes = {
                        ScreenGui = true,
                        Frame = true,
                        TextLabel = true,
                        TextButton = true,
                        ImageButton = true,
                        ImageLabel = true,
                        TextBox = true,
                        ScrollingFrame = true,
                        ViewportFrame = true,
                        VideoFrame = true,
                        CanvasGroup = true,
                        BillboardGui = true,
                        SurfaceGui = true,
                    }
                    if not gui_classes[vpc] then
                        _err("Unable to cast value to Object")
                    end
                end
            end
        end
        if k == "Parent" and isproxy(v) then
            local cur = v
            while cur do
                if cur == px then
                    _err(
                        "Attempt to set parent of "
                            .. (st.propstore[px] and st.propstore[px].Name or hs or "Instance")
                            .. " would result in circular reference"
                    )
                end
                cur = st.parentmap[cur]
            end
        end
        st.propstore[px] = st.propstore[px] or {}
        local oldValue
        local cachedSignals = st.signal_cache and st.signal_cache[px]
        if st.propstore[px].__property_signals or (cachedSignals and (cachedSignals.Changed or cachedSignals.HealthChanged)) then
            local ok, value = _pcall(function() return px[k] end)
            if ok then oldValue = value end
        end
        if className == "Camera" and k == "FieldOfView" then
            if _type(v) ~= "number" then _err("FieldOfView expects a number") end
            v = math.clamp(v, 1, 120)
        end
        if className == "Humanoid" and k == "Health" and _type(v) == "number" then
            v = math.clamp(v, 0, st.propstore[px].MaxHealth or 100)
        end
        if className == "IntValue" and k == "Value" then
            if _type(v) ~= "number" then _err("IntValue.Value expects a number") end
            v = v < 0 and math.ceil(v) or math.floor(v)
        end
        if (className == "ImageLabel" or className == "ImageButton") and k == "ImageTransparency" then
            if _type(v) ~= "number" then _err("ImageTransparency expects a number") end
            v = math.clamp(v, 0, 1)
        end
        st.propstore[px][k] = v
        -- RenderingTest exposes both CFrame and Position. Keep the simulated
        -- position in step with CFrame writes; this does not render anything.
        if className == "RenderingTest" and k == "CFrame" and typeof(v) == "CFrame" then
            st.propstore[px].Position = Vector3.new(v.X, v.Y, v.Z)
        end
        if is_roblox_class(className) and methods.IsA(px, "BasePart") then
            if k == "CFrame" and typeof(v) == "CFrame" then
                st.propstore[px].Position = Vector3.new(v.X, v.Y, v.Z)
            elseif k == "Position" and typeof(v) == "Vector3" then
                local cf = st.propstore[px].CFrame
                local rotation = cf and rawget(cf, "__stored") and rawget(cf, "__stored").Rot
                if rotation then
                    st.propstore[px].CFrame = CFrame.new(v.X, v.Y, v.Z, _unpack(rotation))
                else
                    st.propstore[px].CFrame = CFrame.new(v.X, v.Y, v.Z)
                end
            end
        end
        if k == "Parent" then methods._set_parent(px, v) end
        if k ~= "Parent" and oldValue ~= v then
            local signals = st.propstore[px].__property_signals
            if signals then methods._emit_signal(signals[k]) end
            if cachedSignals and className == "Humanoid" and k == "Health" then
                methods._emit_signal(cachedSignals.HealthChanged, v)
            end
            if cachedSignals and cachedSignals.Changed then
                if className:match("Value$") then
                    if k == "Value" then methods._emit_signal(cachedSignals.Changed, v) end
                else
                    methods._emit_signal(cachedSignals.Changed, k)
                end
            end
        end
        local function ser_val(v)
            if isproxy(v) then
                local mt2 = _getmt(v)
                if mt2 and mt2.__typeof == "CFrame" then
                    local s = rawget(v, "__stored") or {}
                    local rot = s.Rot
                    if rot and (rot[1] ~= 1 or rot[2] ~= 0 or rot[3] ~= 0 or
                        rot[4] ~= 0 or rot[5] ~= 1 or rot[6] ~= 0 or
                        rot[7] ~= 0 or rot[8] ~= 0 or rot[9] ~= 1) then
                        local function number_expr(n)
                            if n ~= n then return "0/0" end
                            if n == math.huge then return "math.huge" end
                            if n == -math.huge then return "-math.huge" end
                            return string.format("%.17g", n)
                        end
                        local values = {number_expr(s.X or 0), number_expr(s.Y or 0), number_expr(s.Z or 0)}
                        for i = 1, 9 do values[#values + 1] = number_expr(rot[i]) end
                        return "CFrame.new(" .. table.concat(values, ", ") .. ")"
                    end
                    return string.format(
                        "CFrame.new(%s, %s, %s)",
                        ser(s.X or 0),
                        ser(s.Y or 0),
                        ser(s.Z or 0)
                    )
                end
                if mt2 and mt2.__typeof == "Vector3" then
                    local s = rawget(v, "__stored") or {}
                    return string.format(
                        "Vector3.new(%s, %s, %s)",
                        ser(s.X or 0),
                        ser(s.Y or 0),
                        ser(s.Z or 0)
                    )
                end
                if mt2 and mt2.__typeof == "Color3" then
                    local srep = mt2.__tostring and mt2.__tostring(v) or ""
                    if srep:match("fromRGB") then
                        local s = rawget(v, "__stored") or {}
                        return string.format(
                            "Color3.fromRGB(%s, %s, %s)",
                            ser(math.floor((s.R or 0) * 255)),
                            ser(math.floor((s.G or 0) * 255)),
                            ser(math.floor((s.B or 0) * 255))
                        )
                    end
                    local s = rawget(v, "__stored") or {}
                    return string.format(
                        "Color3.new(%s, %s, %s)",
                        ser(s.R or 0),
                        ser(s.G or 0),
                        ser(s.B or 0)
                    )
                end
                if mt2 and mt2.__typeof == "Vector2" then
                    local s = rawget(v, "__stored") or {}
                    return string.format(
                        "Vector2.new(%s, %s)",
                        ser(s.X or 0),
                        ser(s.Y or 0)
                    )
                end
                if mt2 and mt2.__typeof == "UDim2" then
                    local s = rawget(v, "__stored") or {}
                    local xs = rawget(s.X, "__stored") or {}
                    local ys = rawget(s.Y, "__stored") or {}
                    return string.format(
                        "UDim2.new(%s, %s, %s, %s)",
                        ser(xs.Scale or 0),
                        ser(xs.Offset or 0),
                        ser(ys.Scale or 0),
                        ser(ys.Offset or 0)
                    )
                end
                if mt2 and mt2.__typeof == "UDim" then
                    local s = rawget(v, "__stored") or {}
                    return string.format(
                        "UDim.new(%s, %s)",
                        ser(s.Scale or 0),
                        ser(s.Offset or 0)
                    )
                end
            end
            return ser(v)
        end
        if is_spied(px) then
            out(string.format("if %s then", pn))
            st.ind = st.ind + 1
            out(string.format("%s.%s = %s", pn, safestr(k), ser_val(v)))
            st.ind = math.max(0, st.ind - 1)
            out("end")
        else
            out(string.format("%s.%s = %s", pn, safestr(k), ser_val(v)))
        end
    end
    mt.__call = function(t, ...)
        local pn = st.reg[px] or hs or "func"
        local non_callable = {
            game = true,
            workspace = true,
        }
        if non_callable[pn] then
            error("attempt to call a " .. typeof(t) .. " value")
        end
        if pn == "fenv" or pn == "getgenv" or pn:match("env") then
            return px
        end
        local args = { ... }
        local sargs = {}
        for _, v in _ipairs(args) do
            table.insert(sargs, ser(v))
        end
        local r = mkpx("res", false)
        local v = mkvar(r, "res")
        out(
            string.format("local %s = %s(%s)", v, pn, table.concat(sargs, ", "))
        )
        return r
    end
    local function mkarith(op)
        return function(a, b)
            local pr, pmr = mktblpx()
            local sa = (st.reg[a] or ser(a))
            local sb = (st.reg[b] or ser(b))
            local rs = "(" .. sa .. " " .. op .. " " .. sb .. ")"
            st.reg[pr] = rs
            pmr.__tostring = function()
                return rs
            end
            pmr.__index = mt.__index
            pmr.__add = mkarith("+")
            pmr.__sub = mkarith("-")
            pmr.__mul = mkarith("*")
            pmr.__div = mkarith("/")
            return pr
        end
    end
    mt.__add = mkarith("+")
    mt.__sub = mkarith("-")
    mt.__mul = mkarith("*")
    mt.__div = mkarith("/")
    mt.__mod = mkarith("%")
    mt.__pow = mkarith("^")
    mt.__concat = mkarith("..")
    local function get_rhs_tokens_for_line(line_num)
        if not st.tokens then
            return nil
        end
        local rhs = {}
        local found_eq = false
        for _, t in _ipairs(st.tokens) do
            if t.line == line_num then
                if found_eq then
                    table.insert(rhs, t)
                elseif t.type == "op" and t.value == "=" then
                    found_eq = true
                end
            end
        end
        if #rhs > 0 then
            return rhs
        end
        return nil
    end
    mt.__eq = function(a, b)
        local is_sp = is_spied(a) or is_spied(b)
        if is_sp then
            local ok, info_src = _pcall(dbg.info, 4, "s")
            local is_internal = ok
                and info_src
                and (info_src:match("catlog") or info_src:match("dumpstring"))
            if not is_internal then
                local line_num, line_content = get_current_script_line()
                if line_num and line_content then
                    local var_name = line_content:match(
                        "^%s*local%s+([%w_]+)%s*=%s*"
                    ) or line_content:match(
                        "^%s*([%w_]+)%s*=%s*"
                    )
                    if var_name then
                        local res_px = mkpx(var_name, false)
                        local vname = mkvar(res_px, var_name)
                        st.spied_vars[var_name] = true
                        st.var_map[var_name] = vname
                        local rhs_tokens = get_rhs_tokens_for_line(line_num)
                        local rhs_expr
                        if rhs_tokens then
                            rhs_expr = translate_tokens(rhs_tokens)
                        end
                        if not rhs_expr or rhs_expr == "" then
                            local sa = st.reg[a] or ser(a)
                            local sb = st.reg[b] or ser(b)
                            rhs_expr = string.format("%s == %s", sa, sb)
                        end
                        out(string.format("local %s = %s", vname, rhs_expr))
                    end
                end
            end
            return true
        end
        return rawequal(a, b)
    end
    local function mkcompare(op)
        return function(a, b)
            local is_sp = is_spied(a) or is_spied(b)
            if is_sp then
                local ok, info_src = _pcall(dbg.info, 4, "s")
                local is_internal = ok
                    and info_src
                    and (
                        info_src:match("catlog") or info_src:match("dumpstring")
                    )
                if not is_internal then
                    local line_num, line_content = get_current_script_line()
                    if line_num and line_content then
                        local var_name = line_content:match(
                            "^%s*local%s+([%w_]+)%s*=%s*"
                        ) or line_content:match(
                            "^%s*([%w_]+)%s*=%s*"
                        )
                        if var_name then
                            local res_px = mkpx(var_name, false)
                            local vname = mkvar(res_px, var_name)
                            st.spied_vars[var_name] = true
                            st.var_map[var_name] = vname
                            local rhs_tokens = get_rhs_tokens_for_line(line_num)
                            local rhs_expr
                            if rhs_tokens then
                                rhs_expr = translate_tokens(rhs_tokens)
                            end
                            if not rhs_expr or rhs_expr == "" then
                                local sa = st.reg[a] or ser(a)
                                local sb = st.reg[b] or ser(b)
                                rhs_expr = string.format("%s %s %s", sa, op, sb)
                            end
                            out(string.format("local %s = %s", vname, rhs_expr))
                        end
                    end
                end
                return true
            end
            return false
        end
    end
    mt.__lt = mkcompare("<")
    mt.__le = mkcompare("<=")
    mt.__unm = function(a)
        local r, rm = mktblpx()
        st.reg[r] = "(-" .. (st.reg[a] or ser(a)) .. ")"
        return r
    end
    mt.__len = function()
        return 0
    end
    mt.__tostring = function()
        if st.propstore[px] and st.propstore[px].Name ~= nil then
            return st.propstore[px].Name
        end
        return st.reg[px] or hs or "Object"
    end
    mt.__pairs = function()
        return function()
            return nil
        end, px, nil
    end
    mt.__ipairs = mt.__pairs
    mt.__namecall = function(t, ...)
        st.current_namecall = st.current_namecall or "Index"
        local args = { ... }
        local method = args[1]
        if _type(method) == "string" then
            st.current_namecall = method
        end
        if methods[method] then
            return methods[method](t, _unpack(args, 2))
        end
        local pn = st.reg[t] or "obj"
        local arg_strs = {}
        for i = 2, #args do
            table.insert(arg_strs, ser(args[i]))
        end
        local res = mkpx("result_" .. tostring(method), false)
        local rv = mkvar(res, tostring(method))
        st.reg[res] = rv
        out(
            string.format(
                "local %s = %s:%s(%s)",
                rv,
                pn,
                tostring(method),
                table.concat(arg_strs, ", ")
            )
        )
        return res
    end
    return px
end
get_event_mock_args = function(evname)
    local name_lower = evname:lower()
    if name_lower:match("heartbeat") or name_lower:match("renderstepped") then
        return { 0.016 }
    elseif name_lower:match("stepped") then
        return { 0.1, 0.016 }
    elseif name_lower:match("touched") or name_lower:match("touchended") then
        return { mkpx("Part", false) }
    elseif
        name_lower:match("inputbegan")
        or name_lower:match("inputended")
        or name_lower:match("inputchanged")
    then
        local input_obj = mkpx("InputObject", false)
        st.propstore[input_obj] = {
            KeyCode = Enum.KeyCode.Space,
            UserInputType = Enum.UserInputType.Keyboard,
        }
        return { input_obj, false }
    elseif
        name_lower:match("characteradded")
        or name_lower:match("characterremoving")
    then
        local char = mkpx("Model", false)
        st.propstore[char] = { ClassName = "Model", Name = "Character" }
        local head = mkpx("Head", false, char)
        st.propstore[head] = { ClassName = "Part", Name = "Head" }
        st.parentmap[head] = char
        local hrp = mkpx("HumanoidRootPart", false, char)
        st.propstore[hrp] = { ClassName = "Part", Name = "HumanoidRootPart" }
        st.parentmap[hrp] = char
        local hum = mkpx("Humanoid", false, char)
        st.propstore[hum] =
            { ClassName = "Humanoid", Name = "Humanoid", Health = 100 }
        st.parentmap[hum] = char
        return { char }
    elseif
        name_lower:match("playeradded") or name_lower:match("playerremoving")
    then
        local p = mkpx("Player", false)
        st.propstore[p] = { UserId = 1, Name = "vole7vin" }
        return { p }
    elseif
        name_lower:match("childadded")
        or name_lower:match("childremoved")
        or name_lower:match("descendantadded")
        or name_lower:match("descendantremoving")
    then
        return { mkpx("Instance", false) }
    elseif name_lower:match("changed") then
        return { "Name" }
    elseif name_lower:match("statechanged") then
        return { Enum.HumanoidStateType.None, Enum.HumanoidStateType.Running }
    elseif name_lower:match("messageout") then
        return { "message", Enum.MessageType.MessageOutput }
    end
    return {}
end
get_default_property_value = function(propName, valueType, forClass)
    local category = valueType.Category
    local name = valueType.Name
    -- class-scoped defaults (real Roblox values)
    if forClass == "Path2D" and propName == "Color3" then
        return Color3.new(0, 0, 0)
    end
    if forClass == "Part" and propName == "Color" then
        return Color3.fromRGB(163, 162, 165)
    end
    if forClass == "Path2D" and (propName == "Thickness" or propName == "ZIndex") then
        return 1
    end
    -- real Roblox Part defaults
    if forClass == "Part" and propName == "Size" then
        return Vector3.new(4, 1.2, 2)
    end
    local num_overrides = {
        Health = 100,
        MaxHealth = 100,
        WalkSpeed = 16,
        JumpPower = 50,
        JumpHeight = 7.2,
        HipHeight = 2,
        Size = 5,
        Volume = 1,
        Pitch = 1,
        Brightness = 2,
        SimulationRadius = 1000,
        Thickness = 1,
        ZIndex = 1,
        BorderSizePixel = 1,
        LineThickness = 1,
        MaxControlPoints = 100,
    }
    if category == "Primitive" and num_overrides[propName] then
        return num_overrides[propName]
    end
    local bool_overrides = {
        Visible = true,
        Enabled = true,
        Active = true,
        AutoLocalize = true,
        ResetOnSpawn = true,
        Archivable = true,
        CastShadow = true,
        CollisionEnabled = true,
        ClassicChat = true,
        BubbleChat = false,
        CharacterAutoLoads = true,
        IsLoaded = true,
    }
    if bool_overrides[propName] ~= nil then
        return bool_overrides[propName]
    end
    if category == "Primitive" then
        if name == "bool" then
            return false
        elseif name == "string" then
            return ""
        elseif
            name == "double"
            or name == "float"
            or name == "int"
            or name == "int64"
        then
            return 0
        end
    elseif category == "DataType" then
        if name == "ContentId" then
            return ""
        elseif name == "Vector3" then
            return Vector3.new()
        elseif name == "Vector2" then
            return Vector2.new()
        elseif name == "CFrame" then
            return CFrame.new()
        elseif name == "Color3" then
            return Color3.new(1, 1, 1)
        elseif name == "UDim" then
            return UDim.new()
        elseif name == "UDim2" then
            return UDim2.new()
        elseif name == "TweenInfo" then
            return TweenInfo.new()
        elseif name == "NumberRange" then
            return NumberRange.new(0)
        elseif name == "NumberSequence" then
            return NumberSequence.new(forClass == "Trail" and propName == "WidthScale" and 1 or 0)
        elseif name == "ColorSequence" then
            return ColorSequence.new(Color3.new(1, 1, 1))
        elseif name == "Rect" then
            return Rect.new(0, 0, 0, 0)
        elseif name == "BrickColor" then
            return BrickColor.new("Medium stone grey")
        elseif name == "DateTime" then
            return DateTime.now()
        elseif name == "Font" then
            return Font.new()
        else
            return mkpx(name, false)
        end
    elseif category == "Enum" then
        return Enum[name].None
    end
    return nil
end
-- shared per-type metatables: Luau fires __eq only when both operands
-- carry the SAME metatable object, so type instances must reuse one mt
local type_mt_cache = {}
local function mktypecon(name)
    local ctor = {}
    local ctmt = {}
    local function fill_stored(s)
        s = s or {}
        if name == "Vector3" then
            s.X = s.X or 0
            s.Y = s.Y or 0
            s.Z = s.Z or 0
            s.Magnitude = s.Magnitude or math.sqrt(s.X ^ 2 + s.Y ^ 2 + s.Z ^ 2)
        elseif name == "Vector2" then
            s.X = s.X or 0
            s.Y = s.Y or 0
            s.Magnitude = s.Magnitude or math.sqrt(s.X ^ 2 + s.Y ^ 2)
        elseif name == "UDim" then
            s.Scale = s.Scale or 0
            s.Offset = s.Offset or 0
        elseif name == "UDim2" then
            s.X = s.X or UDim.new()
            s.Y = s.Y or UDim.new()
            s.Width = s.X
            s.Height = s.Y
        elseif name == "Color3" then
            s.R = s.R or 0
            s.G = s.G or 0
            s.B = s.B or 0
        elseif name == "CFrame" then
            s.X = s.X or (s.Position and s.Position.X) or 0
            s.Y = s.Y or (s.Position and s.Position.Y) or 0
            s.Z = s.Z or (s.Position and s.Position.Z) or 0
            s.Position = s.Position or Vector3.new(s.X, s.Y, s.Z)
            s.Rot = s.Rot or {1,0,0, 0,1,0, 0,0,1}
        elseif name == "Ray" then
            s.Origin = s.Origin
                or (Vector3 and Vector3.new(0, 0, 0))
                or { X = 0, Y = 0, Z = 0 }
            s.Direction = s.Direction
                or (Vector3 and Vector3.new(0, 0, -1))
                or { X = 0, Y = 0, Z = -1 }
        end
        return s
    end
    local function mktypeinst(srep, stored)
        stored = fill_stored(stored)
        local px, pmeta = mktblpx()
        rawset(px, "__stored", stored)
        -- per-instance trace representation, readable by the shared
        -- metatable path and by __tostring when the mt is shared below
        rawset(px, "__pxrep", srep)
        pmeta.__typeof = name
        -- receiver-driven: shared mt below means these must resolve the
        -- instance's own srep/stored, not a closure's
        pmeta.__tostring = function(self)
            local rep = rawget(self, "__pxrep")
            if _type(rep) == "string" then
                return rep
            end
            return srep
        end
        pmeta.__index = function(t, k)
            if k == px_mark or k == "__pxid" then
                return rawget(t, k)
            end
            local tstored = rawget(t, "__stored") or stored
            local trep = rawget(t, "__pxrep") or srep
            if k == "__pxrep" then
                return rawget(t, k)
            end
            if tstored[k] ~= nil then
                return tstored[k]
            end
            if
                (name == "Vector3" or name == "Vector2")
                and (k == "Unit" or k == "unit")
            then
                local unit_stored = {}
                local mag = tstored.Magnitude or 1
                if mag > 0 then
                    unit_stored.X = (tstored.X or 0) / mag
                    unit_stored.Y = (tstored.Y or 0) / mag
                    if name == "Vector3" then
                        unit_stored.Z = (tstored.Z or 0) / mag
                    end
                end
                return mktypeinst("(" .. trep .. ".Unit)", unit_stored)
            end
            if name == "CFrame" and k == "Rotation" then
                return mktypeinst("(" .. trep .. ".Rotation)", {
                    X = 0, Y = 0, Z = 0, Rot = tstored.Rot,
                    Position = Vector3.new(0, 0, 0),
                })
            end
            if k == "X" or k == "Y" or k == "Z" or k == "W" then
                return 0
            end
            if k == "R" or k == "G" or k == "B" then
                return 0
            end
            if k == "Scale" or k == "Offset" then
                return 0
            end
            -- Min/Max fall through to the real method wrappers below
            -- (Vector3:Min/Max are functions, not number properties)
            if k == "Time" then
                return 1
            end
            if k == "Value" then
                if name == "ColorSequenceKeypoint" then
                    return Color3 and Color3.new()
                        or mktypeinst("Color3.new(1,1,1)")
                end
                return 0
            end
            if k == "Envelope" then
                return 0
            end
            if k == "Density" then
                return 0.7
            end
            if k == "Friction" or k == "FrictionWeight" then
                return 0.3
            end
            if k == "Elasticity" or k == "ElasticityWeight" then
                return 1
            end
            if
                (name == "Vector3" or name == "Vector2")
                and (k == "Magnitude" or k == "magnitude")
            then
                return stored.Magnitude or 0
            end
            if k == "inverse" or k == "Inverse" then
                local mw2, mmt2 = mktblpx()
                mmt2.__call = function(_, self2, ...)
                    local target =
                        (_type(self2) == "table" and rawget(self2, "__stored"))
                            and self2
                        or t
                    local s2 = rawget(target, "__stored") or {}
                    local rot = s2.Rot
                    local pos = s2.Position
                    local rst = {}
                    if rot then
                        rst.Rot = {
                            rot[1], rot[4], rot[7],
                            rot[2], rot[5], rot[8],
                            rot[3], rot[6], rot[9],
                        }
                        local pst = rawget(pos, "__stored") or pos or {}
                        local ix = -(rst.Rot[1]*(pst.X or 0) + rst.Rot[2]*(pst.Y or 0) + rst.Rot[3]*(pst.Z or 0))
                        local iy = -(rst.Rot[4]*(pst.X or 0) + rst.Rot[5]*(pst.Y or 0) + rst.Rot[6]*(pst.Z or 0))
                        local iz = -(rst.Rot[7]*(pst.X or 0) + rst.Rot[8]*(pst.Y or 0) + rst.Rot[9]*(pst.Z or 0))
                        rst.X = ix; rst.Y = iy; rst.Z = iz
                        rst.Position = Vector3.new(ix, iy, iz)
                    else
                        rst.X = -(s2.X or 0); rst.Y = -(s2.Y or 0); rst.Z = -(s2.Z or 0)
                        rst.Position = Vector3.new(-(s2.X or 0), -(s2.Y or 0), -(s2.Z or 0))
                    end
                    return mktypeinst("("..(rawget(target, "__pxrep") or trep)..":inverse())", rst)
                end
                mmt2.__index = function(_, sk) return nil end
                return mw2
            end
            if
                (name == "CFrame") and (k == "LookVector" or k == "lookVector")
            then
                local strot = tstored.Rot
                if strot then
                    local lx = strot[1] * 0 + strot[2] * 0 + strot[3] * -1
                    local ly = strot[4] * 0 + strot[5] * 0 + strot[6] * -1
                    local lz = strot[7] * 0 + strot[8] * 0 + strot[9] * -1
                    return mktypecon("Vector3")
                            and mktypecon("Vector3").new(lx, ly, lz)
                        or mktypeinst("(" .. trep .. ".LookVector)")
                end
                return mktypecon("Vector3")
                        and mktypecon("Vector3").new(0, 0, -1)
                    or mktypeinst("(" .. trep .. ".LookVector)")
            end
            if
                (name == "CFrame")
                and (k == "RightVector" or k == "rightVector")
            then
                local strot = tstored.Rot
                if strot then
                    local rx = strot[1] * 1 + strot[2] * 0 + strot[3] * 0
                    local ry = strot[4] * 1 + strot[5] * 0 + strot[6] * 0
                    local rz = strot[7] * 1 + strot[8] * 0 + strot[9] * 0
                    return mktypecon("Vector3")
                            and mktypecon("Vector3").new(rx, ry, rz)
                        or mktypeinst("(" .. trep .. ".RightVector)")
                end
                return mktypecon("Vector3")
                        and mktypecon("Vector3").new(1, 0, 0)
                    or mktypeinst("(" .. trep .. ".RightVector)")
            end
            if (name == "CFrame") and (k == "UpVector" or k == "upVector") then
                local strot = tstored.Rot
                if strot then
                    local ux = strot[1] * 0 + strot[2] * 1 + strot[3] * 0
                    local uy = strot[4] * 0 + strot[5] * 1 + strot[6] * 0
                    local uz = strot[7] * 0 + strot[8] * 1 + strot[9] * 0
                    return mktypecon("Vector3")
                            and mktypecon("Vector3").new(ux, uy, uz)
                        or mktypeinst("(" .. trep .. ".UpVector)")
                end
                return mktypecon("Vector3")
                        and mktypecon("Vector3").new(0, 1, 0)
                    or mktypeinst("(" .. trep .. ".UpVector)")
            end
            if (name == "CFrame") and (k == "Position" or k == "p") then
                if tstored.Position then
                    return tstored.Position
                end
                return Vector3 and Vector3.new()
                    or mktypeinst("(" .. trep .. ".Position)")
            end
            if k == "Origin" then
                if tstored.Origin then
                    return tstored.Origin
                end
                return Vector3 and Vector3.new()
                    or mktypeinst("(" .. trep .. ".Origin)")
            end
            if k == "Direction" then
                if tstored.Direction then
                    return tstored.Direction
                end
                return Vector3 and Vector3.new(0, 0, -1)
                    or mktypeinst("(" .. trep .. ".Direction)")
            end
            if k == "Size" then
                return tstored.Size or mktypeinst("(" .. trep .. ".Size)")
            end
            local mw, mmt = mktblpx()
            mmt.__call = function(_, ...)
                local args = { ... }
                -- shared metatable: the receiver is ANY instance of this
                -- type (same mt), not just the closure's px
                local first = args[1]
                if
                    first == mw
                    or first == px
                    or (_type(first) == "table" and _getmt(first) == _getmt(px))
                then
                    table.remove(args, 1)
                end
                local astrs = {}
                for _, v in _ipairs(args) do
                    table.insert(astrs, st.reg[v] or ser(v))
                end

                local rst = {}
                local method = safestr(k)
                if name == "UDim2" and (method == "Lerp" or method == "lerp") then
                    local other, alpha = args[1], args[2]
                    if typeof(other) ~= "UDim2" or _type(alpha) ~= "number" then
                        _err("UDim2:Lerp expects a UDim2 and number", 2)
                    end
                    local x, y, ox, oy = tstored.X, tstored.Y, other.X, other.Y
                    return UDim2.new(x.Scale + (ox.Scale - x.Scale) * alpha,
                        math.round(x.Offset + (ox.Offset - x.Offset) * alpha),
                        y.Scale + (oy.Scale - y.Scale) * alpha,
                        math.round(y.Offset + (oy.Offset - y.Offset) * alpha))
                end
                if name == "Vector3" or name == "Vector2" then
                    if
                        (method == "Lerp" or method == "lerp")
                        and args[1]
                        and args[2]
                    then
                        local other_stored = rawget(args[1], "__stored")
                        local alpha = _tonumber(args[2])
                        if other_stored and alpha then
                            rst.X = (tstored.X or 0)
                                + (other_stored.X - (tstored.X or 0)) * alpha
                            rst.Y = (tstored.Y or 0)
                                + (other_stored.Y - (tstored.Y or 0)) * alpha
                            if name == "Vector3" then
                                rst.Z = (tstored.Z or 0)
                                    + (other_stored.Z - (tstored.Z or 0))
                                        * alpha
                            end
                        end
                    elseif (method == "Dot" or method == "dot") and args[1] then
                        local other_stored = rawget(args[1], "__stored")
                        if other_stored then
                            local dot = (tstored.X or 0) * (other_stored.X or 0)
                                + (tstored.Y or 0) * (other_stored.Y or 0)
                            if name == "Vector3" then
                                dot = dot
                                    + (tstored.Z or 0)
                                        * (other_stored.Z or 0)
                            end
                            return dot
                        end
                    elseif
                        (method == "Cross" or method == "cross")
                        and args[1]
                        and name == "Vector3"
                    then
                        local other_stored = rawget(args[1], "__stored")
                        if other_stored then
                            rst.X = (tstored.Y or 0) * (other_stored.Z or 0)
                                - (tstored.Z or 0) * (other_stored.Y or 0)
                            rst.Y = (tstored.Z or 0) * (other_stored.X or 0)
                                - (tstored.X or 0) * (other_stored.Z or 0)
                            rst.Z = (tstored.X or 0) * (other_stored.Y or 0)
                                - (tstored.Y or 0) * (other_stored.X or 0)
                        end
                    elseif
                        (method == "Cross" or method == "cross")
                        and args[1]
                        and name == "Vector2"
                    then
                        local other_stored = rawget(args[1], "__stored")
                        if other_stored then
                            return (tstored.X or 0) * (other_stored.Y or 0)
                                - (tstored.Y or 0) * (other_stored.X or 0)
                        end
                    elseif
                        (method == "Min" or method == "min")
                        and args[1]
                        and (name == "Vector3" or name == "Vector2")
                    then
                        local o = rawget(args[1], "__stored")
                        if o then
                            rst.X = math.min(tstored.X or 0, o.X or 0)
                            rst.Y = math.min(tstored.Y or 0, o.Y or 0)
                            if name == "Vector3" then
                                rst.Z = math.min(tstored.Z or 0, o.Z or 0)
                            end
                        end
                    elseif
                        (method == "Max" or method == "max")
                        and args[1]
                        and (name == "Vector3" or name == "Vector2")
                    then
                        local o = rawget(args[1], "__stored")
                        if o then
                            rst.X = math.max(tstored.X or 0, o.X or 0)
                            rst.Y = math.max(tstored.Y or 0, o.Y or 0)
                            if name == "Vector3" then
                                rst.Z = math.max(tstored.Z or 0, o.Z or 0)
                            end
                        end
                    elseif
                        (method == "Angle" or method == "angle")
                        and args[1]
                        and name == "Vector3"
                    then
                        local o = rawget(args[1], "__stored")
                        if o then
                            local dot = (tstored.X or 0) * (o.X or 0)
                                + (tstored.Y or 0) * (o.Y or 0)
                                + (tstored.Z or 0) * (o.Z or 0)
                            local maga = tstored.Magnitude or 1
                            local magb = o.Magnitude or 1
                            local c = dot / (maga * magb)
                            c = math.max(-1, math.min(1, c))
                            return math.acos(c)
                        end
                    elseif
                        (method == "FuzzyEq" or method == "fuzzyeq")
                        and args[1]
                        and (name == "Vector3" or name == "Vector2")
                    then
                        local o = rawget(args[1], "__stored")
                        local eps = _tonumber(args[2]) or 1e-5
                        if o then
                            if name == "Vector3" then
                                return math.abs((tstored.X or 0) - (o.X or 0)) <= eps
                                    and math.abs((tstored.Y or 0) - (o.Y or 0)) <= eps
                                    and math.abs((tstored.Z or 0) - (o.Z or 0)) <= eps
                            end
                            return math.abs((tstored.X or 0) - (o.X or 0)) <= eps
                                and math.abs((tstored.Y or 0) - (o.Y or 0)) <= eps
                        end
                    end
                end
                if name == "Ray" then
                    if
                        (method == "ClosestPoint" or method == "closestPoint")
                        and args[1]
                    then
                        -- project (point - origin) onto direction, clamp >= 0
                        local origin = tstored.Origin
                        local direction = tstored.Direction
                        local oss = _type(origin) == "table"
                            and rawget(origin, "__stored") or origin or {}
                        local dss = _type(direction) == "table"
                            and rawget(direction, "__stored") or direction or {}
                        local pss = _type(args[1]) == "table"
                            and rawget(args[1], "__stored") or args[1] or {}
                        local ox, oy, oz = oss.X or 0, oss.Y or 0, oss.Z or 0
                        local dx, dy, dz = dss.X or 0, dss.Y or 0, dss.Z or 0
                        local px, py, pz = pss.X or 0, pss.Y or 0, pss.Z or 0
                        local vx, vy, vz = px - ox, py - oy, pz - oz
                        local dlen2 = dx * dx + dy * dy + dz * dz
                        local t = 0
                        if dlen2 > 0 then
                            t = (vx * dx + vy * dy + vz * dz) / dlen2
                        end
                        if t < 0 then t = 0 end
                        return Vector3.new(ox + dx * t, oy + dy * t, oz + dz * t)
                    elseif
                        (method == "Distance" or method == "distance")
                        and args[1]
                    then
                        local origin = tstored.Origin
                        local direction = tstored.Direction
                        local oss = _type(origin) == "table"
                            and rawget(origin, "__stored") or origin or {}
                        local dss = _type(direction) == "table"
                            and rawget(direction, "__stored") or direction or {}
                        local pss = _type(args[1]) == "table"
                            and rawget(args[1], "__stored") or args[1] or {}
                        local ox, oy, oz = oss.X or 0, oss.Y or 0, oss.Z or 0
                        local dx, dy, dz = dss.X or 0, dss.Y or 0, dss.Z or 0
                        local px, py, pz = pss.X or 0, pss.Y or 0, pss.Z or 0
                        local vx, vy, vz = px - ox, py - oy, pz - oz
                        local dlen2 = dx * dx + dy * dy + dz * dz
                        local t = 0
                        if dlen2 > 0 then
                            t = (vx * dx + vy * dy + vz * dz) / dlen2
                        end
                        if t < 0 then t = 0 end
                        local cx, cy, cz = ox + dx * t, oy + dy * t, oz + dz * t
                        return math.sqrt(
                            (px - cx) ^ 2 + (py - cy) ^ 2 + (pz - cz) ^ 2
                        )
                    end
                end
                if name == "Color3" then
                    if method == "ToHex" or method == "toHex" then
                        local r = math.floor((tstored.R or 0) * 255 + 0.5)
                        local g = math.floor((tstored.G or 0) * 255 + 0.5)
                        local b = math.floor((tstored.B or 0) * 255 + 0.5)
                        r = math.max(0, math.min(255, r))
                        g = math.max(0, math.min(255, g))
                        b = math.max(0, math.min(255, b))
                        return string.format("%02x%02x%02x", r, g, b)
                    elseif
                        (method == "ToHSV" or method == "toHSV")
                        or method == "ToHSV"
                    then
                        local r = tstored.R or 0
                        local g = tstored.G or 0
                        local b = tstored.B or 0
                        local max = math.max(r, g, b)
                        local min = math.min(r, g, b)
                        local delta = max - min
                        local h = 0
                        if delta > 0 then
                            if max == r then
                                h = ((g - b) / delta) % 6
                            elseif max == g then
                                h = (b - r) / delta + 2
                            else
                                h = (r - g) / delta + 4
                            end
                            h = h / 6
                        end
                        local s = max > 0 and delta / max or 0
                        return h, s, max
                    elseif (method == "Lerp" or method == "lerp") and args[2] then
                        local o = rawget(args[1], "__stored") or {}
                        local alpha = _tonumber(args[2]) or 0
                        rst.R = (tstored.R or 0) + ((o.R or 0) - (tstored.R or 0)) * alpha
                        rst.G = (tstored.G or 0) + ((o.G or 0) - (tstored.G or 0)) * alpha
                        rst.B = (tstored.B or 0) + ((o.B or 0) - (tstored.B or 0)) * alpha
                    end
                end
                if name == "CFrame" then
                    -- real CFrame algebra: R = rotate, T = translate
                    local function rot_of(s)
                        return s.Rot or {1,0,0, 0,1,0, 0,0,1}
                    end
                    local function pos_of(s)
                        local p = s.Position
                        local pst = _type(p) == "table" and rawget(p, "__stored") or p
                        return pst or { X = s.X or 0, Y = s.Y or 0, Z = s.Z or 0 }
                    end
                    local function apply(rot, v)
                        return {
                            X = rot[1]*(v.X or 0) + rot[2]*(v.Y or 0) + rot[3]*(v.Z or 0),
                            Y = rot[4]*(v.X or 0) + rot[5]*(v.Y or 0) + rot[6]*(v.Z or 0),
                            Z = rot[7]*(v.X or 0) + rot[8]*(v.Y or 0) + rot[9]*(v.Z or 0),
                        }
                    end
                    if method == "Lerp" or method == "lerp" then
                        if typeof(args[1]) ~= "CFrame" or _type(args[2]) ~= "number" then
                            _err("CFrame:Lerp expects a CFrame and number", 2)
                        end
                        local other = rawget(args[1], "__stored") or {}
                        local p1, p2 = pos_of(tstored), pos_of(other)
                        local a = native_roblox.CFrame.new(p1.X, p1.Y, p1.Z, _unpack(rot_of(tstored)))
                        local b = native_roblox.CFrame.new(p2.X, p2.Y, p2.Z, _unpack(rot_of(other)))
                        local native = a:Lerp(b, args[2])
                        local x,y,z,r00,r01,r02,r10,r11,r12,r20,r21,r22 = native:GetComponents()
                        rst.X, rst.Y, rst.Z = x,y,z
                        rst.Position = Vector3.new(x,y,z)
                        rst.Rot = {r00,r01,r02,r10,r11,r12,r20,r21,r22}
                    elseif method == "ToOrientation" or method == "toOrientation" or method == "ToEulerAnglesYXZ" or method == "ToEulerAnglesXYZ" or method == "toEulerAnglesXYZ" or method == "ToAxisAngle" or method == "toAxisAngle" then
                        local r, p = rot_of(tstored), pos_of(tstored)
                        local native = native_roblox.CFrame.new(p.X, p.Y, p.Z, _unpack(r))
                        if method == "ToAxisAngle" or method == "toAxisAngle" then
                            local axis, angle = native:ToAxisAngle()
                            return Vector3.new(axis.X, axis.Y, axis.Z), angle
                        elseif method == "ToOrientation" or method == "toOrientation" or method == "ToEulerAnglesYXZ" then
                            return native:ToOrientation()
                        end
                        return native:ToEulerAnglesXYZ()
                    elseif method == "GetComponents" or method == "getComponents" then
                        local r = rot_of(tstored)
                        local p = pos_of(tstored)
                        return p.X, p.Y, p.Z,
                            r[1], r[2], r[3],
                            r[4], r[5], r[6],
                            r[7], r[8], r[9]
                    elseif
                        method == "ToObjectSpace" or method == "toObjectSpace"
                    then
                        local o = rawget(args[1], "__stored") or {}
                        local inv = (tstored.Rot or {1,0,0,0,1,0,0,0,1})
                        local rotT = {
                            inv[1], inv[4], inv[7],
                            inv[2], inv[5], inv[8],
                            inv[3], inv[6], inv[9],
                        }
                        local op = pos_of(o)
                        local tp = pos_of(tstored)
                        local delta = { X = op.X - tp.X, Y = op.Y - tp.Y, Z = op.Z - tp.Z }
                        local rotated = apply(rotT, delta)
                        rst.X = rotated.X; rst.Y = rotated.Y; rst.Z = rotated.Z
                        rst.Rot = rot_of(o)
                        rst.Position = Vector3.new(rotated.X, rotated.Y, rotated.Z)
                    elseif
                        method == "ToWorldSpace" or method == "ToWorldSpace"
                        or method == "ToWorldSpace"
                    then
                        local o = rawget(args[1], "__stored") or {}
                        local rot = rot_of(tstored)
                        local op = pos_of(o)
                        local rotated = apply(rot, op)
                        local tp = pos_of(tstored)
                        rst.X = rotated.X + tp.X
                        rst.Y = rotated.Y + tp.Y
                        rst.Z = rotated.Z + tp.Z
                        rst.Rot = rot_of(tstored)
                        rst.Position = Vector3.new(rst.X, rst.Y, rst.Z)
                    elseif
                        method == "PointToWorldSpace" or method == "pointToWorldSpace"
                    then
                        local o = rawget(args[1], "__stored") or {}
                        local rot = rot_of(tstored)
                        local rotated = apply(rot, o)
                        local tp = pos_of(tstored)
                        return Vector3.new(
                            rotated.X + tp.X,
                            rotated.Y + tp.Y,
                            rotated.Z + tp.Z
                        )
                    elseif
                        method == "PointToObjectSpace" or method == "pointToObjectSpace"
                    then
                        local o = rawget(args[1], "__stored") or {}
                        local rot = rot_of(tstored)
                        local rotT = {
                            rot[1], rot[4], rot[7],
                            rot[2], rot[5], rot[8],
                            rot[3], rot[6], rot[9],
                        }
                        local tp = pos_of(tstored)
                        local delta = {
                            X = (o.X or 0) - tp.X,
                            Y = (o.Y or 0) - tp.Y,
                            Z = (o.Z or 0) - tp.Z,
                        }
                        local rotated = apply(rotT, delta)
                        return Vector3.new(rotated.X, rotated.Y, rotated.Z)
                    elseif
                        method == "VectorToWorldSpace" or method == "vectorToWorldSpace"
                    then
                        local o = rawget(args[1], "__stored") or {}
                        local rot = rot_of(tstored)
                        local rotated = apply(rot, o)
                        return Vector3.new(rotated.X, rotated.Y, rotated.Z)
                    elseif
                        method == "VectorToObjectSpace" or method == "vectorToObjectSpace"
                    then
                        local o = rawget(args[1], "__stored") or {}
                        local rot = rot_of(tstored)
                        local rotT = {
                            rot[1], rot[4], rot[7],
                            rot[2], rot[5], rot[8],
                            rot[3], rot[6], rot[9],
                        }
                        local rotated = apply(rotT, o)
                        return Vector3.new(rotated.X, rotated.Y, rotated.Z)
                    end
                end

                return mktypeinst(
                    trep
                        .. ":"
                        .. method
                        .. "("
                        .. table.concat(astrs, ", ")
                        .. ")",
                    rst
                )
            end
            mmt.__index = function(_, sk)
                return mktypeinst(trep .. "." .. safestr(sk))
            end
            return mw
        end
        pmeta.__newindex = function(t, k, v)
            error(
                "Cannot write to read-only property "
                    .. _tostring(k)
                    .. " of "
                    .. name
            )
        end
        local function tarith(op)
            return function(a, b)
                local sa = st.reg[a] or ser(a)
                local sb = st.reg[b] or ser(b)
                -- scalar operands reach rawget as numbers/strings; only
                -- table proxies carry __stored
                local ast = _type(a) == "table" and rawget(a, "__stored") or nil
                local bst = _type(b) == "table" and rawget(b, "__stored") or nil
                local rst = {}
                if op == "+" then
                    if ast and bst then
                        if name == "Vector3" or name == "Vector2" then
                            rst.X = (ast.X or 0) + (bst.X or 0)
                            rst.Y = (ast.Y or 0) + (bst.Y or 0)
                            if name == "Vector3" then
                                rst.Z = (ast.Z or 0) + (bst.Z or 0)
                            end
                        elseif name == "UDim" then
                            rst.Scale = (ast.Scale or 0) + (bst.Scale or 0)
                            rst.Offset = (ast.Offset or 0) + (bst.Offset or 0)
                        elseif name == "UDim2" then
                            local ax = rawget(ast.X, "__stored") or {}
                            local ay = rawget(ast.Y, "__stored") or {}
                            local bx = rawget(bst.X, "__stored") or {}
                            local by = rawget(bst.Y, "__stored") or {}
                            rst.X = UDim.new((ax.Scale or 0) + (bx.Scale or 0), (ax.Offset or 0) + (bx.Offset or 0))
                            rst.Y = UDim.new((ay.Scale or 0) + (by.Scale or 0), (ay.Offset or 0) + (by.Offset or 0))
                            rst.Width = rst.X
                            rst.Height = rst.Y
                        end
                    end
                elseif op == "-" then
                    if ast and bst then
                        if name == "Vector3" or name == "Vector2" then
                            rst.X = (ast.X or 0) - (bst.X or 0)
                            rst.Y = (ast.Y or 0) - (bst.Y or 0)
                            if name == "Vector3" then
                                rst.Z = (ast.Z or 0) - (bst.Z or 0)
                            end
                        elseif name == "UDim" then
                            rst.Scale = (ast.Scale or 0) - (bst.Scale or 0)
                            rst.Offset = (ast.Offset or 0) - (bst.Offset or 0)
                        elseif name == "UDim2" then
                            local ax = rawget(ast.X, "__stored") or {}
                            local ay = rawget(ast.Y, "__stored") or {}
                            local bx = rawget(bst.X, "__stored") or {}
                            local by = rawget(bst.Y, "__stored") or {}
                            rst.X = UDim.new((ax.Scale or 0) - (bx.Scale or 0), (ax.Offset or 0) - (bx.Offset or 0))
                            rst.Y = UDim.new((ay.Scale or 0) - (by.Scale or 0), (ay.Offset or 0) - (by.Offset or 0))
                            rst.Width = rst.X
                            rst.Height = rst.Y
                        end
                    end
                elseif op == "*" then
                    local ast2 = rawget(a, "__stored")
                    local bst2 = rawget(b, "__stored")
                    if ast2 and bst2 then
                        if name == "Vector3" or name == "Vector2" then
                            rst.X = (ast2.X or 0) * (bst2.X or 0)
                            rst.Y = (ast2.Y or 0) * (bst2.Y or 0)
                            if name == "Vector3" then
                                rst.Z = (ast2.Z or 0) * (bst2.Z or 0)
                            end
                            rst.Magnitude = math.sqrt(rst.X^2 + rst.Y^2 + (name=="Vector3" and (rst.Z or 0)^2 or 0))
                        end
                    else
                        local s, vec
                        local an = _type(a) == "number" and a or (_tonumber(a) ~= nil and _tonumber(a) or nil)
                        local bn = _type(b) == "number" and b or (_tonumber(b) ~= nil and _tonumber(b) or nil)
                        if an then
                            s = an; vec = bst2 or ast2
                        elseif bn then
                            s = bn; vec = ast2 or bst2
                        elseif ast2 and not bst2 then
                            local nb = _type(b) == "number" and b or nil
                            if nb then s = nb; vec = ast2 end
                        elseif bst2 and not ast2 then
                            local na = _type(a) == "number" and a or nil
                            if na then s = na; vec = bst2 end
                        end
                        if s and vec then
                            rst.X = (vec.X or 0) * s
                            rst.Y = (vec.Y or 0) * s
                            if name == "Vector3" then
                                rst.Z = (vec.Z or 0) * s
                            end
                            rst.Magnitude = math.sqrt(rst.X^2 + rst.Y^2 + (name=="Vector3" and (rst.Z or 0)^2 or 0))
                        end
                    end
                elseif op == "/" then
                    if ast and bst then
                        if name == "Vector3" or name == "Vector2" then
                            rst.X = (bst.X ~= 0) and ((ast.X or 0) / bst.X) or 0
                            rst.Y = (bst.Y ~= 0) and ((ast.Y or 0) / bst.Y) or 0
                            if name == "Vector3" then
                                rst.Z = (bst.Z ~= 0) and ((ast.Z or 0) / bst.Z)
                                    or 0
                            end
                        end
                    elseif ast then
                        local scalar = _tonumber(b)
                        if
                            scalar
                            and scalar ~= 0
                            and (name == "Vector3" or name == "Vector2")
                        then
                            rst.X = (ast.X or 0) / scalar
                            rst.Y = (ast.Y or 0) / scalar
                            if name == "Vector3" then
                                rst.Z = (ast.Z or 0) / scalar
                            end
                        end
                    end
                end
                return mktypeinst(
                    "(" .. sa .. " " .. op .. " " .. sb .. ")",
                    rst
                )
            end
        end
        pmeta.__add = tarith("+")
        pmeta.__sub = tarith("-")
        pmeta.__mul = tarith("*")
        pmeta.__div = tarith("/")
        if name == "CFrame" then
            pmeta.__mul = function(a, b)
                local ast = rawget(a, "__stored") or {}
                local bst = rawget(b, "__stored") or {}
                local rst = {}
                if typeof(b) == "Vector3" then
                    local r = ast.Rot
                    local x, y, z = bst.X or 0, bst.Y or 0, bst.Z or 0
                    return Vector3.new(
                        (ast.X or 0) + r[1]*x + r[2]*y + r[3]*z,
                        (ast.Y or 0) + r[4]*x + r[5]*y + r[6]*z,
                        (ast.Z or 0) + r[7]*x + r[8]*y + r[9]*z
                    )
                end
                local function apply(rot, v)
                    if not rot or not v then
                        return { X = 0, Y = 0, Z = 0 }
                    end
                    return {
                        X = rot[1] * (v.X or 0)
                            + rot[2] * (v.Y or 0)
                            + rot[3] * (v.Z or 0),
                        Y = rot[4] * (v.X or 0)
                            + rot[5] * (v.Y or 0)
                            + rot[6] * (v.Z or 0),
                        Z = rot[7] * (v.X or 0)
                            + rot[8] * (v.Y or 0)
                            + rot[9] * (v.Z or 0),
                    }
                end
                local function mulrot(ra, rb)
                    if not ra or not rb then
                        return nil
                    end
                    local r = {}
                    for i = 0, 2 do
                        for j = 0, 2 do
                            local s = 0
                            for k = 0, 2 do
                                s = s + ra[i * 3 + k + 1] * rb[k * 3 + j + 1]
                            end
                            r[i * 3 + j + 1] = s
                        end
                    end
                    return r
                end

                local arot = ast.Rot
                local brot = bst.Rot
                local apos = ast.Position
                local bpos = bst.Position
                if arot and brot then
                    rst.Rot = mulrot(arot, brot)
                    local applied =
                        apply(arot, rawget(bpos, "__stored") or bpos)
                    local px = (
                        rawget(apos, "__stored")
                            and (rawget(apos, "__stored").X or 0)
                        or (apos and apos.X or 0)
                    ) + (applied.X or 0)
                    local py = (
                        rawget(apos, "__stored")
                            and (rawget(apos, "__stored").Y or 0)
                        or (apos and apos.Y or 0)
                    ) + (applied.Y or 0)
                    local pz = (
                        rawget(apos, "__stored")
                            and (rawget(apos, "__stored").Z or 0)
                        or (apos and apos.Z or 0)
                    ) + (applied.Z or 0)
                    rst.Position = Vector3.new(px, py, pz)
                else
                    local px = (
                        rawget(apos, "__stored")
                            and (rawget(apos, "__stored").X or 0)
                        or (apos and apos.X or 0)
                    )
                        + (
                            rawget(bpos, "__stored")
                                and (rawget(bpos, "__stored").X or 0)
                            or (bpos and bpos.X or 0)
                        )
                    local py = (
                        rawget(apos, "__stored")
                            and (rawget(apos, "__stored").Y or 0)
                        or (apos and apos.Y or 0)
                    )
                        + (
                            rawget(bpos, "__stored")
                                and (rawget(bpos, "__stored").Y or 0)
                            or (bpos and bpos.Y or 0)
                        )
                    local pz = (
                        rawget(apos, "__stored")
                            and (rawget(apos, "__stored").Z or 0)
                        or (apos and apos.Z or 0)
                    )
                        + (
                            rawget(bpos, "__stored")
                                and (rawget(bpos, "__stored").Z or 0)
                            or (bpos and bpos.Z or 0)
                        )
                    rst.Position = Vector3.new(px, py, pz)
                    if arot then
                        rst.Rot = arot
                    elseif brot then
                        rst.Rot = brot
                    end
                end
                return mktypeinst(
                    "("
                        .. (st.reg[a] or ser(a))
                        .. " * "
                        .. (st.reg[b] or ser(b))
                        .. ")",
                    rst
                )
            end
        end
        pmeta.__unm = function(a)
            local ast = rawget(a, "__stored")
            local rst = {}
            if ast then
                rst.X = -(ast.X or 0)
                rst.Y = -(ast.Y or 0)
                if name == "Vector3" then
                    rst.Z = -(ast.Z or 0)
                end
            end
            return mktypeinst("(-" .. (st.reg[a] or ser(a)) .. ")", rst)
        end
        pmeta.__eq = function(a, b)
            local ast = rawget(a, "__stored")
            local bst = rawget(b, "__stored")
            if ast and bst then
                if name == "Vector3" then
                    return (ast.X or 0) == (bst.X or 0)
                        and (ast.Y or 0) == (bst.Y or 0)
                        and (ast.Z or 0) == (bst.Z or 0)
                elseif name == "Vector2" then
                    return (ast.X or 0) == (bst.X or 0)
                        and (ast.Y or 0) == (bst.Y or 0)
                elseif name == "Color3" then
                    return math.abs((ast.R or 0) - (bst.R or 0)) < 1e-6
                        and math.abs((ast.G or 0) - (bst.G or 0)) < 1e-6
                        and math.abs((ast.B or 0) - (bst.B or 0)) < 1e-6
                elseif name == "UDim2" then
                    local ax = rawget(ast.X, "__stored") or {}
                    local ay = rawget(ast.Y, "__stored") or {}
                    local bx = rawget(bst.X, "__stored") or {}
                    local by = rawget(bst.Y, "__stored") or {}
                    return (ax.Scale or 0) == (bx.Scale or 0)
                        and (ax.Offset or 0) == (bx.Offset or 0)
                        and (ay.Scale or 0) == (by.Scale or 0)
                        and (ay.Offset or 0) == (by.Offset or 0)
                elseif name == "UDim" then
                    return (ast.Scale or 0) == (bst.Scale or 0)
                        and (ast.Offset or 0) == (bst.Offset or 0)
                elseif name == "CFrame" then
                    if (ast.X or 0) ~= (bst.X or 0)
                        or (ast.Y or 0) ~= (bst.Y or 0)
                        or (ast.Z or 0) ~= (bst.Z or 0) then return false end
                    local ar, br = ast.Rot, bst.Rot
                    for i = 1, 9 do
                        if ar[i] ~= br[i] then return false end
                    end
                    return true
                end
            end
            return rawequal(a, b)
        end
        -- SHARE the metatable across every instance of this type: Luau
        -- only fires __eq when both operands' metatables are the SAME
        -- object, so per-instance metatables made Vector2.new(4,6) ==
        -- Vector2.new(4,6) false. Per-instance state (__stored, __pxrep)
        -- lives in the proxy itself, and __index/__tostring read it from
        -- the receiver, so sharing the mt is behavior-neutral.
        local shared_mt = type_mt_cache[name]
        if shared_mt == nil then
            type_mt_cache[name] = pmeta
        else
            _setmt(px, shared_mt)
        end
        return px
    end
    ctmt.__index = function(t, k)
        if name == "CFrame" and k == "identity" then
            return mktypeinst("CFrame.identity", {
                X = 0,
                Y = 0,
                Z = 0,
                Position = Vector3.new(0, 0, 0),
                Rot = {1,0,0, 0,1,0, 0,0,1},
            })
        elseif (name == "Vector3" or name == "Vector2") and k == "zero" then
            local stored = {X=0,Y=0,Z=0,Magnitude=0}
            local inst = mktypeinst(name .. ".zero", stored)
            local inst_mt = _getmt(inst)
            if inst_mt then
                inst_mt.__typeof = name
                rawset(inst, "__stored", stored)
            end
            return inst
        elseif (name == "Vector3" or name == "Vector2") and (k == "xAxis" or k == "yAxis" or (name == "Vector3" and k == "zAxis")) then
            local stored = { X = k == "xAxis" and 1 or 0, Y = k == "yAxis" and 1 or 0, Z = k == "zAxis" and 1 or 0, Magnitude = 1 }
            return mktypeinst(name .. "." .. k, stored)
        elseif (name == "Vector3" or name == "Vector2") and k == "one" then
            local stored = {X=1,Y=1,Z=1,Magnitude=math.sqrt(name == "Vector2" and 2 or 3)}
            local inst = mktypeinst(name .. ".one", stored)
            local inst_mt = _getmt(inst)
            if inst_mt then
                inst_mt.__typeof = name
                rawset(inst, "__stored", stored)
            end
            return inst
        end
        return function(...)
            local args = { ... }
            local sargs = {}
            for _, v in _ipairs(args) do
                table.insert(sargs, ser(v))
            end
            local as = table.concat(sargs, ", ")
            local srep = name .. "." .. k .. "(" .. as .. ")"
            local stored = {}
            if k == "new" then
                if name == "Vector3" then
                    stored.X = _tonumber(args[1]) or 0
                    stored.Y = _tonumber(args[2]) or 0
                    stored.Z = _tonumber(args[3]) or 0
                    stored.Magnitude =
                        math.sqrt(stored.X ^ 2 + stored.Y ^ 2 + stored.Z ^ 2)
                elseif name == "Vector2" then
                    stored.X = _tonumber(args[1]) or 0
                    stored.Y = _tonumber(args[2]) or 0
                    stored.Magnitude = math.sqrt(stored.X ^ 2 + stored.Y ^ 2)
                elseif name == "Vector2int16" or name == "Vector3int16" then
                    local function int16(v)
                        local n = _tonumber(v) or 0
                        n = n < 0 and math.ceil(n) or math.floor(n)
                        return (n + 32768) % 65536 - 32768
                    end
                    stored.X, stored.Y = int16(args[1]), int16(args[2])
                    if name == "Vector3int16" then stored.Z = int16(args[3]) end
                elseif name == "Axes" then
                    stored.X, stored.Y, stored.Z = false, false, false
                    for _, item in _ipairs(args) do
                        if typeof(item) ~= "EnumItem" or item.EnumType ~= Enum.Axis then
                            _err("Axes.new expects Enum.Axis values", 2)
                        end
                        stored[item.Name] = true
                    end
                elseif name == "Faces" then
                    stored.Top, stored.Bottom, stored.Left, stored.Right, stored.Front, stored.Back = false, false, false, false, false, false
                    for _, item in _ipairs(args) do
                        if typeof(item) ~= "EnumItem" or item.EnumType ~= Enum.NormalId then
                            _err("Faces.new expects Enum.NormalId values", 2)
                        end
                        stored[item.Name] = true
                    end
                elseif name == "Color3" then
                    -- full precision (no 5-decimal quantization): equality
                    -- against Color3.fromRGB channels must be exact
                    local function c(v)
                        local n = _tonumber(v) or 0
                        n = math.max(0, math.min(1, n))
                        return n
                    end
                    stored.R = c(args[1])
                    stored.G = c(args[2])
                    stored.B = c(args[3])
                elseif name == "CFrame" then
                    local first_mt = _type(args[1]) == "table" and _getmt(args[1]) or nil
                    if first_mt and first_mt.__typeof == "Vector3" and args[2] == nil then
                        stored.X, stored.Y, stored.Z = args[1].X, args[1].Y, args[1].Z
                    else
                        stored.X = _tonumber(args[1]) or 0
                        stored.Y = _tonumber(args[2]) or 0
                        stored.Z = _tonumber(args[3]) or 0
                    end
                    stored.Position = Vector3.new(stored.X, stored.Y, stored.Z)
                    -- The 12-number overload supplies the rotation matrix row-major.
                    if #args == 12 then
                        stored.Rot = {}
                        for i = 1, 9 do stored.Rot[i] = _tonumber(args[i + 3]) or 0 end
                    end
                elseif name == "UDim" then
                    stored.Scale = _tonumber(args[1]) or 0
                    stored.Offset = _tonumber(args[2]) or 0
                elseif name == "UDim2" then
                    if typeof(args[1]) == "UDim" and typeof(args[2]) == "UDim" then
                        stored.X, stored.Y = args[1], args[2]
                    else
                        stored.X = UDim.new(_tonumber(args[1]) or 0, _tonumber(args[2]) or 0)
                        stored.Y = UDim.new(_tonumber(args[3]) or 0, _tonumber(args[4]) or 0)
                    end
                    stored.Width = stored.X
                    stored.Height = stored.Y
                elseif name == "Rect" then
                    local x1, y1, x2, y2
                    if args[1] == nil and args[2] == nil then
                        x1, y1, x2, y2 = 0, 0, 0, 0
                    elseif _type(args[1]) == "table" and _type(args[2]) == "table"
                        and typeof(args[1]) == "Vector2" and typeof(args[2]) == "Vector2" then
                        x1, y1, x2, y2 = args[1].X, args[1].Y, args[2].X, args[2].Y
                    elseif _type(args[1]) == "number" and _type(args[2]) == "number"
                        and _type(args[3]) == "number" and _type(args[4]) == "number" then
                        x1, y1, x2, y2 = args[1], args[2], args[3], args[4]
                    else
                        _err("invalid arguments to Rect.new", 2)
                    end
                    local minx, miny = math.min(x1, x2), math.min(y1, y2)
                    local maxx, maxy = math.max(x1, x2), math.max(y1, y2)
                    stored.Min = Vector2.new(minx, miny)
                    stored.Max = Vector2.new(maxx, maxy)
                    stored.Width, stored.Height = maxx - minx, maxy - miny
                elseif name == "NumberRange" then
                    stored.Min = _tonumber(args[1]) or 0
                    stored.Max = _tonumber(args[2]) or stored.Min
                elseif name == "RotationCurveKey" then
                    if _type(args[1]) ~= "number" or typeof(args[2]) ~= "CFrame" or
                        typeof(args[3]) ~= "EnumItem" or args[3].EnumType ~= Enum.KeyInterpolationMode then
                        _err("RotationCurveKey expects time, CFrame and KeyInterpolationMode",2)
                    end
                    stored.Time, stored.Value, stored.Interpolation = args[1], args[2], args[3]
                    stored.LeftTangent, stored.RightTangent = 0, 0
                elseif name == "TweenInfo" then
                    stored.Time = _tonumber(args[1]) or 1
                    stored.EasingStyle = args[2]
                    stored.EasingDirection = args[3]
                    stored.RepeatCount = _tonumber(args[4]) or 0
                    stored.Reverses = args[5] == true
                    stored.DelayTime = _tonumber(args[6]) or 0
                elseif name == "Ray" then
                    stored.Origin = args[1]
                    stored.Direction = args[2]
                elseif name == "PhysicalProperties" then
                    stored.Density = _tonumber(args[1]) or 0.7
                    stored.Friction = _tonumber(args[2]) or 0.3
                    stored.Elasticity = _tonumber(args[3]) or 0.5
                    stored.FrictionWeight = _tonumber(args[4]) or 1
                    stored.ElasticityWeight = _tonumber(args[5]) or 1
                elseif name == "Region3" then
                    local min = args[1]
                    local max = args[2]
                    if typeof(min) ~= "Vector3" or typeof(max) ~= "Vector3" then
                        _err("Region3.new expects two Vector3 values", 2)
                    end
                    stored.Size = Vector3.new(max.X - min.X, max.Y - min.Y, max.Z - min.Z)
                    stored.CFrame = CFrame.new((min.X + max.X)/2, (min.Y + max.Y)/2, (min.Z + max.Z)/2)
                elseif name == "Font" then
                    stored.Family = safestr(args[1])
                    stored.Weight = args[2]
                    stored.Style = args[3]
                    stored.Bold = false
                elseif name == "ColorSequenceKeypoint" then
                    stored.Time = _tonumber(args[1]) or 0
                    stored.Value = args[2]
                    local color_str = "Color3.new(1,1,1)"
                    if args[2] then
                        local cs = rawget(args[2], "__stored")
                        if cs then
                            color_str = string.format(
                                "Color3.new(%s, %s, %s)",
                                ser(cs.R or 0),
                                ser(cs.G or 0),
                                ser(cs.B or 0)
                            )
                        end
                    end
                    srep = string.format(
                        "ColorSequenceKeypoint.new(%s, %s)",
                        ser(stored.Time),
                        color_str
                    )
                elseif name == "NumberSequenceKeypoint" then
                    stored.Time = _tonumber(args[1]) or 0
                    stored.Value = _tonumber(args[2]) or 0
                    stored.Envelope = _tonumber(args[3]) or 0
                    if stored.Envelope ~= 0 then
                        srep = string.format(
                            "NumberSequenceKeypoint.new(%s, %s, %s)",
                            ser(stored.Time),
                            ser(stored.Value),
                            ser(stored.Envelope)
                        )
                    else
                        srep = string.format(
                            "NumberSequenceKeypoint.new(%s, %s)",
                            ser(stored.Time),
                            ser(stored.Value)
                        )
                    end
                elseif name == "ColorSequence" then
                    if _type(args[1]) == "table" and not isproxy(args[1]) then
                        stored.Keypoints = args[1]
                        local kps = {}
                        for _, kp in _ipairs(args[1]) do
                            local ks = rawget(kp, "__stored") or {}
                            local color = ks.Value
                            local color_str = "Color3.new(1,1,1)"
                            if color then
                                local cs2 = rawget(color, "__stored")
                                if cs2 then
                                    color_str = string.format(
                                        "Color3.new(%s, %s, %s)",
                                        ser(cs2.R or 0),
                                        ser(cs2.G or 0),
                                        ser(cs2.B or 0)
                                    )
                                end
                            end
                            table.insert(
                                kps,
                                string.format(
                                    "ColorSequenceKeypoint.new(%s, %s)",
                                    ser(ks.Time or 0),
                                    color_str
                                )
                            )
                        end
                        srep = "ColorSequence.new({"
                            .. table.concat(kps, ", ")
                            .. "})"
                    elseif args[1] then
                        local cs2 = rawget(args[1], "__stored")
                        local color_str = cs2
                                and string.format(
                                    "Color3.new(%s, %s, %s)",
                                    ser(cs2.R or 0),
                                    ser(cs2.G or 0),
                                    ser(cs2.B or 0)
                                )
                            or "Color3.new(1,1,1)"
                        stored.Keypoints = {
                            ColorSequenceKeypoint.new(0, args[1]),
                            ColorSequenceKeypoint.new(1, args[2] or args[1]),
                        }
                        srep = "ColorSequence.new(" .. color_str .. (args[2] and (", " .. ser(args[2])) or "") .. ")"
                    else
                        stored.Keypoints = {
                            ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                            ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
                        }
                        srep = "ColorSequence.new(Color3.new(1,1,1))"
                    end
                elseif name == "NumberSequence" then
                    if _type(args[1]) == "table" and not isproxy(args[1]) then
                        stored.Keypoints = args[1]
                        local kps = {}
                        for _, kp in _ipairs(args[1]) do
                            local ks = rawget(kp, "__stored") or {}
                            local t_val = ks.Time or 0
                            local val = ks.Value or 0
                            local env = ks.Envelope or 0
                            if env ~= 0 then
                                table.insert(
                                    kps,
                                    string.format(
                                        "NumberSequenceKeypoint.new(%s, %s, %s)",
                                        ser(t_val),
                                        ser(val),
                                        ser(env)
                                    )
                                )
                            else
                                table.insert(
                                    kps,
                                    string.format(
                                        "NumberSequenceKeypoint.new(%s, %s)",
                                        ser(t_val),
                                        ser(val)
                                    )
                                )
                            end
                        end
                        srep = "NumberSequence.new({"
                            .. table.concat(kps, ", ")
                            .. "})"
                    elseif args[2] then
                        stored.Keypoints = {
                            NumberSequenceKeypoint.new(0, args[1]),
                            NumberSequenceKeypoint.new(1, args[2]),
                        }
                        srep = string.format(
                            "NumberSequence.new(%s, %s)",
                            ser(args[1]),
                            ser(args[2])
                        )
                    elseif args[1] then
                        stored.Keypoints = {
                            NumberSequenceKeypoint.new(0, args[1]),
                            NumberSequenceKeypoint.new(1, args[1]),
                        }
                        srep = string.format(
                            "NumberSequence.new(%s)",
                            ser(args[1])
                        )
                    else
                        stored.Keypoints = {
                            NumberSequenceKeypoint.new(0, 1),
                            NumberSequenceKeypoint.new(1, 1),
                        }
                        srep = "NumberSequence.new(1)"
                    end
                end
            elseif k == "fromRGB" and name == "Color3" then
                stored.R = (_tonumber(args[1]) or 0) / 255
                stored.G = (_tonumber(args[2]) or 0) / 255
                stored.B = (_tonumber(args[3]) or 0) / 255
            elseif k == "fromHex" and name == "Color3" then
                local hex = safestr(args[1] or "ffffff"):gsub("^#", "")
                stored.R = tonumber(hex:sub(1, 2), 16) / 255 or 0
                stored.G = tonumber(hex:sub(3, 4), 16) / 255 or 0
                stored.B = tonumber(hex:sub(5, 6), 16) / 255 or 0
                srep = string.format(
                    'Color3.fromHex("%s")',
                    safestr(args[1] or "ffffff")
                )
            elseif k == "fromHSV" and name == "Color3" then
                local h = _tonumber(args[1]) or 0
                local s_val = _tonumber(args[2]) or 0
                local v_val = _tonumber(args[3]) or 0
                local r, g, b
                if s_val == 0 then
                    r, g, b = v_val, v_val, v_val
                else
                    local i = math.floor(h * 6)
                    local f = h * 6 - i
                    local p = v_val * (1 - s_val)
                    local q2 = v_val * (1 - f * s_val)
                    local t2 = v_val * (1 - (1 - f) * s_val)
                    i = i % 6
                    if i == 0 then
                        r, g, b = v_val, t2, p
                    elseif i == 1 then
                        r, g, b = q2, v_val, p
                    elseif i == 2 then
                        r, g, b = p, v_val, t2
                    elseif i == 3 then
                        r, g, b = p, q2, v_val
                    elseif i == 4 then
                        r, g, b = t2, p, v_val
                    elseif i == 5 then
                        r, g, b = v_val, p, q2
                    end
                end
                stored.R = r or 0
                stored.G = g or 0
                stored.B = b or 0
                srep = string.format(
                    "Color3.fromHSV(%s, %s, %s)",
                    ser(h),
                    ser(s_val),
                    ser(v_val)
                )
            elseif k == "fromMatrix" and name == "CFrame" then
                local pos, right, up, back = args[1], args[2], args[3], args[4]
                if typeof(pos) ~= "Vector3" or typeof(right) ~= "Vector3"
                    or typeof(up) ~= "Vector3" or (back ~= nil and typeof(back) ~= "Vector3") then
                    _err("CFrame.fromMatrix expects Vector3 arguments", 2)
                end
                local nv = native_roblox.Vector3.new
                local p, r, u = nv(pos.X,pos.Y,pos.Z), nv(right.X,right.Y,right.Z), nv(up.X,up.Y,up.Z)
                local native
                if back then
                    native = native_roblox.CFrame.fromMatrix(p,r,u,nv(back.X,back.Y,back.Z))
                else
                    native = native_roblox.CFrame.fromMatrix(p,r,u)
                end
                local x,y,z,r00,r01,r02,r10,r11,r12,r20,r21,r22 = native:GetComponents()
                stored.X, stored.Y, stored.Z = x, y, z
                stored.Position = Vector3.new(x, y, z)
                stored.Rot = {r00,r01,r02,r10,r11,r12,r20,r21,r22}
                srep = "CFrame.fromMatrix(" .. as .. ")"
            elseif k == "lookAt" and name == "CFrame" then
                local eye, target = args[1], args[2]
                if typeof(eye) ~= "Vector3" or typeof(target) ~= "Vector3" then
                    _err("CFrame.lookAt expects Vector3 positions", 2)
                end
                local up = args[3] or Vector3.new(0, 1, 0)
                if typeof(up) ~= "Vector3" then _err("CFrame.lookAt expects a Vector3 up vector", 2) end
                local dx, dy, dz = target.X-eye.X, target.Y-eye.Y, target.Z-eye.Z
                local len = math.sqrt(dx*dx + dy*dy + dz*dz)
                if len > 1e-12 then
                    dx, dy, dz = dx/len, dy/len, dz/len
                    -- right = forward cross up, back = -forward
                    local rx, ry, rz = dy*up.Z-dz*up.Y, dz*up.X-dx*up.Z, dx*up.Y-dy*up.X
                    local rlen = math.sqrt(rx*rx + ry*ry + rz*rz)
                    if rlen > 1e-12 then
                        rx, ry, rz = rx/rlen, ry/rlen, rz/rlen
                        local ux, uy, uz = (-dy)*rz-(-dz)*ry, (-dz)*rx-(-dx)*rz, (-dx)*ry-(-dy)*rx
                        stored.Rot = {rx,ux,-dx, ry,uy,-dy, rz,uz,-dz}
                    end
                end
                stored.X, stored.Y, stored.Z = eye.X, eye.Y, eye.Z
                stored.Position = Vector3.new(eye.X, eye.Y, eye.Z)
                srep = "CFrame.lookAt(" .. as .. ")"
            elseif k == "fromAxisAngle" and name == "CFrame" then
                local axis, angle = args[1], args[2]
                if typeof(axis) ~= "Vector3" or _type(angle) ~= "number" then
                    _err("CFrame.fromAxisAngle expects a Vector3 and number", 2)
                end
                local x, y, z = axis.X, axis.Y, axis.Z
                local mag = math.sqrt(x*x + y*y + z*z)
                if mag == 0 then _err("CFrame.fromAxisAngle expects a nonzero axis", 2) end
                x, y, z = x/mag, y/mag, z/mag
                local c, sn = math.cos(angle), math.sin(angle)
                local q = 1 - c
                stored.Rot = {
                    c+x*x*q, x*y*q-z*sn, x*z*q+y*sn,
                    y*x*q+z*sn, c+y*y*q, y*z*q-x*sn,
                    z*x*q-y*sn, z*y*q+x*sn, c+z*z*q,
                }
                stored.X, stored.Y, stored.Z = 0, 0, 0
                stored.Position = Vector3.new(0, 0, 0)
                srep = "CFrame.fromAxisAngle(" .. as .. ")"
            elseif k == "Angles" and name == "CFrame" then
                local ax = _tonumber(args[1]) or 0
                local ay = _tonumber(args[2]) or 0
                local az = _tonumber(args[3]) or 0
                local cx, sx = math.cos(ax), math.sin(ax)
                local cy, sy = math.cos(ay), math.sin(ay)
                local cz, sz = math.cos(az), math.sin(az)
                local Rx = { 1, 0, 0, 0, cx, -sx, 0, sx, cx }
                local Ry = { cy, 0, sy, 0, 1, 0, -sy, 0, cy }
                local Rz = { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }
                local function mulmat(a, b)
                    local r = {}
                    for i = 0, 2 do
                        for j = 0, 2 do
                            local s = 0
                            for k2 = 0, 2 do
                                s = s + a[i * 3 + k2 + 1] * b[k2 * 3 + j + 1]
                            end
                            r[i * 3 + j + 1] = s
                        end
                    end
                    return r
                end
                local R = mulmat(mulmat(Rx, Ry), Rz)
                stored.Rot = R
                stored.Position = Vector3.new(0, 0, 0)
                srep = string.format(
                    "CFrame.Angles(%s, %s, %s)",
                    ser(ax),
                    ser(ay),
                    ser(az)
                )
            elseif k == "now" and name == "DateTime" then
                stored.UnixTimestamp = os.time()
                stored.UnixTimestampMillis = os.time() * 1000
            elseif k == "fromScale" and name == "UDim2" then
                local sx = _tonumber(args[1]) or 0
                local sy = _tonumber(args[2]) or 0
                stored.X = UDim.new(sx, 0)
                stored.Y = UDim.new(sy, 0)
                stored.Width = stored.X
                stored.Height = stored.Y
                srep =
                    string.format("UDim2.fromScale(%s, %s)", ser(sx), ser(sy))
            elseif k == "fromOffset" and name == "UDim2" then
                local ox = _tonumber(args[1]) or 0
                local oy = _tonumber(args[2]) or 0
                stored.X = UDim.new(0, ox)
                stored.Y = UDim.new(0, oy)
                stored.Width = stored.X
                stored.Height = stored.Y
                srep =
                    string.format("UDim2.fromOffset(%s, %s)", ser(ox), ser(oy))
            end
            return mktypeinst(srep, stored)
        end
    end
    ctmt.__call = function(t, ...)
        return t.new(...)
    end
    return _setmt(ctor, ctmt)
end
Vector3 = mktypecon("Vector3")
Vector2 = mktypecon("Vector2")
CFrame = mktypecon("CFrame")
Color3 = mktypecon("Color3")
do
    local bc_ctor = {}
    local bc_mt = {}
    local bc_name_to_num = {}
    local bc_num_to_name = {}
    local ok_native, native_roblox = _pcall(_require, "@lune/roblox")
    local native_brickcolor = ok_native and native_roblox.BrickColor or nil
    for i, name in _ipairs(all_brickcolors) do
        local id = i
        if native_brickcolor then
            local ok, color = _pcall(native_brickcolor.new, name)
            if ok and color.Name == name then id = color.Number end
        end
        bc_name_to_num[name] = id
        bc_num_to_name[id] = name
    end
    local function make_bc(name_or_num)
        local px, pmeta = mktblpx()
        local name = _type(name_or_num) == "string" and name_or_num
            or (bc_num_to_name[name_or_num] or "Medium stone grey")
        local num = bc_name_to_num[name] or 1
        if native_brickcolor and _type(name_or_num) == "number" then
            local ok, color = _pcall(native_brickcolor.new, name_or_num)
            if ok then name, num = color.Name, color.Number end
        end
        local bc_rgb = {
            ["White"] = { 242/255, 243/255, 243/255 },
            ["Grey"] = { 161/255, 165/255, 162/255 },
            ["Light yellow"] = { 0.976, 0.914, 0.600 },
            ["Brick yellow"] = { 0.843, 0.773, 0.604 },
            ["Light green (Mint)"] = { 0.761, 0.855, 0.722 },
            ["Light reddish violet"] = { 0.910, 0.729, 0.784 },
            ["Pastel Blue"] = { 0.502, 0.733, 0.859 },
            ["Light orange brown"] = { 0.796, 0.518, 0.259 },
            ["Nougat"] = { 0.800, 0.557, 0.412 },
            ["Bright red"] = { 196/255, 40/255, 28/255 },
            ["Med. reddish violet"] = { 0.769, 0.439, 0.627 },
            ["Bright blue"] = { 0.051, 0.412, 0.675 },
            ["Bright yellow"] = { 0.961, 0.804, 0.188 },
            ["Earth orange"] = { 0.384, 0.278, 0.196 },
            ["Black"] = { 0.106, 0.165, 0.208 },
            ["Dark grey"] = { 0.427, 0.431, 0.424 },
            ["Dark green"] = { 0.157, 0.498, 0.278 },
            ["Medium green"] = { 0.631, 0.769, 0.549 },
            ["Lig. Yellowich orange"] = { 0.953, 0.812, 0.608 },
            ["Bright green"] = { 0.294, 0.592, 0.294 },
            ["Dark orange"] = { 0.627, 0.373, 0.208 },
            ["Light bluish violet"] = { 0.757, 0.792, 0.871 },
            ["Transparent"] = { 0.925, 0.925, 0.925 },
            ["Tr. Red"] = { 0.804, 0.329, 0.294 },
            ["Tr. Lg blue"] = { 0.757, 0.875, 0.941 },
            ["Tr. Blue"] = { 0.482, 0.714, 0.910 },
            ["Tr. Yellow"] = { 0.969, 0.945, 0.553 },
            ["Light blue"] = { 0.706, 0.824, 0.894 },
            ["Tr. Flu. Reddish orange"] = { 0.851, 0.522, 0.424 },
            ["Tr. Green"] = { 0.518, 0.714, 0.553 },
            ["Tr. Flu. Green"] = { 0.973, 0.945, 0.518 },
            ["Phosph. White"] = { 0.925, 0.910, 0.871 },
            ["Light red"] = { 0.933, 0.769, 0.714 },
            ["Medium red"] = { 0.855, 0.525, 0.478 },
            ["Medium blue"] = { 0.431, 0.600, 0.792 },
            ["Light grey"] = { 0.780, 0.757, 0.718 },
            ["Bright violet"] = { 0.420, 0.196, 0.486 },
            ["Br. yellowish orange"] = { 0.886, 0.608, 0.251 },
            ["Bright orange"] = { 0.855, 0.522, 0.255 },
            ["Bright bluish green"] = { 0.000, 0.561, 0.612 },
            ["Earth yellow"] = { 0.408, 0.361, 0.263 },
            ["Bright bluish violet"] = { 0.263, 0.329, 0.576 },
            ["Tr. Brown"] = { 0.749, 0.718, 0.694 },
            ["Medium bluish violet"] = { 0.408, 0.455, 0.675 },
            ["Tr. Medi. reddish violet"] = { 0.898, 0.678, 0.784 },
            ["Med. yellowish green"] = { 0.780, 0.824, 0.235 },
            ["Med. bluish green"] = { 0.333, 0.647, 0.686 },
            ["Light bluish green"] = { 0.718, 0.843, 0.835 },
            ["Br. yellowish green"] = { 0.643, 0.741, 0.278 },
            ["Lig. yellowish green"] = { 0.851, 0.894, 0.655 },
            ["Med. yellowish orange"] = { 0.906, 0.675, 0.345 },
            ["Br. reddish orange"] = { 0.827, 0.435, 0.298 },
            ["Bright reddish violet"] = { 0.573, 0.224, 0.471 },
            ["Light orange"] = { 0.918, 0.722, 0.573 },
            ["Tr. Bright bluish violet"] = { 0.647, 0.647, 0.796 },
            ["Gold"] = { 0.863, 0.737, 0.506 },
            ["Dark nougat"] = { 0.682, 0.478, 0.349 },
            ["Silver"] = { 0.612, 0.639, 0.659 },
            ["Neon orange"] = { 0.835, 0.451, 0.239 },
            ["Neon green"] = { 0.847, 0.867, 0.337 },
            ["Sand blue"] = { 0.455, 0.525, 0.616 },
            ["Sand violet"] = { 0.529, 0.486, 0.565 },
            ["Medium orange"] = { 0.878, 0.596, 0.392 },
            ["Sand yellow"] = { 0.584, 0.541, 0.451 },
            ["Earth blue"] = { 0.125, 0.227, 0.337 },
            ["Earth green"] = { 0.153, 0.275, 0.176 },
            ["Tr. Flu. Blue"] = { 0.812, 0.886, 0.969 },
            ["Sand blue metallic"] = { 0.475, 0.533, 0.631 },
            ["Sand violet metallic"] = { 0.584, 0.557, 0.639 },
            ["Sand yellow metallic"] = { 0.576, 0.529, 0.404 },
            ["Dark grey metallic"] = { 0.341, 0.345, 0.341 },
            ["Black metallic"] = { 0.086, 0.114, 0.196 },
            ["Light grey metallic"] = { 0.671, 0.678, 0.675 },
            ["Sand green"] = { 0.471, 0.565, 0.510 },
            ["Sand red"] = { 0.584, 0.475, 0.467 },
            ["Dark red"] = { 0.482, 0.180, 0.184 },
            ["Tr. Flu. Yellow"] = { 1.000, 0.965, 0.482 },
            ["Tr. Flu. Red"] = { 0.882, 0.643, 0.761 },
            ["Gun metallic"] = { 0.459, 0.424, 0.384 },
            ["Red flip/flop"] = { 0.592, 0.412, 0.357 },
            ["Yellow flip/flop"] = { 0.706, 0.518, 0.333 },
            ["Silver flip/flop"] = { 0.537, 0.529, 0.533 },
            ["Curry"] = { 0.843, 0.663, 0.294 },
            ["Fire Yellow"] = { 0.976, 0.839, 0.180 },
            ["Flame yellowish orange"] = { 0.910, 0.671, 0.176 },
            ["Reddish brown"] = { 0.412, 0.251, 0.157 },
            ["Flame reddish orange"] = { 0.812, 0.376, 0.141 },
            ["Medium stone grey"] = { 163/255, 162/255, 165/255 },
            ["Royal blue"] = { 0.275, 0.404, 0.643 },
            ["Dark Royal blue"] = { 0.137, 0.278, 0.545 },
            ["Bright reddish lilac"] = { 0.557, 0.259, 0.522 },
            ["Dark stone grey"] = { 0.388, 0.373, 0.384 },
            ["Lemon metalic"] = { 0.510, 0.541, 0.365 },
            ["Light stone grey"] = { 0.898, 0.894, 0.875 },
            ["Dark Curry"] = { 0.690, 0.557, 0.267 },
            ["Faded green"] = { 0.439, 0.584, 0.471 },
            ["Turquoise"] = { 0.475, 0.710, 0.710 },
            ["Light Royal blue"] = { 0.624, 0.765, 0.914 },
            ["Medium Royal blue"] = { 0.424, 0.506, 0.718 },
            ["Rust"] = { 0.565, 0.298, 0.165 },
            ["Brown"] = { 0.486, 0.361, 0.275 },
            ["Reddish lilac"] = { 0.588, 0.439, 0.624 },
            ["Lilac"] = { 0.420, 0.384, 0.608 },
            ["Light lilac"] = { 0.655, 0.663, 0.808 },
            ["Bright purple"] = { 0.804, 0.384, 0.596 },
            ["Light purple"] = { 0.894, 0.678, 0.784 },
            ["Light pink"] = { 0.863, 0.565, 0.584 },
            ["Light brick yellow"] = { 0.941, 0.835, 0.627 },
            ["Warm yellowish orange"] = { 0.922, 0.722, 0.498 },
            ["Cool yellow"] = { 0.992, 0.918, 0.553 },
            ["Dove blue"] = { 0.490, 0.733, 0.867 },
            ["Medium lilac"] = { 0.204, 0.169, 0.459 },
            ["Slime green"] = { 0.314, 0.427, 0.329 },
            ["Smoky grey"] = { 0.357, 0.365, 0.412 },
            ["Dark blue"] = { 0.000, 0.063, 0.690 },
            ["Parsley green"] = { 0.173, 0.396, 0.114 },
            ["Steel blue"] = { 0.322, 0.486, 0.682 },
            ["Storm blue"] = { 0.200, 0.345, 0.510 },
            ["Lapis"] = { 0.063, 0.165, 0.863 },
            ["Dark indigo"] = { 0.239, 0.082, 0.522 },
            ["Sea green"] = { 0.204, 0.557, 0.251 },
            ["Shamrock"] = { 0.357, 0.604, 0.298 },
            ["Fossil"] = { 0.624, 0.631, 0.675 },
            ["Mulberry"] = { 0.349, 0.133, 0.349 },
            ["Forest green"] = { 0.122, 0.502, 0.114 },
            ["Cadet blue"] = { 0.624, 0.678, 0.753 },
            ["Electric blue"] = { 0.035, 0.537, 0.812 },
            ["Eggplant"] = { 0.482, 0.000, 0.482 },
            ["Moss"] = { 0.486, 0.612, 0.420 },
            ["Artichoke"] = { 0.541, 0.671, 0.522 },
            ["Sage green"] = { 0.725, 0.769, 0.694 },
            ["Ghost grey"] = { 0.792, 0.796, 0.820 },
            ["Lilac"] = { 0.655, 0.369, 0.608 },
            ["Plum"] = { 0.482, 0.184, 0.482 },
            ["Olivine"] = { 0.580, 0.745, 0.506 },
            ["Laurel green"] = { 0.659, 0.741, 0.600 },
            ["Quill grey"] = { 0.875, 0.875, 0.871 },
            ["Crimson"] = { 0.592, 0.000, 0.000 },
            ["Mint"] = { 0.694, 0.898, 0.651 },
            ["Baby blue"] = { 0.596, 0.761, 0.859 },
            ["Carnation pink"] = { 1.000, 0.596, 0.863 },
            ["Persimmon"] = { 1.000, 0.349, 0.349 },
            ["Maroon"] = { 0.459, 0.000, 0.000 },
            ["Gold"] = { 0.937, 0.722, 0.220 },
            ["Daisy orange"] = { 0.996, 0.859, 0.435 },
            ["Pearl"] = { 0.945, 0.957, 0.949 },
            ["Fog"] = { 0.878, 0.882, 0.886 },
            ["Salmon"] = { 0.996, 0.784, 0.749 },
            ["Terra Cotta"] = { 0.949, 0.529, 0.412 },
            ["Cocoa"] = { 0.710, 0.506, 0.459 },
            ["Wheat"] = { 0.918, 0.847, 0.741 },
            ["Buttermilk"] = { 0.996, 0.957, 0.816 },
            ["Mauve"] = { 0.718, 0.608, 0.710 },
            ["Sunrise"] = { 0.945, 0.722, 0.604 },
            ["Tawny"] = { 0.827, 0.545, 0.435 },
            ["Rust"] = { 0.839, 0.463, 0.333 },
            ["Cashmere"] = { 0.949, 0.722, 0.624 },
            ["Khaki"] = { 0.780, 0.698, 0.580 },
            ["Lily white"] = { 0.961, 0.957, 0.945 },
            ["Seashell"] = { 0.949, 0.871, 0.827 },
            ["Burgundy"] = { 0.600, 0.192, 0.192 },
            ["Cork"] = { 0.757, 0.639, 0.620 },
            ["Burlap"] = { 0.847, 0.780, 0.612 },
            ["Beige"] = { 0.784, 0.718, 0.624 },
            ["Oyster"] = { 0.792, 0.733, 0.659 },
            ["Pine Cone"] = { 0.651, 0.557, 0.494 },
            ["Fawn"] = { 0.761, 0.671, 0.573 },
            ["Hurricane grey"] = { 0.584, 0.537, 0.533 },
            ["Cloudy grey"] = { 0.694, 0.686, 0.678 },
            ["Linen"] = { 0.627, 0.592, 0.573 },
            ["Copper"] = { 0.816, 0.557, 0.443 },
            ["Dirt brown"] = { 0.627, 0.533, 0.463 },
            ["Bronze"] = { 0.608, 0.525, 0.416 },
            ["Flint"] = { 0.569, 0.553, 0.549 },
            ["Dark Taupe"] = { 0.561, 0.490, 0.416 },
            ["Burnt Sienna"] = { 0.698, 0.416, 0.314 },
            ["Institutional white"] = { 0.973, 0.973, 0.973 },
            ["Mid gray"] = { 0.600, 0.600, 0.600 },
            ["Really black"] = { 0.067, 0.067, 0.067 },
            ["Really red"] = { 0.851, 0.094, 0.094 },
            ["Deep orange"] = { 0.808, 0.416, 0.098 },
            ["Alder"] = { 0.733, 0.596, 0.498 },
            ["Dusty Rose"] = { 0.718, 0.573, 0.592 },
            ["Olive"] = { 0.557, 0.561, 0.392 },
            ["New Yeller"] = { 0.992, 0.929, 0.557 },
            ["Really blue"] = { 0.102, 0.529, 0.867 },
            ["Deep blue"] = { 0.055, 0.149, 0.831 },
            ["Cyan"] = { 0.196, 0.718, 0.769 },
            ["CGA brown"] = { 0.620, 0.447, 0.306 },
            ["Magenta"] = { 0.769, 0.259, 0.584 },
            ["Pink"] = { 0.969, 0.580, 0.710 },
            ["Deep orange"] = { 0.878, 0.349, 0.137 },
            ["Teal"] = { 0.000, 0.749, 0.671 },
            ["Toothpaste"] = { 0.635, 0.871, 0.792 },
            ["Lime green"] = { 0.659, 0.820, 0.314 },
            ["Camo"] = { 0.545, 0.608, 0.400 },
            ["Grime"] = { 0.510, 0.620, 0.424 },
            ["Lavender"] = { 0.800, 0.647, 0.902 },
            ["Pastel Light Blue"] = { 0.651, 0.749, 0.859 },
            ["Pastel Orange"] = { 0.976, 0.671, 0.463 },
            ["Pastel Violet"] = { 0.784, 0.667, 0.804 },
            ["Pastel Blue-Green"] = { 0.722, 0.859, 0.800 },
            ["Pastel Green"] = { 0.698, 0.843, 0.698 },
            ["Pastel Yellow"] = { 0.996, 0.961, 0.698 },
            ["Pastel Brown"] = { 0.820, 0.710, 0.620 },
            ["Royal purple"] = { 0.478, 0.263, 0.675 },
            ["Hot pink"] = { 0.973, 0.427, 0.859 },
        }
        local rgb = bc_rgb[name] or { 0.639, 0.635, 0.647 }
        if native_brickcolor then
            local ok, color = _pcall(native_brickcolor.new, name)
            if ok then
                name, num = color.Name, color.Number
                rgb = { color.Color.R, color.Color.G, color.Color.B }
            end
        end
        rawset(
            px,
            "__stored",
            { Name = name, Number = num, r = rgb[1], g = rgb[2], b = rgb[3] }
        )
        pmeta.__typeof = "BrickColor"
        pmeta.__tostring = function()
            return "BrickColor(" .. name .. ")"
        end
        pmeta.__index = function(t, k)
            if k == px_mark or k == "__pxid" then
                return rawget(t, k)
            end
            local s = rawget(t, "__stored") or {}
            if s[k] ~= nil then
                return s[k]
            end
            if k == "Name" then
                return name
            end
            if k == "Number" then
                return num
            end
            if k == "r" or k == "R" then
                return s.r
            end
            if k == "g" or k == "G" then
                return s.g
            end
            if k == "b" or k == "B" then
                return s.b
            end
            if k == "Color" then
                local s2 = rawget(t, "__stored") or {}
                return Color3.new(s2.r or 0.5, s2.g or 0.5, s2.b or 0.5)
            end
            return nil
        end
        return px
    end
    bc_mt.__index = function(t, k)
        if k == "new" or k == "Name" then
            return function(...)
                local args = { ... }
                local arg = args[1]
                if _type(arg) == "string" then
                    return make_bc(arg)
                elseif _type(arg) == "number" then
                    return make_bc(arg)
                else
                    local cs = nil
                    if isproxy(arg) then
                        cs = rawget(arg, "__stored")
                    elseif _type(arg) == "table" and not isproxy(arg) then
                        cs = arg
                    end
                    if cs and (cs.R ~= nil) and (cs.G ~= nil) and (cs.B ~= nil) then
                        local best_name_exact, best_name_approx, best_dist
                        for _, bname in _ipairs(all_brickcolors) do
                            local bc_obj = make_bc(bname)
                            local bs = rawget(bc_obj, "__stored") or {}
                            local dr = math.abs((bs.r or 0) - (cs.R or 0))
                            local dg = math.abs((bs.g or 0) - (cs.G or 0))
                            local db = math.abs((bs.b or 0) - (cs.B or 0))
                            if dr < 1e-3 and dg < 1e-3 and db < 1e-3 then
                                best_name_exact = bname
                                break
                            end
                            local d = dr*dr + dg*dg + db*db
                            if not best_dist or d < best_dist then
                                best_dist = d
                                best_name_approx = bname
                            end
                        end
                        return make_bc(best_name_exact or best_name_approx or "Medium stone grey")
                    end
                end
                return make_bc("Medium stone grey")
            end
        end
        if k == "palette" then
            return function(idx)
                return make_bc(bc_num_to_name[idx] or "Medium stone grey")
            end
        end
        if k == "random" then
            return function()
                local idx = math.random(1, #all_brickcolors)
                return make_bc(all_brickcolors[idx])
            end
        end
        if k == "White" then
            return make_bc("White")
        end
        if k == "Black" then
            return make_bc("Really black")
        end
        if k == "Gray" or k == "Grey" then
            return make_bc("Medium stone grey")
        end
        if k == "Red" then
            return make_bc("Bright red")
        end
        if k == "Yellow" then
            return make_bc("Bright yellow")
        end
        if k == "Green" then
            return make_bc("Bright green")
        end
        if k == "Blue" then
            return make_bc("Bright blue")
        end
        return function(...)
            return make_bc("Medium stone grey")
        end
    end
    bc_mt.__call = function(t, ...)
        local args = { ... }
        local arg = args[1]
        if _type(arg) == "string" then
            return make_bc(arg)
        elseif _type(arg) == "number" then
            return make_bc(arg)
        else
            local cs = nil
            if isproxy(arg) then
                cs = rawget(arg, "__stored")
            elseif _type(arg) == "table" and not isproxy(arg) then
                cs = arg
            end
            if cs and cs.R ~= nil and cs.G ~= nil and cs.B ~= nil then
                local best_name_exact, best_name_approx, best_dist
                for _, bname in _ipairs(all_brickcolors) do
                    local bc_obj = make_bc(bname)
                    local bs = rawget(bc_obj, "__stored") or {}
                    local dr = math.abs((bs.r or 0) - (cs.R or 0))
                    local dg = math.abs((bs.g or 0) - (cs.G or 0))
                    local db = math.abs((bs.b or 0) - (cs.B or 0))
                    if dr < 1e-3 and dg < 1e-3 and db < 1e-3 then
                        best_name_exact = bname
                        break
                    end
                    local d = dr*dr + dg*dg + db*db
                    if not best_dist or d < best_dist then
                        best_dist = d
                        best_name_approx = bname
                    end
                end
                return make_bc(best_name_exact or best_name_approx or "Medium stone grey")
            end
        end
        return make_bc("Medium stone grey")
    end
    BrickColor = _setmt(bc_ctor, bc_mt)
end
UDim = mktypecon("UDim")
UDim2 = mktypecon("UDim2")


-- Path2DControlPoint: UDim2 Position/LeftTangent/RightTangent value type.
-- Constructors: new() | new(position) | new(position, left, right).
do
    local rawnew = function(pos, left, right)
        local function as_udim2(v)
            if _type(v) == "table" then
                local m = _getmt(v)
                if m and m.__typeof == "UDim2" then
                    return v
                end
            end
            return nil
        end
        local zero = UDim2.new()
        return {
            Position = as_udim2(pos) or zero,
            LeftTangent = as_udim2(left) or zero,
            RightTangent = as_udim2(right) or zero,
        }
    end
    local PC = {}
    local PCmt = {}
    PCmt.__index = function(t, k)
        local s = rawget(t, "__pcp")
        if s and s[k] ~= nil then
            return s[k]
        end
        return nil
    end
    PCmt.__newindex = function() error("Path2DControlPoint is read-only") end
    PCmt.__typeof = "Path2DControlPoint"
    PCmt.__eq = function(a, b)
        local sa = rawget(a, "__pcp")
        local sb = rawget(b, "__pcp")
        if sa and sb then
            return sa.Position == sb.Position
                and sa.LeftTangent == sb.LeftTangent
                and sa.RightTangent == sb.RightTangent
        end
        return rawequal(a, b)
    end
    PCmt.__tostring = function(self)
        local s = rawget(self, "__pcp") or {}
        return "Path2DControlPoint.new(" .. _tostring(s.Position) .. ")"
    end
    PCmt.__call = function(_, pos, left, right)
        local stored = rawnew(pos, left, right)
        local inst = {}
        _setmt(inst, PCmt)
        rawset(inst, "__pcp", stored)
        return inst
    end
    PC.new = function(pos, left, right)
        local stored = rawnew(pos, left, right)
        local inst = {}
        _setmt(inst, PCmt)
        rawset(inst, "__pcp", stored)
        return inst
    end
    _G.Path2DControlPoint = PC
    Path2DControlPoint = PC
end

TweenInfo = mktypecon("TweenInfo")
Ray = mktypecon("Ray")
Rect = mktypecon("Rect")
Region3 = mktypecon("Region3")
NumberRange = mktypecon("NumberRange")

-- numrange real tostring: Roblox prints "min max " (trailing space)
do
    local nrctor = NumberRange
    local raw_new = nrctor.new
    NumberRange.new = function(a, b)
        local mn = _tonumber(a) or 0
        local mx = b ~= nil and (_tonumber(b) or mn) or mn
        local inst = raw_new(a, b)
        local m = _getmt(inst)
        if m then
            m.__tostring = function()
                return string.format("%g %g ", mn, mx)
            end
        end
        return inst
    end
end  -- numrange real tostring

NumberSequence = mktypecon("NumberSequence")

-- numseq real tostring: Roblox prints "t v e" triplets per keypoint
do
    local nsctor = NumberSequence
    local raw_new = nsctor.new
    NumberSequence.new = function(a, b, c, d, e, f)
        local t0 = _tonumber(a) or 0
        local v0 = t0
        local inst
        local triplets
        if b == nil and c == nil then
            -- NumberSequence.new(value): keypoints (0, v, 0) and (1, v, 0)
            triplets = { { 0, t0, 0 }, { 1, t0, 0 } }
            inst = raw_new(a)
        elseif d == nil and e == nil and f == nil then
            -- new(time, value) or new(time, value, envelope)
            local env = _tonumber(c) or 0
            triplets = { { _tonumber(a) or 0, _tonumber(b) or 0, env } }
            inst = raw_new(a, b, c)
        else
            triplets = {
                { _tonumber(a) or 0, _tonumber(b) or 0, _tonumber(c) or 0 },
                { _tonumber(d) or 0, _tonumber(e) or 0, _tonumber(f) or 0 },
            }
            inst = raw_new(a, b, c, d, e, f)
        end
        local m = _getmt(inst)
        if m then
            m.__tostring = function()
                local parts = {}
                for _, kp in _ipairs(triplets) do
                    parts[#parts + 1] = string.format(
                        "%g %g %g ",
                        kp[1], kp[2], kp[3]
                    )
                end
                return table.concat(parts)
            end
        end
        return inst
    end
end  -- numseq real tostring

NumberSequenceKeypoint = mktypecon("NumberSequenceKeypoint")
ColorSequenceKeypoint = mktypecon("ColorSequenceKeypoint")
ColorSequence = mktypecon("ColorSequence")
_G.ColorSequence = ColorSequence
_G.ColorSequenceKeypoint = ColorSequenceKeypoint
_G.NumberSequenceKeypoint = NumberSequenceKeypoint
PhysicalProperties = mktypecon("PhysicalProperties")
RaycastParams = mktypecon("RaycastParams")
do
    local mt = _getmt(RaycastParams)
    local old = mt.__index
    mt.__index = function(t, k)
        if k ~= "new" then return old(t, k) end
        return function()
            local obj, om = mktblpx()
            rawset(obj, "__stored", {
                FilterDescendantsInstances = {}, FilterType = Enum.RaycastFilterType.Exclude,
                IgnoreWater = false, RespectCanCollide = false, CollisionGroup = "Default",
                BruteForceAllSlow = false,
            })
            om.__typeof = "RaycastParams"
            om.__index = function(x, key) return (rawget(x, "__stored") or {})[key] end
            om.__newindex = function(x, key, value)
                local values = rawget(x, "__stored")
                if values[key] == nil then _err("invalid RaycastParams field", 2) end
                values[key] = value
            end
            return obj
        end
    end
end
OverlapParams = mktypecon("OverlapParams")
do
    local op_mt = _getmt(OverlapParams)
    local op_orig_index = op_mt.__index
    op_mt.__index = function(t, k)
        if k == "new" then
            return function()
                local inst, imt = mktblpx()
                rawset(inst, "__stored", {
                    FilterDescendantsInstances = {},
                    FilterType = Enum.RaycastFilterType.Exclude,
                    MaxParts = 0,
                    CollisionGroup = "Default",
                    RespectCanCollide = false,
                })
                imt.__typeof = "OverlapParams"
                imt.__index = function(tt, kk)
                    local s = rawget(tt, "__stored") or {}
                    if s[kk] ~= nil then
                        return s[kk]
                    end
                    return nil
                end
                imt.__newindex = function(tt, kk, vv)
                    local s = rawget(tt, "__stored") or {}
                    s[kk] = vv
                end
                imt.__tostring = function()
                    return "OverlapParams"
                end
                return inst
            end
        end
        return op_orig_index(t, k)
    end
end
DateTime = require("./core/io/datetime")
Font = mktypecon("Font")
SharedTable = {
    new = function(t)
        local obj = t or {}
        local mt = {}
        mt.__index = function(_, k)
            return obj[k]
        end
        mt.__newindex = function(_, k, v)
            obj[k] = v
        end
        mt.__len = function()
            return #obj
        end
        mt.__tostring = function()
            return "SharedTable"
        end
        return setmetatable({}, mt)
    end,
}
_setmt(SharedTable, {
    __call = function(t, ...)
        return t.new(...)
    end,
})
Vector2int16 = mktypecon("Vector2int16")
Vector3int16 = mktypecon("Vector3int16")
ValueCurveKey = mktypecon("ValueCurveKey")
FloatCurveKey = mktypecon("FloatCurveKey")
CatalogSearchParams = mktypecon("CatalogSearchParams")
Region3int16 = mktypecon("Region3int16")
RotationCurveKey = mktypecon("RotationCurveKey")
SecurityCapabilities = mktypecon("SecurityCapabilities")
Faces = mktypecon("Faces")
Axes = mktypecon("Axes")
PathWaypoint = mktypecon("PathWaypoint")
_G.SharedTable = SharedTable
_G.Vector2int16 = Vector2int16
_G.Vector3int16 = Vector3int16
_G.ValueCurveKey = ValueCurveKey
_G.FloatCurveKey = FloatCurveKey
_G.CatalogSearchParams = CatalogSearchParams
_G.Region3int16 = Region3int16
_G.RotationCurveKey = RotationCurveKey
_G.SecurityCapabilities = SecurityCapabilities
SecurityCapabilities.fromCurrent = function()
    local px, pmeta = mktblpx()
    pmeta.__typeof = "SecurityCapabilities"
    pmeta.__tostring = function() return "SecurityCapabilities" end
    return px
end
_G.Faces = Faces
_G.Axes = Axes
_G.PathWaypoint = PathWaypoint
-- Random uses independent PCG state; it is a simulation, not native Roblox.
Random = require("./core/io/random").bindVector3(Vector3)
local enum_cache = {}
Enum = mkpx("Enum", true)
local Enum_mt = _getmt(Enum)
Enum_mt.__index = function(t, k)
    if enum_cache[k] then
        return enum_cache[k]
    end
    local eproxy = mkpx("Enum." .. k, false)
    rawset(eproxy, "__enum", true)
    local eproxy_mt = _getmt(eproxy)
    local data = enum_data[k]
    local item_cache = {}
    eproxy_mt.__index = function(tt, ek)
        if ek == "GetEnumItems" then
            return reg_c_func(function(self)
                local items = {}
                local list = (data and data.Items) or {}
                for _, entry in ipairs(list) do
                    local ei = mkpx("Enum." .. k .. "." .. entry.Name, false)
                    st.reg[ei] = "Enum." .. k .. "." .. entry.Name
                    rawset(ei, "__enumitem", true)
                    st.propstore[ei] =
                        { EnumType = eproxy, Name = entry.Name, Value = entry.Value }
                    local ei_mt = _getmt(ei)
                    if ei_mt then
                        ei_mt.__tostring = function()
                            return "Enum." .. k .. "." .. entry.Name
                        end
                    end
                    table.insert(items, ei)
                end
                return items
            end)
        end
        if ek == "FromName" then
            return reg_c_func(function(self, nm)
                local by = data and data.ByName
                local entry = by and by[safestr(nm)]
                if entry then
                    local it = mkpx("Enum." .. k .. "." .. entry.Name, false)
                    st.reg[it] = "Enum." .. k .. "." .. entry.Name
                    rawset(it, "__enumitem", true)
                    local imt = _getmt(it)
                    if imt then
                        imt.__tostring = function()
                            return "Enum." .. k .. "." .. entry.Name
                        end
                    end
                    st.propstore[it] =
                        { EnumType = eproxy, Name = entry.Name, Value = entry.Value }
                    return it
                end
                return nil
            end)
        end
        if ek == "GetEnumItem" then
            return reg_c_func(function(self, v)
                local list = (data and data.Items) or {}
                for _, entry in ipairs(list) do
                    if entry.Value == _tonumber(v) then
                        local it = mkpx("Enum." .. k .. "." .. entry.Name, false)
                        st.reg[it] = "Enum." .. k .. "." .. entry.Name
                        rawset(it, "__enumitem", true)
                        local imt = _getmt(it)
                        if imt then
                            imt.__tostring = function()
                                return "Enum." .. k .. "." .. entry.Name
                            end
                        end
                        st.propstore[it] =
                            { EnumType = eproxy, Name = entry.Name, Value = entry.Value }
                        return it
                    end
                end
                return nil
            end)
        end
        if item_cache[ek] then
            return item_cache[ek]
        end
        local item = mkpx("Enum." .. k .. "." .. ek, false)
        st.reg[item] = "Enum." .. k .. "." .. ek
        rawset(item, "__enumitem", true)
        local item_mt = _getmt(item)
        if item_mt then
            item_mt.__tostring = function()
                return "Enum." .. k .. "." .. ek
            end
        end
        local val = 0
        local entry = data and data.ByName and data.ByName[ek]
        if entry then
            val = entry.Value
        elseif ek == "None" or ek == "User" or ek == "Custom" then
            val = 0
        else
            val = 1
        end
        st.propstore[item] = { EnumType = eproxy, Name = ek, Value = val }
        item_cache[ek] = item
        return item
    end
    eproxy_mt.__tostring = function()
        return "Enum." .. k
    end
    enum_cache[k] = eproxy
    return eproxy
end
Enum_mt.__tostring = function()
    return "Enum"
end
_G.Enum = Enum
game = mkpx("game", true)
workspace = mkpx("workspace", true)
script = mkpx("script", true)
local camera = mkpx("Camera", false, workspace)
st.propstore[game] = {
    PlaceId = placeid,
    GameId = placeid,
    IsLoaded = true,
    ClassName = "DataModel",
    Name = "Game",
    PlaceVersion = 1,
    CreatorId = 0,
    CreatorType = Enum.CreatorType.User,
}
do
    local gmt = _getmt(game)
    if gmt then rawset(gmt, "__metatable", "The metatable is locked") end
    local wmt = _getmt(workspace)
    if wmt then rawset(wmt, "__metatable", "The metatable is locked") end
end
st.propstore[workspace] = {
    SimulationRadius = 1000,
    ClassName = "Workspace",
    Name = "Workspace",
    Gravity = 196.2,
    StreamingEnabled = false,
    StreamingPauseMode = Enum.StreamingPauseMode.Default,
    CurrentCamera = camera,
}
st.parentmap[workspace] = game
st.propstore[camera] = {
    ClassName = "Camera",
    Name = "Camera",
    ViewportSize = Vector2.new(1920, 1080),
    FieldOfView = 70,
    CameraType = Enum.CameraType.Custom,
    NearPlaneZ = -0.1,
    CFrame = CFrame.new(0, 5, 0),
}
Drawing = {
    new = function(tn)
        local ts = safestr(tn)
        local obj = mkpx("Drawing_" .. ts, false)
        local mt = _getmt(obj)
        if ts == "Square" then
            mt.__typeof = "table"
        else
            mt.__typeof = "Drawing"
        end
        local v = mkvar(obj, ts)
        out(string.format("local %s = Drawing.new(%s)", v, q(ts)))
        st.propstore[obj] = {
            Visible = false,
            Color = Color3.new(1, 1, 1),
            Transparency = 1,
            ZIndex = 0,
            ClassName = ts,
        }
        return obj
    end,
    Fonts = {
        UI = 0,
        System = 1,
        Plex = 2,
        Monospace = 3,
    },
}
st.reg[game] = "game"
local restricted_services = {}
for _, serviceName in ipairs(all_services) do
    if serviceName ~= "Lighting" and serviceName ~= "Workspace" then
        restricted_services[serviceName] = true
    end
end
-- The API dump marks abstract or engine-owned classes NotCreatable.
for _, class in _ipairs(api_dump.Classes) do
    for _, tag in _ipairs(class.Tags or {}) do
        if tag == "NotCreatable" then restricted_services[class.Name] = true end
    end
end
Instance = {
    new = function(cn, parent)
        local cs = safestr(cn)
        if not class_members[cs] then
            error(cs .. " is not a valid class name")
        end
        if restricted_services[cs] then 
            error("Instance.new: Unable to create an instance of type '" .. cs .. "'") 
        end
        local obj = mkpx(cs, false)
        st.propstore[obj] = { ClassName = cs, Name = cs }
        if cs == "Part" then
            st.propstore[obj].Size = Vector3.new(4, 1.2, 2)
        elseif cs == "Camera" then
            st.propstore[obj].NearPlaneZ = -0.1
        elseif cs == "Humanoid" then
            -- Lune's native Roblox model defaults to R6.
            st.propstore[obj].RigType = Enum.HumanoidRigType.R6
        elseif cs == "Wire" then
            st.propstore[obj].SourceName, st.propstore[obj].TargetName = "Output", "Input"
        elseif cs == "AudioFader" or cs == "AudioDeviceInput" then
            st.propstore[obj].Volume = 1
        elseif cs == "UIGradient" then
            st.propstore[obj].Color = ColorSequence.new(Color3.new(1, 1, 1))
            st.propstore[obj].Transparency = NumberSequence.new(0)
            st.propstore[obj].Offset = Vector2.new(0, 0)
        end
        local v = mkvar(obj, cs)
        if parent then
            local ps = st.reg[parent] or ser(parent)
            out(string.format("local %s = Instance.new(%s, %s)", v, q(cs), ps))
            obj.Parent = parent
        else
            out(string.format("local %s = Instance.new(%s)", v, q(cs)))
        end
        return obj
    end,
    fromExistingId = function(id)
        local obj = mkpx("Instance", false)
        local v = mkvar(obj, "inst")
        out(string.format("local %s = Instance.fromExistingId(%s)", v, ser(id)))
        return obj
    end,
}
local curtid = 7
getreg = function()
    local reg = {}
    reg[1] = _G
    if st and st.sandbox then
        reg[2] = st.sandbox
    end
    if type(reg) == "table" then
        return reg
    else
        return {}
    end
end
local getregistry = getreg
local replaceclosure = function(old, nw)
    local ok1, old_str = _pcall(function()
        return ser(old)
    end)
    if not ok1 then
        old_str = _tostring(old)
    end
    local ok2, nw_str = _pcall(function()
        return ser(nw)
    end)
    if not ok2 then
        nw_str = _tostring(nw)
    end
    out(string.format("replaceclosure(%s, %s)", old_str, nw_str))
    if _type(old) == "function" and _type(nw) == "function" then
        if _setfenv then
            local ok3, env3 = _pcall(_getfenv, nw)
            if ok3 and env3 then
                _pcall(_setfenv, old, env3)
            end
        end
    end
    return old
end
local efuncs = {
    replicatesignal = function(sig, ...)
        local sname
        if isproxy(sig) then
            sname = st.reg[sig] or "signal"
        elseif _type(sig) == "table" and sig.__path then
            sname = sig.__path
        elseif _type(sig) == "string" then
            sname = sig
        else
            sname = "signal"
        end
        local args = { ... }
        local sargs = {}
        for _, v in _ipairs(args) do
            table.insert(sargs, ser(v))
        end
        if #sargs > 0 then
            out(
                string.format(
                    "replicatesignal(%s, %s)",
                    sname,
                    table.concat(sargs, ", ")
                )
            )
        else
            out(string.format("replicatesignal(%s)", sname))
        end
    end,
    firesignal = function(sig, ...)
        local sname
        if isproxy(sig) then
            sname = st.reg[sig] or "signal"
        elseif _type(sig) == "table" and sig.__path then
            sname = sig.__path
        elseif _type(sig) == "string" then
            sname = sig
        else
            sname = "signal"
        end
        local args = { ... }
        local sargs = {}
        for _, v in _ipairs(args) do
            table.insert(sargs, ser(v))
        end
        if #sargs > 0 then
            out(
                string.format(
                    "firesignal(%s, %s)",
                    sname,
                    table.concat(sargs, ", ")
                )
            )
        else
            out(string.format("firesignal(%s)", sname))
        end
        if isproxy(sig) then
            local props = st.propstore[sig]
            if props and props.callbacks then
                for _, cb in _ipairs(props.callbacks) do
                    if _type(cb) == "function" then
                        _xpcall(function()
                            cb(unpack(args))
                        end, function() end)
                    end
                end
            end
        end
    end,
    getsignalwhitelist = function(sig)
        local sname = isproxy(sig) and (st.reg[sig] or _tostring(sig))
            or ser(sig)
        local r = {}
        local v = mkvar(r, "whitelist")
        out(string.format("local %s = getsignalwhitelist(%s)", v, sname))
        return r
    end,
    getsignalarguments = function(sig)
        local sname = isproxy(sig) and (st.reg[sig] or _tostring(sig))
            or ser(sig)
        local r = {}
        local v = mkvar(r, "args")
        out(string.format("local %s = getsignalarguments(%s)", v, sname))
        return r
    end,
    getsignalargmuents = function(sig)
        local sname = isproxy(sig) and (st.reg[sig] or _tostring(sig))
            or ser(sig)
        local r = {}
        local v = mkvar(r, "args")
        out(string.format("local %s = getsignalargmuents(%s)", v, sname))
        return r
    end,
    setfflag = function(name, val)
        out(
            string.format("setfflag(%s, %s)", q(safestr(name)), q(safestr(val)))
        )
    end,
    getfflags = function()
        local r = {}
        local v = mkvar(r, "fflags")
        out(string.format("local %s = getfflags()", v))
        return r
    end,
    replaceclosure = replaceclosure,
    getreg = getreg,
    getregistry = getreg,

    ypcall = pcall,
    collectgarbage = function(opt, arg)
        if opt == "count" then
            -- Match gcinfo's synthetic heap-size result and return arity.
            return 512
        end
        return 0
    end,
    getgenv = function()
        return st._script_env or st.senv or st.sandbox or _G
    end,
    getrenv = function()
        if not st._renv then
            local renv_store = {}
            st._renv = _setmt({}, {
                __index = function(t, k)
                    if k == "_G" then
                        if not st._renv_G then
                            st._renv_G = {}
                        end
                        return st._renv_G
                    end
                    if k == "game" then return game end
                    if k == "workspace" then return workspace end
                    if k == "shared" then return _G.shared or {} end
                    local v = rawget(renv_store, k)
                    if v ~= nil then
                        return v
                    end
                    return (st.sandbox or _G)[k]
                end,
                __newindex = function(t, k, v)
                    rawset(renv_store, k, v)
                end,
            })
            table.freeze(st._renv)
            st._renv_store = renv_store
        end
        return st._renv
    end,
    getfenv = function(target)
        -- Resolve real stack levels rather than silently accepting any number.
        -- Never return Lune's host environment to the sandboxed script.
        if target == nil then target = 1 end
        if _type(target) == "number" then
            if target ~= target or target < 0 then
                error("invalid argument #1 to 'getfenv' (level must be non-negative)", 2)
            end
            if target == 0 then return st._script_env or st.sandbox end
            local env = _getfenv(target + 1) -- account for this wrapper
            if env == st.sandbox or (st._safe_envs and st._safe_envs[env]) then
                return env
            end
            -- pcall and other C frames have a host environment in Lune;
            -- Roblox exposes the script's global environment instead.
            local frame = dbg.info(target + 1, "f")
            if frame and dbg.info(frame, "s") == "[C]" then
                return st._script_env or st.sandbox
            end
            error("invalid argument #1 to 'getfenv' (invalid level)", 2)
        elseif _type(target) == "function" then
            local env = _getfenv(target)
            if env == st.sandbox or (st._safe_envs and st._safe_envs[env]) then
                return env
            end
            -- Built-ins and engine wrappers must not reveal the host globals.
            return st._script_env or st.sandbox
        end
        error("invalid argument #1 to 'getfenv' (number or function expected)", 2)
    end,
    setfenv = function(fn, env)
        -- Invalid numeric levels must not mutate the sandbox. Delegate those
        -- errors to Luau so a protected call observes the native failure.
        if _type(fn) == "number" and (fn ~= fn or fn <= -1 or fn == math.huge) then
            local ok, result = _pcall(_setfenv, fn, env)
            if not ok then _raw_error(result, 0) end
            return result
        end
        if _type(fn) == "function" and _setfenv then
            _setmt(env, { __index = st.sandbox or _G })
            local result = _setfenv(fn, env)
            st._safe_envs = st._safe_envs or {}
            st._safe_envs[env] = true
            return result
        end
        st.sandbox = env
        return env
    end,
    hookfunction = function(old, nw)
        local old_str = _pcall(function()
            return ser(old)
        end) and ser(old) or _tostring(old)
        local nw_str = _pcall(function()
            return ser(nw)
        end) and ser(nw) or _tostring(nw)
        out(string.format("hookfunction(%s, %s)", old_str, nw_str))
        return old
    end,
    hookmetamethod = function(obj, method, hook)
        out(
            string.format(
                "hookmetamethod(%s, %s, %s)",
                ser(obj),
                q(method),
                ser(hook)
            )
        )
        return function() end
    end,
    getrawmetatable = function(obj)
        if isproxy(obj) then
            local mt = _getmt(obj)
            if mt then return mt end
        end
        if _type(obj) == "table" then
            local mt = _getmt(obj)
            if mt and _type(mt) == "table" then
                local saved = rawget(mt, "__metatable")
                rawset(mt, "__metatable", nil)
                local real = _getmt(obj)
                rawset(mt, "__metatable", saved)
                return real or mt
            end
            return {}
        end
        return _getmt(obj) or {}
    end,
    setrawmetatable = function(obj, mt)
        if _type(obj) == "table" then
            local existing = _getmt(obj)
            if existing and _type(existing) == "table" then
                rawset(existing, "__metatable", nil)
            end
            _setmt(obj, mt)
            return obj
        end
        if isproxy(obj) then
            local existing = _getmt(obj)
            if existing then rawset(existing, "__metatable", nil) end
            _setmt(obj, mt)
            return obj
        end
        return obj
    end,
    getnamecallmethod = function()
        return "__namecall"
    end,
    checkcaller = function()
        return true
    end,
    islclosure = function(f)
        return _type(f) == "function"
    end,
    iscclosure = function(f)
        return false
    end,
    newcclosure = function(f)
        return f
    end,
    newlclosure = function(f)
        if _type(f) ~= "function" then
            error("bad argument #1 to newlclosure (function expected)")
        end
        local new_f = function(...) return f(...) end
        env_functions[new_f] = true
        return new_f
    end,
    clonefunction = function(f)
        return f
    end,
    isexecutorclosure = function(f)
        if _type(f) ~= "function" then return false end
        if iscclosure(f) then return false end
        return true
    end,
    syn = nil,
    http = nil,
    request = function(opts)
        out(string.format("request(%s)", ser(opts)))
        return perform_script_http(opts)
    end,
    http_request = nil,
    setclipboard = function(data)
        local s = safestr(data)
        out(string.format("setclipboard(%s)", ser(s)))
        clipboard_store = s
    end,
    getclipboard = function()
        return clipboard_store or ""
    end,
    identifyexecutor = function()
        local name, ver = "Madium", "1.3.8.0"
        local v = mkvar(name, "nam")
        local ov = mkvar(ver, "ver")
        out(string.format("local %s,%s = identifyexecutor()", v, ov))
        return name, ver
    end,
    gethui = function()
        local hui = mkpx("HiddenUI", false)
        mkvar(hui, "HiddenUI")
        out(string.format("local %s = gethui()", st.reg[hui]))
        return hui
    end,
    getgc = function(inc)
        return { {}, function() end, _G, st.sandbox or _G }
    end,
    getinstances = function()
        local insts = {}
        for i = 1, 5 do
            table.insert(insts, mkpx("Instance" .. i, false))
        end
        return insts
    end,
    getnilinstances = function()
        return {}
    end,
    getscripts = function()
        return { mkpx("LocalScript", false) }
    end,
    getrunningscripts = function()
        return { mkpx("LocalScript", false) }
    end,
    getloadedmodules = function()
        return { mkpx("ModuleScript", false) }
    end,
    getcallingscript = function()
        return script
    end,
    getconstants = function(f)
        if _type(f) ~= "function" then
            error("function expected")
        end
        if _is_internal_fn(f) then
            return {}
        end
        local results = {}
        if dbg and dbg.getupvalue then
            local i = 1
            while true do
                local ok, uvname, uvval = _pcall(dbg.getupvalue, f, i)
                if not ok or uvname == nil then break end
                results[i] = uvval
                results[uvname] = uvval
                i = i + 1
            end
        end
        local ok2, src2 = _pcall(dbg.info, f, "s")
        if ok2 and src2 and src2 ~= "=[C]" then
            local probe = _setmt({}, {__index=_G, __newindex=function()end})
            local ok3, res3 = _pcall(f)
            if ok3 and res3 ~= nil then
                table.insert(results, res3)
            end
        end
        return results
    end,
    setconstant = function(f, idx, val)
        if _type(f) ~= "function" then
            error("function expected")
        end
        st.uv_override = st.uv_override or {}
        st.uv_override[f] = st.uv_override[f] or {}
        st.uv_override[f][idx] = val
        if dbg and dbg.setupvalue then
            _pcall(dbg.setupvalue, f, idx, val)
        end
    end,
}
-- The sandbox wrapper represents the native getfenv for the compatibility
-- debug API; it is still a Luau wrapper, not an actual C closure.
reg_c_func(efuncs.getfenv)
local function getinfo(f, options)
    options = options or "nSslf"
    local resolved_f = f
    if _type(f) == "number" then
        local ok, func = _pcall(debug.info, f + 1, "f")
        if ok and func then
            resolved_f = func
        end
    end
    if _type(resolved_f) ~= "function" then
        error("bad argument #1 to 'getinfo' (function expected)")
    end
    local info = {}
    info.func = resolved_f
    if env_functions[resolved_f] or _cc_closures[resolved_f] then
        info.what = "C"
        info.source = "=[C]"
        info.short_src = "[C]"
        info.currentline = -1
        info.nups = 0
        info.name = ""
        return info
    end
    local c_natives_check = {
        print,
        warn,
        tostring,
        tonumber,
        pairs,
        ipairs,
        next,
        rawget,
        rawset,
        rawequal,
        unpack,
        select,
        assert,
        pcall,
        xpcall,
        setmetatable,
        getmetatable,
        type,
        error,
        collectgarbage,
    }
    for _, fn in _ipairs(c_natives_check) do
        if rawequal(fn, resolved_f) then
            info.what = "C"
            info.source = "=[C]"
            info.short_src = "[C]"
            info.currentline = -1
            info.nups = 0
            info.name = ""
            return info
        end
    end
    local ok, source, line, name, nparams, isvararg = _pcall(function()
        return debug.info(resolved_f, "slna")
    end)
    if ok then
        info.source = source or "=[C]"
        info.short_src = source or "[C]"
        info.currentline = line or -1
        info.name = name or ""
        info.what = "Lua"
        info.nups = 0
        info.nparams = nparams or 0
        info.isvararg = isvararg or false
    else
        info.source = "=(eval)"
        info.short_src = "(eval)"
        info.currentline = -1
        info.name = ""
        info.what = "Lua"
        info.nups = 0
        info.nparams = 0
        info.isvararg = true
    end
    return info
end
local function getinfo(f, options)
    options = options or "nSslf"
    local resolved_f = f
    if _type(f) == "number" then
        local ok, func = _pcall(debug.info, f + 1, "f")
        if ok and func then
            resolved_f = func
        end
    end
    if _type(resolved_f) ~= "function" then
        error("bad argument #1 to 'getinfo' (function expected)")
    end
    local info = {}
    info.func = resolved_f
    if env_functions[resolved_f] then
        info.what = "C"
        info.source = "=[C]"
        info.short_src = "[C]"
        info.currentline = -1
        info.nups = 0
        info.name = ""
        return info
    end
    local ok, source, line, name, nparams, isvararg = _pcall(function()
        return debug.info(resolved_f, "slna")
    end)
    if ok then
        info.source = source or "=[C]"
        info.short_src = source or "[C]"
        info.currentline = line or -1
        info.name = name or ""
        info.what = "Lua"
        info.nups = 0
        info.nparams = nparams or 0
        info.isvararg = isvararg or false
    else
        info.source = "=(eval)"
        info.short_src = "(eval)"
        info.currentline = -1
        info.name = ""
        info.what = "Lua"
        info.nups = 0
        info.nparams = 0
        info.isvararg = true
    end
    return info
end
local function custom_next(t, k)
    if t == _G then
        local iter_t = {}
        iter_t._G = _G
        for key, val in _pairs(st.gassigns) do
            iter_t[key] = val
        end
        return _next(iter_t, k)
    end
    if isproxy(t) and k == nil and st.reg[t] then
        local pn = st.reg[t] or "obj"
        out(string.format("for _k, _v in next, %s do", pn))
        st.ind = st.ind + 1
        st.pending_iter = (st.pending_iter or 0) + 1
    end
    return _next(t, k)
end
pairs = function(t)
    if st.getchldrn_pending and rawequal(t, st.getchldrn_pending.objects) then
        local data = st.getchldrn_pending
        st.getchldrn_pending = nil
        out(string.format("for _, child in %s do", data.call))
        st.ind = st.ind + 1
        st.pending_iter = (st.pending_iter or 0) + 1
        local i = 0
        -- zero children is a legal result (#GetChildren() == 0 must hold):
        -- no DummyChild injection into the returned table
        local obj2 = data.objects
        local done = false
        return function()
            i = i + 1
            if i <= #obj2 then return i, obj2[i] end
            if not done then
                done = true
                st.ind = math.max(0, st.ind - 1)
                out("end")
                st.pending_iter = math.max(0, (st.pending_iter or 1) - 1)
            end
        end, obj2, 0
    end
    
    if st.getdesc_pending and rawequal(t, st.getdesc_pending.objects) then
        local data = st.getdesc_pending
        st.getdesc_pending = nil
        out(string.format("for _, desc in pairs(%s:GetDescendants()) do", data.parent))
        st.ind = st.ind + 1
        st.pending_iter = (st.pending_iter or 0) + 1
        local yielded = false
        local closed = false
        return function()
            if not yielded then
                yielded = true
                return 1, data.objects[1]
            end
            if not closed then
                closed = true
                st.ind = st.ind - 1
                out("end")
                st.pending_iter = math.max(0, (st.pending_iter or 1) - 1)
            end
        end, data.objects, 0
    end
    
    local function tname(v)
        if v == _G then return "_G"
        elseif isproxy(v) then return st.reg[v] or "obj"
        elseif _type(v) == "table" then
            if st.reg[v] then return st.reg[v] end
            local ok, s = _pcall(ser, v)
            if ok and s then
                return s
            end
            local id = _tostring(v):match("table: (.+)") or "t"
            id = id:gsub("[^%w]", "_")
            return "tbl_" .. id
        else
            return ser(v)
        end
    end
    
    local pn = tname(t)
    
    if not pn:match("^tbl_") and type(pn) ~= "number" then
        out(string.format("for _i, _v in pairs(%s) do", pn))
        st.ind = st.ind + 1
        st.pending_iter = (st.pending_iter or 0) + 1
    end
    
    local entries = {}
    if isproxy(t) then
        entries = get_children_of(t)
        if #entries == 0 then
            local dummy = mkpx("item", false, t)
            st.propstore[dummy] = { ClassName = "Instance", Name = "Item" }
            table.insert(entries, dummy)
        end
    elseif _type(t) == "table" then
        for k, v in _pairs(t) do
            table.insert(entries, { k = k, v = v })
        end
    end
    
    local i = 0
    local is_raw = _type(t) == "table" and not isproxy(t)
    local done = false
    
    local should_log = not pn:match("^tbl_")
    
    local function close_iter()
        if not done then
            done = true
            if should_log then
                st.ind = math.max(0, st.ind - 1)
                out("end")
                st.pending_iter = math.max(0, (st.pending_iter or 1) - 1)
            end
        end
    end
    
    if is_raw then
        return function()
            i = i + 1
            local entry = entries[i]
            if entry then
                return entry.k, entry.v
            end
            close_iter()
        end, entries, nil
    else
        return function()
            i = i + 1
            if i <= #entries then
                return i, entries[i]
            end
            close_iter()
        end, entries, nil
    end
end
reg_c_func(pairs)
ipairs = function(t)
    if st.getchldrn_pending and rawequal(t, st.getchldrn_pending.objects) then
        local data = st.getchldrn_pending
        st.getchldrn_pending = nil
        out(string.format("for _, child in ipairs(%s) do", data.call))
        st.ind = st.ind + 1
        st.pending_iter = (st.pending_iter or 0) + 1
        local i = 0
        local obj2 = data.objects
        local done = false
        return function()
            i = i + 1
            if i <= #obj2 then return i, obj2[i] end
            if not done then
                done = true
                st.ind = math.max(0, st.ind - 1)
                out("end")
                st.pending_iter = math.max(0, (st.pending_iter or 1) - 1)
            end
        end, obj2, 0
    end

    if st.getdesc_pending and rawequal(t, st.getdesc_pending.objects) then
        local data = st.getdesc_pending
        st.getdesc_pending = nil
        out(string.format("for _, desc in pairs(%s:GetDescendants()) do", data.parent))
        st.ind = st.ind + 1
        st.pending_iter = (st.pending_iter or 0) + 1
        local i = 0
        local done = false
        return function()
            i = i + 1
            if i <= #data.objects then return i, data.objects[i] end
            if not done then
                done = true
                st.ind = math.max(0, st.ind - 1)
                out("end")
                st.pending_iter = math.max(0, (st.pending_iter or 1) - 1)
            end
        end, data.objects, 0
    end

    if _type(t) == "table" and not isproxy(t) and not st.reg[t] then
        return _ipairs(t)
    end

    local function tname(v)
        if v == _G then return "_G"
        elseif isproxy(v) then return st.reg[v] or "obj"
        elseif _type(v) == "table" then
            if st.reg[v] then return st.reg[v] end
            return nil
        else
            local ok, s = _pcall(ser, v)
            return (ok and s) or nil
        end
    end

    local pn = tname(t)
    local should_log = pn ~= nil

    if should_log and type(pn) ~= "number" then
        out(string.format("for _i, _v in ipairs(%s) do", pn))
        st.ind = st.ind + 1
        st.pending_iter = (st.pending_iter or 0) + 1
    end

    local done = false
    local function close_iter()
        if not done then
            done = true
            if should_log then
                st.ind = math.max(0, st.ind - 1)
                out("end")
                st.pending_iter = math.max(0, (st.pending_iter or 1) - 1)
            end
        end
    end

    if _type(t) == "table" and not isproxy(t) then
        local i = 0
        return function()
            i = i + 1
            if t[i] ~= nil then return i, t[i] end
            close_iter()
        end, t, 0
    end

    local children = isproxy(t) and get_children_of(t) or {}
    if #children == 0 then
        local dummy = mkpx("item", false, t)
        st.propstore[dummy] = { ClassName = "Instance", Name = "Item" }
        table.insert(children, dummy)
    end

    local i = 0
    return function()
        i = i + 1
        if i <= #children then return i, children[i] end
        close_iter()
    end, children, 0
end
reg_c_func(ipairs)
type = function(...)
    local obj = ...
    if isproxy(obj) then
        local mt_t = _getmt(obj)
        if mt_t and mt_t.__typeof == "function" then
            return "function"
        end
        local mt = _getmt(obj)
        if mt and mt.__type then
            return mt.__type
        end
        if rawget(obj, "__enumitem") then
            return "userdata"
        end
        if rawget(obj, "__enum") then
            return "userdata"
        end
        if rawget(obj, "__signal") then
            return "userdata"
        end
        if rawget(obj, "__connection") then
            return "userdata"
        end
        local stored = rawget(obj, "__stored")
        if stored then
            local mt2 = _getmt(obj)
            if mt2 and mt2.__typeof then
                return "userdata"
            end
        end
        if st.reg[obj] == "_VERSION" then
            return "string"
        end
        return "userdata"
    end
    if isuid(obj) then
        return "number"
    end
    return _type(obj)
end
reg_c_func(type)
error = function(msg, lvl)
    -- Faithful to raw Luau: error(nil)/error()/error("") raise with a nil or
    -- empty message (pcall returns false + nil/""), they do NOT silently
    -- return; and no message is special-cased into suppression — that
    -- spoofed tamper-style checks into passing. The dump still records the
    -- error call, then the real raise happens below.
    if _type(msg) == "string" then
        if not msg:find("arithmetic") then
            out('error("' .. msg .. '")')
        end
    elseif msg ~= nil then
        out('error(' .. tostring(msg) .. ')')
    end
    local cleaned = _type(msg) == "string" and cleanpath(msg) or msg
    if lvl then
        return _err(cleaned, lvl)
    else
        return _err(cleaned, 1)
    end
end
typeof = function(...)
    local obj = ...
    if isuid(obj) then
        return "number"
    end
    if isproxy(obj) then
        if obj == game or obj == workspace then
            return "Instance"
        end
        if obj == Enum then
            return "Enums"
        end
        if rawget(obj, "__enum") then
            return "Enum"
        end
        if rawget(obj, "__enumitem") then
            return "EnumItem"
        end
        if rawget(obj, "__connection") then
            return "RBXScriptConnection"
        end
        if rawget(obj, "__signal") then
            return "RBXScriptSignal"
        end
        if st.propstore[obj] and st.propstore[obj]._bufstr ~= nil then
            return "buffer"
        end
        local mt = _getmt(obj)
        if _type(mt) == "table" and mt.__typeof then
            return mt.__typeof
        end
        local props = st.propstore[obj]
        if props and props.ClassName then
            return "Instance"
        end
        return "Instance"
    end
    if _type(obj) == "table" then
        local mt = _getmt(obj)
        if _type(mt) == "table" and mt.__typeof then
            if mt.__typeof == "Drawing" then return "table" end
            return mt.__typeof
        end
    end
    return _type(obj)
end
_G.typeof = typeof
reg_c_func(typeof)
settings = function()
    -- stable singleton: every call answers the same GlobalSettings
    if st.settings_singleton == nil then
        local s = mkpx("Settings", false)
        local rendering = mkpx("Rendering", false)
        st.propstore[rendering] = {
            QualityLevel = Enum.QualityLevel.Item1,
        }
        st.propstore[s] = {
            Rendering = rendering,
        }
        local names = {
            "GameSettings",
            "LuaSettings",
            "Diagnostics",
            "PhysicsSettings",
            "NetworkSettings",
            "RenderSettings",
            "TaskScheduler",
        }
        local ord = {}
        for _, name in _ipairs(names) do
            local child = mkpx(name, false)
            st.parentmap[child] = s
            st.propstore[child] = { Name = name }
            table.insert(ord, child)
        end
        st.propstore[s].__ordered_children = ord
        st.settings_singleton = s
    end
    return st.settings_singleton
end
_G.settings = settings
reg_c_func(settings)
-- live UserSettings global: stable singleton with real GetService chain
UserSettings = function()
    if st.usersettings_singleton == nil then
        local us = mkpx("UserSettings", true)
        st.propstore[us] = {
            ClassName = "UserSettings",
            Name = "UserSettings",
        }
        local usmt = _getmt(us)
        if usmt then
            usmt.__index = function(t, k)
                if k == "GameSettings" then
                    return t:GetService("UserGameSettings")
                end
                if k == "GetService" then
                    return reg_c_func(function(_, sn)
                        local sn_s = safestr(sn)
                        if sn_s == "UserGameSettings" then
                            if st.usergamesettings_singleton == nil then
                                local ugs = mkpx("UserGameSettings", true)
                                st.propstore[ugs] = {
                                    ClassName = "UserGameSettings",
                                    Name = "UserGameSettings",
                                    MasterVolume = 0.5,
                                    MouseSensitivity = 1,
                                    ComputerCameraMovementMode = Enum.ComputerCameraMovementMode.Default,
                                }
                                for _, event in _ipairs({"Changed", "FullscreenChanged"}) do
                                    local signal = mkpx("UserGameSettings." .. event, false, ugs)
                                    rawset(signal, "__signal", true)
                                    st.propstore[ugs][event] = signal
                                end
                                local ugsmt = _getmt(ugs)
                                if ugsmt then
                                    ugsmt.__index = function(tt, kk)
                                        local s2 = st.propstore[tt]
                                        if s2 and s2[kk] ~= nil then
                                            return s2[kk]
                                        end
                                        return get_default_property_value(
                                            safestr(kk),
                                            { Category = "Primitive", Name = "number" },
                                            "UserGameSettings"
                                        )
                                    end
                                end
                                st.usergamesettings_singleton = ugs
                            end
                            return st.usergamesettings_singleton
                        end
                        error("UserSettings:GetService: unknown service " .. sn_s, 2)
                    end)
                end
                local s2 = st.propstore[t]
                if s2 and s2[k] ~= nil then
                    return s2[k]
                end
                return nil
            end
        end
        st.usersettings_singleton = us
    end
    return st.usersettings_singleton
end
_G.UserSettings = UserSettings
reg_c_func(UserSettings)
tostring = function(...)
    local obj = ...
    if _type(obj) == "function" then
        if env_functions[obj] or _cc_closures[obj] or obj == typeof or obj == tostring then
            return "function: builtin"
        end
    end
    if isproxy(obj) then
        local pn = st.reg[obj] or safestr(obj)
        st.lctr = (st.lctr or 0) + 1
        local vname = "str_" .. st.lctr
        out(string.format("local %s = tostring(%s)", vname, pn))
        local mt = _getmt(obj)
        if _type(mt) == "table" then
            if mt.__tostring then
                return mt.__tostring(obj)
            end
            if mt.__typeof == "SharedTable" then
                return "SharedTable"
            end
        end
        return st.propstore[obj] and st.propstore[obj].Name
            or st.reg[obj]
            or "Instance"
    end
    return _tostring(obj)
end
reg_c_func(tostring)
tonumber = function(...)
    local obj, base = ...
    local objis = typeof(obj)
    local objis2 = _type(obj)
    if isproxy(obj) then
        local pn = st.reg[obj] or safestr(obj)
        st.lctr = (st.lctr or 0) + 1
        local vname = "num_" .. st.lctr
        out(string.format("local %s = tonumber(%s)", vname, pn))
    end
    if isuid(obj) then
        return 123456789
    end
    return _tonumber(obj, base)
end
reg_c_func(tonumber)
getmetatable = function(...)
    local obj = ...
    if isproxy(obj) then
        local raw_result = _getmt(obj)
        if _type(raw_result) == "string" then
            local lmt = mkpx("LockedMetatable", false)
            local lmmt = _getmt(lmt)
            lmmt.__tostring = function() return raw_result end
            return lmt
        end
        if raw_result and _type(raw_result) == "table" then
            local guard = rawget(raw_result, "__metatable")
            if guard ~= nil then
                local lmt = mkpx("LockedMetatable", false)
                local lmmt = _getmt(lmt)
                lmmt.__tostring = function() return _tostring(guard) end
                return lmt
            end
        end
        local lmt = mkpx("LockedMetatable", false)
        local lmmt = _getmt(lmt)
        lmmt.__tostring = function() return "The metatable is locked" end
        return lmt
    end
    return _getmt(obj)
end
_G.getmetatable = getmetatable
reg_c_func(getmetatable)
setmetatable = function(t, mt)
    if isproxy(t) then
        local pn = st.reg[t] or ""
        if pn == "game" or pn == "workspace" or pn == "script" or pn == "shared"
            or pn:match("^game:GetService")
            or (st.propstore[t] and (st.propstore[t].ClassName == "DataModel" or st.propstore[t].ClassName == "Workspace"))
        then
            error("The metatable is locked")
        end
    end
    return _setmt(t, mt)
end
reg_c_func(setmetatable)
rawequal = function(a, b)
    return _rawequal(a, b)
end
_G.rawequal = rawequal
local _pcall_var_count = 0
-- Run the script's real protected calls, but do not invent pcall wrappers
-- in the execution trace. The trace is observational and may not replay the
-- original error-handling semantics after the wrappers are omitted.
local function begin_protected_trace()
    if st._flush_buffer_trace then st._flush_buffer_trace() end
    local depths = st._trace_protected_depths
    if not depths then
        depths = {}
        st._trace_protected_depths = depths
    end
    local thread = _cor.running() or st
    local depth = depths[thread] or 0
    depths[thread] = depth + 1
    return thread, depth, #st.out
end
local function end_protected_trace(thread, depth, start, results)
    if st._flush_buffer_trace then st._flush_buffer_trace() end
    st._trace_protected_depths[thread] = depth > 0 and depth or nil
    if depth ~= 0 then return end
    -- A returned proxy may be used later; keeping its declaration visible is
    -- more important than grouping this particular call into a local scope.
    if results[1] then
        for i = 2, results.n do
            local value = results[i]
            local name = _type(value) == "table" and st.reg[value] or nil
            if _type(name) == "string" and name:match("^[%a_][%w_]*$") then
                for j = start + 1, #st.out do
                    if st.out[j]:match("^%s*local%s+" .. name .. "%s*[,=]") then
                        return
                    end
                end
            end
        end
    end
    -- Keep locals from many independent protected calls in separate lexical
    -- scopes, avoiding Luau's 200-local limit without emitting a pcall.
    for i = start + 1, #st.out do
        if st.out[i]:match("^%s*local%s+") then
            table.insert(st.out, start + 1, "do")
            table.insert(st.out, "end")
            break
        end
    end
end
pcall = function(f, ...)
    local thread, depth, start = begin_protected_trace()
    local results = table.pack(_pcall(f, ...))
    end_protected_trace(thread, depth, start, results)
    if not results[1] then
        local e = results[2]
        if _type(e) == "string" and (e:match("TIMEOUT") or e:match("DUMP_LIMIT")) then
            error(e)
        end
    end
    return table.unpack(results, 1, results.n)
end
reg_c_func(pcall)
xpcall = function(f, msgh, ...)
    local function sh(e)
        if _type(e) == "string" and (e:match("TIMEOUT") or e:match("DUMP_LIMIT")) then
            return e
        end
        if msgh then
            return msgh(e)
        end
        return e
    end
    local thread, depth, start = begin_protected_trace()
    local results = table.pack(_xpcall(f, sh, ...))
    end_protected_trace(thread, depth, start, results)
    if not results[1] then
        local e = results[2]
        if _type(e) == "string" and (e:match("TIMEOUT") or e:match("DUMP_LIMIT")) then
            error(e)
        end
    end
    return table.unpack(results, 1, results.n)
end
reg_c_func(xpcall)
local function iskeysys(code)
    local pats = {
        "key[%s_]*system",
        "enter[%s_]*key",
        "verify",
        "getkey",
        "hwid",
        "whitelist",
        "authentication",
        "license",
        "keylink",
        "licsense",
    }
    local cl = code:lower()
    for _, p in _ipairs(pats) do
        if cl:find(p) then
            return true
        end
    end
    return false
end
local _invalidated_cache = {}
local _cc_closures = {}
task = _setmt({
    wait = function(dur)
        if dur ~= nil and _type(dur) ~= "number" then
            _err("invalid argument #1 to 'wait' (number expected)", 2)
        end
        if dur ~= nil then
            out(string.format("task.wait(%s)", ser(dur)))
        else
            out("task.wait()")
        end
        -- Yield to the simulated scheduler; immediate nil made real scripts
        -- take the wrong branch and could leave while-true tasks spinning.
        local wait_dur = dur or 0.03
        if wait_dur < 0.015 then wait_dur = 0.015 end
        if not st._scheduler_running then
            -- Engine imported by host code: no CatLog coroutine scheduler is
            -- driving the caller, so do not suspend it permanently.
            return wait_dur
        end
        local elapsed = _cor.yield("wait", wait_dur)
        return _type(elapsed) == "number" and elapsed or wait_dur
    end,
    spawn = function(f, ...)
        local args = { ... }
        local thread
        if _type(f) == "thread" then
            thread = f
        elseif _type(f) == "function" then
            thread = _cor.create(f)
        else
            error(
                "invalid argument #1 to 'spawn' (function or thread expected, got "
                    .. _type(f)
                    .. ")",
                2
            )
        end
        out("task.spawn(function()")
        st.ind = st.ind + 1
        st.in_cb = true
        local od = st.cf_depth
        st.cf_depth = 0
        local res = { _cor.resume(thread, _unpack(args)) }
        while res[1] and (res[2] == "catlog_http" or res[2] == "catlog_checkpoint") do
            local response = _cor.yield(res[2], res[3])
            res = { _cor.resume(thread, response) }
        end
        st.cf_depth = od
        while st.cf_depth > 0 do
            st.ind = st.ind - 1
            out("end")
            st.cf_depth = st.cf_depth - 1
        end
        st.ind = st.ind - 1
        out("end)")
        st.in_cb = false
        local ok = res[1]
        if not ok then
            _print("TASK COROUTINE ERROR:", res[2])
        end
        if ok then
            if _cor.status(thread) == "suspended" then
                local yield_type = res[2]
                local yield_val = res[3]
                local wait_dur = (yield_type == "wait" and yield_val) or 0.03
                local new_item = {
                    type = "delay",
                    fn = thread,
                    args = {},
                    time = st.virtual_time + wait_dur,
                    thread = thread,
                }
                table.insert(st.task_queue, new_item)
            end
        end
        return thread
    end,
    delay = function(dur, f, ...)
        local thread = queue_task("delay", dur or 0, f, ...)
        return thread
    end,
    defer = function(f, ...)
        local thread = queue_task("defer", nil, f, ...)
        return thread
    end,
    cancel = function(t)
        out(string.format("task.cancel(%s)", ser(t)))
        cancelled_threads[t] = true
    end,
    synchronize = function()
        out("task.synchronize()")
    end,
    desynchronize = function()
        out("task.desynchronize()")
    end,
}, {
    __call = function()
        error("attempt to call a table value")
    end,
})
wait = function(dur)
    dur = dur or 0.03
    if dur < 0.015 then
        dur = 0.015
    end
    out(string.format("wait(%s)", ser(dur)))
    _cor.yield("wait", dur)
    return os.clock(), dur
end
delay = function(dur, f)
    local thread = queue_task("delay", dur or 0, f)
    return thread
end
spawn = function(f)
    local thread = queue_task("defer", nil, f)
    return thread
end
tick = function()
    return os.time()
end
time = function()
    return os.clock()
end
elapsedTime = function()
    return os.clock()
end
replicatesignal = function(sig, ...)
    local args = { ... }
    local sargs = {}
    for _, v in _ipairs(args) do
        table.insert(sargs, ser(v))
    end
    local sname
    if isproxy(sig) then
        sname = st.reg[sig] or "signal"
    elseif _type(sig) == "table" and sig.__path then
        sname = sig.__path
    elseif _type(sig) == "string" then
        sname = sig
    else
        sname = "signal"
    end
    if isproxy(sig) then
        local sigClass = st.propstore[sig] and st.propstore[sig].ClassName
        if sigClass == "RemoteEvent" or sigClass == "RemoteFunction" then
            error("replicatesignal cannot be used on a " .. sigClass)
        end
        local parent = st.parentmap[sig]
        local parentClass = parent and st.propstore[parent] and st.propstore[parent].ClassName
        if parentClass == "RemoteFunction" then
            error("replicatesignal cannot be used on a RemoteFunction")
        end
        if sname:find("OnClientInvoke") or sname:find("OnServerInvoke") then
            error("replicatesignal cannot be used on a RemoteFunction")
        end
    end
    out(string.format("replicatesignal(%s%s)", sname,
        #sargs > 0 and (", " .. table.concat(sargs, ", ")) or ""))
end
firesignal = function(sig, ...)
    local args = { ... }
    local sargs = {}
    for _, v in _ipairs(args) do
        table.insert(sargs, ser(v))
    end
    local pn = isproxy(sig) and (st.reg[sig] or "signal") or ser(sig)
    out(string.format("firesignal(%s%s)", pn,
        #sargs > 0 and (", " .. table.concat(sargs, ", ")) or ""))

    if not isproxy(sig) then return end

    local callbacks = st.propstore[sig] and st.propstore[sig].callbacks
    if not callbacks or #callbacks == 0 then return end

    for _, cb in _ipairs(callbacks) do
        if _type(cb) == "function" then
            _xpcall(function()
                cb(_unpack(args))
            end, function() end)
        end
    end
end
syn = {}
http = {}
fluxus = {}

-- Executor filesystem is a per-process virtual workspace. Never fall back to
-- the host filesystem: uploaded scripts must not read deployment credentials.
local function virtual_path(path)
    if _type(path) ~= "string" then error("path must be a string", 2) end
    local s = path:gsub("\\", "/")
    if s == "" or s:sub(1, 1) == "/" or s:match("^%a:") or s:find("%z") then
        error("path rejected", 2)
    end
    local parts = {}
    for part in s:gmatch("[^/]+") do
        if part == ".." or part:lower() == ".env" or part:lower() == ".main.luau" then
            error("path rejected", 2)
        end
        if part ~= "." then table.insert(parts, part) end
    end
    if #parts == 0 then error("path rejected", 2) end
    return table.concat(parts, "/")
end
readfile = function(path)
    local s = virtual_path(path)
    out(string.format("readfile(%s)", q(s)))
    local data = writefile_store[s]
    if _type(data) ~= "string" then error("readfile: file not found", 2) end
    return data
end
writefile = function(path, content)
    local s = virtual_path(path)
    if s:lower():match("%.exe$") or s:lower():match("%.bat$") or s:lower():match("%.scr$") then
        error("invalid file extension", 2)
    end
    if _type(content) ~= "string" then error("writefile: content must be a string", 2) end
    writefile_store[s] = content
    out(string.format("writefile(%s, %s)", q(s), q(content:sub(1, 80) .. (#content > 80 and "..." or ""))))
end
isfile = function(path)
    local s = virtual_path(path)
    out(string.format("isfile(%s)", ser(s)))
    return _type(writefile_store[s]) == "string"
end
loadfile = function(path)
    local s = virtual_path(path)
    local content = writefile_store[s]
    if _type(content) ~= "string" then return nil, "cannot open file" end
    if content:find("%z") then return nil, "binary bytecode is not supported" end
    local env = st._script_env or st.sandbox or _G
    local chunk, err = _loadstr(content, "@" .. s, "t", env)
    if not chunk then return nil, err end
    _pcall(_setfenv, chunk, env)
    return chunk
end
dofile = function(path)
    local chunk, err = loadfile(path)
    if not chunk then error(err, 2) end
    return chunk()
end
function getscriptcallstack()
    local stack = {}
    local level = 2 
    while true do
        local success, source, line, name = _pcall(debug.info, level, "sln")
        if not success or not source then
            break
        end
        if name == "" or not name then
            name = "(anonymous function)"
        end
        table.insert(stack, {
            level = level - 1,
            source = source,
            line = line,
            function_name = name
        })
        level = level + 1
    end
    return stack
end
firetouchinterest = function(part, other, toggle)
    out(string.format("firetouchinterest(%s, %s, %s)", ser(part), ser(other), ser(toggle)))
end
fireproximityprompt = function(pp)
    out(string.format("fireproximityprompt(%s)", ser(pp)))
    if not pp then return end
    local ok, sig = pcall(function() return pp.Triggered end)
    if not ok or not sig then return end
    local callbacks = st.propstore[sig] and st.propstore[sig].callbacks
    if not callbacks or #callbacks == 0 then return end
    local lp
    if st.services and st.services["Players"] then
        local ps = st.services["Players"]
        lp = st.propstore[ps] and st.propstore[ps].LocalPlayer
    end
    for _, cb in _ipairs(callbacks) do
        if _type(cb) == "function" then
            _xpcall(function() cb(lp) end, function() end)
        end
    end
end
newlclosure = function(f)
    if _type(f) ~= "function" then
        error("bad argument #1 to newlclosure (function expected)")
    end
    local cc = newcclosure(f)
    local wrapper = function(...)
        return cc(...)
    end
    local pn = st.reg[f] or "f"
    local v = mkvar(wrapper, "lclosure")
    out(string.format("local %s = newlclosure(%s)", v, pn))
    return wrapper
end
restorefunction = function(f)
    out(string.format("restorefunction(%s)", ser(f)))
    return f
end
getupvalues = function(f)
    if type(f) ~= "function" then error("function expected") end
    local result = {}
    local i = 1
    while true do
        local ok, name, val = pcall(dbg.getupvalue, f, i)
        if not ok or not name then break end
        result[i] = val
        result[name] = val
        i = i + 1
    end
    return result
end
setupvalue = function(f, idx, val)
    if type(f) ~= "function" then error("function expected") end
    if dbg.setupvalue then
        pcall(dbg.setupvalue, f, idx, val)
    end
    return true
end
getconstants = function(f)
    if type(f) ~= "function" then return {} end
    local result = {}
    local i = 1
    while true do
        local ok, name, val = pcall(dbg.getupvalue, f, i)
        if not ok or not name then break end
        result[i] = val
        result[name] = val
        i = i + 1
    end
    return result
end
setconstant = function(f, idx, val)
    if type(f) ~= "function" then error("function expected") end
    if dbg.setupvalue then
        pcall(dbg.setupvalue, f, idx, val)
    end
end
getprotos = function(f)
    if type(f) ~= "function" then return {} end
    return {}
end
getproto = function(f, idx, activated)
    if type(f) ~= "function" then return nil end
    local inner = function() return nil end
    if activated then return {inner} end
    return inner
end
getstack = function(lvl, idx)
    st.fakestack = st.fakestack or {"ab", "cd"}
    if idx then return st.fakestack[idx] or "ab" end
    return st.fakestack
end
getbspval = function(instance, prop)
    local pn = isproxy(instance) and (st.reg[instance] or "obj") or ser(instance)
    local r = mkpx("bspval", false)
    local v = mkvar(r, "bspval")
    out(string.format("local %s = getbspval(%s, %s)", v, pn, q(safestr(prop or ""))))
    return r
end
getclipboard = function()
    local r = ""
    local v = mkvar(r, "clipboard")
    out(string.format("local %s = getclipboard()", v))
    return r
end
setfflag = function(name, val)
    out(string.format("setfflag(%s, %s)", q(safestr(name)), q(safestr(val))))
end
keypress = function(k)
    out(string.format("keypress(%s)", ser(k)))
end
keyrelease = function(k)
    out(string.format("keyrelease(%s)", ser(k)))
end
do
local stellar = _require("./core/io/stellar")
local stellarEnabled = (proc.env or {}).CATMIO_STELLAR_POST == "1"
request = function(opts)
    local result
    if stellarEnabled and st._scheduler_running and _type(opts) == "table"
        and opts.Url == "https://trystellar.wtf/api/submit"
        and _type(opts.Method) == "string" and opts.Method:upper() == "POST" then
        -- Custom scheduler cannot safely await Lune network futures. Queue
        -- the upload until the observed coroutine has terminated, then add
        -- the real response link to the trace. Never claim a fake success.
        local saved = {Url = opts.Url, Method = opts.Method, Body = opts.Body}
        st._stellar_job = function()
            return stellar.submit(saved, true, function() return _require("@lune/net") end)
        end
        result = {Body = "", StatusCode = 0, StatusMessage = "Stellar upload queued", Success = false}
    else
        result = stellar.submit(opts, false, function() return _require("@lune/net") end)
    end
    if result then
        st._stellar_interaction = true
        out('request({Url = "https://trystellar.wtf/api/submit", Method = "POST"})')
        if result.StatusMessage ~= "Stellar upload queued" then
            note("Stellar POST failed or disabled: " .. _tostring(result.StatusMessage))
        end
        return result
    end
    if _type(opts) ~= "table" then
        out(string.format("request(%s)", ser(opts)))
        return {Body="", StatusCode=0, StatusMessage="Invalid HTTP request", Headers={}, Success=false}
    end
    if not opts._CatlogWrapped then out("request(" .. ser(opts) .. ")") end
    local response
    if st._scheduler_running then
        if _cor.isyieldable and not _cor.isyieldable() then
            return {Body="", StatusCode=0, StatusMessage="HTTP cannot await in this callback", Headers={}, Success=false}
        end
        response = _cor.yield("catlog_http", opts)
    else
        response = perform_script_http(opts)
    end
    if not response or not response.Success then st._offline_request = true end
    return response or {Body="", StatusCode=0, StatusMessage="HTTP request failed", Headers={}, Success=false}

end
syn.http_request = request
syn.request = request
http_request = request
http.request = request
fluxus.request = request
efuncs.request = request
end
delfile = function(path)
    local s = virtual_path(path)
    out(string.format("delfile(%s)", q(s)))
    writefile_store[s] = nil
end
isfolder = function(path)
    local s = virtual_path(path)
    out(string.format("isfolder(%s)", q(s)))
    return writefile_store[s .. "/"] == true
end
delfolder = function(path)
    local s = virtual_path(path)
    out(string.format("delfolder(%s)", q(s)))
    local base = s .. "/"
    for p in _pairs(writefile_store) do
        if p:sub(1, #base) == base then writefile_store[p] = nil end
    end
end
appendfile = function(path, content)
    local s = virtual_path(path)
    if _type(content) ~= "string" then error("appendfile: content must be a string", 2) end
    local existing = writefile_store[s]
    if existing ~= nil and _type(existing) ~= "string" then error("appendfile: not a file", 2) end
    writefile_store[s] = (existing or "") .. content
    out(string.format("appendfile(%s, %s)", q(s), q(content:sub(1, 80) .. (#content > 80 and "..." or ""))))
end
makefolder = function(path)
    local s = virtual_path(path)
    out(string.format("makefolder(%s)", q(s)))
    local prefix = ""
    for part in s:gmatch("[^/]+") do
        prefix = prefix == "" and part or (prefix .. "/" .. part)
        writefile_store[prefix .. "/"] = true
    end
end
listfiles = function(folder)
    local s = virtual_path(folder)
    local v = mkvar(folder, "file")
    out(string.format("local %s = listfiles(%s)", v, ser(s)))
    local results, seen = {}, {}
    local base = s .. "/"
    for path in _pairs(writefile_store) do
        if path:sub(1, #base) == base then
            local remaining = path:sub(#base + 1)
            local child = remaining:match("^([^/]+)")
            if child then
                local full = base .. child
                if not seen[full] then seen[full] = true; table.insert(results, full) end
            end
        end
    end
    table.sort(results)
    return results
end
cleardrawcache = function()
    out("cleardrawcache()")
end
getscripts = function()
    local v = mkvar("scripts")
    out(string.format("local %s = getscripts()", v))
    local results = {}
    for px, props in _pairs(st.propstore) do
        if
            isproxy(px)
            and (
                props.ClassName == "LocalScript"
                or props.ClassName == "Script"
                or props.ClassName == "ModuleScript"
            )
        then
            table.insert(results, px)
        end
    end
    if #results == 0 then
        local s = mkpx("LocalScript", false)
        st.propstore[s] = { ClassName = "LocalScript", Name = "Script" }
        table.insert(results, s)
    end
    return results
end
getsenv = function(scr)
    if scr and isproxy(scr) then
        local props = st.propstore[scr]
        if props and props.ClassName == "LocalScript" then
            local env = _setmt({}, {
                __index = st.sandbox or _G,
                __newindex = function(t, k, v)
                    rawset(st.sandbox or _G, k, v)
                end,
            })
            env.script = scr
            return env
        end
    end
    return st.sandbox or _G
end
getrenv = function()
    if not st._renv then
        local renv_store = {}
        st._renv = _setmt({}, {
            __index = function(t, k)
                if k == "_G" then
                    if not st._renv_G then
                        st._renv_G = {}
                    end
                    return st._renv_G
                end
                local v = rawget(renv_store, k)
                if v ~= nil then
                    return v
                end
                return (st.sandbox or _G)[k]
            end,
            __newindex = function(t, k, v)
                rawset(renv_store, k, v)
            end,
        })
        table.freeze(st._renv)
        st._renv_store = renv_store
    end
    return st._renv
end
getrunningscripts = function()
    local results = {}
    local v = mkvar(results, "scripts")
    out(string.format("local %s = getrunningscripts()", v))
    local animate_found = false
    for px, props in _pairs(st.propstore) do
        if
            isproxy(px)
            and (
                props.ClassName == "LocalScript"
                or props.ClassName == "Script"
            )
        then
            local parent = st.parentmap[px]
            if parent ~= nil then
                table.insert(results, px)
                if props.Name == "Animate" then
                    animate_found = true
                end
            end
        end
    end
    if not animate_found then
        local char = nil
        if st.services and st.services["Players"] then
            local ps = st.propstore[st.services["Players"]]
            if ps and ps.LocalPlayer then
                char = st.propstore[ps.LocalPlayer]
                    and st.propstore[ps.LocalPlayer].Character
            end
        end
        local animate = mkpx("Animate", false)
        st.propstore[animate] = { ClassName = "LocalScript", Name = "Animate" }
        if char then
            st.parentmap[animate] = char
        else
            st.parentmap[animate] = workspace
        end
        table.insert(results, 1, animate)
        if not st._animate_script then
            st._animate_script = animate
        end
    end
    return results
end
getscriptbytecode = function(obj)
    local pn = st.reg[obj] or "obj"
    local v = mkvar(obj, "bytecode")
    out(string.format("local %s = getscriptbytecode(%s)", v, pn))
    if isproxy(obj) then
        local props = st.propstore[obj]
        if props and props.Source then
            local ok, Luau = _pcall(_require, "@lune/luau")
            if ok and Luau then
                local compiled_ok, bytecode = _pcall(Luau.compile, props.Source)
                if compiled_ok and _type(bytecode) == "string" then
                    return bytecode
                end
            end
        end
    end
    return "\0return function() end"
end
dumpstring = function(obj)
    local pn = st.reg[obj] or "script"
    out(string.format("dumpstring(%s)", pn))
    if isproxy(obj) then
        local props = st.propstore[obj]
        if props and props.Source then
            return "\0" .. props.Source
        end
    end
    return "\0return function() end"
end
getscripthash = function(obj)
    local pn = st.reg[obj] or "script"
    out(string.format("getscripthash(%s)", pn))
    if isproxy(obj) then
        local props = st.propstore[obj]
        if props and props.Source then
            local hash = 0
            for i = 1, #props.Source do
                hash = (hash * 31 + props.Source:byte(i)) % 2147483647
            end
            return string.format("%016x", hash)
        end
    end
    return string.rep("0", 64)
end
getgc = function(inc)
    if type(inc) ~= "table" then
        error("invalid argument #1 to 'getgc' (table expected, got " .. type(inc) .. ")")
    end
    local v = mkvar(inc, "gc")
    out(string.format("local %s = getgc()", v))
    return {}
end
getgenv = function()
    if st._genv_proxy then
        return st._genv_proxy
    end
    local genv = st._script_env or st.sandbox or _G
    st._genv_proxy = _setmt({}, {
        __index = function(t, k)
            if genv then
                local v = rawget(genv, k)
                if v ~= nil then
                    return v
                end
            end
            return rawget(_G, k)
        end,
        __newindex = function(t, k, v)
            st.gassigns[k] = v
            if isproxy(v) then
                local ks = safestr(k)
                st.reg[v] = ks
                st.revreg[ks] = v
            end
            if genv then
                rawset(genv, k, v)
            end
            rawset(_G, k, v)
        end,
    })
    return st._genv_proxy
end
getloadedmodules = function()
    local results = {}
    local v = mkvar(results, "modules")
    out(string.format("local %s = getloadedmodules()", v))
    for px, props in _pairs(st.propstore) do
        if isproxy(px) and props.ClassName == "ModuleScript" then
            table.insert(results, px)
        end
    end
    if #results == 0 then
        local m = mkpx("ModuleScript", false)
        st.propstore[m] = { ClassName = "ModuleScript", Name = "Module" }
        table.insert(results, m)
    end
    return results
end
setfpscap = function(fps)
    if _type(fps) ~= "number" then
        error("bad argument #1 to setfpscap (number expected)")
    end
    out(string.format("setfpscap(%s)", ser(fps)))
end
getfpscsp = function()
    local fps = 60
    local v = mkvar(_tostring(fps), "Fps")
    out(string.format("local %s = getfpscap()", v))
end
setclipboard = function(data)
    local s = safestr(data)
    out(string.format("setclipboard(%s)", ser(s)))
    clipboard_store = s
end
toclipboard = function(data)
    local s = safestr(data)
    out(string.format("toclipboard(%s)", ser(s)))
    clipboard_store = s
end
getclipboard = function()
    out(string.format("local %s = getclipboard()", mkvar(clipboard_store or "", "clipboard")))
    return clipboard_store or ""
end
getthreadidentity = function()
    local ov = curtid
    local v = mkvar(ov, "identity")
    out(string.format("local %s = getthreadidentity()", v))
    return ov
end
getidentity = function()
    local ov = curtid
    local v = mkvar(ov, "identity")
    out(string.format("local %s = getidentity()", v))
    return ov
end
getthreadcontext = function()
    local ov = curtid
    local v = mkvar(ov, "identity")
    out(string.format("local %s = getthreadcontext()", v))
    return ov
end
setthreadidentity = function(id)
    local ov = curtid
    local v = mkvar(ov, "identity")
    out(string.format("local %s = setthreadidentity(%s)", v, id))
    curtid = id
end
setidentity = function(id)
    local ov = curtid
    local v = mkvar(ov, "identity")
    out(string.format("local %s = setidentity(%s)", v, id))
    curtid = id
end
setthreadcontext = function(id)
    local ov = curtid
    local v = mkvar(ov, "identity")
    out(string.format("local %s = setthreadcontext(%s)", v, id))
    curtid = id
end
getcustomasset = function(path)
    local p = safestr(path)
    if p:sub(1, 1) == "/" or p:match("^%a:[/\\]") or p:find("..", 1, true) then
        error("getcustomasset: invalid path")
    end
    out(string.format("getcustomasset(%s)", q(p)))
    local sanitized = p:gsub("[^%w_.]", "_")
    return "rbxasset://" .. sanitized
end
getinstances = function()
    local insts = {}
    local v = mkvar(insts, "instances")
    out(string.format("local %s = getinstances()", v))
    for px, props in _pairs(st.propstore) do
        if isproxy(px) and _type(props.ClassName) == "string" and is_roblox_class(props.ClassName) then
            table.insert(insts, px)
        end
    end
    return insts
end
getnilinstances = function()
    local insts = {}
    local v = mkvar(insts, "instances")
    out(string.format("local %s = getnilinstances()", v))
    for px, props in _pairs(st.propstore) do
        if isproxy(px) and _type(props.ClassName) == "string" and is_roblox_class(props.ClassName) and st.parentmap[px] == nil then
            table.insert(insts, px)
        end
    end
    return insts
end
setrbxclipboard = function(data)
    out(string.format("setrbxclipboard(%s)", ser(data)))
end
getrawmetatable = function(obj)
    local pn = isproxy(obj) and (st.reg[obj] or "obj") or ser(obj)
    local vn = "mt_" .. (st.lctr + 1)
    st.lctr = st.lctr + 1
    out(string.format("local %s = getrawmetatable(%s)", vn, pn))
    if isproxy(obj) then
        local mt = _getmt(obj)
        if mt then
            if not rawget(mt, "__namecall") then
                rawset(mt, "__namecall", function(self, method, ...)
                    if methods[method] then
                        return methods[method](self, ...)
                    end
                    return nil
                end)
            end
            rawset(mt, "__metatable", nil)
            return mt
        end
    end
    if isproxy(obj) then
        local mt = _getmt(obj)
        if mt and _type(mt) == "table" then
            local result = {}
            for k, v in _pairs(mt) do
                if k ~= "__metatable" then
                    result[k] = v
                end
            end
            return result
        end
        return mt
    end
    local ok, mt = _pcall(function()
        return (_type(debug) == "table" and debug.getmetatable)
                and debug.getmetatable(obj)
            or nil
    end)
    if ok and mt ~= nil then
        return mt
    end
    if _type(obj) == "table" then
        local existing = _getmt(obj)
        if existing and _type(existing) == "table" then
            local saved = rawget(existing, "__metatable")
            rawset(existing, "__metatable", nil)
            local real = _getmt(obj)
            rawset(existing, "__metatable", saved)
            return real or existing
        end
        return existing
    end
    if _type(obj) == "table" then
        local saved_mt = _getmt(obj)
        if saved_mt then
            local guard = rawget(saved_mt, "__metatable")
            rawset(saved_mt, "__metatable", nil)
            local real = _getmt(obj)
            rawset(saved_mt, "__metatable", guard)
            return real or saved_mt
        end
    end
    return _getmt(obj)
end
queue_on_teleport = function(code)
    out(string.format("queue_on_teleport(%s)", ser(code)))
end
queueonteleport = function(code)
    out(string.format("queueonteleport(%s)", ser(code)))
end
mouse1click = function()
    out("mouse1click()")
end
mouse1press = function()
    out("mouse1press()")
end
mouse1release = function()
    out("mouse1release()")
end
mouse2click = function()
    out("mouse2click()")
end
mouse2press = function()
    out("mouse2press()")
end
mouse2release = function()
    out("mouse2release()")
end
mousemoveabs = function(x, y)
    out(string.format("mousemoveabs(%s, %s)", ser(x), ser(y)))
end
mousemoverel = function(x, y)
    out(string.format("mousemoverel(%s, %s)", ser(x), ser(y)))
end
mousescroll = function(x, y, z)
    out(
        string.format(
            "mousescroll(%s, %s, %s)",
            ser(x),
            ser(y or 0),
            ser(z or 0)
        )
    )
end
hookfunction = function(target, hook)
    if _type(target) ~= "function" and not isproxy(target) and _type(target) ~= "table" then
        error("bad argument #1 to hookfunction (function expected)")
    end
    if _type(hook) ~= "function" then
        error("bad argument #2 to hookfunction (function expected)")
    end
    local target_name = nil
    for k, v in _pairs(_G) do
        if v == target then
            target_name = k
            break
        end
    end
    target_name = target_name or st.reg[target] or "func"
    st.hook_originals = st.hook_originals or {}
    if not st.hook_originals[target] then
        st.hook_originals[target] = target
    end
    if st.sandbox then
        for k, v in _pairs(st.sandbox) do
            if v == target then
                rawset(st.sandbox, k, hook)
            end
        end
    end
    for k, v in _pairs(_G) do
        if rawequal(v, target) then rawset(_G, k, hook) end
    end
    if st.sandbox then
        for k, v in _pairs(st.sandbox) do
            if rawequal(v, target) then rawset(st.sandbox, k, hook) end
        end
    end
    local orig_proxy = mkpx("original_" .. target_name, false)
    st.reg[orig_proxy] = "original_" .. target_name
    local ov = mkvar(orig_proxy, "orig")
    out(
        string.format(
            "local %s = hookfunction(%s, function(...))",
            ov,
            target_name
        )
    )
    st.ind = st.ind + 1
    out(string.format("local result = %s(...)", ov))
    out("return result")
    st.ind = st.ind - 1
    out("end)")
    local orig_ref = target
    local orig_closure = function(...)
        return orig_ref(...)
    end
    env_functions[orig_closure] = true
    _cc_closures[orig_closure] = true
    return orig_closure
end
hookmetamethod = function(obj, method, hook)
    if not (isproxy(obj) or _type(obj) == "table" or _type(obj) == "string") then
        error("bad argument #1 to hookmetamethod (table/userdata expected)")
    end
    if _type(method) ~= "string" then
        error("bad argument #2 to hookmetamethod (string expected)")
    end
    if _type(hook) ~= "function" then
        error("bad argument #3 to hookmetamethod (function expected)")
    end
    local obj_name = st.reg[obj] or "obj"
    local mt = _getmt(obj)
    if mt and _type(mt) == "table" then
        rawset(mt, "__metatable", nil)
    end
    mt = _getmt(obj) or {}
    local original = rawget(mt, method)
    local hooked
    if method == "__namecall" then
        hooked = function(self, ...)
            return hook(self, ...)
        end
    else
        hooked = hook
    end
    local ok = _pcall(rawset, mt, method, hooked)
    if not ok then
        mt[method] = hooked
    end
    local ov_name = "orig_" .. method .. "_" .. (st.lctr + 1)
    st.lctr = st.lctr + 1
    out(string.format(
        "local %s = hookmetamethod(%s, %s, function(self, ...)\n    return %s(self, ...)\nend)",
        ov_name, obj_name, q(method), ov_name
    ))
    local orig_wrapper, orig_mt_w = mktblpx()
    st.reg[orig_wrapper] = ov_name
    orig_mt_w.__call = function(_, ...)
        if _type(original) == "function" then
            return original(...)
        end
        if method == "__index" and isproxy(obj) then
            local self_, key = ...
            return st.propstore[self_] and st.propstore[self_][key]
        end
        return nil
    end
    orig_mt_w.__tostring = function() return "function: 0x" .. string.format("%08x", st.pxid) end
    env_functions[orig_wrapper] = true
    return orig_wrapper
end
setsimulationradius = function(f, c)
    if type(f) ~= "number" then
        error("invalid argument #1 to 'setsimulationradius' (number expected, got " .. type(f) .. ")")
    end
    if type(c) ~= "number" then
        error("invalid argument #2 to 'setsimulationradius' (number expected, got " .. type(c) .. ")")
    end
    out(string.format("setsimulationradius(%s, %s)", ser(f), ser(c)))
end
isnetworkowner = function(f)
    local v = mkvar(f, "isowner")
    out(string.format("local %s = isnetworkowner(%s)", v, ser(f)))
    return true
end
getnamecallmethod = function()
    return st.current_namecall or "Index"
end
setnamecallmethod = function(method)
    st.current_namecall = method
end
isreadonly = function(t)
    if _type(t) ~= "table" then
        return false
    end
    if _frozen_tables[t] then
        return true
    end
    local ok, frozen = _pcall(function()
        local isfrozen = rawget(table, "isfrozen") or (htbl and htbl.isfrozen)
        return isfrozen and isfrozen(t) or false
    end)
    if ok and frozen then
        return true
    end
    local mt = _getmt(t)
    if not mt then
        return false
    end
    local ok2, ni = _pcall(rawget, mt, "__newindex")
    return ok2 and ni ~= nil
end
setreadonly = function(t, ro)
    if _type(t) ~= "table" then
        return
    end
    if ro then
        _frozen_tables[t] = true
        local mt = _getmt(t) or {}
        _pcall(rawset, mt, "__newindex", function()
            error("attempt to modify a readonly table")
        end)
        _pcall(rawset, mt, "__metatable", nil)
        _setmt(t, mt)
    else
        _frozen_tables[t] = nil
        local mt = _getmt(t)
        if mt and _type(mt) == "table" then
            _pcall(rawset, mt, "__newindex", nil)
            _pcall(rawset, mt, "__metatable", nil)
        end
    end
end
setrawmetatable = function(obj, mt)
    if isproxy(obj) then
        local existing = _getmt(obj)
        if existing and _type(existing) == "table" then
            for k, v in _pairs(mt) do
                rawset(existing, k, v)
            end
            rawset(existing, "__metatable", nil)
        end
        return obj
    end
    local ok, existing = _pcall(_getmt, obj)
    if ok and existing and _type(existing) == "table" then
        _pcall(rawset, existing, "__metatable", nil)
    end
    _pcall(_setmt, obj, mt)
    return obj
end
rconsoleclear = function()
    out("rconsoleclear()")
end
rconsolecreate = function()
    out("rconsolecreate()")
end
rconsoledestroy = function()
    out("rconsoledestroy()")
end
rconsoleinput = function()
    out("rconsoleinput()")
    return ""
end
rconsoleprint = function(text)
    out(string.format("rconsoleprint(%s)", ser(text)))
end
rconsolesettitle = function(title)
    out(string.format("rconsolesettitle(%s)", ser(title)))
end
rconsolename = function(title)
    out(string.format("rconsolename(%s)", ser(title)))
end
consoleclear = function()
    out("consoleclear()")
end
consolecreate = function()
    out("consolecreate()")
end
consoledestroy = function()
    out("consoledestroy()")
end
consoleinput = function()
    out("consoleinput()")
    return ""
end
consoleprint = function(text)
    out(string.format("consoleprint(%s)", ser(text)))
end
consolesettitle = function(title)
    out(string.format("consolesettitle(%s)", ser(title)))
end
checkcaller = function()
    out("checkcaller()")
    return true
end
clonefunction = function(f)
    if _type(f) ~= "function" then
        return f
    end
    local fn_name = st.reg[f] or "func"
    local r_var = mkvar(f, "cloned")
    out(string.format("local %s = clonefunction(%s)", r_var, fn_name))
    local clone = function(...)
        return f(...)
    end
    st.reg[clone] = r_var
    return clone
end

newcclosure = function(f, hook)
    if _type(f) ~= "function" then
        return f
    end
    local fn_name = st.reg[f] or "func"
    local r = mkpx("cclosure", false)
    local v = mkvar(r, "cclosure")
    out(string.format("local %s = newcclosure(%s, function(...)", v, fn_name))
    st.ind = st.ind + 1
    if _type(hook) == "function" then
        local od = st.cf_depth
        st.cf_depth = 0
        local opending = st.pending_iter
        st.pending_iter = 0
        _xpcall(function()
            hook()
        end, function() end)
        while st.pending_iter and st.pending_iter > 0 do
            st.ind = st.ind - 1
            out("end")
            st.pending_iter = st.pending_iter - 1
        end
        while st.cf_depth > 0 do
            st.ind = st.ind - 1
            out("end")
            st.cf_depth = st.cf_depth - 1
        end
        st.pending_iter = opending
        st.cf_depth = od
    end
    st.ind = st.ind - 1
    out("end)")
    local closure = hook or function(...) return f(...) end
    env_functions[closure] = true
    _cc_closures[closure] = true
    return closure
end
newlclosure = function(f)
    if _type(f) ~= "function" then
        error("bad argument #1 to newlclosure (function expected)")
    end
    local fn_name = st.reg[f] or "func"
    local v = mkvar(f, "lclosure")
    out(string.format("local %s = newlclosure(%s)", v, fn_name))
    local new_f = function(...) return f(...) end
    env_functions[new_f] = true
    return new_f
end
iscclosure = function(f)
    if _type(f) ~= "function" and _type(f) ~= "table" then
        out(string.format("iscclosure(%s) -- false (not a function)", ser(f)))
        return false
    end
    if _type(f) == "table" then
        local mt = _getmt(f)
        if _type(mt) == "table" and mt.__typeof == "function" then
            out(string.format("iscclosure(%s) -- true (wrapped)", ser(f)))
            return true
        end
        out(string.format("iscclosure(%s) -- false (table)", ser(f)))
        return false
    end
    if _cc_closures[f] then
        out(string.format("iscclosure(%s) -- true", st.reg[f] or "func"))
        return true
    end
    if task then
        for _, v in _pairs(task) do
            if rawequal(v, f) then
                out(string.format("iscclosure(%s) -- true (task)", st.reg[f] or "func"))
                return true
            end
        end
    end
    if coroutine then
        for _, v in _pairs(coroutine) do
            if rawequal(v, f) then
                out(string.format("iscclosure(%s) -- true (coroutine)", st.reg[f] or "func"))
                return true
            end
        end
    end
    local c_natives = {
        print, warn, tostring, tonumber, pairs, ipairs, next,
        rawget, rawset, rawequal, unpack, select, assert,
        pcall, xpcall, setmetatable, getmetatable, type, error, collectgarbage,
    }
    for _, v in _ipairs(c_natives) do
        if v == f then
            out(string.format("iscclosure(%s) -- true (native)", st.reg[f] or "func"))
            return true
        end
    end
    local ok, what = pcall(debug.info, f, "s")
    local result = ok and what == "=[C]"
    out(string.format("iscclosure(%s) -- %s", st.reg[f] or "func", _tostring(result)))
    return result
end
islclosure = function(f)
    if _type(f) ~= "function" and _type(f) ~= "table" then
        out(string.format("islclosure(%s) -- false (not a function)", ser(f)))
        return false
    end
    if _type(f) == "table" then
        local mt = _getmt(f)
        if _type(mt) == "table" and mt.__typeof == "function" then
            out(string.format("islclosure(%s) -- false (wrapped cclosure)", ser(f)))
            return false
        end
        out(string.format("islclosure(%s) -- false (table)", ser(f)))
        return false
    end
    if _cc_closures[f] then
        out(string.format("islclosure(%s) -- false (is cclosure)", st.reg[f] or "func"))
        return false
    end
    local c_natives = {
        print, warn, tostring, tonumber, pairs, ipairs, next,
        rawget, rawset, rawequal, unpack, select, assert,
        pcall, xpcall, setmetatable, getmetatable, type, error, collectgarbage,
    }
    for _, v in _ipairs(c_natives) do
        if v == f then out(string.format("islclosure(%s) -- false (native)", st.reg[f] or "func")) return false end
    end
    local ok, what = _pcall(dbg.info, f, "s")
    out(string.format("islclosure(%s) -- unknown", st.reg[f] or "func"))
    return not (ok and what == "=[C]")
end
isexecutorclosure = function(f)
    if _type(f) ~= "function" then
        out(string.format("isexecutorclosure(%s) -- false (not a function)", ser(f)))
        return false
    end
    if iscclosure(f) then
        out(string.format("isexecutorclosure(%s) -- false (cclosure)", st.reg[f] or "func"))
        return false
    end
    local fn_name = st.reg[f] or "func"
    out(string.format("isexecutorclosure(%s) -- true", fn_name))
    return true
end
checkclosure = function(f)
    local v = mkvar(f, "closure")
    out(string.format("local %s = checkclosure(%s)", v, ser(f)))
    return _type(f) == "function"
end
isourclosure = function(f)
    local v = mkvar(f, "closure")
    out(string.format("local %s = isourclosure(%s)", v, ser(f)))
    return _type(f) == "function"
end
identifyexecutor = function()
    local name, ver = "Madium", "1.3.8.0"
    local v = mkvar(name, "nam")
    local ov = mkvar(ver, "ver")
    out(string.format("local %s,%s = identifyexecutor()", v, ov))
    return name, ver
end
getexecutorname = function()
    local name = "Madium"
    local v = mkvar(name, "name")
    out(string.format("local %s = getexecutorname()", v))
    return name
end
gethwid = function()
    local hwid = "32a9c6d8c2e68d7b0abbdddb5e687b61ff9cdee64bac0c132f9534c871daf859"
    local v = mkvar(hwid, "Hwid")
    out(string.format("local %s = gethwid()", v))
    return hwid
end
cloneref = function(obj)
    if not isproxy(obj) or typeof(obj) ~= "Instance" then
        _err("cloneref expects an Instance", 2)
    end
    local ov = mkvar(obj, "ref")
    out(string.format("local %s = cloneref(%s)", ov, ser(obj)))
    local clone, cmt = mktblpx()
    local orig_mt = _getmt(obj)
    for k, v in _pairs(orig_mt) do
        cmt[k] = v
    end
    st.propstore[clone] = st.propstore[obj]
    st.parentmap[clone] = st.parentmap[obj]
    rawset(clone, "__cloneref_original", rawget(obj, "__pxid"))
    if st.reg[obj] then
        st.reg[clone] = st.reg[obj]
    end
    return clone
end
clonereference = function(obj)
    if not isproxy(obj) then
        return obj
    end
    local ov = mkvar(obj, "ref")
    out(string.format("local %s = clonereference(%s)", ov, ser(obj)))
    local clone, cmt = mktblpx()
    local orig_mt = _getmt(obj)
    for k, v in _pairs(orig_mt) do
        cmt[k] = v
    end
    st.propstore[clone] = st.propstore[obj]
    st.parentmap[clone] = st.parentmap[obj]
    rawset(clone, "__clonereference_original", rawget(obj, "__pxid"))
    if st.reg[obj] then
        st.reg[clone] = st.reg[obj]
    end
    return clone
end
compareinstances = function(a, b)
    if not isproxy(a) or not isproxy(b) or typeof(a) ~= "Instance" or typeof(b) ~= "Instance" then
        _err("compareinstances expects Instances", 2)
    end
    local v = mkvar(a, "inst")
    out(string.format("local %s = compareinstances(%s, %s)", v, ser(a), ser(b)))
    local a_id = rawget(a, "__pxid")
    local b_id = rawget(b, "__pxid")
    if a_id == b_id then
        return true
    end
    local a_orig = rawget(a, "__cloneref_original")
    local b_orig = rawget(b, "__cloneref_original")
    if a_orig and a_orig == b_id then
        return true
    end
    if b_orig and b_orig == a_id then
        return true
    end
    if a_orig and b_orig and a_orig == b_orig then
        return true
    end
    return false
end
getscriptclosure = function(scr)
    local v = mkvar(scr, "scriptc")
    out(string.format("local %s = getscriptclosure(%s)", v, ser(scr)))
    local r = function()
        return mkpx("closure_result", false)
    end
    return r
end
getscriptfunction = function(scr)
    local v = mkvar(scr, "scriptc")
    out(string.format("local %s = getscriptfunction(%s)", v, ser(scr)))
    local r = function()
        return mkpx("closure_result", false)
    end
    return r
end
fireclickdetector = function(cd, dist)
    out(string.format("fireclickdetector(%s, %s)", ser(cd), ser(dist or 0)))
    if not cd then
        return
    end
    local ok, sig = pcall(function()
        return cd.MouseClick
    end)
    if not ok or not sig then
        return
    end
    local callbacks = st.propstore[sig] and st.propstore[sig].callbacks
    if not callbacks or #callbacks == 0 then
        return
    end
    local lp
    if st.services and st.services["Players"] then
        local ps = st.services["Players"]
        lp = st.propstore[ps] and st.propstore[ps].LocalPlayer
    end
    for _, cb in _ipairs(callbacks) do
        if _type(cb) == "function" then
            _xpcall(function()
                cb(lp)
            end, function() end)
        end
    end
end
getcallbackvalue = function(obj, prop)
    local pn = st.reg[obj] or "obj"
    st.propstore[obj] = st.propstore[obj] or {}
    local r = st.propstore[obj][prop]
    if r then
        return r
    end
    r = mkpx("callback", false)
    local v = mkvar(r, "cb")
    out(
        string.format(
            "local %s = getcallbackvalue(%s, %s)",
            v,
            pn,
            q(safestr(prop))
        )
    )
    return r
end
getconnections = function(sig)
    local v = mkvar(sig, "conn")
    out(string.format("local %s = getconnections(%s)", v, ser(sig)))
    if isproxy(sig) and rawget(sig, "__functional_signal") then
        local items = {}
        for _, entry in _ipairs(st.propstore[sig].__connections or {}) do
            local state = st.propstore[entry.connection]
            if state and state.Connected then
                local data = {Function = entry.fn, ForeignState = false, LuaConnection = true}
                data.Fire = function(_, ...) if state.__enabled ~= false and state.Connected then return entry.fn(...) end end
                data.Defer = function(_, ...) if state.__enabled ~= false and state.Connected then return queue_task("defer", nil, entry.fn, ...) end end
                data.Disable = function() state.__enabled = false end
                data.Enable = function() if state.Connected then state.__enabled = true end end
                data.Disconnect = function() state.Connected = false end
                setmetatable(data, {__index = function(_, key)
                    if key == "Enabled" then return state.__enabled ~= false and state.Connected end
                end})
                table.insert(items, data)
            end
        end
        return items
    end
    local conn = mkpx("conn", false)
    rawset(conn, "__connection", true)
    local dummy_thread = coroutine.create(function() end)
    local conn_data = {
        Function = function() end,
        Thread = dummy_thread,
        Fire = function(self, ...) end,
        Defer = function(self, ...) end,
        Disconnect = function(self)
            out(string.format("-- connection:Disconnect()"))
            conn_data.Enabled = false
        end,
        Disable = function(self)
            conn_data.Enabled = false
        end,
        Enable = function(self)
            conn_data.Enabled = true
        end,
        Enabled = true,
        ForeignState = false,
        LuaConnection = true,
    }
    st.propstore[conn] = conn_data
    local mt = _getmt(conn)
    local orig_index = mt.__index
    mt.__index = function(t, k)
        if conn_data[k] ~= nil then
            return conn_data[k]
        end
        if k == px_mark or k == "__pxid" then
            return rawget(t, k)
        end
        return nil
    end
    return { conn }
end
gethiddenproperty = function(obj, prop)
    local v = mkvar(obj, "prop")
    out(string.format("local %s = gethiddenproperty(%s, %s)", v, ser(obj), ser(prop)))
    local p = safestr(prop)
    local key = _tostring(rawget(obj, "__pxid") or obj) .. "_" .. p
    if hidden_props[key] ~= nil then
        return hidden_props[key], true
    end
    local defaults = { size_xml = 5, size = 5 }
    local def = defaults[p]
    return def, def ~= nil
end
sethiddenproperty = function(obj, prop, val)
    local pn = st.reg[obj] or "obj"
    local p = safestr(prop)
    local key = _tostring(rawget(obj, "__pxid") or obj) .. "_" .. p
    hidden_props[key] = val
    out(string.format("sethiddenproperty(%s, %s, %s)", pn, q(p), ser(val)))
    return true
end
local non_scriptable_defaults = { size_xml = false, size = false }
isscriptable = function(obj, prop)
    local p = safestr(prop)
    local pxid = isproxy(obj) and rawget(obj, "__pxid") or _tostring(obj)
    local key = _tostring(pxid) .. "_" .. p
    if scriptable_props[key] ~= nil then
        local v = mkvar(obj, "is")
        out(string.format("local %s = isscriptable(%s, %s)", v, ser(obj), ser(prop)))
        return scriptable_props[key]
    end
    if isproxy(obj) then
        local className = st.propstore[obj] and st.propstore[obj].ClassName
        if className then
            -- size_xml is a hidden serialized Fire field and does not appear
            -- in this API dump; model that specific known field per instance.
            if className == "Fire" and p == "size_xml" then return false end
            local member = find_member(className, p)
            if member and member.NotScriptable then
                local v = mkvar(obj, "is")
                out(string.format("local %s = isscriptable(%s, %s)", v, ser(obj), ser(prop)))
                return false
            end
        end
    end
    local v = mkvar(obj, "is")
    out(string.format("local %s = isscriptable(%s, %s)", v, ser(obj), ser(prop)))
    return true
end
setscriptable = function(obj, prop, val)
    local pn = st.reg[obj] or "inst"
    local p = safestr(prop)
    local key = _tostring(rawget(obj, "__pxid") or _tostring(obj)) .. "_" .. p
    local prev = isscriptable(obj, prop)
    scriptable_props[key] = val
    out(string.format("setscriptable(%s, %s, %s)", pn, q(p), ser(val)))
    return prev
end
-- Raw LZ4 block encoder/decoder (no frame header), with a bounded output.
-- The uncompressed size must be supplied to decode and is checked exactly.
do
    local limit = 16 * 1024 * 1024
    local function extend(parts, n)
        while n >= 255 do table.insert(parts, string.char(255)); n = n - 255 end
        table.insert(parts, string.char(n))
    end
    lz4compress = function(data)
        if _type(data) ~= "string" then error("lz4compress: expected string", 2) end
        local n = #data
        if n > limit then error("lz4compress: input exceeds limit", 2) end
        local parts, hashes = {}, {}
        local anchor, pos = 1, 1
        -- Last five bytes are literals; the last match starts at least 12
        -- bytes before the end, as required by the LZ4 block specification.
        while pos <= n - 12 do
            local a, b, c, d = data:byte(pos, pos + 3)
            local key = (a + b * 31 + c * 961 + d * 29791) % 65536
            local prev = hashes[key]
            hashes[key] = pos
            if prev and pos - prev <= 65535 and data:sub(prev, prev + 3) == data:sub(pos, pos + 3) then
                local length = 4
                while pos + length <= n - 5 and data:byte(prev + length) == data:byte(pos + length) do
                    length = length + 1
                end
                local literals, matchcode = pos - anchor, length - 4
                table.insert(parts, string.char(math.min(literals, 15) * 16 + math.min(matchcode, 15)))
                if literals >= 15 then extend(parts, literals - 15) end
                if literals > 0 then table.insert(parts, data:sub(anchor, pos - 1)) end
                local offset = pos - prev
                table.insert(parts, string.char(offset % 256, math.floor(offset / 256)))
                if matchcode >= 15 then extend(parts, matchcode - 15) end
                pos = pos + length
                anchor = pos
            else
                pos = pos + 1
            end
        end
        local literals = n - anchor + 1
        table.insert(parts, string.char(math.min(literals, 15) * 16))
        if literals >= 15 then extend(parts, literals - 15) end
        table.insert(parts, data:sub(anchor))
        return table.concat(parts)
    end
    lz4decompress = function(data, size)
        if _type(data) ~= "string" then error("lz4decompress: expected string", 2) end
        if _type(size) ~= "number" or size ~= math.floor(size) or size < 0 or size > limit then
            error("lz4decompress: invalid uncompressed size", 2)
        end
        local result = buffer.create(size)
        local pos, written, total = 1, 0, #data
        if total == 0 then error("lz4decompress: empty block", 2) end
        local function extended(base)
            if base < 15 then return base end
            while true do
                if pos > total then error("lz4decompress: truncated length", 2) end
                local byte = data:byte(pos); pos = pos + 1
                base = base + byte
                if base > limit then error("lz4decompress: length exceeds limit", 2) end
                if byte ~= 255 then return base end
            end
        end
        while pos <= total do
            local token = data:byte(pos); pos = pos + 1
            local literals = extended(math.floor(token / 16))
            if pos + literals - 1 > total or written + literals > size then error("lz4decompress: invalid literals", 2) end
            if literals > 0 then buffer.writestring(result, written, data:sub(pos, pos + literals - 1)) end
            pos = pos + literals; written = written + literals
            if pos > total then break end
            if pos + 1 > total then error("lz4decompress: truncated offset", 2) end
            local offset = data:byte(pos) + data:byte(pos + 1) * 256; pos = pos + 2
            if offset == 0 or offset > written then error("lz4decompress: invalid offset", 2) end
            local count = extended(token % 16) + 4
            if written + count > size then error("lz4decompress: output exceeds size", 2) end
            for _ = 1, count do
                buffer.writeu8(result, written, buffer.readu8(result, written - offset))
                written = written + 1
            end
        end
        if written ~= size then error("lz4decompress: size mismatch", 2) end
        return buffer.tostring(result)
    end
end
_G.lz4compress = lz4compress
_G.lz4decompress = lz4decompress
local profileStack = {}
debug = {
    getconstant = function(f, idx)
        if _type(f) ~= "function" then
            return nil
        end
        if _is_internal_fn(f) then
            return nil
        end
        local i = 1
        local results = {}
        while true do
            local ok, name, val = _pcall(dbg.getupvalue, f, i)
            if not ok or not name then
                break
            end
            results[i] = val
            i = i + 1
        end
        return results[idx]
    end,
    getconstants = function(f)
        if _type(f) ~= "function" then
            return {}
        end
        if _is_internal_fn(f) then
            return {}
        end
        local results = {}
        local i = 1
        while true do
            local ok, name, val = _pcall(dbg.getupvalue, f, i)
            if not ok or not name then
                break
            end
            results[i] = val
            i = i + 1
        end
        return results
    end,
    getupvalue = function(f, idx)
        if _type(f) ~= "function" then
            return nil
        end
        if _is_internal_fn(f) then
            return nil
        end
        if dbg and dbg.getupvalue then
            local ok, uvname, uvval = _pcall(dbg.getupvalue, f, idx)
            if ok and uvname ~= nil then
                return uvname, uvval
            end
        end
        if idx == 1 then
            local ok, val = _pcall(f)
            if ok and val ~= nil then
                return "upvalue", val
            end
        end
        return "upvalue_" .. _tostring(idx), idx
    end,
    getupvalues = function(f)
        if _type(f) ~= "function" then
            return {}
        end
        if _is_internal_fn(f) then
            return {}
        end
        local result = {}
        local i = 1
        while true do
            local ok, name, val = _pcall(dbg.getupvalue, f, i)
            if not ok or not name then
                break
            end
            result[i] = val
            result[name] = val
            i = i + 1
        end
        return result
    end,
    setconstant = function(f, idx, val)
        if _type(f) ~= "function" then
            return
        end
        if _is_internal_fn(f) then
            return
        end
        if dbg.setupvalue then
            _pcall(dbg.setupvalue, f, idx, val)
        end
        st.uv_override = st.uv_override or {}
        st.uv_override[f] = st.uv_override[f] or {}
        st.uv_override[f][idx] = val
    end,
    setstack = function(lvl, idx, val)
        st.fakestack = st.fakestack or {}
        st.fakestack[idx] = val
    end,
    getstack = function(lvl, idx)
        st.fakestack = st.fakestack or { "ab" }
        if idx then
            return st.fakestack[idx] or "ab"
        end
        return st.fakestack
    end,
    setupvalue = function(f, idx, val)
        if _type(f) ~= "function" then
            return false
        end
        if _is_internal_fn(f) then
            return false
        end
        local ok = dbg.setupvalue and _pcall(dbg.setupvalue, f, idx, val)
            or false
        st.uv_override = st.uv_override or {}
        st.uv_override[f] = st.uv_override[f] or {}
        st.uv_override[f][idx] = val
        return true
    end,
    getinfo = function(f, opts)
        local resolved_f = f
        if _type(f) == "number" then
            local ok, func = _pcall(dbg.info, f + 1, "f")
            if ok and func then
                resolved_f = func
            end
        end
        local base = {}
        base.func = resolved_f
        if _type(resolved_f) == "function" then
            local is_c = env_functions[resolved_f] or _cc_closures[resolved_f]
            if not is_c then
                local c_natives = {print, warn, tostring, tonumber, pairs, ipairs,
                    next, rawget, rawset, rawequal, unpack, select, assert,
                    pcall, xpcall, setmetatable, getmetatable, type, error, collectgarbage}
                for _, fn in _ipairs(c_natives) do
                    if rawequal(fn, resolved_f) then is_c = true; break end
                end
            end
            local source_ok, source = _pcall(dbg.info, resolved_f, "s")
            if not is_c then
                is_c = source_ok and source == "[C]"
            end
            base.what = is_c and "C" or "Lua"
            base.source = is_c and "[C]" or (source_ok and source or "")
            base.short_src = base.source
            if is_c then
                base.numparams, base.is_vararg = 0, 1
            else
                local ok2, nparams, isva = _pcall(dbg.info, resolved_f, "a")
                if ok2 then
                    base.numparams = nparams or 0
                    base.is_vararg = isva and 1 or 0
                end
            end
            local public_name = env_functions[resolved_f]
            if _type(public_name) == "string" then
                base.name = public_name:match("([^.]+)$")
            else
                local ok3, name = _pcall(dbg.info, resolved_f, "n")
                if ok3 then base.name = name or "" end
            end
        else
            base.what = "C"
            base.source = "[C]"
            base.short_src = "[C]"
        end
        base.currentline = -1
        base.nups = 0
        base.numparams = base.numparams or 0
        base.is_vararg = base.is_vararg or 0
        base.name = base.name or ""
        base.linedefined = -1
        base.lastlinedefined = -1
        return base
    end,
    getproto = function(f, idx, activated)
        local inner = nil
        if _type(f) == "function" then
            local i = 1
            while true do
                local ok, name, val =
                    _pcall(dbg.getupvalue or function() end, f, i)
                if not ok or not name then
                    break
                end
                if _type(val) == "function" then
                    inner = val
                    break
                end
                i = i + 1
            end
        end
        inner = inner or function()
            return 1
        end
        if activated then
            return { inner }
        end
        return inner
    end,
    getprotos = function(f)
        return {}
    end,
    getmetatable = _getmt,
    setmetatable = _setmt,
    traceback = function(...)
        -- Let Luau validate both ordinary and thread overloads. In particular,
        -- a bad level must throw rather than becoming a successful traceback.
        local ok, validation = _pcall(_traceback, ...)
        if not ok then _raw_error(validation, 0) end
        local first, second = ...
        if _type(first) == "thread" then
            return clean_traceback(validation)
        end
        local level = second == nil and 1 or tonumber(second)
        local ok2, tb = _pcall(_traceback, first, level + 1)
        return clean_traceback(ok2 and tb or validation)
    end,
    getregistry = function()
        local reg = {}
        reg[1] = _G
        if st and st.sandbox then
            reg[2] = st.sandbox
        end
        return reg
    end,
    getlocal = function(level, idx)
        st.fakelocals = st.fakelocals or { "_local1", "_local2", "_local3" }
        local name = st.fakelocals[idx] or ("v" .. _tostring(idx))
        return name, nil
    end,
    setlocal = function(level, idx, val)
        st.fakelocals = st.fakelocals or {}
        st.fakelocals[idx] = val
        return true
    end,
    setproto = function(f, proto)
        return f
    end,
    validlevel = function(f)
        return true
    end,
    profilebegin = function(label)
        _assert(type(label) == "string", "Label must be a string")
        table.insert(profileStack, {
            label = label,
            startTime = os.clock()
        })
    end,
    getfenv = function(object)
        if type(object) == "number" then
            local info = debug.getinfo(object + 1)
            if info and info.func then
                object = info.func
            else
                error("Invalid stack level", 2)
            end
        end
        assert(type(object) == "function", "Argument #1 must be a function or stack level")
        local success, env = _pcall(getfenv, object)
        if success then
            return env
        else
            return shared or _G
        end
    end,
    setupvaluename = function(f)
        _assert(type(f) == "function" or type(f) == "number", "Argument #1 must be a function or stack level")
        _assert(type(index) == "number", "Argument #2 must be a number")
        _assert(type(newName) == "string", "Argument #3 must be a string")
        local closure = (type(f) == "number") and debug.getinfo(f).func or f
        local proto = debug.getproto(closure)
        if proto and proto.upvalues and proto.upvalues[index] then
            proto.upvalues[index].name = newName
        else
            error("Upvalue index out of range", 2)
        end
    end,
    getlocals = function(levelOrFunc)
        local locals = {}
        local index = 1
        while true do
            local name, value = debug.getlocal(levelOrFunc, index)
            if not name then break end
            if not string.match(name, "^%(") then
                locals[name] = value
            end
            index = index + 1
        end
        return locals
    end,
    profileend = function()
        local currentProfile = table.remove(profileStack)
        if not currentProfile then
            error("profileend() called without a matching profilebegin()", 2)
        end
        local elapsedTime = os.clock() - currentProfile.startTime
        return currentProfile.label,elapsedTime
    end,
    info = function(...)
        -- Delegate argument checking to the actual Luau runtime, including
        -- argument count, thread overload and exact error strings. Discard
        -- the result: stack presentation below still uses CatLog's model.
        local valid, validation_error = _pcall(dbg.info, ...)
        if not valid then
            _raw_error(validation_error, 0)
        end
        local thread_or_funcOrLevel, funcOrLevel_or_opts, opts_or_nil = ...
        local thread, fn, opts
        if _type(thread_or_funcOrLevel) == "thread" then
            thread = thread_or_funcOrLevel
            fn = funcOrLevel_or_opts
            opts = opts_or_nil
        else
            fn = thread_or_funcOrLevel
            opts = funcOrLevel_or_opts
        end
        local target_line
        local zero_frame = false
        -- The running thread overload sees the same stack as the ordinary
        -- overload; a suspended thread has its own level-zero yield frame.
        if thread and thread == _cor.running() then thread = nil end
        if _type(fn) == "number" and fn == 0 and not thread then
            zero_frame = true
            fn = dbg.info
        elseif _type(fn) == "number" then
            local current_user_frame = thread and -1 or 0
            local target_fn
            local depth = thread and 0 or 4
            local implementation_source = dbg.info(reg_c_func, "s")
            local implementation_env = _getfenv(reg_c_func)
            while true do
                local ok, f, src, line
                if thread then
                    ok, f, src, line = _pcall(dbg.info, thread, depth, "fsl")
                else
                    ok, f, src, line = _pcall(dbg.info, depth, "fsl")
                end
                if not ok or not f then break end
                local env_ok, frame_env = _pcall(_getfenv, f)
                local is_user = src ~= "[C]" and (src ~= implementation_source
                    or (env_ok and frame_env ~= implementation_env))
                if is_user or src == "[C]" then
                    current_user_frame += 1
                    if current_user_frame == fn then
                        target_fn, target_line = f, line
                        break
                    end
                end
                if st._main_chunk and f == st._main_chunk then break end
                depth += 1
            end
            -- Native Luau returns no results for levels above the stack.
            if not target_fn then return end
            -- Native protected-call frames are represented by CatLog's public
            -- wrappers in the script environment, not by hidden host functions.
            if target_fn == _pcall then target_fn = pcall end
            if target_fn == _xpcall then target_fn = xpcall end
            fn = target_fn
        end
        local is_c = false
        if _type(fn) == "function" then
            if env_functions[fn] or _cc_closures[fn] then
                is_c = true
            else
                local ok, src = _pcall(dbg.info, fn, "s")
                if ok and src == "[C]" then
                    is_c = true
                end
            end
        end
        local results = {}
        local optsStr = _tostring(opts or "")
        for i = 1, #optsStr do
            local c = optsStr:sub(i, i)
            if c == "f" then
                table.insert(results, zero_frame and (st._debug_info_proxy or fn) or fn)
            elseif c == "l" then
                if _type(fn) == "function" then
                    if is_c then
                        table.insert(results, -1)
                    else
                        local ok, line = _pcall(dbg.info, fn, "l")
                        table.insert(
                            results,
                            target_line or ((ok and _type(line) == "number") and line or 0)
                        )
                    end
                else
                    table.insert(results, -1)
                end
            elseif c == "a" then
                if is_c then
                    -- Luau native C functions report zero fixed parameters
                    -- and a variadic signature, regardless of our wrapper.
                    table.insert(results, 0)
                    table.insert(results, true)
                elseif _type(fn) == "function" then
                    local ok, np, isva = _pcall(dbg.info, fn, "a")
                    if ok then
                        table.insert(results, np or 0)
                        table.insert(results, isva == true)
                    else
                        table.insert(results, 0)
                        table.insert(results, false)
                    end
                else
                    table.insert(results, 0)
                    table.insert(results, false)
                end
            elseif c == "s" then
                if _type(fn) == "function" then
                    if is_c then
                        table.insert(results, "[C]")
                    else
                        local ok, src = _pcall(dbg.info, fn, "s")
                        table.insert(results, (ok and src) or "[C]")
                    end
                else
                    table.insert(results, "[C]")
                end
            elseif c == "n" then
                if _type(fn) == "function" then
                    local public_name = env_functions[fn]
                    if _type(public_name) == "string" then
                        table.insert(results, public_name:match("([^.]+)$"))
                    else
                        local ok, name = _pcall(dbg.info, fn, "n")
                        table.insert(results, (ok and name) or nil)
                    end
                else
                    table.insert(results, nil)
                end
            end
        end
        return _unpack(results)
    end,
}
-- Lune does not expose most executor debug primitives. Never fabricate
-- upvalues, constants, prototypes, locals or stack mutations. If a runtime
-- really provides the exact primitive, forward its results; otherwise fail
-- explicitly so a protected caller cannot mistake a mock for a real bypass.
for _, api in _ipairs({"getupvalue", "getupvalues", "setupvalue", "getconstant", "getconstants", "setconstant", "getproto", "getprotos", "setproto", "getstack", "setstack", "getlocal", "getlocals", "setlocal", "setupvaluename"}) do
    debug[api] = function(...)
        local native = dbg and dbg[api]
        if _type(native) == "function" then return native(...) end
        _print("UNSUPPORTED DEBUG API: " .. api .. "; trace is incomplete")
        error("debug." .. api .. " is unsupported by this runtime", 2)
    end
end
getupvalues, setupvalue = debug.getupvalues, debug.setupvalue
getconstants, setconstant = debug.getconstants, debug.setconstant
getproto, getprotos, getstack = debug.getproto, debug.getprotos, debug.getstack
efuncs.getconstants, efuncs.setconstant = getconstants, setconstant
WebSocket = {
    connect = function(url)
        local ws = {}
        local pn = q(safestr(url))
        out(string.format("local ASPws = WebSocket.connect(%s)", pn))
        ws.Send = function(self, data)
            out(string.format("ASPws:Send(%s)", ser(data)))
        end
        ws.Close = function(self)
            out("ASPws:Close()")
        end
        ws.OnMessage = mkpx("WebSocket.OnMessage", false)
        ws.OnClose = mkpx("WebSocket.OnClose", false)
        rawset(ws.OnMessage, "__signal", true)
        rawset(ws.OnClose, "__signal", true)
        st.reg[ws.OnMessage] = "ASPws.OnMessage"
        st.reg[ws.OnClose] = "ASPws.OnClose"
        return ws
    end,
}
isrbxactive = function()
    return true
end
isgameactive = function()
    return true
end
isrenderobj = function(obj)
    if not isproxy(obj) then
        return false
    end
    local mt = _getmt(obj)
    return mt and mt.__typeof == "Drawing"
end
getrenderproperty = function(obj, prop)
    if not isproxy(obj) then
        return nil
    end
    st.propstore[obj] = st.propstore[obj] or {}
    return st.propstore[obj][safestr(prop)]
end
setrenderproperty = function(obj, prop, val)
    if not isproxy(obj) then
        return
    end
    st.propstore[obj] = st.propstore[obj] or {}
    st.propstore[obj][safestr(prop)] = val
    local pn = st.reg[obj] or "obj"
    out(
        string.format(
            "setrenderproperty(%s, %s, %s)",
            pn,
            q(safestr(prop)),
            ser(val)
        )
    )
end
function gethui()
    local hui = mkpx("HiddenUI", false)
    mkvar(hui, "HiddenUI")
    out(string.format("local %s = gethui()", st.reg[hui]))
    return hui
end
function cryptencrypt(data, key)
    local v = mkvar(data, "encrypt")
    out(string.format("local %s = cryptencrypt(%s)", v, ser(data)))
    return data
end
function cryptdecrypt(data, key)
    local v = mkvar(data, "dencrypt")
    out(string.format("local %s = cryptdencrypt(%s)", v, ser(data)))
    return data
end
DataTime = {}
function DataTime.now()
    local ov = ""
    local v = mkvar(ov, "time")
    out(string.format("local %s = DataTime.now()", v))
    local instance = {}
    function instance:ToIsoDate()
        local v = mkvar(ov, "oDate")
        out(string.format("local %s = %s:ToIsoDate()", v, instance))
        return ov
    end
    return ov
end
local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function base64_decode(data)
    data = data:gsub("[^" .. b .. "=]", "")
    return (
        data:gsub(".", function(x)
            if x == "=" then
                return ""
            end
            local r, f = "", (b:find(x) - 1)
            for i = 6, 1, -1 do
                r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0")
            end
            return r
        end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
            if #x ~= 8 then
                return ""
            end
            local c = 0
            for i = 1, 8 do
                c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0)
            end
            return string.char(c)
        end)
    )
end
crypt = {}
base64 = {}
crypt.base64 = {}
function base64.decode(s)
    local v = mkvar(s, "decoded")
    out(string.format("local %s = base64.decode(%s)", v, ser(s)))
    return base64_decode(s)
end
function crypt.base64.encode(data)
    local v = mkvar(data, "encoded")
    out(string.format("local %s = crypt.base64.encode(%s)", v, ser(data)))
    local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    return (
        (data:gsub(".", function(x)
            local r, byte = "", x:byte()
            for i = 8, 1, -1 do
                r = r .. (byte % 2 ^ i - byte % 2 ^ (i - 1) > 0 and "1" or "0")
            end
            return r
        end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
            if #x < 6 then
                return ""
            end
            local c = 0
            for i = 1, 6 do
                c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0)
            end
            return b:sub(c + 1, c + 1)
        end) .. ({ "", "==", "=" })[#data % 3 + 1]
    )
end
function crypt.base64.decode(s)
    local v = mkvar(s, "decoded")
    out(string.format("local %s = crypt.base64.decode(%s)", v, ser(s)))
    return base64_decode(s)
end
function crypt.base64encode(data)
    local v = mkvar(data, "encoded")
    out(string.format("local %s = crypt.base64encode(%s)", v, ser(data)))
    local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    return (
        (data:gsub(".", function(x)
            local r, byte = "", x:byte()
            for i = 8, 1, -1 do
                r = r .. (byte % 2 ^ i - byte % 2 ^ (i - 1) > 0 and "1" or "0")
            end
            return r
        end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
            if #x < 6 then
                return ""
            end
            local c = 0
            for i = 1, 6 do
                c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0)
            end
            return b:sub(c + 1, c + 1)
        end) .. ({ "", "==", "=" })[#data % 3 + 1]
    )
end
function crypt.base64decode(data)
    local v = mkvar(data, "dencoded")
    out(string.format("local %s = crypt.base64decode(%s)", v, ser(data)))
    return base64_decode(data)
end
function crypt.encrypt(data, key, iv, mode)
    local v = mkvar(data, "encrypt")
    out(string.format("local %s = crypt.encrypt(%s)", v, ser(data)))
    return data, iv or "iv"
end
function crypt.decrypt(data, key, iv, mode)
    local v = mkvar(data, "decrypt")
    out(string.format("local %s = crypt.decrypt(%s)", v, ser(data)))
    return data
end
crypt.generatebytes = function(size)
    local s = tonumber(size) or 16
    local bytes = {}
    for i = 1, s do
        bytes[i] = string.char(math.random(0, 255))
    end
    local v = mkvar(_tostring(size), "bytes")
    out(string.format("local %s = crypt.generatebytes(%s)", v, crypt.base64encode(table.concat(bytes))))
    return crypt.base64encode(table.concat(bytes))
end
crypt.generatekey = function()
    local bytes = {}
    for i = 1, 32 do
        bytes[i] = string.char(math.random(0, 255))
    end
    local raw = table.concat(bytes)
    local v = mkvar(raw, "key")
    out(string.format("local %s = crypt.generatekey()", v))
    return crypt.base64encode(raw)
end
function crypt.hash(data, algo)
    return string.rep("0", 64)
end
function crypt.hexencode(str)
    local v = mkvar(str, "encoded")
    out(string.format("local %s = crypt.hexencode(%s)", v, ser(str)))
    return (string.gsub(str, ".", function(c)
        return string.format("%02x", string.byte(c))
    end))
end
function crypt.hexdecode(hex_str)
    local v = mkvar(hex_str, "decoded")
    out(string.format("local %s = crypt.hexdecode(%s)", v, ser(hex_str)))
    return (string.gsub(hex_str, "%x%x", function(cc)
        return string.char(tonumber(cc, 16))
    end))
end
crypt.base64_encode = crypt.base64encode
crypt.base64_decode = crypt.base64decode
base64.encode = crypt.base64encode
base64.decode = crypt.base64decode
base64_encode = crypt.base64encode
_G.base64_decode = base64_decode
local _invalidated_cache = {}
local _replaced_cache = {}
cache = {
    invalidate = function(obj)
        if not obj then return end
        local pn = st.reg[obj] or "obj"
        out(string.format("cache.invalidate(%s)", ser(pn)))
        _invalidated_cache[obj] = true
    end,
    iscached = function(obj)
        local v = mkvar(obj, "cached")
        out(string.format("local %s = cache.iscached(%s)", v, ser(pn)))
        if not obj then return false end
        return not _invalidated_cache[obj]
    end,
    replace = function(obj, newobj)
        if not obj then return end
        local pn = st.reg[obj] or "obj"
        local nn = st.reg[newobj] or "newobj"
        out(string.format("cache.replace(%s, %s)", ser(pn), ser(nn)))
        _invalidated_cache[obj] = true
        _replaced_cache[obj] = newobj
        _replaced_cache[newobj] = obj
        if st.reg[obj] then
            st.reg[newobj] = st.reg[obj]
            st.revreg[st.reg[obj]] = newobj
        end
        st.propstore[newobj] = st.propstore[obj]
        st.parentmap[newobj] = st.parentmap[obj]
    end,
}
local buffer = {}
buffer.__index = buffer
function buffer.new()
    local self = _setmt({}, buffer)
    self.parts = {}
    self.length = 0
    return self
end
function buffer:append(...)
    local args = { ... }
    for i = 1, #args do
        local str = _tostring(args[i])
        table.insert(self.parts, str)
        self.length = self.length + #str
    end
    return self
end
function buffer:appendln(...)
    self:append(...)
    return self:append("\n")
end
function buffer:prepend(str)
    str = _tostring(str)
    table.insert(self.parts, 1, str)
    self.length = self.length + #str
    return self
end
function buffer:len()
    return self.length
end
function buffer:clear()
    self.parts = {}
    self.length = 0
    return self
end
function buffer:tostring()
    return table.concat(self.parts)
end
function buffer:__tostring()
    return self:tostring()
end
function buffer:__concat(other)
    return self:tostring() .. _tostring(other)
end
function buffer:sub(i, j)
    return self:tostring():sub(i, j)
end
function buffer:isempty()
    return self.length == 0
end
function buffer:insert(pos, str)
    str = _tostring(str)
    table.insert(self.parts, pos, str)
    self.length = self.length + #str
    return self
end
function buffer:pop()
    if #self.parts == 0 then
        return nil
    end
    local part = table.remove(self.parts)
    self.length = self.length - #part
    return part
end
function buffer:join(separator, ...)
    local args = { ... }
    for i = 1, #args do
        if i > 1 then
            self:append(separator)
        end
        self:append(args[i])
    end
    return self
end
function buffer:format(fmt, ...)
    return self:append(string.format(fmt, ...))
end
function buffer:rep(str, n)
    for i = 1, n do
        self:append(str)
    end
    return self
end
function buffer:parts_count()
    return #self.parts
end
function buffer:optimize()
    if #self.parts > 1 then
        local str = table.concat(self.parts)
        self.parts = { str }
    end
    return self
end
function buffer:write_to_file(filename)
    local file, err = io.open(filename, "w")
    if not file then
        return nil, err
    end
    file:write(self:tostring())
    file:close()
    return true
end
function buffer.from_file(filename)
    local file, err = io.open(filename, "r")
    if not file then
        return nil, err
    end
    local content = file:read("*all")
    file:close()
    local buf = buffer.new()
    buf:append(content)
    return buf
end
function buffer:clone()
    local new_buf = buffer.new()
    for i = 1, #self.parts do
        table.insert(new_buf.parts, self.parts[i])
    end
    new_buf.length = self.length
    return new_buf
end
function buffer:iter_parts()
    local i = 0
    return function()
        i = i + 1
        if i <= #self.parts then
            return self.parts[i]
        end
    end
end
raknet = {}
Raknet = {}
rnet = {}
function raknet.desync(b)
    out("raknet.desync(" .. ser(b) .. ")")
end
raknet.add_send_hook = function()
    out("-- invalid use of raknet.add_send_hook")
end
function Raknet.desync(b)
    out("Raknet.desync(" .. ser(b) .. ")")
end
function rnet.desync(b)
    out("rnet.desync(" .. ser(b) .. ")")
end
_cor = coroutine
local hcor = {
    create = function(f)
        return _cor.create(function(...)
            return f(...)
        end)
    end,
    wrap = function(f)
        local co = _cor.create(f)
        return function(...)
            local res = _pack(_cor.resume(co, ...))
            while res[1] and (res[2] == "catlog_http" or res[2] == "catlog_checkpoint") do
                local response = _cor.yield(res[2], res[3])
                res = _pack(_cor.resume(co, response))
            end
            if not res[1] then error(res[2], 2) end
            return _unpack(res, 2, res.n)
        end
    end,
    resume = function(co, ...)
        local res = _pack(_cor.resume(co, ...))
        while res[1] and (res[2] == "catlog_http" or res[2] == "catlog_checkpoint") do
            local response = _cor.yield(res[2], res[3])
            res = _pack(_cor.resume(co, response))
        end
        if not res[1] then
            local e = res[2]
            if _type(e) == "string" and e:match("TIMEOUT") then
                error(e)
            end
        end
        return _unpack(res, 1, res.n)
    end,
    yield = _cor.yield,
    status = _cor.status,
    running = _cor.running,
    isyieldable = _cor.isyieldable or function()
        return true
    end,
    close = _cor.close or function()
        return true
    end,
}
_G.bit = blib
_G.bit32 = _native_bit32
_G.string = hstr
_G.table = htbl
_G.coroutine = hcor
-- Lune 0.8 predates math.lerp. Keep the native library isolated and add
-- the Luau-specified endpoint-preserving interpolation when absent.
_G.math = table.clone(math)
_G.math.lerp = math.lerp or function(a, b, t)
    if _type(a) ~= "number" or _type(b) ~= "number" or _type(t) ~= "number" then
        _err("math.lerp expects three numbers", 2)
    end
    return t == 1 and b or a + (b - a) * t
end
_G.os = {
    clock = os.clock,
    time = os.time,
    date = os.date,
    exit = function()
        out("os.exit()")
    end,
    execute = function(s,c)
        if s and c then
            out(string.format("os.execute(%s, %s)", ser(s), ser(c)))
        else
            out(string.format("os.execute(%s)", ser(s)))
        end
    end,
    getenv = function()
        local ov = "env"
        local v = mkvar(ov, "get")
        out(string.format("local %s = os.getenv()", v))
        return ov
    end,
    remove = function(s)
        if s then
            out("os.remove("..ser(s)..")")
        else
            out("os.remove()")
        end
    end,
    rename = function(s)
        local v = mkvar(s, "name")
        out(string.format("local %s = os.rename(%s)", v, ser(s)))
        return v
    end,
    tmpname = function()
        return "/tmp/blocked"
    end,
}
local utf8 = {}
for k, v in _pairs(_G.utf8 or {}) do
    utf8[k] = v
end
-- Roblox exposes grapheme clusters, not individual Unicode code points.
-- The table-backed fallback is offline and covers Unicode 15.1.
utf8.graphemes = require("./core/io/graphemes")
utf8.charpattern = utf8.charpattern or "[\0-\x7F\xC2-\xFD][\x80-\xBF]*"
utf8.char = utf8.char or string.char
utf8.codepoint = utf8.codepoint or function(s, i, j)
    i = i or 1; j = j or i
    local results = {}
    for k = i, j do
        local b = string.byte(s, k)
        if b then table.insert(results, b) end
    end
    return table.unpack(results)
end
utf8.codes = utf8.codes or function(s)
    local i = 0
    return function()
        i = i + 1
        if i > #s then return nil end
        return i, string.byte(s, i)
    end
end
utf8.len = utf8.len or function(s, i, j)
    if type(s) ~= "string" then return nil, 1 end
    i = i or 1; j = j or #s
    local count = 0
    local pos = i
    while pos <= j do
        local b = string.byte(s, pos)
        if not b then break end
        local len = 1
        if b >= 0xF0 then len = 4
        elseif b >= 0xE0 then len = 3
        elseif b >= 0xC0 then len = 2 end
        pos = pos + len
        count = count + 1
    end
    return count
end
utf8.offset = utf8.offset or function(s, n, i)
    i = i or (n >= 0 and 1 or #s + 1)
    if n == 0 then return i end
    local step = n > 0 and 1 or -1
    local count = math.abs(n)
    local pos = i
    while count > 0 do
        pos = pos + step
        if pos < 1 or pos > #s then return nil end
        local b = string.byte(s, pos)
        if b and (b < 0x80 or b >= 0xC0) then count = count - 1 end
    end
    return pos
end
_G.utf8 = utf8
_G.debug = efuncs.debug
_G.pairs = pairs
_G.ipairs = ipairs
_G.next = custom_next
_G.tostring = tostring
_G.tonumber = tonumber
_G.getmetatable = getmetatable
_G.setmetatable = _setmt
_G.pcall = pcall
_G.xpcall = xpcall
_G.error = _err
local _assert = assert
assert = function(v, ...)
    -- This successful environment guard was already evaluated by the script.
    -- Avoid emitting the synthetic, constant no-op; still run native assert.
    -- Never filter source, other strings, failing assertions, or other checks.
    local env_guard = v == true and _select("#", ...) == 1 and _select(1, ...) == "env"
    -- Successful assertions from our own datatype implementations are not
    -- script statements. Check the immediate caller, not any script frame
    -- further up the stack. Failures still propagate through native assert.
    local internal_guard = false
    if v and dbg and dbg.info then
        local ok, source = _pcall(dbg.info, 3, "s")
        internal_guard = ok and _type(source) == "string"
            and (source:match('^%[string "core/io/') ~= nil
                or source:match('^@?core/io/') ~= nil
                or source:match('^%[string "[^"]*/core/io/') ~= nil
                or source:match('^@?/[^\n]*/core/io/') ~= nil)
    end
    if not env_guard and not internal_guard and get_current_script_line() then
        local sargs = { ser(v) }
        local n = select("#", ...)
        for i = 1, n do
            local a = select(i, ...)
            table.insert(sargs, ser(a))
        end
        out(string.format("assert(%s)", table.concat(sargs, ", ")))
    end
    return _assert(v, ...)
end
_G.assert = assert
select = function(idx, ...)
    if idx == "#" then
        return _select("#", ...)
    end
    local args = { ... }
    for _, v in _ipairs(args) do
        if isproxy(v) then
            local pn = st.reg[v] or "obj"
            out(string.format("select(%s, %s)", ser(idx), pn))
            break
        end
    end
    return _select(idx, ...)
end
_G.select = select
_G.type = type
_G.typeof = typeof
rawget = function(t, k)
    -- scalar operands legally reach rawget through traced arithmetic;
    -- real rawget semantics for non-tables are "no environment crash"
    if _type(t) ~= "table" then
        return nil
    end
    local v = _rawget(t, k)
    local is_dunder = _type(k) == "string" and k:sub(1, 2) == "__"
    if
        isproxy(t)
        and _type(k) ~= "table"
        and not is_dunder
        and st.reg[t]
        and get_current_script_line()
    then
        local pn = st.reg[t]
        out(string.format("rawget(%s, %s)", pn, ser(k)))
    end
    return v
end
_G.rawget = rawget
rawset = function(t, k, v)
    local internal_keys = {
        __pxid = true,
        __enum = true,
        __enumitem = true,
        __signal = true,
        __connection = true,
        __stored = true,
    }
    local is_dunder = _type(k) == "string" and k:sub(1, 2) == "__"
    if
        isproxy(t)
        and _type(k) ~= "table"
        and not is_dunder
        and not internal_keys[k]
        and st.reg[t]
        and get_current_script_line()
    then
        local pn = st.reg[t]
        out(string.format("rawset(%s, %s, %s)", pn, ser(k), ser(v)))
    end
    return _rawset(t, k, v)
end
_G.rawset = rawset
rawequal = function(a, b)
    return _rawequal(a, b)
end
_G.rawequal = rawequal
rawlen = function(t)
    if isproxy(t) and st.reg[t] then
        local pn = st.reg[t] or "obj"
        out(string.format("local len = rawlen(%s)", pn))
        return 0
    end
    if _type(t) == "table" then
        return #t
    end
    if _type(t) == "string" then
        return #t
    end
    error("table or string expected")
end
_G.rawlen = rawlen
_G.unpack = _unpack
_G.pack = _pack
_G.task = task
_G.wait = wait
_G.Wait = wait
_G.delay = delay
_G.Delay = delay
_G.spawn = spawn
_G.Spawn = spawn
_G.tick = tick
_G.time = time
_G.elapsedTime = elapsedTime
_G.game = game
_G.Game = game
_G.workspace = workspace
_G.Workspace = workspace
_G.script = script
_G.Enum = Enum
_G.Instance = Instance
_G.Random = Random
_G.SharedTable = SharedTable
_G.Vector3 = Vector3
_G.Vector2 = Vector2
_G.CFrame = CFrame
_G.Color3 = Color3
_G.BrickColor = BrickColor
_G.UDim = UDim
_G.UDim2 = UDim2
_G.TweenInfo = TweenInfo
_G.Ray = Ray
_G.RaycastParams = RaycastParams
_G.Font = Font
_G.Rect = Rect
_G.Region3 = Region3
_G.NumberRange = NumberRange
_G.NumberSequence = NumberSequence
_G.NumberSequenceKeypoint = NumberSequenceKeypoint
_G.ColorSequence = ColorSequence
_G.ColorSequenceKeypoint = ColorSequenceKeypoint
_G.PhysicalProperties = PhysicalProperties
_G.DateTime = DateTime
_G.OverlapParams = OverlapParams
_G.Vector2int16 = Vector2int16
_G.Vector3int16 = Vector3int16
_G.Region3int16 = Region3int16
_G.ValueCurveKey = ValueCurveKey
_G.FloatCurveKey = FloatCurveKey
_G.RotationCurveKey = RotationCurveKey
_G.CatalogSearchParams = CatalogSearchParams
_G.PathWaypoint = PathWaypoint
_G.Faces = Faces
_G.Axes = Axes
-- Luau vector is a separate optional library, not the Roblox Vector3 constructor.
if _type(_native_vector) == "function" then
    -- Lune 0.8 exposes the native constructor directly, newer Lune exposes
    -- the Luau vector library. Keep both vector(...) and vector.create(...).
    _G.vector = _setmt({
        create = _native_vector,
        magnitude = function(v) return (v.x * v.x + v.y * v.y + v.z * v.z) ^ 0.5 end,
        zero = _native_vector(0, 0, 0),
        one = _native_vector(1, 1, 1),
    }, {
        __call = function(_, ...) return _native_vector(...) end,
    })
else
    _G.vector = _native_vector
end
_G.SecurityCapabilities = SecurityCapabilities
_G.loadstring = loadstring
_G.load = load
_G.print = print
_G.warn = warn
_G.require = nil
_G.Drawing = efuncs.Drawing
_G.WebSocket = efuncs.WebSocket
local standard_libs =
    { math, string, table, coroutine, os, bit, bit32, utf8, debug, buffer }
for _, lib in _ipairs(standard_libs) do
    for _, v in _pairs(lib) do
        reg_c_func(v)
    end
end
-- These wrappers implement the corresponding native Luau library entries.
-- Keep their public names for observational debug traces and their C origin
-- for debug.info; do not classify arbitrary user functions as builtins.
for _, name in _ipairs({"concat", "insert", "remove", "sort", "unpack", "move", "find", "clear", "clone", "freeze", "isfrozen"}) do
    local f = htbl[name]
    if _type(f) == "function" then env_functions[f] = "table." .. name end
end
for _, name in _ipairs({"char", "format", "lower", "upper"}) do
    local f = hstr[name]
    if _type(f) == "function" then env_functions[f] = "string." .. name end
end
reg_c_func(print)
reg_c_func(warn)
reg_c_func(error)
reg_c_func(assert)
reg_c_func(select)
reg_c_func(next)
reg_c_func(pairs)
reg_c_func(ipairs)
reg_c_func(rawget)
reg_c_func(rawset)
reg_c_func(rawequal)
reg_c_func(rawlen)
reg_c_func(unpack)
reg_c_func(pack)
reg_c_func(loadstring)
reg_c_func(load)
reg_c_func(require)
reg_c_func(newproxy)
reg_c_func(settings)
reg_c_func(UserSettings)
reg_c_func(gcinfo)
reg_c_func(collectgarbage)
-- Remember public global names only for functions already registered as
-- simulated C closures; ordinary script closures are never classified here.
for name, f in _pairs({type=type, typeof=typeof, tostring=tostring, tonumber=tonumber,
    pcall=pcall, xpcall=xpcall, print=print, warn=warn, error=error,
    assert=assert, select=select, pairs=pairs, ipairs=ipairs, next=next,
    getmetatable=getmetatable, setmetatable=setmetatable, rawget=rawget,
    rawset=rawset, rawequal=rawequal, rawlen=rawlen, unpack=unpack}) do
    if _type(f) == "function" and env_functions[f] then env_functions[f] = name end
end
-- The exposed getfenv is the registered executor wrapper, not the host
-- function of the same name. Give debug traces its public expression.
env_functions[efuncs.getfenv] = "getfenv"
_G.shared = mkpx("shared", true)
_G.ypcall = pcall
_G.string.dump = function(f)
    error("unable to dump given function")
end
local utf8 = {}
for k, v in _pairs(_G.utf8 or {}) do
    utf8[k] = v
end
utf8.graphemes = utf8.graphemes
    or function(s, i, j)
        i = i or 1
        j = j or #s
        local pos = i
        return function()
            if pos > j then
                return nil
            end
            local start = pos
            local byte = string.byte(s, pos)
            local len = 1
            if byte then
                if byte >= 0xF0 then
                    len = 4
                elseif byte >= 0xE0 then
                    len = 3
                elseif byte >= 0xC0 then
                    len = 2
                else
                    len = 1
                end
            end
            pos = pos + len
            return start, pos - 1
        end
    end
utf8.charpattern = utf8.charpattern or "[\0-\x7F\xC2-\xFD][\x80-\xBF]*"
utf8.char = utf8.char or string.char
utf8.codepoint = utf8.codepoint or string.byte
utf8.codes = utf8.codes
    or function(s)
        return function()
            return nil
        end
    end
utf8.len = utf8.len or function(s)
    return #s
end
utf8.offset = utf8.offset or function(s, n)
    return n
end
_G.utf8 = utf8
_G._G = _G
_setmt(_G, {
    __newindex = function(t, k, v)
        rawset(t, k, v)
    end,
})
-- Lune/Luau already provides real newproxy userdata and metatables.
-- A fake Instance proxy breaks Lua code using __call, __len and __gc.
_G.newproxy = _newproxy
_G.settings = function()
    -- stable singleton across calls (real GlobalSettings shape)
    if st.settings_singleton == nil then
        local gs = mkpx("Settings", true)
        st.propstore[gs] = {
            ClassName = "GlobalSettings",
            Name = "Global Settings",
        }
        st.settings_singleton = gs
    end
    out("local settings = settings()")
    return st.settings_singleton
end
_G.__US_PROBE = function() return "probe-ok" end
_G.UserSettings = function()
    -- stable singleton; GetService("UserGameSettings") shares identity
    if st.usersettings_singleton == nil then
        local us = mkpx("UserSettings", true)
        st.propstore[us] = {
            ClassName = "UserSettings",
            Name = "UserSettings",
        }
        local usmt = _getmt(us)
        if usmt then
            usmt.__index = function(t, k)
                if k == "GameSettings" then
                    return t:GetService("UserGameSettings")
                end
                if k == "GetService" then
                    return reg_c_func(function(_, sn)
                        local sn_s = safestr(sn)
                        if sn_s == "UserGameSettings" then
                            if st.usergamesettings_singleton == nil then
                                local ugs = mkpx("UserGameSettings", true)
                                st.propstore[ugs] = {
                                    ClassName = "UserGameSettings",
                                    Name = "UserGameSettings",
                                    MasterVolume = 0.5,
                                    MouseSensitivity = 1,
                                    ComputerCameraMovementMode = Enum.ComputerCameraMovementMode.Default,
                                }
                                for _, event in _ipairs({"Changed", "FullscreenChanged"}) do
                                    local signal = mkpx("UserGameSettings." .. event, false, ugs)
                                    rawset(signal, "__signal", true)
                                    st.propstore[ugs][event] = signal
                                end
                                local ugsmt = _getmt(ugs)
                                if ugsmt then
                                    ugsmt.__index = function(tt, kk)
                                        local s2 = st.propstore[tt]
                                        if s2 and s2[kk] ~= nil then
                                            return s2[kk]
                                        end
                                        return get_default_property_value(
                                            safestr(kk),
                                            { Category = "Primitive", Name = "number" },
                                            "UserGameSettings"
                                        )
                                    end
                                end
                                st.usergamesettings_singleton = ugs
                            end
                            return st.usergamesettings_singleton
                        end
                        error("UserSettings:GetService: unknown service " .. sn_s, 2)
                    end)
                end
                local s2 = st.propstore[t]
                if s2 and s2[k] ~= nil then
                    return s2[k]
                end
                return nil
            end
        end
        st.usersettings_singleton = us
    end
    out("local userSettings = UserSettings()")
    return st.usersettings_singleton
end
_G.gcinfo = function()
    return 512
end
_G.collectgarbage = function(opt, arg)
    if opt == "count" then
        return 512
    end
    return 0
end
_G.LuaphContinue = function() end
-- Keep buffer proxies for trace serialization, but delegate actual binary
-- operations and bounds/type checks to Lune's native Luau buffer library.
_G.buffer = {}
do
    local native = _native_buffer
    local function get_buffer(value)
        if not isproxy(value) or not st.propstore[value] or _type(st.propstore[value]._bufstr) ~= "string" then
            _err("buffer expected", 3)
        end
        local props = st.propstore[value]
        if not props._bufnative then props._bufnative = native.fromstring(props._bufstr) end
        return props._bufnative
    end
    local function make_buffer(buffer_value, expr)
        local proxy = mkpx("buffer", false)
        st.propstore[proxy]._bufstr = "" -- marker; materialize bytes only when needed
        st.propstore[proxy]._bufnative = buffer_value
        local v = mkvar(proxy, "buf")
        out("local " .. v .. " = " .. expr)
        return proxy
    end
    _G.buffer.create = function(size)
        local b = native.create(size)
        return make_buffer(b, "buffer.create(" .. ser(size) .. ")")
    end
    _G.buffer.fromstring = function(value)
        local b = native.fromstring(value)
        return make_buffer(b, "buffer.fromstring(" .. ser(value) .. ")")
    end
    _G.buffer.tostring = function(b) return native.tostring(get_buffer(b)) end
    _G.buffer.len = function(b) return native.len(get_buffer(b)) end
    for _, name in _ipairs({"readi8", "readu8", "readi16", "readu16", "readi32", "readu32", "readf32", "readf64", "readstring"}) do
        _G.buffer[name] = function(b, ...) return native[name](get_buffer(b), ...) end
    end
    -- Adjacent same-kind integer writes often reconstruct a packed binary
    -- image. Preserve every resulting byte in bounded writestring batches;
    -- never discard repeated operations or combine across an observed line.
    local function flush_buffer_trace()
        local pending = st._pending_u32
        st._pending_u32 = nil
        st._flush_buffer_trace = nil
        if not pending then return end
        local line
        if #pending.bytes < 128 then
            -- Short sequences (including repeated writes) stay as individual
            -- observed calls, preserving the pre-existing trace format.
            local lines = {}
            for i, value in _ipairs(pending.values) do
                line = "buffer." .. pending.kind .. "(" .. pending.name .. ", "
                    .. ser(pending.offset + (i - 1) * pending.width) .. ", " .. ser(value) .. ")"
                table.insert(lines, string.rep("    ", pending.ind) .. line)
            end
            -- Insert the entire short run before out can yield a checkpoint.
            out(table.concat(lines, "\n"), true)
        else
            line = "buffer.writestring(" .. pending.name .. ", " .. pending.offset
                .. ", " .. ser(table.concat(pending.bytes)) .. ")"
            out(string.rep("    ", pending.ind) .. line, true)
        end
    end
    local widths = {writei8 = 1, writeu8 = 1, writei16 = 2, writeu16 = 2, writei32 = 4, writeu32 = 4}
    for _, name in _ipairs({"writei8", "writeu8", "writei16", "writeu16", "writei32", "writeu32", "writef32", "writef64", "writestring", "fill"}) do
        _G.buffer[name] = function(b, ...)
            local nb = get_buffer(b)
            local args = _pack(...)
            local offset = args[1]
            local width = widths[name]
            local groupable = width ~= nil and args.n == 2
                and _type(offset) == "number" and offset == math.floor(offset)
                and _type(args[2]) == "number"
            local pending = st._pending_u32
            if pending and (not groupable or pending.buffer ~= b or pending.kind ~= name
                or pending.next_offset ~= offset or pending.ind ~= st.ind) then
                flush_buffer_trace()
                pending = nil
            end
            -- Native validation happens for every write, even batched ones.
            native[name](nb, _unpack(args, 1, args.n))
            if groupable then
                if not pending then
                    pending = {buffer = b, name = ser(b), kind = name, width = width, offset = offset,
                        next_offset = offset, ind = st.ind, bytes = {}, values = {}}
                    st._pending_u32 = pending
                    st._flush_buffer_trace = flush_buffer_trace
                end
                table.insert(pending.bytes, native.readstring(nb, offset, width))
                table.insert(pending.values, args[2])
                pending.next_offset = offset + width
                if #pending.bytes >= 256 then flush_buffer_trace() end
            else
                local recorded = { ser(b) }
                for i = 1, args.n do table.insert(recorded, ser(args[i])) end
                out("buffer." .. name .. "(" .. table.concat(recorded, ", ") .. ")")
            end
        end
    end
    -- Bit-level APIs exist on newer Luau runtimes; delegate where available.
    if _type(native.readbits) == "function" then
        _G.buffer.readbits = function(b, ...) return native.readbits(get_buffer(b), ...) end
    end
    if _type(native.writebits) == "function" then
        _G.buffer.writebits = function(b, ...)
            local nb = get_buffer(b)
            local args = _pack(...)
            native.writebits(nb, _unpack(args, 1, args.n))
            local recorded = {ser(b)}
            for i = 1, args.n do table.insert(recorded, ser(args[i])) end
            out("buffer.writebits(" .. table.concat(recorded, ", ") .. ")")
        end
    end
    _G.buffer.copy = function(target, targetOffset, source, sourceOffset, count)
        local dst = get_buffer(target)
        local src = target == source and dst or get_buffer(source)
        native.copy(dst, targetOffset, src, sourceOffset, count)
        local recorded = { ser(target), ser(targetOffset), ser(source) }
        if sourceOffset ~= nil or count ~= nil then table.insert(recorded, ser(sourceOffset)) end
        if count ~= nil then table.insert(recorded, ser(count)) end
        out("buffer.copy(" .. table.concat(recorded, ", ") .. ")")
    end
end
local function decode_b91(enc)
    local cs =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!#$%&()*+,./:;<=>?@[]^_`{|}~\"' "
    local dec = {}
    for i = 1, #cs do
        dec[cs:sub(i, i)] = i - 1
    end
    local res = {}
    local b = 0
    local n = 0
    local v = -1
    for i = 1, #enc do
        local ch = enc:sub(i, i)
        local val = dec[ch]
        if val ~= nil then
            if v == -1 then
                v = val
            else
                v = v + val * 91
                local lo = v % 8192
                local bits = lo > 88 and 13 or 14
                b = b + v * (2 ^ n)
                n = n + bits
                while n >= 8 do
                    table.insert(res, string.char(b % 256))
                    b = math.floor(b / 256)
                    n = n - 8
                end
                v = -1
            end
        end
    end
    if v ~= -1 then
        b = b + v * (2 ^ n)
        n = n + 13
        while n >= 8 do
            table.insert(res, string.char(b % 256))
            b = math.floor(b / 256)
            n = n - 8
        end
    end
    return table.concat(res)
end
local function pull_junkie(code)
    local chunks = {}
    for ch in code:gmatch("%[=%[(.-)%]=%]") do
        table.insert(chunks, ch)
    end
    if #chunks > 0 then
        local decoded = decode_b91(table.concat(chunks))
        if decoded and #decoded > 50 then
            return decoded
        end
    end
    return nil
end
loadstring = function(code, cname)
    st._dynamic_load_seen = true
    if _type(code) == "number" then
        error("bad argument #1 to 'loadstring' (string expected, got number)", 2)
    end
    if _type(code) ~= "string" then
        local url = st.last_url
        st.last_url = nil
        _pcall_var_count = _pcall_var_count + 1
        local varName = "cat_" .. _pcall_var_count
        if url then
            out(
                string.format(
                    'local %s = loadstring(game:HttpGet("%s"))()',
                    varName,
                    url
                )
            )
        else
            out(
                string.format(
                    "local %s = loadstring(%s)()",
                    varName,
                    _tostring(code)
                )
            )
        end
        return function()
            local mock = mkpx("ModuleResult", false)
            st.reg[mock] = varName
            return mock
        end
    end

    if code == "" and st._offline_request then
        st._offline_dynamic_load = true
    end
    if code:find("%z") then
        return nil, "binary bytecode is not supported"
    end
    -- Retain unique text stages before compiling or invoking them. This does
    -- not bypass checks, execute extra branches, or assert complete recovery.
    st._stage_seen = st._stage_seen or {}
    st._stage_count = st._stage_count or 0
    st._stage_bytes = st._stage_bytes or 0
    if #code > 0 and #code <= 2 * 1024 * 1024 and st._stage_count < 8
        and st._stage_bytes + #code <= 4 * 1024 * 1024 and not st._stage_seen[code] then
        local number = st._stage_count + 1
        st._stage_seen[code] = true
        st._stage_count = number
        st._stage_bytes = st._stage_bytes + #code
        st._pending_stages = st._pending_stages or {}
        table.insert(st._pending_stages, {
            path=string.format("core/misc/stage_%03d.lua", number), source=code,
        })
    end
    local env = st._script_env or st.sandbox or _G
    -- Do not rewrite loops inside dynamically loaded source: that changes
    -- its behaviour and can silently fake the result of a protection check.
    -- No synthetic register-cap rejection here: the real compiler (Lune's
    -- Luau) already enforces its own register limit and returns the error
    -- Roblox would. Fabricating one changed scripts' behavior (a chunk that
    -- compiles fine was reported as nil + error), so hand the compile
    -- straight to _loadstr below.
    local chunk, e = _loadstr(code, cname or "loadstring", "t", env)
    if chunk and _type(chunk) == "function" then
        _pcall(_setfenv, chunk, env)
        -- Compilation is not execution. The stage is retained internally
        -- above; only effects observed when the caller runs chunk belong in
        -- the primary output. Serializing code here prepended the packed
        -- loader and falsely implied that even unused chunks were executed.
        return chunk
    end
    local err_str = _type(e) == "string" and e or (_type(chunk) == "string" and chunk or "compile error")
    -- A failed compilation has no executed source to add to the result.
    return nil, err_str
end
load = loadstring
_G.loadstring = loadstring
_G.load = loadstring
require = function(weird_input_arg)
    local gatekept_slops = {
        ffi = true,
        socket = true,
        lfs = true,
        python = true,
        jit = true
    }
    local clown_module_name = _type(weird_input_arg) == "string" and weird_input_arg or ""
    if clown_module_name:sub(1, 6) == "@lune/" then
        error("lune imports are forbidden")
    end
    if gatekept_slops[clown_module_name] then
        out(string.format("blocked require of %s", q(clown_module_name)))
        error("this module is blocked")
    end
    local ugly_ass_string = st.reg[weird_input_arg] or ser(weird_input_arg)
    local cursed_proxy_guy = mkpx("reqmod", false)
    local funky_var_dude = mkvar(cursed_proxy_guy, "mod")
    out(string.format("local %s = require(%s)", funky_var_dude, ugly_ass_string))
    return cursed_proxy_guy
end
print = function(...)
    local args = { ... }
    local parts = {}

    local function is_G_table(val)
        return val == _G or (st and (val == st._renv_G or val == st._renv or val == st._user_shared_global))
    end

    if #args == 1 and is_G_table(args[1]) then
        _print(args[1])
        out("print(_G)")
        return
    end
    -- Mirror real prints to the real console so user output is visible
    -- in the terminal (the dump keeps its own trace of every print).
    if #args > 0 and args[1] ~= nil and _type(args[1]) ~= "function" then
        _print(_unpack(args))
    end
    if
        #args == 0
        or (#args == 1 and (args[1] == nil or _type(args[1]) == "function"))
    then
        local l, line_code = get_current_script_line()
        if l and line_code then
            local inner = line_code:match("print%s*(%b())")
            if inner then
                inner = inner:sub(2, -2)
                if inner:match("%S") then
                    out(string.format("print(%s)", inner))
                    return
                end
            end
        end
    end
    for _, v in _ipairs(args) do
        if is_G_table(v) then
            table.insert(parts, "_G")
        elseif isproxy(v) then
            table.insert(parts, st.reg[v] or safestr(v))
        else
            table.insert(parts, ser(v))
        end
    end
    out(string.format("print(%s)", table.concat(parts, ", ")))
end
warn = function(...)
    local args = { ... }
    local parts = {}

    local function is_G_table(val)
        return val == _G or (st and (val == st._renv_G or val == st._renv or val == st._user_shared_global))
    end

    if
        #args == 0
        or (#args == 1 and (args[1] == nil or _type(args[1]) == "function"))
    then
        local l, line_code = get_current_script_line()
        if l and line_code then
            local inner = line_code:match("warn%s*(%b())")
            if inner then
                inner = inner:sub(2, -2)
                if inner:match("%S") then
                    out(string.format("warn(%s)", inner))
                    return
                end
            end
        end
    end
    for _, v in _ipairs(args) do
        if is_G_table(v) then
            table.insert(parts, "_G")
        else
            table.insert(parts, ser(v))
        end
    end
    out(string.format("warn(%s)", table.concat(parts, ", ")))
end
_G.loadstring = loadstring
_G.load = load
_G.require = require
_G.print = print
_G.warn = warn
getcallingscript = efuncs.getcallingscript
_G.getcallingscript = getcallingscript
_G.lune = nil
_G.lfs = nil
_G["@lune/fs"] = nil
_G["@lune/net"] = nil
_G["@lune/process"] = nil
_G["@lune/stdio"] = nil
_G["@lune/serde"] = nil
_G.firetouchinterest = firetouchinterest
_G.fireproximityprompt = fireproximityprompt
_G.fireclickdetector = fireclickdetector
_G.firesignal = firesignal
_G.replicatesignal = efuncs.replicatesignal
_G.getsignalwhitelist = efuncs.getsignalwhitelist
_G.getsignalarguments = efuncs.getsignalarguments
_G.getconnections = getconnections
_G.getconstants = efuncs.getconstants
_G.setconstant = efuncs.setconstant
_G.gethiddenproperty = gethiddenproperty
_G.sethiddenproperty = sethiddenproperty
_G.isscriptable = isscriptable
_G.setscriptable = setscriptable
_G.cloneref = cloneref
_G.compareinstances = compareinstances
_G.hookfunction = hookfunction
_G.hookmetamethod = hookmetamethod
_G.newcclosure = newcclosure
_G.clonefunction = clonefunction
_G.iscclosure = iscclosure
_G.islclosure = islclosure
_G.isexecutorclosure = isexecutorclosure
_G.firesignal = firesignal
_G.replicatesignal = replicatesignal
local catlog = {}
catlog.__index = catlog
function catlog.reset()
    if st._debug_info_proxy then env_functions[st._debug_info_proxy] = nil end
    writefile_store = {}
    hidden_props = {}
    scriptable_props = {}
    st = {
        out = {},
        ind = 0,
        reg = {},
        revreg = {},
        names = {},
        parentmap = {},
        propstore = {},
        callgraph = {},
        vartypes = {},
        strrefs = {},
        pxid = 0,
        DistributedGameTime = 0,
        cbdepth = 0,
        pending_iter = 0,
        last_url = nil,
        last_line = nil,
        rep_count = 0,
        cur_size = 0,
        lctr = 0,
        getdesc_pending = nil,
        getchldrn_pending = nil,
        limit_hit = false,
        loopctr = 0,
        cap_consts = {},
        cap_strings = {},
        sandbox = nil,
        vm_type = nil,
        t_start = os.clock(),
        cf_depth = 0,
        in_cb = false,
        cb_stack = {},
        gassigns = {},
        _genv_proxy = nil,
        virtual_time = 0,
        task_queue = {},
        services = {},
        current_namecall = "Index",
        source_lines = {},
        verbatim = false,
        var_map = {},
        spied_vars = {},
        parsed_blocks = {},
        _renv = nil,
    }
    cancelled_threads = {}
    tctr = {}
    enum_cache = {}
    game = mkpx("game", true)
    workspace = mkpx("workspace", true)
    script = mkpx("script", true)
    local script_parent = mkpx("LocalPlayer", false)
    st.propstore[script_parent] =
        { ClassName = "PlayerScripts", Name = "PlayerScripts" }
    st.reg[script_parent] = "script.Parent"
    st.parentmap[script] = script_parent
    st.parentmap[workspace] = game
    local camera = mkpx("Camera", false, workspace)
    st.propstore[camera] = {
        ClassName = "Camera",
        Name = "Camera",
        ViewportSize = Vector2.new(1920, 1080),
        FieldOfView = 70,
        CameraType = Enum.CameraType.Custom,
        NearPlaneZ = -0.1,
        CFrame = CFrame.new(0, 5, 0),
    }
    local terrain = mkpx("Terrain", false, workspace)
    st.propstore[terrain] = { ClassName = "Terrain", Name = "Terrain" }
    local baseplate = mkpx("Baseplate", false, workspace)
    st.propstore[baseplate] = { ClassName = "Part", Name = "Baseplate" }
    st.propstore[game] = {
        PlaceId = placeid,
        GameId = placeid,
        IsLoaded = true,
        ClassName = "DataModel",
        Name = "Game",
        PlaceVersion = 1,
        CreatorId = 0,
        CreatorType = Enum.CreatorType.User,
    }
    st.propstore[workspace] = {
        SimulationRadius = 1000,
        ClassName = "Workspace",
        Name = "Workspace",
        Gravity = 196.2,
        StreamingEnabled = false,
        StreamingPauseMode = Enum.StreamingPauseMode.Default,
        CurrentCamera = camera,
    }
    Enum = mkpx("Enum", true)
    local Enum_mt = _getmt(Enum)
    Enum_mt.__index = function(t, k)
        if enum_cache[k] then
            return enum_cache[k]
        end
        local eproxy = mkpx("Enum." .. k, false)
        rawset(eproxy, "__enum", true)
        local eproxy_mt = _getmt(eproxy)
        local data = enum_data[k]
        local item_cache = {}
        local function mkitem(ename)
            local entry = data and data.ByName and data.ByName[ename]
            local it = mkpx("Enum." .. k .. "." .. ename, false)
            st.reg[it] = "Enum." .. k .. "." .. ename
            rawset(it, "__enumitem", true)
            local imt = _getmt(it)
            if imt then
                imt.__tostring = function()
                    return "Enum." .. k .. "." .. ename
                end
            end
            st.propstore[it] = {
                EnumType = eproxy,
                Name = ename,
                Value = entry and entry.Value or 0,
            }
            return it
        end
        eproxy_mt.__index = function(tt, ek)
            if ek == "GetEnumItems" then
                return reg_c_func(function(self)
                    local items = {}
                    local list = (data and data.Items) or {}
                    for _, entry in ipairs(list) do
                        if not item_cache[entry.Name] then
                            item_cache[entry.Name] = mkitem(entry.Name)
                        end
                        table.insert(items, item_cache[entry.Name])
                    end
                    return items
                end)
            end
            if ek == "FromName" then
                return reg_c_func(function(self, nm)
                    local nm_s = safestr(nm)
                    if item_cache[nm_s] then
                        return item_cache[nm_s]
                    end
                    local by = data and data.ByName
                    if by and by[nm_s] then
                        item_cache[nm_s] = mkitem(nm_s)
                        return item_cache[nm_s]
                    end
                    return nil
                end)
            end
            if ek == "GetEnumItem" then
                return reg_c_func(function(self, v)
                    local list = (data and data.Items) or {}
                    local vnum = _tonumber(v)
                    for _, entry in ipairs(list) do
                        if entry.Value == vnum then
                            if not item_cache[entry.Name] then
                                item_cache[entry.Name] = mkitem(entry.Name)
                            end
                            return item_cache[entry.Name]
                        end
                    end
                    return nil
                end)
            end
            if item_cache[ek] then
                return item_cache[ek]
            end
            local item = mkpx("Enum." .. k .. "." .. ek, false)
            st.reg[item] = "Enum." .. k .. "." .. ek
            rawset(item, "__enumitem", true)
            local item_mt = _getmt(item)
            if item_mt then
                item_mt.__tostring = function()
                    return "Enum." .. k .. "." .. ek
                end
            end
            local val = 0
            local entry = data and data.ByName and data.ByName[ek]
            if entry then
                val = entry.Value
            elseif ek == "None" or ek == "User" or ek == "Custom" then
                val = 0
            else
                val = 1
            end
            st.propstore[item] = { EnumType = eproxy, Name = ek, Value = val }
            item_cache[ek] = item
            return item
        end
        eproxy_mt.__tostring = function()
            return "Enum." .. k
        end
        enum_cache[k] = eproxy
        return eproxy
    end
    Enum_mt.__tostring = function()
        return "Enum"
    end
    _G.game = game
    _G.workspace = workspace
    _G.script = script
    _G.Enum = Enum
    _G.shared = {}
    _G._VERSION = "Luau"
    _G.ypcall = pcall
    local players = mkpx("Players", false, game)
    st.propstore[players] = { ClassName = "Players", Name = "Players" }
    local localPlayer = mkpx("LocalPlayer", false, players)
    st.propstore[localPlayer] = { ClassName = "Player", Name = "LocalPlayer", UserId = 1, DisplayName = "LocalPlayer" }
    st.propstore[players].LocalPlayer = localPlayer
    local character = mkpx("Character", false, workspace)
    st.propstore[character] = { ClassName = "Model", Name = "LocalPlayer" }
    st.propstore[localPlayer].Character = character
    local animate = mkpx("Animate", false, character)
    st.propstore[animate] = { ClassName = "LocalScript", Name = "Animate", Source = "print('Animate')" }
    st.propstore[character].Animate = animate
    local humanoid = mkpx("Humanoid", false, character)
    st.propstore[humanoid] = { ClassName = "Humanoid", Name = "Humanoid" }
    local hrp = mkpx("HumanoidRootPart", false, character)
    st.propstore[hrp] = { ClassName = "Part", Name = "HumanoidRootPart", Size = Vector3.new(2, 2, 1) }
    st.propstore[character].HumanoidRootPart = hrp
    st.propstore[character].Humanoid = humanoid
    st.services["Players"] = players
end
function catlog.getout()
    return getout()
end
function catlog.save(fname)
    return saveout(fname)
end
function catlog.callgraph()
    return st.callgraph
end
function catlog.strrefs()
    return st.strrefs
end
function catlog.stats()
    local cs = 0
    for _ in _pairs(st.cap_strings) do
        cs = cs + 1
    end
    return {
        lines = #st.out,
        remotes = #st.callgraph,
        sus_strings = #st.strrefs,
        proxies = st.pxid,
        cap_strings = cs,
        gassigns = st.gassigns,
    }
end
-- Conservative static folding of literal string.char calls. Never runs the
-- input and preserves all unrelated source bytes, comments, and whitespace.
-- If the string library might be shadowed/mutated, preserve the input instead.
function catlog._decode_literal_chars(code)
    if #code > 1024 * 1024 or code:find("`", 1, true) then return code, 0 end
    local ok, tokens = _pcall(lex, code)
    if not ok or not tokens then return code, 0 end
    local significant, cursor = {}, 1
    for _, token in _ipairs(tokens) do
        local value = token.value
        local first, last = code:find(value, cursor, true)
        if not first or not code:sub(cursor, first-1):match("^%s*$") then return code, 0 end
        if token.type ~= "newline" and token.type ~= "comment" then
            table.insert(significant, {value=value, type=token.type, first=first, last=last})
        end
        cursor = last+1
    end
    if not code:sub(cursor):match("^%s*$") then return code, 0 end
    local forbidden = {getfenv=true, setfenv=true, getgenv=true, getrenv=true,
        _G=true, rawset=true, setmetatable=true, require=true, load=true}
    for i, token in _ipairs(significant) do
        if token.type == "ident" and forbidden[token.value] then return code, 0 end
        if token.type == "ident" and token.value == "string" then
            local before = significant[i-1]
            local dot, member, call = significant[i+1], significant[i+2], significant[i+3]
            if (before and (before.value == "." or before.value == ":")) or
                not dot or dot.value ~= "." or not member or member.type ~= "ident" or
                not call or call.value ~= "(" then return code, 0 end
        end
    end
    local edits = {}
    for i, token in _ipairs(significant) do
        local a,b,c = significant[i+1], significant[i+2], significant[i+3]
        if token.value == "string" and token.type == "ident" and a and a.value=="." and
            b and b.value=="char" and c and c.value=="(" then
            local j, bytes, expectNumber = i+4, {}, true
            local valid = true
            while significant[j] and significant[j].value ~= ")" do
                local t = significant[j]
                if expectNumber then
                    if t.type ~= "number" or not t.value:match("^%d+$") then valid=false; break end
                    local n = tonumber(t.value)
                    if not n or n>255 then valid=false; break end
                    table.insert(bytes, n); expectNumber=false
                else
                    if t.value ~= "," then valid=false; break end
                    expectNumber=true
                end
                j += 1
            end
            if expectNumber and #bytes>0 then valid=false end
            if not significant[j] or significant[j].value ~= ")" then valid=false end
            if valid then
                local original = code:sub(token.first, significant[j].last)
                -- Comments within a call must not be deleted by a fold.
                if not original:find("--",1,true) then
                    local chars = {}
                    for _, n in _ipairs(bytes) do table.insert(chars, string.char(n)) end
                    table.insert(edits, {first=token.first, last=significant[j].last,
                        replacement=string.format("%q",table.concat(chars))})
                end
            end
        end
    end
    if #edits==0 then return code, 0 end
    for i=#edits,1,-1 do
        local e=edits[i]
        code=code:sub(1,e.first-1)..e.replacement..code:sub(e.last+1)
    end
    -- Do not emit a transformation that cannot be compiled.
    local loaded, chunk = _pcall(_loadstr, code, "static_source_check", "t", {})
    if not loaded or not chunk then return nil, 0 end
    return code, #edits
end
-- Static decoder for a strictly matched pure XOR helper. It never evaluates
-- input code. Unknown helper shapes, reassignment or nonliteral arguments
-- are preserved unchanged, rather than guessed.
function catlog._decode_xor_literals(code)
    if #code > 1024*1024 or code:find("`",1,true) then return code, 0 end
    local ok, toks = _pcall(lex, code)
    if not ok or not toks then return code, 0 end
    local ts, cursor = {}, 1
    for _, t in _ipairs(toks) do
        local a,b = code:find(t.value,cursor,true)
        if not a or not code:sub(cursor,a-1):match("^%s*$") then return code,0 end
        if t.type ~= "newline" and t.type ~= "comment" and t.value ~= ";" then
            table.insert(ts,{value=t.value,type=t.type,first=a,last=b})
        end
        cursor=b+1
    end
    if not code:sub(cursor):match("^%s*$") then return code,0 end
    local pattern = [[
local $char = string . char local $byte = string . byte local $sub = string . sub
local $bit = bit32 or bit local $xor = $bit . bxor
local $concat = table . concat local $insert = table . insert
local function $decode ( $source , $key ) local $result = { }
for $index = 1 , # $source do
$insert ( $result , $char ( $xor ( $byte ( $sub ( $source , $index , $index + 1 ) ) ,
$byte ( $sub ( $key , 1 + ( $index % # $key ) , 1 + ( $index % # $key ) + 1 ) ) ) % 256 ) )
end return $concat ( $result ) end
]]
    local spec={};for part in pattern:gmatch("%S+") do table.insert(spec,part) end
    local vars, assigned = {}, {}
    for i, expected in _ipairs(spec) do
        local t=ts[i];if not t then return code,0 end
        if expected:sub(1,1)=="$" then
            local name=expected:sub(2)
            if t.type ~= "ident" then return code,0 end
            if vars[name] and vars[name] ~= t.value then return code,0 end
            if not vars[name] and assigned[t.value] then return code,0 end
            vars[name]=t.value;assigned[t.value]=true
        elseif t.value~=expected then return code,0 end
    end
    -- Aliases/decoder are local, and may not be reassigned, shadowed or
    -- referenced elsewhere. Decoder calls must be two literal strings.
    local counts={}
    for i,t in _ipairs(ts) do
        if t.type=="ident" then counts[t.value]=(counts[t.value] or 0)+1 end
    end
    local signatureCounts={}
    for i=1,#spec do
        local t=ts[i];if t.type=="ident" then signatureCounts[t.value]=(signatureCounts[t.value] or 0)+1 end
    end
    for _, name in _ipairs({"char","byte","sub","bit","xor","concat","insert"}) do
        local v=vars[name]
        if counts[v] ~= signatureCounts[v] then return code,0 end
    end
    local function decimal_bytes(lit)
        if lit:sub(1,1)~='"' or lit:sub(-1)~='"' then return nil end
        local bytes, i = {}, 2
        while i<#lit do
            if lit:sub(i,i)~="\\" then return nil end
            local digits=lit:sub(i+1):match("^(%d%d?%d?)")
            if not digits then return nil end
            local n=tonumber(digits)
            if n>255 then return nil end
            table.insert(bytes,n);i=i+1+#digits
        end
        return bytes
    end
    local edits={}
    for i=#spec+1,#ts do
        local t=ts[i]
        if t.type=="ident" and t.value==vars.decode then
            local before=ts[i-1]
            local op,a,comma,b,close=ts[i+1],ts[i+2],ts[i+3],ts[i+4],ts[i+5]
            if (before and (before.value=="." or before.value==":")) or
                not op or op.value~="(" or not a or a.type~="string" or
                not comma or comma.value~="," or not b or b.type~="string" or
                not close or close.value~=")" then return code,0 end
            local original=code:sub(t.first,close.last)
            if original:find("--",1,true) then return code,0 end
            local encrypted,key=decimal_bytes(a.value),decimal_bytes(b.value)
            if not encrypted or not key or #key==0 then return code,0 end
            local outbytes={}
            for j,n in _ipairs(encrypted) do
                table.insert(outbytes,string.char(_native_bit32.bxor(n,key[(j%#key)+1])%256))
            end
            table.insert(edits,{first=t.first,last=close.last,value=string.format("%q",table.concat(outbytes))})
        end
    end
    if #edits==0 then return code,0 end
    local changed=code
    for i=#edits,1,-1 do
        local e=edits[i];changed=changed:sub(1,e.first-1)..e.value..changed:sub(e.last+1)
    end
    local loaded,chunk=_pcall(_loadstr,changed,"static_xor_check","t",{})
    if not loaded or not chunk then return code,0 end
    return changed,#edits
end
-- Narrow constant-folding for the cache/keyed XOR helper shown below. Never
-- execute the loader or anything except a single validated literal chunk.
function catlog._decode_positional_xor_literals(code)
    local signature = [=[local _k4at=(1+0)
local _mp5u={}
local function _czrb(s)
local r=_mp5u[s]
if r then return r end
local n,o,p=#s,{},1
local by,ch,bx=string.byte,string.char,bit32.bxor
while p<=n do
local e=p+3999
if e>n then e=n end
local t={by(s,p,e)}
for i=1,#t do t[i]=bx(t[i],(_k4at+(p+i-2)*7)%256) end
o[#o+1]=ch(table.unpack(t))
p=e+1
end
r=table.concat(o)
_mp5u[s]=r
return r
end
]=]
    if #code > 1024*1024 or code:sub(1,#signature) ~= signature then return code,0 end
    local ok,tokens=_pcall(lex,code)
    if not ok or not tokens then return code,0 end
    local ts,cursor={},1
    for _,t in _ipairs(tokens) do
        local a,b=code:find(t.value,cursor,true)
        if not a or not code:sub(cursor,a-1):match("^%s*$") then return code,0 end
        if t.type ~= "newline" and t.type ~= "comment" then
            if t.value == "`" then return code,0 end
            table.insert(ts,{value=t.value,type=t.type,first=a,last=b})
        end
        cursor=b+1
    end
    if not code:sub(cursor):match("^%s*$") then return code,0 end
    local keyUses, cacheUses, edits = 0,0,{}
    for i,t in _ipairs(ts) do
        if t.type == "ident" and t.value == "_k4at" then keyUses+=1 end
        if t.type == "ident" and t.value == "_mp5u" then cacheUses+=1 end
        -- Reject direct rebinding or mutation of a helper dependency.
        if t.first > #signature and t.type == "ident" and
            (t.value == "string" or t.value == "table" or t.value == "bit32") then
            local before, next1, next2, next3 = ts[i-1], ts[i+1], ts[i+2], ts[i+3]
            if (before and before.value == "local") or
                (next1 and (next1.value == "=" or next1.value == "[")) or
                (next1 and next1.value == "." and next2 and next3 and next3.value == "=") then
                return code,0
            end
        end
        if t.type == "ident" and t.value == "_czrb" and t.first > #signature then
            local before=ts[i-1]
            local op,lit,close=ts[i+1],ts[i+2],ts[i+3]
            if (before and (before.value == "." or before.value == ":")) or
                not op or op.value~="(" or not lit or lit.type~="string" or
                not close or close.value~=")" then return code,0 end
            local quote=lit.value:sub(1,1)
            if (quote~='"' and quote~="'") or lit.value:sub(-1)~=quote then return code,0 end
            if code:sub(t.last+1,lit.first-1):find("--",1,true) or
                code:sub(lit.last+1,close.first-1):find("--",1,true) then return code,0 end
            -- The lexer has isolated exactly one quoted literal; the compiled
            -- chunk can only return that literal, not execute user statements.
            local parsed,fn=_pcall(_loadstr,"return "..lit.value,"literal_only","t",{})
            if not parsed or not fn then return code,0 end
            local got,bytes=_pcall(fn)
            if not got or _type(bytes)~="string" then return code,0 end
            local out={}
            for j=1,#bytes do out[j]=string.char(_native_bit32.bxor(string.byte(bytes,j),(1+(j-1)*7)%256)) end
            local escaped = {'"'}
            for _, ch in _ipairs(out) do
                local byte = string.byte(ch)
                if byte >= 32 and byte <= 126 and ch ~= '"' and ch ~= "\\" then
                    table.insert(escaped, ch)
                else
                    table.insert(escaped, string.format("\\%03d", byte))
                end
            end
            table.insert(escaped, '"')
            table.insert(edits,{first=t.first,last=close.last,value=table.concat(escaped)})
        end
    end
    if keyUses~=2 or cacheUses~=3 or #edits==0 then return code,0 end
    local out=code
    for i=#edits,1,-1 do local e=edits[i];out=out:sub(1,e.first-1)..e.value..out:sub(e.last+1) end
    local parsed,fn=_pcall(_loadstr,out,"static_positional_xor_check","t",{})
    if not parsed or not fn then return code,0 end
    return out,#edits
end
-- Safe readability improvement: split statement/table semicolons using the
-- lexer (never change a semicolon inside strings or comments).
function catlog._split_static_semicolons(code)
    if #code > 1024*1024 or code:find("`",1,true) then return code end
    local ok,tokens=_pcall(lex,code)
    if not ok or not tokens then return code end
    local positions,cursor={},1
    for _,token in _ipairs(tokens) do
        local a,b=code:find(token.value,cursor,true)
        if not a or not code:sub(cursor,a-1):match("^%s*$") then return code end
        if token.type=="punct" and token.value==";" and code:sub(b+1,b+1)~="\n" then
            table.insert(positions,b)
        end
        cursor=b+1
    end
    if not code:sub(cursor):match("^%s*$") then return code end
    local out=code
    for i=#positions,1,-1 do local p=positions[i];out=out:sub(1,p).."\n"..out:sub(p+1) end
    local parsed,chunk=_pcall(_loadstr,out,"static_format_check","t",{})
    if not parsed or not chunk then return code end
    return out
end
function catlog.dumpfile(inpath, outpath)
    catlog.reset()
    -- Save the trace produced by the sandbox, not the original input.
    st.verbatim = false
    local t_begin = os.clock()
    lz4compress = lz4compress
    lz4decompress = lz4decompress
    local code, e = readbin(inpath)
    if not code then
        print("cant read " .. inpath)
        print(e or "unknown")
        return false
    end
    -- A normal return from a known packed VM does not establish that its
    -- payload was recovered. This is a status only; never rewrite the source
    -- or remove any observed trace lines based on the signature.
    local unverified_packed_trace = code:match("^%s*%-%-%s*This script was protected by Orvyn%s*%[") ~= nil
        or code:match("^%s*%-%-%s*This file was protected using Luraph Obfuscator%s+v") ~= nil
    if code:match("ironbrew") or code:match("return%(function%(") then
        st.vm_type = "ironbrew"
    end
    if
        code:match("Junkie")
        or (code:match("b91") and code:match("loadstring%(d%(table%.concat"))
    then
        st.vm_type = "junkie"
        local dok, decoded = _pcall(pull_junkie, code)
        if dok and decoded and #decoded > 100 then
            _pcall(function()
                fs.writeFile("core/io/dumped_output.lua", decoded)
            end)
            code = decoded
            note("junkie decoded ok")
        end
    end
    st.source_lines = {}
    local start = 1
    while true do
        local pos = code:find("\n", start, true)
        if not pos then
            local last = code:sub(start)
            if last:sub(-1) == "\r" then
                last = last:sub(1, -2)
            end
            table.insert(st.source_lines, last)
            break
        end
        local line = code:sub(start, pos - 1)
        if line:sub(-1) == "\r" then
            line = line:sub(1, -2)
        end
        table.insert(st.source_lines, line)
        start = pos + 1
    end
    local ok_lex, tokens = _pcall(lex, code)
    if ok_lex and tokens then
        add_line_numbers_to_tokens(tokens, code)
        st.tokens = tokens
        st.parsed_blocks = parse_blocks(tokens)
    end
    -- Roblox's _G is a separate script-shared table, not the script's
    -- built-in/executor global environment. Ordinary writes remain visible.
    st._user_shared_global = st._user_shared_global or {}
    local senv = {
        _G = st._user_shared_global,
        _VERSION = "Luau",
        type = type,
        typeof = typeof,
        tostring = tostring,
        tonumber = tonumber,
        pairs = pairs,
        ipairs = ipairs,
        next = custom_next,
        select = _select,
        decode_b91 = decode_b91,
        pull_junkie = pull_junkie,
        unpack = _unpack,
        getmetatable = getmetatable,
        setmetatable = _setmt,
        rawget = rawget,
        rawset = rawset,
        rawequal = rawequal,
        rawlen = rawlen or function(t)
            return #t
        end,
        pcall = pcall,
        xpcall = xpcall,
        error = _err,
        assert = assert,
        math = _G.math,
        randomseed = math.randomseed,
        string = hstr,
        table = htbl,
        coroutine = hcor,
        os = _G.os,
        bit = blib,
        bit32 = _native_bit32,
        utf8 = _G.utf8,
        debug = efuncs.debug,
        buffer = _G.buffer,
        vector = _G.vector,
        Vector3 = Vector3,
        Vector2 = Vector2,
        CFrame = CFrame,
        Color3 = Color3,
        BrickColor = BrickColor,
        UDim = UDim,
        UDim2 = UDim2,
        TweenInfo = TweenInfo,
        Ray = Ray,
        Rect = Rect,
        Region3 = Region3,
        NumberRange = NumberRange,
        NumberSequence = NumberSequence,
        NumberSequenceKeypoint = NumberSequenceKeypoint,
        ColorSequence = ColorSequence,
        ColorSequenceKeypoint = ColorSequenceKeypoint,
        PhysicalProperties = PhysicalProperties,
        RaycastParams = RaycastParams,
        Random = Random,
        DateTime = DateTime,
        OverlapParams = OverlapParams,
        Font = Font,
        Vector2int16 = Vector2int16,
        Vector3int16 = Vector3int16,
        Region3int16 = Region3int16,
        ValueCurveKey = ValueCurveKey,
        FloatCurveKey = FloatCurveKey,
        RotationCurveKey = RotationCurveKey,
        CatalogSearchParams = CatalogSearchParams,
        PathWaypoint = PathWaypoint,
        Faces = Faces,
        Axes = Axes,
        SecurityCapabilities = SecurityCapabilities,
        SharedTable = SharedTable,
        game = game,
        Game = game,
        workspace = workspace,
        Workspace = workspace,
        script = script,
        Enum = Enum,
        Instance = Instance,
        shared = _G.shared,
        task = task,
        wait = wait,
        Wait = wait,
        delay = delay,
        Delay = delay,
        spawn = spawn,
        Spawn = spawn,
        tick = tick,
        time = time,
        elapsedTime = elapsedTime,
        print = print,
        warn = warn,
        loadstring = loadstring,
        load = load,
        require = require,
        newproxy = _G.newproxy,
        settings = _G.settings,
        UserSettings = _G.UserSettings,
        gcinfo = _G.gcinfo,
        collectgarbage = _G.collectgarbage,
        ypcall = pcall,
        LuaphContinue = function() end,
        all_services = all_services,
        all_events = all_events,
        all_brickcolors = all_brickcolors,
        all_creatable = all_creatable,
        all_datatypes = all_datatypes,
        all_globals = all_globals,
        all_libraries = all_libraries,
        all_enums = all_enums,
    }
    for nm, fn in _pairs(efuncs) do
        senv[nm] = fn
    end
    senv.Env = senv
    senv.Drawing = efuncs.Drawing
    senv.WebSocket = WebSocket
    senv.crypt = crypt
    senv.base64 = base64
    senv.base64_decode = base64_decode
    senv.base64_encode = base64_encode
    senv.cache = cache
    local d_proxy = {}
    for k, v in _pairs(debug) do
        if _type(v) == "function" then
            d_proxy[k] = function(...)
                local sargs = {}
                local old_ser = st._in_ser
                st._in_ser = true
                for i = 1, _select("#", ...) do
                    local a = _select(i, ...)
                    local known_name = _type(a) == "function" and env_functions[a]
                    if _type(known_name) == "string" then
                        sargs[i] = known_name
                    else
                        -- Inspecting a function must not execute it. At depth
                        -- one ser records an unobserved body instead. Evaluate
                        -- serialization once, never twice as a pcall probe.
                        local ok, repr = _pcall(ser, a, 1)
                        if ok then
                            sargs[i] = repr
                        else
                            if not st.function_body_unobserved then
                                st.function_body_unobserved = true
                                _print("FUNCTION BODY NOT OBSERVED: trace is incomplete")
                            end
                            sargs[i] = "nil"
                        end
                    end
                end
                st._in_ser = old_ser
                local call = string.format("debug.%s(%s)", k, table.concat(sargs, ", "))
                local depths = st._trace_protected_depths
                local protected = depths and depths[_cor.running() or st]
                -- A protected call that is invalid in native Luau will throw
                -- again on replay. Preserve that call but keep its protection;
                -- do not emit a bare failing call before the rest of the trace.
                local valid = true
                if protected and k == "info" then
                    valid = _pcall(dbg.info, ...)
                elseif protected and k == "traceback" then
                    valid = _pcall(_traceback, ...)
                elseif protected and (k == "getupvalue" or k == "getupvalues" or k == "setupvalue"
                    or k == "getconstant" or k == "getconstants" or k == "setconstant"
                    or k == "getproto" or k == "getprotos" or k == "setproto"
                    or k == "getstack" or k == "setstack" or k == "getlocal"
                    or k == "getlocals" or k == "setlocal" or k == "setupvaluename")
                    and _type(dbg[k]) ~= "function" then
                    valid = false
                end
                if valid then
                    out(call)
                else
                    local suffix = #sargs > 0 and (", " .. table.concat(sargs, ", ")) or ""
                    out("pcall(debug." .. k .. suffix .. ")")
                end
                return v(...)
            end
        else
            d_proxy[k] = v
        end
    end
    st._debug_info_proxy = d_proxy.info
    env_functions[d_proxy.info] = "debug.info"
    senv.debug = d_proxy
    senv.setnamecallmethod = setnamecallmethod
    senv.getreg = getreg
    senv.getregistry = getreg
    senv.replaceclosure = replaceclosure
    senv.clonereference = clonereference
    senv.fluxus = fluxus
    senv.mouse2press = efuncs.mouse2press
    senv.mouse2release = efuncs.mouse2release
    senv.replicatesignal = replicatesignal
    senv.getsignalwhitelist = getsignalwhitelist
    senv.getsignalarguments = getsignalarguments
    senv.getsignalargmuents = getsignalargmuents
    senv.setfflag = setfflag
    senv.getfflags = getfflags
    senv.getconnections = getconnections
    senv.cloneref = cloneref
    senv.getinstances = getinstances
    senv.getnilinstances = getnilinstances
    senv.fireclickdetector = fireclickdetector
    senv.gethiddenproperty = gethiddenproperty
    senv.sethiddenproperty = sethiddenproperty
    senv.lz4compress = lz4compress
    senv.lz4decompress = lz4decompress
    senv.readfile = efuncs.readfile
    senv.writefile = efuncs.writefile
    senv.isfile = efuncs.isfile
    senv.delfile = efuncs.delfile
    senv.listfiles = efuncs.listfiles
    senv.appendfile = efuncs.appendfile
    senv.makefolder = makefolder
    senv.isfolder = isfolder
    senv.delfolder = delfolder
    senv.delfile = delfile
    senv.loadfile = loadfile
    senv.dofile = dofile
    senv.writefile = writefile or efuncs.writefile
    senv.readfile = readfile or efuncs.readfile
    senv.isfile = isfile or efuncs.isfile
    senv.listfiles = listfiles or efuncs.listfiles
    senv.appendfile = appendfile or efuncs.appendfile
    senv.delfile = delfile or efuncs.delfile
    senv.makefolder = makefolder or efuncs.makefolder
    senv.isfolder = isfolder or efuncs.isfolder
    senv.delfolder = delfolder or efuncs.delfolder
    senv.getcallingscript = efuncs.getcallingscript
    senv.getconstants = efuncs.getconstants
    senv.setconstant = efuncs.setconstant
    senv.firetouchinterest = firetouchinterest
    senv.fireproximityprompt = fireproximityprompt
    senv.firesignal = firesignal
    senv.fireclickdetector = fireclickdetector
    senv.replicatesignal = efuncs.replicatesignal
    senv.lune = nil
    senv.lfs = nil
    senv["@lune/fs"] = nil
    senv["@lune/net"] = nil
    senv.setscriptable = setscriptable
    senv.isscriptable = isscriptable
    senv.hookfunction = hookfunction
    senv.hookmetamethod = hookmetamethod
    senv.newcclosure = newcclosure
    senv.clonefunction = clonefunction
    senv.iscclosure = iscclosure
    senv.islclosure = islclosure
    senv.isexecutorclosure = isexecutorclosure
    senv.checkcaller = checkcaller
    senv.getrawmetatable = getrawmetatable
    senv.setrawmetatable = setrawmetatable
    senv.getnamecallmethod = getnamecallmethod
    senv.firetouchinterest = firetouchinterest
    senv.fireproximityprompt = fireproximityprompt
    senv.fireclickdetector = fireclickdetector
    senv.firesignal = firesignal
    senv.cloneref = cloneref
    senv.compareinstances = compareinstances
    senv.lz4compress = lz4compress
    senv.lz4decompress = lz4decompress
    senv.cache = cache
    senv.Drawing = Drawing
    senv.WebSocket = WebSocket
    senv.crypt = crypt
    senv.base64 = base64
    senv.getexecutorname = getexecutorname
    senv.toclipboard = toclipboard
    senv.rconsoleprint = rconsoleprint
    senv.rconsolewarn = rconsoleprint
    senv.rconsoleerr = rconsoleprint
    senv.rconsoleclear = rconsoleclear
    senv.rconsolename = rconsolename
    senv.rconsoleinput = rconsoleinput
    senv.firesignal = firesignal
    senv.replicatesignal = replicatesignal
    senv.getscriptcallstack = getscriptcallstack
    senv.getfpscap = getfpscap
    _setmt(_G, {
        __newindex = function(t, k, v)
            if v ~= nil then
                out(string.format("_G.%s = %s", _tostring(k), ser(v)))
                rawset(t, k, v)
            end
        end,
    })
    local sbox = _setmt(senv, {
        __newindex = function(t, k, v)
            st.gassigns[k] = v
            out(string.format("_G.%s = %s", safestr(k), ser(v)))
            rawset(_G, k, v)
        end,
    })
    st.sandbox = sbox
    local ok, chunk, le = _pcall(function()
        return _loadstr(code, "script", "bt", sbox)
    end)
    if not ok or not chunk then
        if not ok then
            print("CRASH IN LOADSTR: ", chunk)
            fs.writeFile("core/misc/CRASH.txt", code)
        end
        local ok2, chunk2, le2 = _pcall(function()
            return _loadstr(code, "script", "t", sbox)
        end)
        if ok2 and chunk2 then
            chunk = chunk2
            le = nil
        else
            chunk = nil
            le = chunk2 or le2
        end
    end
    _pcall(function()
        fs.writeFile(
            "core/misc/debug_load_err.txt",
            "err: " .. (le or "unk") .. "\n\n" .. code:sub(1, 5000)
        )
    end)
    -- A script that never compiled has nothing to trace. Report the compile
    -- failure on stdout with the runner's known marker (the bot's runner
    -- turns `[*] run status:` lines into user-facing reasons), skip the
    -- coroutine run, and still write the diagnostic file above.
    if chunk == nil then
        print("[*] run status: script compilation failed")
        local errfirst = _type(le) == "string" and le:match("[^\n]+") or le
        print("load error: " .. _tostring(errfirst or "unknown"))
        return false
    end
    -- Lune's loader copies the supplied globals into the compiled chunk's
    -- actual environment. Record that table without exposing host globals.
    st._script_env = _getfenv(chunk)
    st._safe_envs = { [st._script_env] = true, [st.sandbox] = true }
    st._checkpoint_path = outpath or cfg.outfile
    st._checkpoint_time = nil
    checkpoint_trace(true)
    -- The first observation should be checkpointed even if followed by an
    -- infinite non-yielding loop before the next timer tick.
    st._checkpoint_time = nil
    st.t_start = os.clock()
    st.virtual_time = 0
    st.task_queue = {}
    cancelled_threads = {}
    local resume_args = {}
    local main_dead = false
    st._advance_physics = methods._advance_physics
    st._debris_next = methods._debris_next
    st._debris_flush = methods._debris_flush
    st._run_next = methods._rs_next
    st._run_tick = methods._rs_tick
    st._scheduler_running = true
    local ok, rerr = _xpcall(function()
        local co = _cor.create(chunk)
        if _sethook then
            local count = 0
            _sethook(co, function()
                count = count + 1
                if count > 20000000 then
                    _sethook(co, nil)
                    error("TIMEOUT: Instruction limit exceeded")
                end
            end, "", 1000)
        end
        while not main_dead or #st.task_queue > 0 or methods._debris_next() ~= nil do
            if os.clock() - st.t_start > cfg.timeout then
                note("timed out after " .. cfg.timeout .. "s")
                break
            end
            if not main_dead then
                st._executing_script = true
                local res = { _cor.resume(co, _unpack(resume_args)) }
                st._executing_script = false
                local cok = res[1]
                if not cok then
                    st._script_error = true
                    local ce = res[2]
                    _print("COROUTINE ERROR:", ce)
                    if _type(ce) == "string" then
                        if ce:match("invalid utf%-8") or ce:match("binary") then
                            break
                        elseif
                            ce:match("TIMEOUT") or ce:match("DUMP_LIMIT")
                        then
                            break
                        end
                    end
                    break
                end
                if _cor.status(co) ~= "dead" then
                    local yield_type = res[2]
                    local yield_val = res[3]
                    if yield_type == "catlog_checkpoint" then
                        checkpoint_trace(false)
                        resume_args = {}
                    elseif yield_type == "catlog_http" then
                        resume_args = { perform_script_http(yield_val) }
                    elseif yield_type == "wait" then
                        local wait_dur = yield_val or 0.03
                        advance_virtual_time(wait_dur)
                        resume_args = { wait_dur, os.clock() }
                    else
                        resume_args = {}
                    end
                else
                    main_dead = true
                    while st.pending_iter and st.pending_iter > 0 do
                        st.ind = st.ind - 1
                        out("end")
                        st.pending_iter = st.pending_iter - 1
                    end
                    while st.cf_depth > 0 do
                        st.ind = st.ind - 1
                        out("end")
                        st.cf_depth = st.cf_depth - 1
                    end
                    advance_virtual_time(0)
                end
            else
                local next_time = nil
                for _, item in _ipairs(st.task_queue) do
                    if item.type == "delay" then
                        if not next_time or item.time < next_time then
                            next_time = item.time
                        end
                    end
                end
                local debris_time = methods._debris_next()
                if debris_time and (not next_time or debris_time < next_time) then next_time = debris_time end
                local has_defer = false
                for _, item in _ipairs(st.task_queue) do
                    if item.type == "defer" then
                        has_defer = true
                        break
                    end
                end
                if has_defer then
                    advance_virtual_time(0)
                elseif next_time then
                    local diff = next_time - st.virtual_time
                    advance_virtual_time(math.max(0, diff))
                else
                    break
                end
            end
        end
        st._stellar_ready = _cor.status(co) == "dead"
    end, function(er)
        return cleanpath(_tostring(er))
    end)
    st._scheduler_running = false
    -- Only after the user coroutine has ended can Lune's own network
    -- scheduler safely await the POST. A failure never becomes a fake link.
    if st._stellar_job and st._stellar_ready then
        -- Lune 0.8's network client derives its user-agent from _VERSION and
        -- panics on the sandbox value "Luau". Temporarily restore a Lune-like
        -- host version only after the script coroutine has finished.
        local host_env = _getfenv(0)
        local saved_version = host_env._VERSION
        host_env._VERSION = "Lune 0"
        local upload_ok, response = _pcall(st._stellar_job)
        host_env._VERSION = saved_version
        st._stellar_job = nil
        if upload_ok and response and response.Success then
            local json_ok, data = _pcall(serde.decode, "json", response.Body)
            if json_ok and _type(data) == "table" and _type(data.url) == "string"
                and data.url:match("^https://[^%s]+$") then
                _print("Stellar result:", data.url)
                out("print(" .. q("Stellar result: " .. data.url) .. ")")
            else
                out("print(" .. q("Stellar responded without a valid URL") .. ")")
            end
        else
            out("print(" .. q("Stellar POST failed: " .. _tostring(response and response.StatusMessage or "network error")) .. ")")
        end
    elseif st._stellar_job then
        out("print(" .. q("Stellar POST skipped because script execution did not finish") .. ")")
        st._stellar_job = nil
    end
    if not ok then
        note("terminated " .. (rerr or "unknown"))
    end
    for k, v in _pairs(st.gassigns) do
        out(string.format("_G.%s = %s", safestr(k), ser(v)))
    end
    if st._flush_buffer_trace then st._flush_buffer_trace() end
    st._checkpoint_path = nil
    local banner = "-- this file was generated by catmio | https://discord.gg/2aDSEyhcq"
    if unverified_packed_trace then
        _print("UNVERIFIED PACKED TRACE: payload completeness is not established")
    end
    -- If a loader cannot progress after a logged-but-unsent request, retain
    -- its source instead of passing a short execution trace off as its code.
    -- The diagnostic stays on stdout rather than inside the generated file.
    if st._offline_request and (st._script_error or not st._dynamic_load_seen or st._offline_dynamic_load)
        and not st._stellar_interaction and code:find("loadstring", 1, true) then
        local static, folded = catlog._decode_literal_chars(code)
        if not static then static = code end
        local xorStatic, xorFolded = catlog._decode_xor_literals(static)
        local positionalStatic, positionalFolded = catlog._decode_positional_xor_literals(xorStatic or static)
        static = positionalFolded > 0 and positionalStatic or catlog._split_static_semicolons(xorStatic or static)
        st.verbatim = true
        st.out = {banner, static}
        _print("STATIC LOADER ONLY: an HTTP request was not executed; literal strings folded:", folded + xorFolded + positionalFolded)
        return catlog.save(outpath or cfg.outfile)
    end
    table.insert(st.out, 1, banner)
    return catlog.save(outpath or cfg.outfile)
end
function catlog.dumpstring(code, outpath)
    catlog.reset()
    local chunk, e = _load(code, "str_input", "t", st.sandbox or _G)
    if not chunk then
        note("load err " .. (e or "unk"))
        return false, e
    end
    _xpcall(function()
        chunk()
    end, function() end)
    if outpath then
        return catlog.save(outpath)
    end
    return true, getout()
end
local args2 = proc.args
if args2[1] then
    local inp = args2[1]
    local outp = args2[2] or cfg.outfile
    print(string.rep("=", 52))
    print("in  " .. inp)
    print("out " .. outp)
    print("engine catlog :: studio-2026 dump")
    local ok = catlog.dumpfile(inp, outp)
    if ok then
        print("saved to " .. outp)
        local s = catlog.stats()
        print(
            string.format(
                "lines %d | remotes %d | proxies %d",
                s.lines,
                s.remotes,
                s.proxies
            )
        )
        if s.cap_strings > 0 then
            print("captured " .. s.cap_strings .. " strings")
        end
        local gc = 0
        for _ in _pairs(s.gassigns) do
            gc = gc + 1
        end
        if gc > 0 then
            print("tracked " .. gc .. " global assigns")
        end
    else
        print("failed check error output")
    end
else
    local exists = _pcall(function()
        return fs.readFile("core/io/obfuscated.lua")
    end)
    if exists then
        local ok = catlog.dumpfile("core/io/obfuscated.lua")
        if ok then
            print("saved to " .. cfg.outfile)
        end
    else
        print("no input file given")
    end
end
-- A standalone worker owns its runtime. Once the bounded virtual scheduler,
-- diagnostics and file writes have finished, native idle jobs must not keep
-- the CLI alive. Module imports still return the API without exiting.
if args2[1] then
    proc.exit(0)
end
return catlog