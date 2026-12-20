-- VEL_Evade_Loader.lua — AVEL build, ollie bench
-- single file, paste di executor, jalan.

local function makeEnv()
    return setmetatable({}, {__index = getfenv()})
end

local modules = {}

modules.config = function()
    return {
        checkpoints = {},
        teleport_delay = 0.15,
        evade_interval = 0.5,
        walk_speed = 16,
        detect_radius = 200,
        bypass_methods = {
            hook_heartbeat = true,
            spoof_velocity = true,
            clear_flags = true,
            metatable_guard = true,
        },
        autofarm = {
            enabled = false,
            interval = 0.4,
            max_stages = 0,
            on_stage = function(stage, total) end,
        },
        antikick = {
            enabled = true,
            reconnect_delay = 3,
            block_kick = true,
        },
        movement = {
            enabled = true,
            walk_speed = 32,
            jump_power = 80,
            hip_height = 2,
            bypass_velocity = true,
        },
        autorejoin = {
            enabled = true,
            delay = 5,
            max_attempts = 10,
            place_id = nil,
        },
        checkpoint_sort = {
            by_stage_attribute = true,
            attribute_name = "Stage",
            fallback_distance = true,
        },
    }
end

modules.checkpoint = function(cfg)
    local players = game:GetService("Players")
    local lp = players.LocalPlayer

    local function isCheckpoint(obj)
        local n = obj.Name:lower()
        return n:find("checkpoint") or n:find("check point") or n:find("flag")
            or (obj:IsA("BasePart") and obj:GetAttribute("Checkpoint") == true)
    end

    local function scanCheckpoints()
        local list = {}
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("BasePart") and isCheckpoint(d) then
                table.insert(list, d)
            end
        end
        if cfg.checkpoint_sort.by_stage_attribute then
            local attr = cfg.checkpoint_sort.attribute_name
            table.sort(list, function(a, b)
                local sa, sb = a:GetAttribute(attr), b:GetAttribute(attr)
                if sa and sb then return sa < sb end
                if sa then return true end
                if sb then return false end
                local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
                if hrp then
                    return (a.Position - hrp.Position).Magnitude
                        < (b.Position - hrp.Position).Magnitude
                end
                return false
            end)
        elseif cfg.checkpoint_sort.fallback_distance then
            local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                table.sort(list, function(a, b)
                    return (a.Position - hrp.Position).Magnitude
                        < (b.Position - hrp.Position).Magnitude
                end)
            end
        end
        return list
    end

    local function teleportTo(part)
        if not part or not part.Parent then return false end
        local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then return false end
        hrp.CFrame = CFrame.new(part.Position + Vector3.new(0, 3, 0))
        return true
    end

    local function teleportNext()
        local list = scanCheckpoints()
        if #list == 0 then
            warn("[VEL] no checkpoint found")
            return false
        end
        for _, part in ipairs(list) do
            if teleportTo(part) then
                task.wait(cfg.teleport_delay)
                local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
                if hrp then
                    firetouchinterest(hrp, part, 0)
                    firetouchinterest(hrp, part, 1)
                end
            end
        end
        return true
    end

    return { scan = scanCheckpoints, teleportTo = teleportTo, teleportNext = teleportNext }
end

modules.evade = function(cfg)
    local players = game:GetService("Players")
    local lp = players.LocalPlayer

    local function clearFlags()
        if not cfg.bypass_methods.clear_flags then return end
        pcall(function()
            for _, v in pairs(getgenv() or {}) do
                if type(v) == "table" and rawget(v, "_flags") then
                    rawset(v, "_flags", {})
                end
            end
        end)
        pcall(function()
            local char = lp.Character
            local hum = char and char:FindFirstChild("Humanoid")
            if hum and getconnections then
                for _, c in getconnections(hum.HealthChanged) do
                    if c.Function then c:Disconnect() end
                end
            end
        end)
    end

    local function hookHeartbeat()
        if not cfg.bypass_methods.hook_heartbeat then return end
        local char = lp.Character
        local hum = char and char:FindFirstChild("Humanoid")
        if not hum then return end
        pcall(function()
            local old
            old = hookfunction(hum.ChangeState, function(self, state)
                if state == Enum.HumanoidStateType.Jumping
                or state == Enum.HumanoidStateType.Freefall then
                    return old(self, Enum.HumanoidStateType.Running)
                end
                return old(self, state)
            end)
        end)
    end

    local function spoofVelocity()
        if not cfg.bypass_methods.spoof_velocity then return end
        local char = lp.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        pcall(function()
            local mt = getrawmetatable(hrp)
            if mt and setreadonly then setreadonly(mt, false) end
            local oldIndex = mt.__index
            mt.__index = function(self, k)
                if k == "Velocity" or k == "AssemblyLinearVelocity" then
                    return Vector3.new(0, 0, 0)
                end
                return oldIndex(self, k)
            end
            if setreadonly then setreadonly(mt, true) end
        end)
    end

    local function metatableGuard()
        if not cfg.bypass_methods.metatable_guard then return end
        pcall(function()
            local ac = getgenv()._anticheat or getgenv().AC
            if ac and type(ac) == "table" then
                setmetatable(ac, {
                    __index = function() return nil end,
                    __newindex = function() end,
                })
            end
        end)
    end

    local function runEvade()
        clearFlags()
        hookHeartbeat()
        spoofVelocity()
        metatableGuard()
    end

    task.spawn(function()
        while task.wait(cfg.evade_interval) do
            pcall(runEvade)
        end
    end)

    return { runEvade = runEvade }
end

modules.autofarm = function(cfg, checkpoint)
    local players = game:GetService("Players")
    local lp = players.LocalPlayer

    local running = false
    local currentStage = 0
    local totalStages = 0

    local function detectTotalStages()
        totalStages = #checkpoint.scan()
        return totalStages
    end

    local function farmStep()
        if not running then return false end
        local list = checkpoint.scan()
        if #list == 0 then return false end
        if cfg.autofarm.max_stages > 0 and currentStage >= cfg.autofarm.max_stages then
            return false
        end
        local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then return false end
        local nearest, nearestDist = nil, math.huge
        for _, part in ipairs(list) do
            local d = (part.Position - hrp.Position).Magnitude
            if d < nearestDist then nearest, nearestDist = part, d end
        end
        if not nearest then return false end
        checkpoint.teleportTo(nearest)
        task.wait(cfg.teleport_delay)
        firetouchinterest(hrp, nearest, 0)
        firetouchinterest(hrp, nearest, 1)
        currentStage += 1
        if cfg.autofarm.on_stage then
            pcall(cfg.autofarm.on_stage, currentStage, totalStages)
        end
        return true
    end

    local function start()
        if running then return end
        running = true
        detectTotalStages()
        currentStage = 0
        task.spawn(function()
            while running do
                local ok = farmStep()
                if not ok then
                    task.wait(cfg.autofarm.interval * 2)
                end
                task.wait(cfg.autofarm.interval)
            end
        end)
    end

    local function stop() running = false end
    local function status()
        return { running = running, stage = currentStage, total = totalStages }
    end

    return { start = start, stop = stop, status = status, detectTotalStages = detectTotalStages }
end

modules.antikick = function(cfg)
    local players = game:GetService("Players")
    local lp = players.LocalPlayer

    local function hookKick()
        if not cfg.antikick.block_kick then return end
        pcall(function()
            hookfunction(lp.Kick, function(self, reason)
                warn("[VEL] kick blocked:", reason)
                return nil
            end)
        end)
        pcall(function()
            for _, c in getconnections(lp.OnTeleport) do
                if c.Function then c:Disconnect() end
            end
        end)
    end

    local function reconnect()
        task.wait(cfg.antikick.reconnect_delay)
        pcall(function()
            game:GetService("TeleportService"):Teleport(game.PlaceId, lp)
        end)
    end

    local function watch()
        lp.OnTeleport:Connect(function()
            if cfg.antikick.enabled then reconnect() end
        end)
        lp.CharacterRemoving:Connect(function()
            task.wait(cfg.antikick.reconnect_delay)
            if cfg.antikick.enabled then
                pcall(function()
                    game:GetService("TeleportService"):Teleport(game.PlaceId, lp)
                end)
            end
        end)
    end

    return { hookKick = hookKick, reconnect = reconnect, watch = watch }
end

modules.speed = function(cfg)
    local players = game:GetService("Players")
    local lp = players.LocalPlayer

    local function apply()
        if not cfg.movement.enabled then return end
        local char = lp.Character or lp.CharacterAdded:Wait()
        local hum = char:WaitForChild("Humanoid")
        hum.WalkSpeed = cfg.movement.walk_speed
        hum.JumpPower = cfg.movement.jump_power
        hum.HipHeight = cfg.movement.hip_height
        hum.UseJumpPower = true
        if cfg.movement.bypass_velocity then
            pcall(function()
                local mt = getrawmetatable(hum)
                if mt and setreadonly then setreadonly(mt, false) end
                local oldIndex = mt.__index
                mt.__index = function(self, k)
                    if k == "WalkSpeed" or k == "JumpPower" then
                        return 16
                    end
                    return oldIndex(self, k)
                end
                if setreadonly then setreadonly(mt, true) end
            end)
        end
    end

    local function watch()
        lp.CharacterAdded:Connect(function()
            task.wait(0.2)
            apply()
        end)
    end

    return { apply = apply, watch = watch }
end

modules.autorejoin = function(cfg)
    local players = game:GetService("Players")
    local lp = players.LocalPlayer
    local ts = game:GetService("TeleportService")
    local attempts = 0

    local function doRejoin()
        if not cfg.autorejoin.enabled then return end
        if attempts >= cfg.autorejoin.max_attempts then
            warn("[VEL] autorejoin max attempts reached")
            return
        end
        attempts += 1
        local placeId = cfg.autorejoin.place_id or game.PlaceId
        task.wait(cfg.autorejoin.delay)
        pcall(function()
            ts:Teleport(placeId, lp)
        end)
    end

    local function watch()
        lp.OnTeleport:Connect(function() doRejoin() end)
        players.PlayerRemoving:Connect(function(p)
            if p == lp then doRejoin() end
        end)
        pcall(function()
            game:GetService("RobloxReplicatedStorage")
                .GetAttributeChangedSignal("DisconnectReason")
                :Connect(function() doRejoin() end)
        end)
    end

    return { watch = watch, doRejoin = doRejoin }
end

-- ===== boot =====
local cfg = modules.config()
local checkpoint = modules.checkpoint(cfg)
local evade = modules.evade(cfg)
local autofarm = modules.autofarm(cfg, checkpoint)
local antikick = modules.antikick(cfg)
local speed = modules.speed(cfg)
local autorejoin = modules.autorejoin(cfg)

local players = game:GetService("Players")
local lp = players.LocalPlayer

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "VEL_Evade"
gui.ResetOnSpawn = false
gui.Parent = lp:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 240, 0, 280)
frame.Position = UDim2.new(1, -260, 0, 20)
frame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
frame.BackgroundTransparency = 0.15
frame.BorderSizePixel = 0
frame.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundTransparency = 1
title.Text = "AVEL // VEL EVADE"
title.TextColor3 = Color3.fromRGB(0, 255, 180)
title.Font = Enum.Font.Code
title.TextSize = 14
title.Parent = frame

local function makeBtn(text, y, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 220, 0, 28)
    b.Position = UDim2.new(0, 10, 0, y)
    b.BackgroundColor3 = color
    b.Text = text
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.Font = Enum.Font.Code
    b.TextSize = 11
    b.Parent = frame
    return b
end

local btnTp    = makeBtn("TELEPORT CHECKPOINT", 40,  Color3.fromRGB(0, 200, 140))
local btnEvade = makeBtn("EVADE: ON",         74,  Color3.fromRGB(90, 0, 0))
local btnFarm  = makeBtn("AUTOFARM: OFF",     108, Color3.fromRGB(40, 40, 90))
local btnKick  = makeBtn("ANTIKICK: ON",      142, Color3.fromRGB(40, 40, 90))
local btnSpeed = makeBtn("SPEED: ON",         176, Color3.fromRGB(40, 40, 90))
local btnRejoin= makeBtn("AUTOREJOIN: ON",    210, Color3.fromRGB(40, 40, 90))

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, 0, 0, 40)
status.Position = UDim2.new(0, 0, 0, 242)
status.BackgroundTransparency = 1
status.Text = "idle"
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.Font = Enum.Font.Code
status.TextSize = 10
status.TextWrapped = true
status.Parent = frame

btnTp.MouseButton1Click:Connect(function()
    status.Text = "teleporting..."
    task.spawn(function()
        local ok = checkpoint.teleportNext()
        status.Text = ok and "done" or "no checkpoint"
    end)
end)

btnEvade.MouseButton1Click:Connect(function()
    if btnEvade.Text == "EVADE: ON" then
        evade.runEvade()
        btnEvade.Text = "EVADE: OFF"
        btnEvade.BackgroundColor3 = Color3.fromRGB(0, 120, 0)
    else
        btnEvade.Text = "EVADE: ON"
        btnEvade.BackgroundColor3 = Color3.fromRGB(90, 0, 0)
    end
end)

btnFarm.MouseButton1Click:Connect(function()
    if btnFarm.Text == "AUTOFARM: OFF" then
        autofarm.start()
        btnFarm.Text = "AUTOFARM: ON"
        btnFarm.BackgroundColor3 = Color3.fromRGB(0, 90, 0)
    else
        autofarm.stop()
        btnFarm.Text = "AUTOFARM: OFF"
        btnFarm.BackgroundColor3 = Color3.fromRGB(40, 40, 90)
    end
end)

btnKick.MouseButton1Click:Connect(function()
    if btnKick.Text == "ANTIKICK: ON" then
        cfg.antikick.enabled = false
        btnKick.Text = "ANTIKICK: OFF"
        btnKick.BackgroundColor3 = Color3.fromRGB(90, 0, 0)
    else
        cfg.antikick.enabled = true
        btnKick.Text = "ANTIKICK: ON"
        btnKick.BackgroundColor3 = Color3.fromRGB(40, 40, 90)
    end
end)

btnSpeed.MouseButton1Click:Connect(function()
    if btnSpeed.Text == "SPEED: ON" then
        cfg.movement.enabled = false
        btnSpeed.Text = "SPEED: OFF"
        btnSpeed.BackgroundColor3 = Color3.fromRGB(90, 0, 0)
    else
        cfg.movement.enabled = true
        speed.apply()
        btnSpeed.Text = "SPEED: ON"
        btnSpeed.BackgroundColor3 = Color3.fromRGB(40, 40, 90)
    end
end)

btnRejoin.MouseButton1Click:Connect(function()
    if btnRejoin.Text == "AUTOREJOIN: ON" then
        cfg.autorejoin.enabled = false
        btnRejoin.Text = "AUTOREJOIN: OFF"
        btnRejoin.BackgroundColor3 = Color3.fromRGB(90, 0, 0)
    else
        cfg.autorejoin.enabled = true
        btnRejoin.Text = "AUTOREJOIN: ON"
        btnRejoin.BackgroundColor3 = Color3.fromRGB(40, 40, 90)
    end
end)

task.spawn(function()
    while task.wait(0.5) do
        local s = autofarm.status()
        if s.running then
            status.Text = string.format("farm: %d/%d", s.stage, s.total)
        else
            status.Text = "idle"
        end
    end
end)

task.spawn(function()
    task.wait(0.5)
    evade.runEvade()
    antikick.hookKick()
    antikick.watch()
    speed.watch()
    speed.apply()
    autorejoin.watch()
end)

print("[VEL] loaded — AVEL build, ollie bench")