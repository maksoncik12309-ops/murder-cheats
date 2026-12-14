--[[
    MURDER CHEAT  v1.0
    Roblox executor script (Luau).

    Requires: executor with Drawing API for ESP.
    mousemoverel is required for the aimbot.

    Keys: INSERT  show / hide menu
          RMB     hold to aim
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local LP = Players.LocalPlayer

if type(getgenv) == "function" then
    local previous = getgenv().MurderCheat
    if type(previous) == "table" and type(previous.Unload) == "function" then
        pcall(previous.Unload)
    end
end

local DrawingLib = Drawing
local HAS_DRAWING = type(DrawingLib) == "table" and type(DrawingLib.new) == "function"
local FONT = 2
if HAS_DRAWING and DrawingLib.Fonts then
    FONT = DrawingLib.Fonts.Plex or 2
end

local moveMouse = mousemoverel
local HAS_MOUSE = type(moveMouse) == "function"

local cfg = {
    Aim = {
        Enabled = true,
        FOV = 140,
        Speed = 100,
        Smooth = 0.35,
        Part = "Head",
        Mode = "crosshair",
        Sticky = true,
        Toggle = false,
        TeamCheck = false,
        WallCheck = true,
        SkipProtected = true,
        MouseGain = 0.5,
        CrosshairOffsetX = 7,
        CrosshairOffsetY = -4,
        Prediction = 0,
        ShowFov = true,
    },
    Visual = {
        Box = true,
        UnlimitedDistance = true,
        Enabled = true,
        Corners = true,
        Arrow = true,
        Name = true,
        Distance = true,
        Health = true,
        Tracer = false,
        Dot = true,
        Skeleton = true,
        TeamColor = true,
        MaxDistance = 1500,
    },
    Misc = {
        Fullbright = false,
        Watermark = true,
    },
}

if not HAS_DRAWING then
    cfg.Visual.Enabled = false
end

local binds = {
    aim = { kind = "mouse", value = Enum.UserInputType.MouseButton2, label = "Аим" },
    menu = { kind = "key", value = Enum.KeyCode.Insert, label = "Меню" },
    esp = { kind = "key", value = Enum.KeyCode.F2, label = "ESP" },
    fullbright = { kind = "key", value = Enum.KeyCode.F3, label = "Fullbright" },
    unload = { kind = "key", value = Enum.KeyCode.End, label = "Выгрузка" },
}

local aimToggled = false
local listeningBind = nil

local Accent = Color3.fromRGB(179, 137, 255)
local AccentDark = Color3.fromRGB(84, 60, 139)
local Bg = Color3.fromRGB(11, 12, 22)
local Panel = Color3.fromRGB(19, 19, 33)
local Panel2 = Color3.fromRGB(31, 29, 46)
local Stroke = Color3.fromRGB(61, 53, 80)
local Text = Color3.fromRGB(236, 236, 242)
local Muted = Color3.fromRGB(138, 138, 154)

local connections = {}
local espCache = {}
local unloaded = false
local aimHeld = false
local watermarkFps
local hudClock
local watermark
local unload
local activationReady = false

local function bind(signal, fn)
    local connection = signal:Connect(fn)
    table.insert(connections, connection)
    return connection
end

local function addCorner(object, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = object
    return corner
end

local function addStroke(object, color, thickness, transparency)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color or Stroke
    stroke.Thickness = thickness or 1
    stroke.Transparency = transparency or 0
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = object
    return stroke
end

local function addPadding(object, left, right, top, bottom)
    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0, left or 0)
    padding.PaddingRight = UDim.new(0, right or 0)
    padding.PaddingTop = UDim.new(0, top or 0)
    padding.PaddingBottom = UDim.new(0, bottom or 0)
    padding.Parent = object
end

local function newDrawing(class, properties)
    if not HAS_DRAWING then
        return nil
    end
    local ok, object = pcall(function()
        return DrawingLib.new(class)
    end)
    if not ok or not object then
        return nil
    end
    if properties then
        for key, value in pairs(properties) do
            pcall(function()
                object[key] = value
            end)
        end
    end
    return object
end

local function removeDrawing(object)
    if object then
        pcall(function()
            object:Remove()
        end)
    end
end

local function setLine(line, fromPoint, toPoint, color, thickness, transparency)
    if not line then
        return
    end
    line.Visible = true
    line.From = fromPoint
    line.To = toPoint
    line.Color = color
    line.Thickness = thickness or 1
    line.Transparency = transparency or 1
end

local function hideLine(line)
    if line then
        line.Visible = false
    end
end

local function destroyEsp(player)
    local cache = espCache[player]
    if not cache then return end
    espCache[player] = nil
    for key, object in pairs(cache) do
        if key == "bones" then
            for _, line in pairs(object) do
                pcall(function() line.Visible = false end)
                removeDrawing(line)
            end
        else
            pcall(function() object.Visible = false end)
            removeDrawing(object)
        end
    end
end

local function getEsp(player)
    local cache = espCache[player]
    if cache then
        return cache
    end
    if not HAS_DRAWING then
        return nil
    end
    cache = {
        box = newDrawing("Square", { Thickness = 1, Filled = false, Visible = false }),
        tlH = newDrawing("Line", { Thickness = 1, Visible = false }),
        tlV = newDrawing("Line", { Thickness = 1, Visible = false }),
        trH = newDrawing("Line", { Thickness = 1, Visible = false }),
        trV = newDrawing("Line", { Thickness = 1, Visible = false }),
        blH = newDrawing("Line", { Thickness = 1, Visible = false }),
        blV = newDrawing("Line", { Thickness = 1, Visible = false }),
        brH = newDrawing("Line", { Thickness = 1, Visible = false }),
        brV = newDrawing("Line", { Thickness = 1, Visible = false }),
        arrowL = newDrawing("Line", { Thickness = 2, Visible = false }),
        arrowR = newDrawing("Line", { Thickness = 2, Visible = false }),
        name = newDrawing("Text", {
            Size = 13,
            Center = true,
            Outline = true,
            OutlineColor = Color3.new(0, 0, 0),
            Font = FONT,
            Visible = false,
        }),
        tracer = newDrawing("Line", { Thickness = 1, Visible = false }),
        hpBg = newDrawing("Square", { Filled = true, Visible = false }),
        hpFill = newDrawing("Square", { Filled = true, Visible = false }),
        dot = newDrawing("Circle", { Thickness = 1, Filled = true, Visible = false }),
        bones = {},
    }
    espCache[player] = cache
    return cache
end

local function hideEsp(cache)
    for key, object in pairs(cache) do
        if key == "bones" then
            for _, line in pairs(object) do
                pcall(function() line.Visible = false end)
            end
        else
            pcall(function() object.Visible = false end)
        end
    end
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function canSee(part, character)
    local camera = workspace.CurrentCamera
    rayParams.FilterDescendantsInstances = { LP.Character, camera }
    local result = workspace:Raycast(camera.CFrame.Position, part.Position - camera.CFrame.Position, rayParams)
    return result == nil or result.Instance:IsDescendantOf(character)
end

local R15_BONES = {
    { "Head", "UpperTorso" },
    { "UpperTorso", "LowerTorso" },
    { "LowerTorso", "LeftUpperLeg" },
    { "LeftUpperLeg", "LeftLowerLeg" },
    { "LeftLowerLeg", "LeftFoot" },
    { "LowerTorso", "RightUpperLeg" },
    { "RightUpperLeg", "RightLowerLeg" },
    { "RightLowerLeg", "RightFoot" },
    { "UpperTorso", "LeftUpperArm" },
    { "LeftUpperArm", "LeftLowerArm" },
    { "LeftLowerArm", "LeftHand" },
    { "UpperTorso", "RightUpperArm" },
    { "RightUpperArm", "RightLowerArm" },
    { "RightLowerArm", "RightHand" },
}

local R6_BONES = {
    { "Head", "Torso" },
    { "Torso", "Left Arm" },
    { "Torso", "Right Arm" },
    { "Torso", "Left Leg" },
    { "Torso", "Right Leg" },
}

local function ensureBoneLines(cache, count)
    for index = 1, count do
        if not cache.bones[index] then
            cache.bones[index] = newDrawing("Line", { Thickness = 1, Visible = false })
        end
    end
end

local function targetPart(character)
    local head = character:FindFirstChild("Head")
    if head and head:IsA("BasePart") then return head end
    return nil
end

local function viewportMouse()
    local camera = workspace.CurrentCamera
    if camera then
        local size = camera.ViewportSize
        return Vector2.new(size.X * (0.5 + cfg.Aim.CrosshairOffsetX / 100), size.Y * (0.5 + cfg.Aim.CrosshairOffsetY / 100))
    end
    return UIS:GetMouseLocation()
end

local lockedPlayer = nil

local function evaluateTarget(player, camera, mouse, maxScreenDistance)
    if player == LP then
        return nil
    end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not character or not humanoid or humanoid.Health <= 0 then
        return nil
    end

    -- ForceField is Roblox's standard visible spawn/invulnerability protection.
    if cfg.Aim.SkipProtected and character:FindFirstChildOfClass("ForceField") then
        return nil
    end

    local sameTeam = cfg.Aim.TeamCheck and player.Team and LP.Team and player.Team == LP.Team
    if sameTeam then
        return nil
    end

    local parts = {}
    local head = targetPart(character)
    if head then table.insert(parts, head) end

    local limit = maxScreenDistance or cfg.Aim.FOV
    local bestPart = nil
    local bestPoint = nil
    local bestScreenDistance = nil

    for _, part in ipairs(parts) do
        local predicted = part.Position
        local screen, onScreen = camera:WorldToViewportPoint(predicted)
        if onScreen and screen.Z > 0 then
            local point = Vector2.new(screen.X, screen.Y)
            local screenDistance = (point - mouse).Magnitude
            if screenDistance <= limit and (bestScreenDistance == nil or screenDistance < bestScreenDistance) then
                if not cfg.Aim.WallCheck or canSee(part, character) then
                    bestPart = part
                    bestPoint = point
                    bestScreenDistance = screenDistance
                end
            end
        end
    end

    if not bestPart then
        return nil
    end

    return {
        player = player,
        part = bestPart,
        screen = bestPoint,
        screenDistance = bestScreenDistance,
        worldDistance = (camera.CFrame.Position - bestPart.Position).Magnitude,
    }
end

local function getAimTarget()
    local camera = workspace.CurrentCamera
    if not camera then
        return nil
    end
    local mouse = viewportMouse()

    if cfg.Aim.Sticky and lockedPlayer then
        local locked = evaluateTarget(lockedPlayer, camera, mouse, cfg.Aim.FOV)
        if locked and locked.screenDistance <= cfg.Aim.FOV then
            return locked
        end
        lockedPlayer = nil
    end

    local best = nil
    local bestScore = math.huge

    for _, player in ipairs(Players:GetPlayers()) do
        local target = evaluateTarget(player, camera, mouse)
        if target then
            local score = cfg.Aim.Mode == "nearest" and target.worldDistance or target.screenDistance
            if score < bestScore then
                bestScore = score
                best = target
            end
        end
    end

    lockedPlayer = best and best.player or nil
    return best
end

local bodyNames = {
    "Head", "Torso", "UpperTorso", "LowerTorso",
    "Left Arm", "Right Arm", "Left Leg", "Right Leg",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
    "RightUpperLeg", "RightLowerLeg", "RightFoot"
}

local function updateEsp()
    if not HAS_DRAWING then
        return
    end
    local camera = workspace.CurrentCamera
    if not camera then
        return
    end
    local viewport = camera.ViewportSize

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LP then
            local character = player.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local cache = espCache[player]
            local visible = false
            local distance = 0
            local minX, minY, maxX, maxY
            local color = Accent

            if cfg.Visual.Enabled and character and humanoid and humanoid.Health > 0 and root then
                distance = (camera.CFrame.Position - root.Position).Magnitude
                if cfg.Visual.UnlimitedDistance or distance <= cfg.Visual.MaxDistance then
                    minX, minY = math.huge, math.huge
                    maxX, maxY = -math.huge, -math.huge
                    local any = false
                    local rootScreen, rootVisible = camera:WorldToViewportPoint(root.Position)
                    if rootScreen.Z > 0 and rootVisible then
                        for _, partName in ipairs(bodyNames) do
                            local part = character:FindFirstChild(partName)
                            if part and part:IsA("BasePart") then
                                local cf, size = part.CFrame, part.Size
                                for xi = -0.5, 0.5, 1 do
                                    for yi = -0.5, 0.5, 1 do
                                        for zi = -0.5, 0.5, 1 do
                                            local point = camera:WorldToViewportPoint(cf * Vector3.new(size.X * xi, size.Y * yi, size.Z * zi))
                                            if point.Z > 0.1 then
                                                any = true
                                                minX = math.min(minX, math.clamp(point.X, 0, viewport.X))
                                                minY = math.min(minY, math.clamp(point.Y, 0, viewport.Y))
                                                maxX = math.max(maxX, math.clamp(point.X, 0, viewport.X))
                                                maxY = math.max(maxY, math.clamp(point.Y, 0, viewport.Y))
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end

                    if any and maxX - minX >= 2 and maxY - minY >= 2 then
                        visible = true
                        color = (cfg.Visual.TeamColor and player.Team) and player.TeamColor.Color or Accent
                    end
                end
            end

            if visible then
                cache = getEsp(player)
            end

            if not cache then
                -- nothing to update
            elseif not visible then
                hideEsp(cache)
            else
                local width = maxX - minX
                local height = maxY - minY
                local centerX = minX + width * 0.5
                local head = character:FindFirstChild("Head")

                if cache.box then
                    cache.box.Visible = cfg.Visual.Box
                    if cfg.Visual.Box then
                        cache.box.Position = Vector2.new(minX, minY)
                        cache.box.Size = Vector2.new(width, height)
                        cache.box.Color = color
                        cache.box.Thickness = 1
                        cache.box.Transparency = 0.70
                    end
                end

                if cfg.Visual.Corners then
                    local cornerLength = math.clamp(math.min(width, height) * 0.24, 5, 15)
                    setLine(cache.tlH, Vector2.new(minX, minY), Vector2.new(minX + cornerLength, minY), color, 1)
                    setLine(cache.tlV, Vector2.new(minX, minY), Vector2.new(minX, minY + cornerLength), color, 1)
                    setLine(cache.trH, Vector2.new(maxX - cornerLength, minY), Vector2.new(maxX, minY), color, 1)
                    setLine(cache.trV, Vector2.new(maxX, minY), Vector2.new(maxX, minY + cornerLength), color, 1)
                    setLine(cache.blH, Vector2.new(minX, maxY), Vector2.new(minX + cornerLength, maxY), color, 1)
                    setLine(cache.blV, Vector2.new(minX, maxY - cornerLength), Vector2.new(minX, maxY), color, 1)
                    setLine(cache.brH, Vector2.new(maxX - cornerLength, maxY), Vector2.new(maxX, maxY), color, 1)
                    setLine(cache.brV, Vector2.new(maxX, maxY - cornerLength), Vector2.new(maxX, maxY), color, 1)
                else
                    hideLine(cache.tlH)
                    hideLine(cache.tlV)
                    hideLine(cache.trH)
                    hideLine(cache.trV)
                    hideLine(cache.blH)
                    hideLine(cache.blV)
                    hideLine(cache.brH)
                    hideLine(cache.brV)
                end

                local arrowTipY = minY - 4
                if cfg.Visual.Arrow then
                    setLine(cache.arrowL, Vector2.new(centerX - 5, minY - 10), Vector2.new(centerX, arrowTipY), color, 2)
                    setLine(cache.arrowR, Vector2.new(centerX, arrowTipY), Vector2.new(centerX + 5, minY - 10), color, 2)
                else
                    hideLine(cache.arrowL)
                    hideLine(cache.arrowR)
                end

                local bonePairs = character:FindFirstChild("UpperTorso") and R15_BONES or R6_BONES
                ensureBoneLines(cache, #bonePairs)
                for index, pair in ipairs(bonePairs) do
                    local line = cache.bones[index]
                    if cfg.Visual.Skeleton then
                        local firstPart = character:FindFirstChild(pair[1])
                        local secondPart = character:FindFirstChild(pair[2])
                        if firstPart and secondPart then
                            local firstScreen, firstOnScreen = camera:WorldToViewportPoint(firstPart.Position)
                            local secondScreen, secondOnScreen = camera:WorldToViewportPoint(secondPart.Position)
                            if firstOnScreen and secondOnScreen and firstScreen.Z > 0 and secondScreen.Z > 0 then
                                setLine(
                                    line,
                                    Vector2.new(firstScreen.X, firstScreen.Y),
                                    Vector2.new(secondScreen.X, secondScreen.Y),
                                    color,
                                    1,
                                    0.55
                                )
                            else
                                hideLine(line)
                            end
                        else
                            hideLine(line)
                        end
                    else
                        hideLine(line)
                    end
                end
                for index = #bonePairs + 1, #cache.bones do
                    hideLine(cache.bones[index])
                end

                local label = ""
                if cfg.Visual.Name then
                    label = player.DisplayName
                end
                if cfg.Visual.Distance then
                    local suffix = "[" .. math.floor(distance) .. "m]"
                    label = label ~= "" and (label .. "  " .. suffix) or suffix
                end
                if cache.name then
                    cache.name.Visible = label ~= ""
                    cache.name.Text = label
                    local nameOffset = cfg.Visual.Arrow and 28 or 16
                    cache.name.Position = Vector2.new(centerX, math.max(minY - nameOffset, 1))
                    cache.name.Color = cfg.Visual.Name and color or Color3.fromRGB(225, 225, 235)
                    cache.name.Transparency = 1
                end

                if cache.hpBg and cache.hpFill then
                    local showHealth = cfg.Visual.Health
                    cache.hpBg.Visible = showHealth
                    cache.hpFill.Visible = showHealth
                    if showHealth then
                        local fraction = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
                        cache.hpBg.Position = Vector2.new(minX - 6, minY)
                        cache.hpBg.Size = Vector2.new(3, height)
                        cache.hpBg.Color = Color3.fromRGB(14, 14, 19)
                        cache.hpBg.Transparency = 1
                        cache.hpFill.Position = Vector2.new(minX - 6, maxY - height * fraction)
                        cache.hpFill.Size = Vector2.new(3, math.max(height * fraction, 1))
                        cache.hpFill.Color = Color3.fromHSV(fraction * 0.33, 0.85, 1)
                        cache.hpFill.Transparency = 1
                    end
                end

                if cache.tracer then
                    cache.tracer.Visible = cfg.Visual.Tracer
                    cache.tracer.From = Vector2.new(viewport.X * 0.5, viewport.Y)
                    cache.tracer.To = Vector2.new(centerX, maxY)
                    cache.tracer.Color = color
                    cache.tracer.Thickness = 1
                    cache.tracer.Transparency = 0.4
                end

                if cache.dot and head then
                    local headScreen, headOnScreen = camera:WorldToViewportPoint(head.Position)
                    cache.dot.Visible = cfg.Visual.Dot and headOnScreen and headScreen.Z > 0
                    if cache.dot.Visible then
                        cache.dot.Position = Vector2.new(headScreen.X, headScreen.Y)
                        cache.dot.Radius = 3
                        cache.dot.Color = color
                        cache.dot.Filled = true
                        cache.dot.Transparency = 1
                    end
                end

                if cache.name and not cfg.Visual.Name and not cfg.Visual.Distance then
                    cache.name.Visible = false
                end
            end
        else
            local cache = espCache[player]
            if cache then
                hideEsp(cache)
            end
        end
    end
end

local fovCircle = newDrawing("Circle", {
    Thickness = 1,
    Filled = false,
    NumSides = 64,
    Color = Accent,
    Transparency = 0.45,
    Visible = false,
})

local targetMark = {
    up = newDrawing("Line", { Thickness = 2, Visible = false, Color = Color3.fromRGB(255, 255, 255) }),
    down = newDrawing("Line", { Thickness = 2, Visible = false, Color = Color3.fromRGB(255, 255, 255) }),
    left = newDrawing("Line", { Thickness = 2, Visible = false, Color = Color3.fromRGB(255, 255, 255) }),
    right = newDrawing("Line", { Thickness = 2, Visible = false, Color = Color3.fromRGB(255, 255, 255) }),
}

local function updateTargetMark(target)
    local visible = target ~= nil
    for _, line in pairs(targetMark) do
        if line then
            line.Visible = visible
        end
    end
    if not target then
        return
    end
    local x = target.screen.X
    local y = target.screen.Y
    setLine(targetMark.up, Vector2.new(x, y - 11), Vector2.new(x, y - 4), Color3.fromRGB(255, 255, 255), 2)
    setLine(targetMark.down, Vector2.new(x, y + 4), Vector2.new(x, y + 11), Color3.fromRGB(255, 255, 255), 2)
    setLine(targetMark.left, Vector2.new(x - 11, y), Vector2.new(x - 4, y), Color3.fromRGB(255, 255, 255), 2)
    setLine(targetMark.right, Vector2.new(x + 4, y), Vector2.new(x + 11, y), Color3.fromRGB(255, 255, 255), 2)
end

-- Mouse-relative feedback follows the actual game camera controls.
local aimRemainder = Vector2.new(0, 0)
local aimTargetPlayer = nil
local function updateAim(deltaTime)
    local target = nil
    local active = cfg.Aim.Enabled and ((cfg.Aim.Toggle and aimToggled) or (not cfg.Aim.Toggle and aimHeld))
    if active and HAS_MOUSE and not UIS:GetFocusedTextBox() then
        target = getAimTarget()
        if target then
            if aimTargetPlayer ~= target.player then
                aimRemainder = Vector2.new(0, 0)
                aimTargetPlayer = target.player
            end
            local error = target.screen - viewportMouse()
            if error.Magnitude > 2 then
                local rate = 2 + cfg.Aim.Speed * 0.20
                local factor = 1 - math.exp(-rate * math.min(deltaTime, 0.05))
                local movement = error * factor * cfg.Aim.MouseGain + aimRemainder
                local maximum = 24
                if movement.Magnitude > maximum then movement = movement.Unit * maximum end
                local function round(n)
                    return n >= 0 and math.floor(n + 0.5) or math.ceil(n - 0.5)
                end
                local x, y = round(movement.X), round(movement.Y)
                aimRemainder = movement - Vector2.new(x, y)
                if x ~= 0 or y ~= 0 then pcall(moveMouse, x, y) end
            else
                aimRemainder = Vector2.new(0, 0)
            end
        else
            aimTargetPlayer = nil
            aimRemainder = Vector2.new(0, 0)
        end
    else
        lockedPlayer = nil
        aimTargetPlayer = nil
        aimRemainder = Vector2.new(0, 0)
    end
    updateTargetMark(target)
end

local function updateFov()
    if not fovCircle then
        return
    end
    local show = cfg.Aim.Enabled and cfg.Aim.ShowFov
    fovCircle.Visible = show
    if show then
        fovCircle.Position = viewportMouse()
        fovCircle.Radius = cfg.Aim.FOV
        fovCircle.Color = Accent
    end
end

local fullbrightOriginal = {
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime,
    FogEnd = Lighting.FogEnd,
    Ambient = Lighting.Ambient,
}

local function setFullbright(enabled)
    if enabled then
        Lighting.Brightness = 3
        Lighting.ClockTime = 14
        Lighting.FogEnd = 1000000
        Lighting.Ambient = Color3.fromRGB(180, 180, 180)
    else
        Lighting.Brightness = fullbrightOriginal.Brightness
        Lighting.ClockTime = fullbrightOriginal.ClockTime
        Lighting.FogEnd = fullbrightOriginal.FogEnd
        Lighting.Ambient = fullbrightOriginal.Ambient
    end
end

-- UI -------------------------------------------------------------------------

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MurderCheatUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 999

pcall(function()
    if type(gethui) == "function" then
        local hidden = gethui()
        if hidden then
            screenGui.Parent = hidden
            return
        end
    end
    screenGui.Parent = LP:WaitForChild("PlayerGui")
end)
if not screenGui.Parent then
    screenGui.Parent = LP:WaitForChild("PlayerGui")
end

local canvas = Instance.new("CanvasGroup")
canvas.Name = "Root"
canvas.Size = UDim2.fromOffset(570, 380)
canvas.Position = UDim2.new(0.5, -285, 0.5, -190)
canvas.BackgroundTransparency = 1
canvas.GroupTransparency = 1
canvas.Parent = screenGui
canvas.Visible = false

local uiScale = Instance.new("UIScale")
uiScale.Scale = 0.94
uiScale.Parent = canvas

local shadow = Instance.new("Frame")
shadow.Size = UDim2.new(1, 12, 1, 12)
shadow.Position = UDim2.fromOffset(-6, -6)
shadow.BackgroundColor3 = Color3.new(0, 0, 0)
shadow.BackgroundTransparency = 0.55
shadow.BorderSizePixel = 0
shadow.ZIndex = 1
shadow.Parent = canvas
addCorner(shadow, 16)

local main = Instance.new("Frame")
main.Size = UDim2.fromScale(1, 1)
main.BackgroundColor3 = Bg
main.BorderSizePixel = 0
main.ZIndex = 2
main.Parent = canvas
addCorner(main, 12)
addStroke(main, Accent, 1, 0.65)
local windowAccent = Instance.new("Frame")
windowAccent.Name = "AccentLine"
windowAccent.Size = UDim2.new(1, -40, 0, 2)
windowAccent.Position = UDim2.fromOffset(20, 0)
windowAccent.BackgroundColor3 = Accent
windowAccent.BorderSizePixel = 0
windowAccent.ZIndex = 4
windowAccent.Parent = main
addCorner(windowAccent, 1)

local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new(Color3.fromRGB(33, 27, 48), Color3.fromRGB(12, 13, 20))
gradient.Rotation = 115
gradient.Parent = main

local topbar = Instance.new("Frame")
topbar.Size = UDim2.new(1, 0, 0, 48)
topbar.BackgroundTransparency = 1
topbar.ZIndex = 3
topbar.Parent = main

local dragArea = Instance.new("Frame")
dragArea.Size = UDim2.new(1, -110, 1, 0)
dragArea.BackgroundTransparency = 1
dragArea.Active = true
dragArea.Parent = topbar

local title = Instance.new("TextLabel")
title.Size = UDim2.new(0, 320, 0, 22)
title.Position = UDim2.fromOffset(18, 6)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left
title.RichText = true
title.Text = '<font color="#B389FF">MURDER</font> <font color="#FFFFFF">CHEAT</font>'
title.Parent = dragArea

local subtitle = Instance.new("TextLabel")
subtitle.Size = UDim2.new(0, 320, 0, 14)
subtitle.Position = UDim2.fromOffset(18, 26)
subtitle.BackgroundTransparency = 1
subtitle.Font = Enum.Font.Gotham
subtitle.TextSize = 10
subtitle.TextColor3 = Muted
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Text = "PREMIUM INTERFACE   /   v2.0"
subtitle.Parent = dragArea

local function topButton(label, offsetX, color)
    local button = Instance.new("TextButton")
    button.Size = UDim2.fromOffset(28, 28)
    button.Position = UDim2.new(1, offsetX, 0, 10)
    button.BackgroundColor3 = Panel2
    button.BackgroundTransparency = 0.25
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Font = Enum.Font.GothamBold
    button.TextSize = 14
    button.TextColor3 = color or Muted
    button.Text = label
    button.ZIndex = 4
    button.Parent = topbar
    addCorner(button, 7)

    button.MouseEnter:Connect(function()
        TweenService:Create(button, TweenInfo.new(0.15), {
            BackgroundTransparency = 0,
            TextColor3 = Text,
        }):Play()
    end)
    button.MouseLeave:Connect(function()
        TweenService:Create(button, TweenInfo.new(0.15), {
            BackgroundTransparency = 0.25,
            TextColor3 = color or Muted,
        }):Play()
    end)
    return button
end

local divider = Instance.new("Frame")
divider.Size = UDim2.new(1, 0, 0, 1)
divider.Position = UDim2.fromOffset(0, 47)
divider.BackgroundColor3 = Stroke
divider.BorderSizePixel = 0
divider.ZIndex = 3
divider.Parent = main

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 134, 1, -48)
sidebar.Position = UDim2.fromOffset(0, 48)
sidebar.BackgroundColor3 = Panel
sidebar.BorderSizePixel = 0
sidebar.ZIndex = 3
sidebar.Parent = main
addPadding(sidebar, 9, 9, 10, 10)

local sideList = Instance.new("UIListLayout")
sideList.Padding = UDim.new(0, 3)
sideList.SortOrder = Enum.SortOrder.LayoutOrder
sideList.Parent = sidebar

local sideBorder = Instance.new("Frame")
sideBorder.Size = UDim2.new(0, 1, 1, -48)
sideBorder.Position = UDim2.fromOffset(133, 48)
sideBorder.BackgroundColor3 = Stroke
sideBorder.BackgroundTransparency = 0.35
sideBorder.BorderSizePixel = 0
sideBorder.ZIndex = 4
sideBorder.Parent = main

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -134, 1, -48)
content.Position = UDim2.fromOffset(134, 48)
content.BackgroundTransparency = 1
content.ClipsDescendants = true
content.ZIndex = 3
content.Parent = main

local order = 0

local function createPage()
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.fromScale(1, 1)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 2
    page.ScrollBarImageColor3 = Accent
    page.ScrollBarImageTransparency = 0.3
    page.CanvasSize = UDim2.new()
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.ScrollingDirection = Enum.ScrollingDirection.Y
    page.Visible = false
    page.ZIndex = 3
    page.Parent = content
    addPadding(page, 16, 12, 12, 14)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = page
    return page
end

local pages = {
    aim = createPage(),
    visuals = createPage(),
    misc = createPage(),
    binds = createPage(),
}

local function createSection(page, label)
    order = order + 1
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 28)
    frame.BackgroundTransparency = 1
    frame.LayoutOrder = order
    frame.Parent = page

    local text = Instance.new("TextLabel")
    text.Size = UDim2.fromScale(1, 1)
    text.BackgroundTransparency = 1
    text.Font = Enum.Font.GothamBold
    text.TextSize = 10
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.RichText = true
    text.Text = '<font color="#B389FF">//</font>  <font color="#8A8A9A">' .. label:upper() .. "</font>"
    text.Parent = frame
    return frame
end

local function createToggle(page, label, default, callback)
    order = order + 1

    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, 0, 0, 44)
    row.BackgroundColor3 = Panel2
    row.BorderSizePixel = 0
    row.AutoButtonColor = false
    row.Text = ""
    row.LayoutOrder = order
    row.Parent = page
    addCorner(row, 8)
    local rowStroke = addStroke(row, Stroke, 1, 0.45)

    local text = Instance.new("TextLabel")
    text.Size = UDim2.new(1, -62, 1, 0)
    text.Position = UDim2.fromOffset(12, 0)
    text.BackgroundTransparency = 1
    text.Font = Enum.Font.Gotham
    text.TextSize = 13
    text.TextColor3 = Text
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.TextTruncate = Enum.TextTruncate.AtEnd
    text.Text = label
    text.Parent = row

    local switch = Instance.new("Frame")
    switch.Size = UDim2.fromOffset(36, 18)
    switch.Position = UDim2.new(1, -48, 0.5, -9)
    switch.BackgroundColor3 = Color3.fromRGB(44, 44, 58)
    switch.BorderSizePixel = 0
    switch.Parent = row
    addCorner(switch, 9)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(12, 12)
    knob.Position = UDim2.fromOffset(3, 3)
    knob.BackgroundColor3 = Color3.fromRGB(232, 232, 238)
    knob.BorderSizePixel = 0
    knob.Parent = switch
    addCorner(knob, 6)

    local enabled = default

    local function set(value, silent)
        enabled = value
        TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Position = value and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3),
        }):Play()
        TweenService:Create(switch, TweenInfo.new(0.18), {
            BackgroundColor3 = value and Accent or Color3.fromRGB(44, 44, 58),
        }):Play()
        if not silent then
            callback(value)
        end
    end

    row.MouseButton1Click:Connect(function()
        set(not enabled)
    end)
    row.MouseEnter:Connect(function()
        TweenService:Create(rowStroke, TweenInfo.new(0.15), {
            Color = Accent,
            Transparency = 0.55,
        }):Play()
    end)
    row.MouseLeave:Connect(function()
        TweenService:Create(rowStroke, TweenInfo.new(0.15), {
            Color = Stroke,
            Transparency = 0.45,
        }):Play()
    end)

    set(default, true)
    return { set = set, get = function() return enabled end }
end

local function createSlider(page, label, minimum, maximum, step, default, callback)
    order = order + 1

    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 56)
    row.BackgroundColor3 = Panel2
    row.BorderSizePixel = 0
    row.LayoutOrder = order
    row.Parent = page
    addCorner(row, 8)
    addStroke(row, Stroke, 1, 0.45)

    local text = Instance.new("TextLabel")
    text.Size = UDim2.new(1, -100, 0, 18)
    text.Position = UDim2.fromOffset(12, 8)
    text.BackgroundTransparency = 1
    text.Font = Enum.Font.Gotham
    text.TextSize = 13
    text.TextColor3 = Text
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.Text = label
    text.Parent = row

    local valueLabel = Instance.new("TextLabel")
    valueLabel.Size = UDim2.new(0, 70, 0, 18)
    valueLabel.Position = UDim2.new(1, -82, 0, 8)
    valueLabel.BackgroundTransparency = 1
    valueLabel.Font = Enum.Font.GothamBold
    valueLabel.TextSize = 12
    valueLabel.TextColor3 = Accent
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    valueLabel.Parent = row

    local track = Instance.new("Frame")
    track.Size = UDim2.new(1, -24, 0, 16)
    track.Position = UDim2.fromOffset(12, 34)
    track.BackgroundTransparency = 1
    track.Active = true
    track.Parent = row

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, 0, 0, 4)
    bar.Position = UDim2.fromOffset(0, 6)
    bar.BackgroundColor3 = Color3.fromRGB(40, 40, 54)
    bar.BorderSizePixel = 0
    bar.Parent = track
    addCorner(bar, 2)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = Accent
    fill.BorderSizePixel = 0
    fill.Parent = bar
    addCorner(fill, 2)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(10, 10)
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(0, 0, 0, 8)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.Parent = track
    addCorner(knob, 5)

    local value = default
    local dragging = false

    local function format(number)
        if step >= 1 then
            return tostring(math.floor(number + 0.5))
        end
        return string.format("%.2f", number)
    end

    local function apply(number, silent)
        number = math.clamp(number, minimum, maximum)
        if step and step > 0 then
            number = math.floor((number - minimum) / step + 0.5) * step + minimum
        end
        value = math.clamp(number, minimum, maximum)
        local alpha = (maximum > minimum) and ((value - minimum) / (maximum - minimum)) or 0
        fill.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0, 8)
        valueLabel.Text = format(value)
        if not silent then
            callback(value)
        end
    end

    local function updateFromMouse()
        local mouseX = UIS:GetMouseLocation().X
        local width = math.max(track.AbsoluteSize.X, 1)
        local alpha = math.clamp((mouseX - track.AbsolutePosition.X) / width, 0, 1)
        apply(minimum + (maximum - minimum) * alpha)
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            updateFromMouse()
        end
    end)
    bind(UIS.InputChanged, function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            updateFromMouse()
        end
    end)
    bind(UIS.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)

    apply(default, true)
    return { set = apply }
end

local function createCycle(page, label, options, defaultIndex, callback)
    order = order + 1

    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, 0, 0, 42)
    row.BackgroundColor3 = Panel2
    row.BorderSizePixel = 0
    row.AutoButtonColor = false
    row.Text = ""
    row.LayoutOrder = order
    row.Parent = page
    addCorner(row, 8)
    local rowStroke = addStroke(row, Stroke, 1, 0.45)

    local text = Instance.new("TextLabel")
    text.Size = UDim2.new(1, -160, 1, 0)
    text.Position = UDim2.fromOffset(12, 0)
    text.BackgroundTransparency = 1
    text.Font = Enum.Font.Gotham
    text.TextSize = 13
    text.TextColor3 = Text
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.Text = label
    text.Parent = row

    local valueLabel = Instance.new("TextLabel")
    valueLabel.Size = UDim2.new(0, 130, 1, 0)
    valueLabel.Position = UDim2.new(1, -142, 0, 0)
    valueLabel.BackgroundTransparency = 1
    valueLabel.Font = Enum.Font.GothamBold
    valueLabel.TextSize = 12
    valueLabel.TextColor3 = Accent
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    valueLabel.Parent = row

    local index = defaultIndex or 1

    local function apply(silent)
        local option = options[index]
        valueLabel.Text = "‹ " .. option.label .. " ›"
        if not silent then
            callback(index, option)
        end
    end

    row.MouseButton1Click:Connect(function()
        index = index % #options + 1
        apply(false)
    end)
    row.MouseEnter:Connect(function()
        TweenService:Create(rowStroke, TweenInfo.new(0.15), {
            Color = Accent,
            Transparency = 0.55,
        }):Play()
    end)
    row.MouseLeave:Connect(function()
        TweenService:Create(rowStroke, TweenInfo.new(0.15), {
            Color = Stroke,
            Transparency = 0.45,
        }):Play()
    end)

    apply(true)
end

local function createButton(page, label, background, foreground, callback)
    order = order + 1

    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, 0, 0, 42)
    button.BackgroundColor3 = background
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Font = Enum.Font.GothamBold
    button.TextSize = 13
    button.TextColor3 = foreground
    button.Text = label
    button.LayoutOrder = order
    button.Parent = page
    addCorner(button, 8)

    button.MouseEnter:Connect(function()
        TweenService:Create(button, TweenInfo.new(0.15), {
            BackgroundColor3 = background:Lerp(Color3.new(1, 1, 1), 0.12),
        }):Play()
    end)
    button.MouseLeave:Connect(function()
        TweenService:Create(button, TweenInfo.new(0.15), {
            BackgroundColor3 = background,
        }):Play()
    end)
    button.MouseButton1Click:Connect(callback)
end

local function createInfo(page, label)
    order = order + 1

    local text = Instance.new("TextLabel")
    text.Size = UDim2.new(1, 0, 0, 38)
    text.BackgroundTransparency = 1
    text.Font = Enum.Font.Gotham
    text.TextSize = 11
    text.TextColor3 = Muted
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.TextYAlignment = Enum.TextYAlignment.Top
    text.TextWrapped = true
    text.Text = label
    text.LayoutOrder = order
    text.Parent = page
end

local bindRows = {}
local panelKeyLabels = {}
local refreshBindPanel

local bindOrder = { "aim", "menu", "esp", "fullbright", "unload" }

local mouseNames = {
    [Enum.UserInputType.MouseButton1] = "LMB",
    [Enum.UserInputType.MouseButton2] = "RMB",
    [Enum.UserInputType.MouseButton3] = "MMB",
}

local function bindLabel(bind)
    if not bind then
        return "—"
    end
    if bind.kind == "mouse" then
        return mouseNames[bind.value] or bind.value.Name
    end
    return bind.value.Name:upper()
end

local function createBindRow(page, key, label)
    order = order + 1

    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, 0, 0, 46)
    row.BackgroundColor3 = Panel2
    row.BorderSizePixel = 0
    row.AutoButtonColor = false
    row.Text = ""
    row.LayoutOrder = order
    row.Parent = page
    addCorner(row, 8)
    local rowStroke = addStroke(row, Stroke, 1, 0.45)

    local text = Instance.new("TextLabel")
    text.Size = UDim2.new(1, -140, 1, 0)
    text.Position = UDim2.fromOffset(12, 0)
    text.BackgroundTransparency = 1
    text.Font = Enum.Font.Gotham
    text.TextSize = 13
    text.TextColor3 = Text
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.Text = label
    text.Parent = row

    local chip = Instance.new("TextLabel")
    chip.Size = UDim2.fromOffset(110, 26)
    chip.Position = UDim2.new(1, -122, 0.5, -13)
    chip.BackgroundColor3 = Bg
    chip.BorderSizePixel = 0
    chip.Font = Enum.Font.GothamBold
    chip.TextSize = 11
    chip.TextColor3 = Accent
    chip.Text = bindLabel(binds[key])
    chip.Parent = row
    addCorner(chip, 6)
    addStroke(chip, Stroke, 1, 0.2)

    local function refresh()
        if listeningBind == key then
            chip.Text = "НАЖМИ..."
        else
            chip.Text = bindLabel(binds[key])
        end
        chip.TextColor3 = Accent
    end

    bindRows[key] = refresh

    row.MouseButton1Click:Connect(function()
        listeningBind = key
        for _, update in pairs(bindRows) do
            update()
        end
        TweenService:Create(rowStroke, TweenInfo.new(0.15), {
            Color = Accent,
            Transparency = 0.3,
        }):Play()
    end)
    row.MouseEnter:Connect(function()
        TweenService:Create(rowStroke, TweenInfo.new(0.15), {
            Color = Accent,
            Transparency = 0.55,
        }):Play()
    end)
    row.MouseLeave:Connect(function()
        TweenService:Create(rowStroke, TweenInfo.new(0.15), {
            Color = Stroke,
            Transparency = 0.45,
        }):Play()
    end)

    refresh()
end

-- AIM page -------------------------------------------------------------------

createSection(pages.aim, "Aimbot")

createToggle(pages.aim, "Включить аим", cfg.Aim.Enabled, function(value)
    cfg.Aim.Enabled = value
    if not value then
        aimToggled = false
    end
end)

createSlider(pages.aim, "FOV (пиксели)", 40, 400, 1, cfg.Aim.FOV, function(value)
    cfg.Aim.FOV = value
end)

createSlider(pages.aim, "Скорость аима", 1, 100, 1, cfg.Aim.Speed, function(value)
    cfg.Aim.Speed = value
end)

createSlider(pages.aim, "Чувствительность аима", 0.1, 2, 0.1, cfg.Aim.MouseGain, function(value)
    cfg.Aim.MouseGain = value
end)
createSlider(pages.aim, "Прицел: сдвиг X (%)", -20, 20, 0.5, cfg.Aim.CrosshairOffsetX, function(value)
    cfg.Aim.CrosshairOffsetX = value
end)
createSlider(pages.aim, "Прицел: сдвиг Y (%)", -20, 20, 0.5, cfg.Aim.CrosshairOffsetY, function(value)
    cfg.Aim.CrosshairOffsetY = value
end)
createInfo(pages.aim, "Совмести центр круга FOV с прицелом игры с помощью сдвига X и Y.")

createToggle(pages.aim, "Проверка стен", cfg.Aim.WallCheck, function(value)
    cfg.Aim.WallCheck = value
end)

createToggle(pages.aim, "Не целиться в защищённых", cfg.Aim.SkipProtected, function(value)
    cfg.Aim.SkipProtected = value
    if value then lockedPlayer = nil end
end)
createInfo(pages.aim, "Проверка защиты обнаруживает стандартный ForceField. Другие виды бессмертия могут не распознаваться.")

createInfo(pages.aim, "Удерживай назначенную кнопку: прицел в центре экрана наводится на голову.")

-- VISUALS page ---------------------------------------------------------------

createSection(pages.visuals, "ESP")

order = order + 1
local preview = Instance.new("Frame")
preview.Name = "ESPPreview"
preview.Size = UDim2.new(1, 0, 0, 180)
preview.BackgroundColor3 = Color3.fromRGB(13, 14, 23)
preview.BorderSizePixel = 0
preview.ClipsDescendants = true
preview.LayoutOrder = order
preview.Parent = pages.visuals
addCorner(preview, 10)
addStroke(preview, Stroke, 1, 0.25)
local previewTitle = Instance.new("TextLabel")
previewTitle.Size = UDim2.new(1, -20, 0, 22)
previewTitle.Position = UDim2.fromOffset(10, 5)
previewTitle.BackgroundTransparency = 1
previewTitle.Font = Enum.Font.GothamBold
previewTitle.TextSize = 10
previewTitle.TextColor3 = Muted
previewTitle.TextXAlignment = Enum.TextXAlignment.Left
previewTitle.Text = "ESP PREVIEW  /  ОБРАЗЕЦ"
previewTitle.Parent = preview
local previewBody = Instance.new("Frame")
previewBody.Size = UDim2.fromOffset(36, 40)
previewBody.Position = UDim2.new(0.5, -18, 0, 67)
previewBody.BackgroundColor3 = Color3.fromRGB(79, 105, 151)
previewBody.BorderSizePixel = 0
previewBody.Parent = preview
addCorner(previewBody, 5)
local previewHead = Instance.new("Frame")
previewHead.Size = UDim2.fromOffset(25, 25)
previewHead.Position = UDim2.new(0.5, -12, 0, 38)
previewHead.BackgroundColor3 = Color3.fromRGB(244, 202, 153)
previewHead.BorderSizePixel = 0
previewHead.Parent = preview
addCorner(previewHead, 4)
local function avatarPart(name, size, x, y, color, radius)
    local part = Instance.new("Frame")
    part.Name = name
    part.Size = UDim2.fromOffset(size[1], size[2])
    part.Position = UDim2.new(0.5, x, 0, y)
    part.BackgroundColor3 = color
    part.BorderSizePixel = 0
    part.Parent = preview
    addCorner(part, radius or 3)
    return part
end
-- A simple R6-style avatar, not a generic silhouette.
local armColor = Color3.fromRGB(79, 105, 151)
local handColor = Color3.fromRGB(244, 202, 153)
local legColor = Color3.fromRGB(47, 53, 78)
avatarPart("LeftArm", {10, 34}, -30, 68, armColor)
avatarPart("RightArm", {10, 34}, 20, 68, armColor)
avatarPart("LeftHand", {10, 7}, -30, 97, handColor, 2)
avatarPart("RightHand", {10, 7}, 20, 97, handColor, 2)
avatarPart("LeftLeg", {15, 33}, -17, 109, legColor)
avatarPart("RightLeg", {15, 33}, 2, 109, legColor)
avatarPart("Hair", {25, 7}, -12, 37, Color3.fromRGB(39, 33, 41), 3)
local face = Instance.new("TextLabel")
face.Size = UDim2.fromOffset(25, 18)
face.Position = UDim2.new(0.5, -12, 0, 45)
face.BackgroundTransparency = 1
face.Font = Enum.Font.GothamBold
face.TextSize = 12
face.TextColor3 = Color3.fromRGB(53, 43, 44)
face.Text = "•ᴗ•"
face.Parent = preview
local shirt = Instance.new("TextLabel")
shirt.Size = UDim2.fromOffset(36, 18)
shirt.Position = UDim2.new(0.5, -18, 0, 76)
shirt.BackgroundTransparency = 1
shirt.Font = Enum.Font.GothamBold
shirt.TextSize = 10
shirt.TextColor3 = Color3.fromRGB(218, 227, 247)
shirt.Text = "R"
shirt.Parent = preview
local previewBox = Instance.new("Frame")
previewBox.Size = UDim2.fromOffset(72, 112)
previewBox.Position = UDim2.new(0.5, -36, 0, 33)
previewBox.BackgroundTransparency = 1
previewBox.Parent = preview
local previewOutline = addStroke(previewBox, Accent, 1, 0.15)
local previewName = Instance.new("TextLabel")
previewName.Size = UDim2.fromOffset(170, 18)
previewName.Position = UDim2.new(0.5, -85, 0, 16)
previewName.BackgroundTransparency = 1
previewName.Font = Enum.Font.GothamBold
previewName.TextSize = 11
previewName.TextColor3 = Accent
previewName.Text = "Player  [42m]"
previewName.Parent = preview
local previewHealth = Instance.new("Frame")
previewHealth.Size = UDim2.fromOffset(3, 112)
previewHealth.Position = UDim2.new(0.5, -42, 0, 33)
previewHealth.BackgroundColor3 = Color3.fromRGB(75, 220, 143)
previewHealth.BorderSizePixel = 0
previewHealth.Parent = preview
addCorner(previewHealth, 2)
local previewDot = Instance.new("Frame")
previewDot.Size = UDim2.fromOffset(5, 5)
previewDot.Position = UDim2.new(0.5, -2, 0, 45)
previewDot.BackgroundColor3 = Accent
previewDot.BorderSizePixel = 0
previewDot.Parent = preview
addCorner(previewDot, 3)
local previewSkeleton = Instance.new("Frame")
previewSkeleton.Size = UDim2.fromOffset(2, 70)
previewSkeleton.Position = UDim2.new(0.5, -1, 0, 57)
previewSkeleton.BackgroundColor3 = Accent
previewSkeleton.BackgroundTransparency = 0.25
previewSkeleton.BorderSizePixel = 0
previewSkeleton.Parent = preview
for _, bone in ipairs({{-14,12,28,2},{-14,12,2,27},{14,12,2,27},{-12,45,24,2},{-12,45,2,24},{12,45,2,24}}) do
    local line = Instance.new("Frame")
    line.Position = UDim2.fromOffset(bone[1], bone[2])
    line.Size = UDim2.fromOffset(bone[3], bone[4])
    line.BackgroundColor3 = Accent
    line.BackgroundTransparency = 0.25
    line.BorderSizePixel = 0
    line.Parent = previewSkeleton
end
local previewCorners = Instance.new("Frame")
previewCorners.Size = UDim2.fromOffset(72, 112)
previewCorners.Position = UDim2.new(0.5, -36, 0, 33)
previewCorners.BackgroundTransparency = 1
previewCorners.Parent = preview
for _, spec in ipairs({{0,0,12,2},{0,0,2,12},{60,0,12,2},{70,0,2,12},{0,110,12,2},{0,100,2,12},{60,110,12,2},{70,100,2,12}}) do
    local line = Instance.new("Frame")
    line.Position = UDim2.fromOffset(spec[1], spec[2])
    line.Size = UDim2.fromOffset(spec[3], spec[4])
    line.BackgroundColor3 = Accent
    line.BorderSizePixel = 0
    line.Parent = previewCorners
end
local previewArrow = Instance.new("TextLabel")
previewArrow.Size = UDim2.fromOffset(30, 16)
previewArrow.Position = UDim2.new(0.5, -15, 0, 22)
previewArrow.BackgroundTransparency = 1
previewArrow.Font = Enum.Font.GothamBold
previewArrow.TextSize = 14
previewArrow.TextColor3 = Accent
previewArrow.Text = "⌄"
previewArrow.Parent = preview
local previewTracer = Instance.new("Frame")
previewTracer.Size = UDim2.fromOffset(1, 22)
previewTracer.Position = UDim2.new(0.5, 0, 0, 145)
previewTracer.BackgroundColor3 = Accent
previewTracer.BorderSizePixel = 0
previewTracer.Parent = preview
local function updateEspPreview()
    local show = cfg.Visual.Enabled
    previewCorners.Visible = show and cfg.Visual.Corners
    previewArrow.Visible = show and cfg.Visual.Arrow
    previewTracer.Visible = show and cfg.Visual.Tracer
    previewBox.Visible = show and cfg.Visual.Box
    previewHealth.Visible = show and cfg.Visual.Health
    previewDot.Visible = show and cfg.Visual.Dot
    previewSkeleton.Visible = show and cfg.Visual.Skeleton
    previewName.Visible = show and (cfg.Visual.Name or cfg.Visual.Distance)
    local n = cfg.Visual.Name and "Player" or ""
    if cfg.Visual.Distance then n = n .. (n ~= "" and "  " or "") .. "[42m]" end
    previewName.Text = n
end
updateEspPreview()

local espToggle = createToggle(pages.visuals, "Включить ESP", cfg.Visual.Enabled, function(value)
    cfg.Visual.Enabled = value and HAS_DRAWING
    if not cfg.Visual.Enabled then
        for _, cache in pairs(espCache) do hideEsp(cache) end
    end
end)

createToggle(pages.visuals, "Тонкая рамка", cfg.Visual.Box, function(value)
    cfg.Visual.Box = value
end)
createToggle(pages.visuals, "Без лимита дистанции", cfg.Visual.UnlimitedDistance, function(value)
    cfg.Visual.UnlimitedDistance = value
end)

createToggle(pages.visuals, "Уголки", cfg.Visual.Corners, function(value)
    cfg.Visual.Corners = value
end)

createToggle(pages.visuals, "Стрелка", cfg.Visual.Arrow, function(value)
    cfg.Visual.Arrow = value
end)

createToggle(pages.visuals, "Имя", cfg.Visual.Name, function(value)
    cfg.Visual.Name = value
end)

createToggle(pages.visuals, "Дистанция", cfg.Visual.Distance, function(value)
    cfg.Visual.Distance = value
end)

createToggle(pages.visuals, "Здоровье", cfg.Visual.Health, function(value)
    cfg.Visual.Health = value
end)

createToggle(pages.visuals, "Линия к цели", cfg.Visual.Tracer, function(value)
    cfg.Visual.Tracer = value
end)

createToggle(pages.visuals, "Точка на голове", cfg.Visual.Dot, function(value)
    cfg.Visual.Dot = value
end)

createToggle(pages.visuals, "Скелет", cfg.Visual.Skeleton, function(value)
    cfg.Visual.Skeleton = value
end)

createToggle(pages.visuals, "Цвет команды", cfg.Visual.TeamColor, function(value)
    cfg.Visual.TeamColor = value
end)

createSlider(pages.visuals, "Макс. дистанция", 100, 3000, 50, cfg.Visual.MaxDistance, function(value)
    cfg.Visual.MaxDistance = value
end)

createInfo(pages.visuals, "ESP работает через Drawing и виден сквозь стены.")

-- MISC page ------------------------------------------------------------------

createSection(pages.misc, "Прочее")

local fullbrightToggle = createToggle(pages.misc, "Fullbright", cfg.Misc.Fullbright, function(value)
    cfg.Misc.Fullbright = value
    setFullbright(value)
end)

createToggle(pages.misc, "Верхний HUD", cfg.Misc.Watermark, function(value)
    cfg.Misc.Watermark = value
    if watermark then
        watermark.Visible = value
    end
end)

createInfo(pages.misc, "Клавиши меняются во вкладке БИНДЫ. Панель справа показывает текущие значения.")

createInfo(pages.misc, (HAS_DRAWING and "Drawing: OK" or "Drawing: НЕТ — ESP отключён")
    .. "    "
    .. (HAS_MOUSE and "mousemoverel: OK" or "mousemoverel: НЕТ — аим не работает"))

createButton(pages.misc, "ВЫГРУЗИТЬ ЧИТ", AccentDark, Color3.fromRGB(255, 235, 240), function()
    if unload then
        unload()
    end
end)

-- BINDS page -----------------------------------------------------------------

createSection(pages.binds, "Клавиши")

createBindRow(pages.binds, "aim", "Аим")
createBindRow(pages.binds, "menu", "Меню")
createBindRow(pages.binds, "esp", "ESP")
createBindRow(pages.binds, "fullbright", "Fullbright")
createBindRow(pages.binds, "unload", "Выгрузка")

createInfo(pages.binds, "Клик по строке, затем нажми новую клавишу или кнопку мыши. Escape — отмена.")

-- Tabs -----------------------------------------------------------------------

local tabDefinitions = {
    { id = "aim", label = "АИМ" },
    { id = "visuals", label = "ВИЗУАЛ" },
    { id = "binds", label = "БИНДЫ" },
    { id = "misc", label = "ПРОЧЕЕ" },
}

local tabs = {}
local currentTab = nil
local selectTab

for index, definition in ipairs(tabDefinitions) do
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, 0, 0, 40)
    button.BackgroundColor3 = Panel2
    button.BackgroundTransparency = 1
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Font = Enum.Font.GothamBold
    button.TextSize = 11
    button.TextColor3 = Muted
    button.TextXAlignment = Enum.TextXAlignment.Left
    button.Text = "   " .. definition.label
    button.LayoutOrder = index
    button.ZIndex = 4
    button.Parent = sidebar
    addCorner(button, 7)

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(0, 2, 0, 16)
    bar.Position = UDim2.new(0, 0, 0.5, -8)
    bar.BackgroundColor3 = Accent
    bar.BackgroundTransparency = 1
    bar.BorderSizePixel = 0
    bar.ZIndex = 5
    bar.Parent = button
    addCorner(bar, 1)

    tabs[definition.id] = { button = button, bar = bar }

    button.MouseButton1Click:Connect(function()
        selectTab(definition.id)
    end)
    button.MouseEnter:Connect(function()
        if currentTab ~= definition.id then
            TweenService:Create(button, TweenInfo.new(0.15), { TextColor3 = Text }):Play()
        end
    end)
    button.MouseLeave:Connect(function()
        if currentTab ~= definition.id then
            TweenService:Create(button, TweenInfo.new(0.15), { TextColor3 = Muted }):Play()
        end
    end)
end

selectTab = function(id)
    currentTab = id
    for tabId, tab in pairs(tabs) do
        local active = tabId == id
        TweenService:Create(tab.button, TweenInfo.new(0.18), {
            TextColor3 = active and Text or Muted,
            BackgroundTransparency = active and 0.35 or 1,
        }):Play()
        TweenService:Create(tab.bar, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            BackgroundTransparency = active and 0 or 1,
        }):Play()
        pages[tabId].Visible = active
    end

    local page = pages[id]
    page.Position = UDim2.new(0, 0, 0, 7)
    TweenService:Create(page, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Position = UDim2.new(0, 0, 0, 0),
    }):Play()
end

selectTab("aim")

local quickUnload = Instance.new("TextButton")
quickUnload.Size = UDim2.new(0, 116, 0, 34)
quickUnload.Position = UDim2.new(0, 9, 1, -44)
quickUnload.BackgroundColor3 = AccentDark
quickUnload.BorderSizePixel = 0
quickUnload.AutoButtonColor = false
quickUnload.Font = Enum.Font.GothamBold
quickUnload.TextSize = 10
quickUnload.TextColor3 = Color3.fromRGB(255, 235, 240)
quickUnload.Text = "ВЫГРУЗИТЬ"
quickUnload.ZIndex = 6
quickUnload.Parent = main
addCorner(quickUnload, 8)

quickUnload.MouseEnter:Connect(function()
    TweenService:Create(quickUnload, TweenInfo.new(0.15), {
        BackgroundColor3 = AccentDark:Lerp(Color3.new(1, 1, 1), 0.15),
    }):Play()
end)
quickUnload.MouseLeave:Connect(function()
    TweenService:Create(quickUnload, TweenInfo.new(0.15), {
        BackgroundColor3 = AccentDark,
    }):Play()
end)
quickUnload.MouseButton1Click:Connect(function()
    if unload then
        unload()
    end
end)

-- Top HUD: FPS and time only, without a background.
watermark = Instance.new("Frame")
watermark.Name = "CompactHUD"
watermark.Size = UDim2.fromOffset(180, 22)
watermark.AnchorPoint = Vector2.new(0.5, 0)
watermark.Position = UDim2.new(0.5, 0, 0, 18)
watermark.BackgroundTransparency = 1
watermark.ZIndex = 20
watermark.Visible = cfg.Misc.Watermark
watermark.Parent = screenGui

watermarkFps = Instance.new("TextLabel")
watermarkFps.Size = UDim2.fromOffset(80, 22)
watermarkFps.BackgroundTransparency = 1
watermarkFps.Font = Enum.Font.GothamBold
watermarkFps.TextSize = 12
watermarkFps.TextColor3 = Text
watermarkFps.TextStrokeTransparency = 0.35
watermarkFps.TextXAlignment = Enum.TextXAlignment.Right
watermarkFps.Text = "0 FPS"
watermarkFps.ZIndex = 21
watermarkFps.Parent = watermark

local hudDot = Instance.new("TextLabel")
hudDot.Size = UDim2.fromOffset(20, 22)
hudDot.Position = UDim2.fromOffset(80, 0)
hudDot.BackgroundTransparency = 1
hudDot.Font = Enum.Font.GothamBold
hudDot.TextSize = 12
hudDot.TextColor3 = Accent
hudDot.TextStrokeTransparency = 0.35
hudDot.Text = "·"
hudDot.ZIndex = 21
hudDot.Parent = watermark

hudClock = Instance.new("TextLabel")
hudClock.Size = UDim2.fromOffset(80, 22)
hudClock.Position = UDim2.fromOffset(100, 0)
hudClock.BackgroundTransparency = 1
hudClock.Font = Enum.Font.GothamBold
hudClock.TextSize = 12
hudClock.TextColor3 = Text
hudClock.TextStrokeTransparency = 0.35
hudClock.TextXAlignment = Enum.TextXAlignment.Left
hudClock.Text = "--:--:--"
hudClock.ZIndex = 21
hudClock.Parent = watermark

-- Keybind panel --------------------------------------------------------------

local bindPanel = Instance.new("Frame")
bindPanel.Size = UDim2.fromOffset(190, 184)
bindPanel.AnchorPoint = Vector2.new(1, 0)
bindPanel.Position = UDim2.new(1, -12, 0, 44)
bindPanel.BackgroundColor3 = Color3.fromRGB(12, 12, 17)
bindPanel.BackgroundTransparency = 0.1
bindPanel.BorderSizePixel = 0
bindPanel.ZIndex = 20
bindPanel.Parent = screenGui
addCorner(bindPanel, 10)
addStroke(bindPanel, Stroke, 1, 0.2)

local bindGradient = Instance.new("UIGradient")
bindGradient.Color = ColorSequence.new(Color3.fromRGB(25, 25, 34), Color3.fromRGB(10, 10, 14))
bindGradient.Rotation = 20
bindGradient.Parent = bindPanel

local bindPanelTitle = Instance.new("TextLabel")
bindPanelTitle.Size = UDim2.new(1, -24, 0, 16)
bindPanelTitle.Position = UDim2.fromOffset(12, 8)
bindPanelTitle.BackgroundTransparency = 1
bindPanelTitle.Font = Enum.Font.GothamBold
bindPanelTitle.TextSize = 10
bindPanelTitle.TextColor3 = Accent
bindPanelTitle.TextXAlignment = Enum.TextXAlignment.Left
bindPanelTitle.Text = "БИНДЫ"
bindPanelTitle.ZIndex = 21
bindPanelTitle.Parent = bindPanel

for index, key in ipairs(bindOrder) do
    local y = 32 + (index - 1) * 28

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromOffset(86, 20)
    label.Position = UDim2.fromOffset(12, y)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.Gotham
    label.TextSize = 11
    label.TextColor3 = Muted
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Text = binds[key].label
    label.ZIndex = 21
    label.Parent = bindPanel

    local chip = Instance.new("TextLabel")
    chip.Size = UDim2.fromOffset(76, 20)
    chip.Position = UDim2.new(1, -88, 0, y - 1)
    chip.BackgroundColor3 = Panel2
    chip.BorderSizePixel = 0
    chip.Font = Enum.Font.GothamBold
    chip.TextSize = 10
    chip.TextColor3 = Accent
    chip.Text = bindLabel(binds[key])
    chip.ZIndex = 21
    chip.Parent = bindPanel
    addCorner(chip, 5)

    panelKeyLabels[key] = chip
end

refreshBindPanel = function()
    for key, chip in pairs(panelKeyLabels) do
        chip.Text = bindLabel(binds[key])
    end
end

refreshBindPanel()

-- Separate arrow remains visible when the bind panel is collapsed.
local bindPanelArrow = Instance.new("TextButton")
bindPanelArrow.Name = "BindPanelArrow"
bindPanelArrow.Size = UDim2.fromOffset(30, 30)
bindPanelArrow.AnchorPoint = Vector2.new(1, 0)
bindPanelArrow.Position = UDim2.new(1, -12, 0, 15)
bindPanelArrow.BackgroundColor3 = Panel2
bindPanelArrow.BorderSizePixel = 0
bindPanelArrow.AutoButtonColor = false
bindPanelArrow.Font = Enum.Font.GothamBold
bindPanelArrow.TextSize = 20
bindPanelArrow.TextColor3 = Text
bindPanelArrow.Text = "›"
bindPanelArrow.ZIndex = 22
bindPanelArrow.Parent = screenGui
addCorner(bindPanelArrow, 8)
addStroke(bindPanelArrow, Stroke, 1, 0.2)
bind(bindPanelArrow.MouseButton1Click, function()
    bindPanel.Visible = not bindPanel.Visible
    bindPanelArrow.Text = bindPanel.Visible and "›" or "‹"
end)

-- Menu behaviour -------------------------------------------------------------

local fullSize = UDim2.fromOffset(570, 380)
local miniSize = UDim2.fromOffset(220, 48)
local minimized = false
local menuOpen = true

local function setMinimized(value)
    minimized = value
    sidebar.Visible = not value
    content.Visible = not value
    divider.Visible = not value
    quickUnload.Visible = not value
    TweenService:Create(canvas, TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Size = value and miniSize or fullSize,
    }):Play()
end

local function setMenu(open)
    menuOpen = open
    if open then
        canvas.Visible = true
        canvas.GroupTransparency = 1
        TweenService:Create(canvas, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            GroupTransparency = 0,
        }):Play()
    else
        local tween = TweenService:Create(canvas, TweenInfo.new(0.18), { GroupTransparency = 1 })
        tween:Play()
        tween.Completed:Connect(function()
            if not menuOpen then
                canvas.Visible = false
            end
        end)
    end
end

local minimizeButton = topButton("—", -70)
minimizeButton.MouseButton1Click:Connect(function()
    setMinimized(not minimized)
    minimizeButton.Text = minimized and "▢" or "—"
end)

local closeButton = topButton("✕", -38, Accent)
closeButton.MouseButton1Click:Connect(function()
    setMenu(false)
end)

local dragging = false
local dragStart
local dragOrigin

dragArea.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        dragOrigin = canvas.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

bind(UIS.InputChanged, function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart
        canvas.Position = UDim2.new(
            dragOrigin.X.Scale,
            dragOrigin.X.Offset + delta.X,
            dragOrigin.Y.Scale,
            dragOrigin.Y.Offset + delta.Y
        )
    end
end)

-- Input ----------------------------------------------------------------------

local function matchesBind(input, bind)
    if not bind then
        return false
    end
    if bind.kind == "mouse" then
        return input.UserInputType == bind.value
    end
    return input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == bind.value
end

local function refreshBindRows()
    for _, update in pairs(bindRows) do
        update()
    end
end

bind(UIS.InputBegan, function(input, gameProcessed)
    if not activationReady then return end
    if listeningBind then
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Focus then
            return
        end
        if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
            listeningBind = nil
            refreshBindRows()
            refreshBindPanel()
            return
        end

        local newBind = nil
        if input.UserInputType == Enum.UserInputType.Keyboard then
            if input.KeyCode ~= Enum.KeyCode.Unknown then
                newBind = { kind = "key", value = input.KeyCode }
            end
        elseif input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.MouseButton2
            or input.UserInputType == Enum.UserInputType.MouseButton3 then
            newBind = { kind = "mouse", value = input.UserInputType }
        end

        if not newBind then
            return
        end

        local key = listeningBind
        local previous = binds[key]
        newBind.label = previous.label

        for otherKey, other in pairs(binds) do
            if otherKey ~= key and other.kind == newBind.kind and other.value == newBind.value then
                binds[otherKey] = { kind = previous.kind, value = previous.value, label = other.label }
            end
        end

        binds[key] = newBind
        listeningBind = nil
        if key == "aim" then
            aimHeld = false
            aimToggled = false
        end
        refreshBindRows()
        refreshBindPanel()
        return
    end

    if UIS:GetFocusedTextBox() then return end
    -- RMB may already be used by the game camera.
    if matchesBind(input, binds.aim) then
        if cfg.Aim.Toggle then aimToggled = not aimToggled else aimHeld = true end
        return
    end
    if gameProcessed then return end

    if matchesBind(input, binds.menu) then
        setMenu(not menuOpen)
    elseif matchesBind(input, binds.esp) then
        if espToggle then
            espToggle.set(not espToggle.get())
        end
    elseif matchesBind(input, binds.fullbright) then
        if fullbrightToggle then
            fullbrightToggle.set(not fullbrightToggle.get())
        end
    elseif matchesBind(input, binds.unload) then
        if unload then
            unload()
        end
    elseif matchesBind(input, binds.aim) then
        if cfg.Aim.Toggle then
            aimToggled = not aimToggled
        else
            aimHeld = true
        end
    end
end)

bind(UIS.InputEnded, function(input)
    if matchesBind(input, binds.aim) and not cfg.Aim.Toggle then
        aimHeld = false
    end
end)

bind(Players.PlayerRemoving, function(player)
    destroyEsp(player)
end)

bind(UIS.WindowFocusReleased, function()
    aimHeld = false
    aimToggled = false
end)

-- FPS + render ---------------------------------------------------------------

local frameCount = 0
local frameTime = 0
local fps = 0
local clockTime = 0

local function updateFps(deltaTime)
    frameCount = frameCount + 1
    frameTime = frameTime + deltaTime
    if frameTime >= 0.5 then
        fps = math.floor(frameCount / frameTime + 0.5)
        frameCount = 0
        frameTime = 0
        if watermarkFps then
            watermarkFps.Text = fps .. " FPS"
        end
    end
end

local function updateClock(deltaTime)
    clockTime = clockTime + deltaTime
    if clockTime >= 0.25 then
        clockTime = 0
        if hudClock then
            local ok, value = pcall(os.date, "%H:%M:%S")
            hudClock.Text = ok and value or "--:--:--"
        end
    end
end

local renderConnection = RunService.RenderStepped:Connect(function(deltaTime)
    if unloaded then
        return
    end
    if activationReady then
        updateEsp()
        updateFov()
    end
    if pages.visuals.Visible then updateEspPreview() end
    updateFps(deltaTime)
    updateClock(deltaTime)
end)
table.insert(connections, renderConnection)

-- Apply aim after Roblox's camera update, otherwise the camera can overwrite it.
local aimRenderName = "MurderCheat_Aim_AfterCamera"
RunService:BindToRenderStep(aimRenderName, Enum.RenderPriority.Camera.Value + 1, function(deltaTime)
    if not unloaded and activationReady then updateAim(deltaTime) end
end)

-- Unload ---------------------------------------------------------------------

unload = function()
    if unloaded then
        return
    end
    unloaded = true
    RunService:UnbindFromRenderStep(aimRenderName)

    for index = #connections, 1, -1 do
        pcall(function()
            connections[index]:Disconnect()
        end)
        connections[index] = nil
    end

    for player in pairs(espCache) do
        destroyEsp(player)
    end

    removeDrawing(fovCircle)
    for _, line in pairs(targetMark) do
        removeDrawing(line)
    end

    if cfg.Misc.Fullbright then
        setFullbright(false)
    end

    if screenGui then
        screenGui:Destroy()
    end

    if type(getgenv) == "function" then
        local environment = getgenv()
        if environment.MurderCheat then
            environment.MurderCheat = nil
        end
    end
end

if type(getgenv) == "function" then
    getgenv().MurderCheat = {
        Config = cfg,
        Unload = unload,
    }
end

-- Loading toast belongs to screenGui and is removed on unload.
local loadToast = Instance.new("CanvasGroup")
loadToast.Name = "LoadToast"
loadToast.Size = UDim2.fromOffset(270, 62)
loadToast.AnchorPoint = Vector2.new(1, 1)
loadToast.Position = UDim2.new(1, -20, 1, 76)
loadToast.BackgroundColor3 = Panel2
loadToast.BorderSizePixel = 0
loadToast.GroupTransparency = 1
loadToast.ZIndex = 30
loadToast.Parent = screenGui
addCorner(loadToast, 11)
addStroke(loadToast, Accent, 1, 0.35)
local toastTitle = Instance.new("TextLabel")
toastTitle.Size = UDim2.new(1, -30, 0, 24)
toastTitle.Position = UDim2.fromOffset(15, 8)
toastTitle.BackgroundTransparency = 1
toastTitle.Font = Enum.Font.GothamBold
toastTitle.TextSize = 14
toastTitle.TextColor3 = Text
toastTitle.TextXAlignment = Enum.TextXAlignment.Left
toastTitle.Text = "Cheat Load  •  ЗАГРУЗКА"
toastTitle.ZIndex = 31
toastTitle.Parent = loadToast
local toastDetail = Instance.new("TextLabel")
toastDetail.Size = UDim2.new(1, -30, 0, 18)
toastDetail.Position = UDim2.fromOffset(15, 34)
toastDetail.BackgroundTransparency = 1
toastDetail.Font = Enum.Font.Gotham
toastDetail.TextSize = 10
toastDetail.TextColor3 = Muted
toastDetail.TextXAlignment = Enum.TextXAlignment.Left
toastDetail.Text = "Включение через 5 секунд..."
toastDetail.ZIndex = 31
toastDetail.Parent = loadToast
TweenService:Create(loadToast, TweenInfo.new(0.55, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
    GroupTransparency = 0,
    Position = UDim2.new(1, -20, 1, -20),
}):Play()
local loadSound = Instance.new("Sound")
loadSound.SoundId = "rbxassetid://9118823101"
loadSound.Volume = 0.5
loadSound.Parent = screenGui
pcall(function() loadSound:Play() end)
task.delay(5, function()
    if unloaded or not screenGui or not screenGui.Parent then return end
    activationReady = true
    toastTitle.Text = "ЧИТ ВКЛЮЧЁН"
    toastDetail.Text = "Готово  ·  Insert — меню"
    pcall(function() loadSound.TimePosition = 0; loadSound:Play() end)
    task.delay(1.2, function()
        if unloaded or not loadToast or not loadToast.Parent then return end
        TweenService:Create(loadToast, TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
            GroupTransparency = 1,
            Position = UDim2.new(1, -20, 1, 76),
        }):Play()
        task.delay(0.35, function()
            if unloaded or not screenGui or not screenGui.Parent then return end
            if loadToast and loadToast.Parent then loadToast:Destroy() end
            if menuOpen then
                canvas.Visible = true
                canvas.GroupTransparency = 1
                uiScale.Scale = 0.90
                TweenService:Create(uiScale, TweenInfo.new(0.48, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
                TweenService:Create(canvas, TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {GroupTransparency = 0}):Play()
            end
        end)
    end)
end)

task.defer(function()
    TweenService:Create(uiScale, TweenInfo.new(0.35, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Scale = 1,
    }):Play()
    TweenService:Create(canvas, TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        GroupTransparency = 0,
    }):Play()
end)
