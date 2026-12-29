local function popup(text) -- on-screen notification, used only for the boss level notice
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", { Title = "LTTB HUB", Text = text, Duration = 8 })
    end)
    print("[LTTB]", text)
end
local function notify(text) print("[LTTB]", text) end -- console only
notify("Script started")

local function main()
-- Blox Fruits auto farm, Sea 1 (level 1-700). Delta build: touch menu with Auto Farm Level.
-- NOT tested in game. Every game name in CFG.Game and in the farm code is from memory: verify on your build.

local CFG = {
    Weapon = "Melee",      -- Tool.ToolTip: "Melee", "Sword", "Blox Fruit"
    Speed = 250,           -- studs/s when 200 studs or more away
    NearSpeed = 320,       -- studs/s closer than that
    AutoBuso = true,       -- turn Buso Haki on when the character does not have it
    MobDodge = true,       -- rise 20 studs while a quest mob plays an attack animation
    Height = 15,           -- as redz
    Bring = true,          -- pull mobs together; ones that take no damage are put back
    MaxBring = 8,          -- never gather or hit more than this many mobs
    BringRadius = 300,     -- around the gather spot
    SkipPlayers = false,   -- true: do not gather when another player is within 60 studs of the spot
    ClaimTime = 1.5,       -- longest wait above a far mob before pulling it
    Alternate = true,      -- take the two mob quests of the island in turn
    FarmY = 25,            -- lowest hover above a quest mob; taller mobs raise it
    AttackReach = 15,      -- start hitting this far beyond Height, uncalibrated
    FastAttack = true,     -- remote hits; names and arguments unverified on this build
    HitRange = 60,         -- studs around the target included in one hit, uncalibrated
    MaxLevel = 700,
    -- starter mob each team must NOT farm ("Trainee" is from memory)
    SkipByTeam = { Pirates = "Trainee", Marines = "Bandit" },
    AutoTeam = "Marines",  -- only used when no team is chosen yet
    AttackDelay = 0.0001,  -- as redz
    FinishBelow = 0.1,     -- health share (small red sliver) at which a mob is finished off
    LeftoverBelow = 0.3,   -- when one dies, a survivor at or below this is finished first
    ParallelHits = 16,     -- secure hits allowed in flight
    FastAttackSpeed = 350, -- 4 hit rounds per frame, above the redz slider max (300 = 3)
    -- coordinates from the redz file (CFrameQuest / CFrameMon), Pirate Village
    QuestPos = { BuggyQuest1 = Vector3.new(-1141.07483, 4.10001802, 3831.5498) },
    Game = { PlaceId = 2753915549, Remote = "CommF_", QuestModule = "Quests", GuideModule = "GuideModule" },
}

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local VU = game:GetService("VirtualUser")
local LP = Players.LocalPlayer
if not game:IsLoaded() then game.Loaded:Wait() end

local env = (getgenv and getgenv()) or _G
if env.BF_Unload then env.BF_Unload() end

local alive, enabled = true, false
local conns = {}

local status -- on-screen label, mobile has no handy console
local titleBar
local function show(msg)
    if status then status.Text = msg end
end
local lastLog
local function log(...)
    local t = {}
    for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
    local msg = table.concat(t, " ")
    if msg == lastLog then return end
    lastLog = msg
    print("[BF]", msg) show(msg)
end
local function need(v, what) if not v then error("[BF] missing: " .. what, 0) end return v end

if game.PlaceId ~= CFG.Game.PlaceId then
    warn("[BF] PlaceId " .. game.PlaceId .. " differs from expected Sea 1 id; continuing, verify")
end

---------------------------------------------------------------- GUI
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "BF_Farm", false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- the open list must cover the card below
if not pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end) then
    gui.Parent = LP:WaitForChild("PlayerGui")
end
local UIS = game:GetService("UserInputService")
local BG, CARD, ACCENT = Color3.fromRGB(32, 32, 34), Color3.fromRGB(48, 48, 52), Color3.fromRGB(96, 190, 255)
local function make(class, parent, pos, size, props)
    local o = Instance.new(class)
    o.Position, o.Size, o.BorderSizePixel, o.BackgroundColor3 = pos, size, 0, CARD
    if class == "TextLabel" or class == "TextButton" then
        o.Text, o.TextColor3, o.TextSize, o.Font = "", Color3.new(1, 1, 1), 13, Enum.Font.GothamMedium
        o.TextXAlignment = Enum.TextXAlignment.Left
    end
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = parent
    return o
end
local function round(o, r) Instance.new("UICorner", o).CornerRadius = UDim.new(0, r or 6) return o end
local U, O = UDim2.new, UDim2.fromOffset
local NORMAL, BIG = O(440, 310), O(540, 360)

local win = round(make("Frame", gui, U(0.5, -253, 0.5, -174), NORMAL,
    { BackgroundColor3 = BG, BackgroundTransparency = 0.08, ClipsDescendants = true }), 10)
Instance.new("UIScale", win).Scale = 1.15
local bar = make("TextLabel", win, O(14, 0), U(1, -120, 0, 36), { Text = "LTTB HUB", BackgroundTransparency = 1, Active = true })
bar.TextTruncate = Enum.TextTruncate.AtEnd
titleBar = bar
local function barButton(offset, text)
    return make("TextButton", win, U(1, offset, 0, 3), O(32, 30),
        { Text = text, BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16 })
end
local minBtn, maxBtn, closeBtn = barButton(-104, "-"), barButton(-70, "□"), barButton(-36, "X")
make("Frame", win, O(0, 36), U(1, 0, 0, 1))

-- square logo button: tap to show or hide the menu, hold and drag to move it
do
    local DATA = table.concat({
        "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",
    })
    local ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local function decode(text)
        local value = {}
        for i = 1, #ABC do value[ABC:sub(i, i)] = i - 1 end
        local out, buffer, bits = {}, 0, 0
        for c in text:gmatch("[%w+/]") do
            buffer, bits = buffer * 64 + value[c], bits + 6
            if bits >= 8 then
                bits = bits - 8
                out[#out + 1] = string.char(math.floor(buffer / 2 ^ bits))
                buffer = buffer % 2 ^ bits
            end
        end
        return table.concat(out)
    end

    local logo = round(make("ImageButton", gui, U(0, 14, 0.3, 0), O(56, 56),
        { BackgroundColor3 = Color3.new(0, 0, 0), AutoButtonColor = false }), 8)
    local ok, asset = pcall(function()
        local custom = getcustomasset or getsynasset
        writefile("lttb_logo.png", decode(DATA))
        return custom("lttb_logo.png")
    end)
    if ok and asset then
        logo.Image = asset
    else -- executor without writefile or getcustomasset: write the name instead
        make("TextLabel", logo, O(0, 0), U(1, 0, 1, 0), { Text = "Quốc\nDũng", TextSize = 15, Font = Enum.Font.GothamBlack,
            TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 1 })
    end

    local from, origin, dragged
    logo.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            from, origin, dragged = input.Position, logo.Position, false
            local changed
            changed = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    if from and not dragged then win.Visible = not win.Visible end
                    from = nil
                    changed:Disconnect()
                end
            end)
        end
    end)
    -- tracked through UserInputService so a fast drag does not slip off the button
    conns[#conns + 1] = UIS.InputChanged:Connect(function(input)
        if from and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local d = input.Position - from
            if dragged or d.Magnitude > 8 then
                dragged = true
                logo.Position = U(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
            end
        end
    end)
end

local tab = round(make("TextLabel", win, O(8, 46), O(120, 32), { Text = "    Main Farm" }))
-- marker of the open tab: a child of the window, so it can slide between the tabs
local marker = round(make("Frame", win, O(8, 54), O(3, 16), { BackgroundColor3 = ACCENT, ZIndex = 2 }), 2)

local page = make("Frame", win, O(140, 42), U(1, -148, 1, -50), { BackgroundTransparency = 1 })
local card = round(make("Frame", page, O(0, 38), U(1, 0, 0, 60))) -- below the weapon list header
make("TextLabel", card, O(12, 10), U(1, -80, 0, 20), { Text = "Auto Farm Level", BackgroundTransparency = 1 })
make("TextLabel", card, O(12, 30), U(1, -80, 0, 20), { Text = "Level 1-700", TextColor3 = Color3.fromRGB(160, 160, 165), TextSize = 11, BackgroundTransparency = 1 })
local toggle = round(make("TextButton", card, U(1, -56, 0.5, -11), O(44, 22), { BackgroundColor3 = Color3.fromRGB(90, 90, 95) }), 11)
local knob = round(make("Frame", toggle, O(2, 2), O(18, 18), { BackgroundColor3 = Color3.new(1, 1, 1) }), 9)

-- BEGIN weapon card
-- "Gun" and "Blox Fruit" ToolTip values are from memory: verify by equipping on your build.
local WEAPONS = { "Melee", "Sword", "Gun", "Blox Fruit" }
local dropHead = round(make("TextButton", page, O(0, 0), U(1, 0, 0, 30), { AutoButtonColor = false }))
local dropText = make("TextLabel", dropHead, O(12, 0), U(1, -44, 1, 0), { BackgroundTransparency = 1, Font = Enum.Font.GothamBold })
local arrow = make("TextLabel", dropHead, U(1, -30, 0, 5), O(20, 20), { Text = ">", TextSize = 18, Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 1 })
local dropList = round(make("Frame", page, O(0, 32), U(1, 0, 0, #WEAPONS * 22), { Visible = false, ZIndex = 2, Active = true }))
local weaponBtns = {}
local function setOpen(open)
    dropList.Visible = open
    arrow.Rotation = open and 90 or 0
end
local function selectWeapon(choice)
    CFG.Weapon = choice
    dropText.Text = "Select Weapon: " .. choice
    for id, btn in pairs(weaponBtns) do
        btn.TextColor3 = (id == choice) and ACCENT or Color3.new(1, 1, 1)
    end
    setOpen(false)
end
for i, id in ipairs(WEAPONS) do
    local btn = make("TextButton", dropList, O(12, (i - 1) * 22), U(1, -24, 0, 22),
        { Text = id, Font = Enum.Font.GothamBold, BackgroundTransparency = 1, ZIndex = 3 })
    weaponBtns[id] = btn
    btn.Activated:Connect(function() selectWeapon(id) end)
end
dropHead.Activated:Connect(function() setOpen(not dropList.Visible) end)
selectWeapon(CFG.Weapon)
-- END weapon card


---------------------------------------------------------------- TEAM
local team
local function currentTeam()
    local t = LP.Team
    if t and (t.Name == "Pirates" or t.Name == "Marines") then return t.Name end
end
local commF
local function invoke(...)
    local ok, result = pcall(commF.InvokeServer, commF, ...)
    if not ok then log("remote error:", result) end
    return ok, result
end
local function ensureTeam()
    local remotes = need(RS:WaitForChild("Remotes", 30), "Remotes")
    commF = need(remotes:WaitForChild(CFG.Game.Remote, 30), CFG.Game.Remote)
    local graceEnd = os.clock() + 2
    while alive and not currentTeam() and os.clock() < graceEnd do task.wait(0.1) end
    for _ = 1, 10 do
        if not alive or currentTeam() then break end
        invoke("SetTeam", CFG.AutoTeam)
        task.wait(1)
    end
    return currentTeam()
end

---------------------------------------------------------------- CHARACTER
local function parts(model)
    local hum = model and model:FindFirstChildOfClass("Humanoid")
    local root = model and model:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then return hum, root end
end
local goal, face -- where the Heartbeat mover takes the character
local function upright(pos, look)
    local flat = Vector3.new(look.X, 0, look.Z)
    flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
    return CFrame.lookAt(pos, pos + flat)
end

---------------------------------------------------------------- BRING
-- At most CFG.MaxBring mobs are held. A dead one is replaced by exactly one new mob.
-- Only held mobs are ever hit. Moving them is done as in the redz file.
local function bareName(name) return (name:gsub("%s*%[.*$", "")) end
local doomed = setmetatable({}, { __mode = "k" }) -- leftovers to finish first
-- Gathering and farm position follow the Night Hub aura farm: mobs are pulled onto the spot of
-- the aimed mob, only while this client owns their physics, and the character hovers above it.
local Bring = {}
do
    local held = {} -- [mob] = state
    local list = {} -- mobs picked by the last scan, anchor first
    local ghosts = setmetatable({}, { __mode = "k" }) -- [mob] = time it may be picked again
    local heights = setmetatable({}, { __mode = "k" })
    local anchor, spot, scanned = nil, nil, 0

    local function near(position, range)
        local _, root = parts(LP.Character)
        return root ~= nil and (root.Position - position).Magnitude <= range
    end

    local function owns(part)
        if type(isnetworkowner) == "function" then
            local ok, result = pcall(isnetworkowner, part)
            if ok then return result == true end
        end
        return part.ReceiveAge == 0
    end

    local function claimRadius()
        if type(sethiddenproperty) == "function" then
            pcall(sethiddenproperty, LP, "MaxSimulationRadius", 5000)
            pcall(sethiddenproperty, LP, "SimulationRadius", 5000)
        end
        if type(setsimulationradius) == "function" then pcall(setsimulationradius, 5000, 5000) end
    end

    local function stateOf(mob, hum)
        local state = held[mob]
        if not state then
            local now = os.clock()
            state = { hum = hum, speed = hum.WalkSpeed, health = hum.Health, changed = now, lost = 0, lostAt = 0 }
            held[mob] = state
        end
        return state
    end

    local function release(mob)
        local state = held[mob]
        if state and state.frozen and state.hum.Parent then state.hum.WalkSpeed = state.speed end
        held[mob] = nil
    end

    local function releaseAll()
        for mob in pairs(held) do release(mob) end
    end

    function Bring.reset()
        releaseAll()
        table.clear(list)
        anchor, spot, scanned = nil, nil, 0
    end

    local function valid(mob, name)
        local folder = workspace:FindFirstChild("Enemies")
        return mob and mob.Parent == folder and parts(mob) and bareName(mob.Name) == name
    end

    local function playerNear(position)
        for _, player in ipairs(Players:GetPlayers()) do
            local root = player ~= LP and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            if root and (root.Position - position).Magnitude < 60 then return true end
        end
        return false
    end

    local function nearest(name, from)
        local folder = workspace:FindFirstChild("Enemies")
        local best, bestDist = nil, math.huge
        for _, mob in ipairs(folder and folder:GetChildren() or {}) do
            local hum, root = parts(mob)
            if hum and bareName(mob.Name) == name then
                local dist = (root.Position - from).Magnitude
                if dist < bestDist then best, bestDist = mob, dist end
            end
        end
        return best
    end

    local function scan(name)
        table.clear(list)
        list[1] = anchor
        if not CFG.Bring or (CFG.SkipPlayers and playerNear(spot.Position)) then return end
        local folder = workspace:FindFirstChild("Enemies")
        local found = {}
        for _, mob in ipairs(folder and folder:GetChildren() or {}) do
            local hum, root = parts(mob)
            if hum and mob ~= anchor and bareName(mob.Name) == name and os.clock() >= (ghosts[mob] or 0)
                and not hum.DisplayName:find("Boss") then
                local dist = (root.Position - spot.Position).Magnitude
                if dist <= CFG.BringRadius then found[#found + 1] = { mob = mob, dist = dist } end
            end
        end
        table.sort(found, function(a, b) return a.dist < b.dist end)
        for i = 1, math.min(#found, CFG.MaxBring - 1) do list[#list + 1] = found[i].mob end
    end

    -- returns the gather CFrame and the aimed mob
    function Bring.step(name, from)
        -- one mob is gone: a survivor left in the red is killed first
        local removed = false
        for mob, state in pairs(held) do
            if not valid(mob, name) then release(mob) removed = true end
        end
        if removed then
            for mob, state in pairs(held) do
                if state.hum.Health <= state.hum.MaxHealth * CFG.LeftoverBelow then doomed[mob] = true end
            end
        end
        if not valid(anchor, name) then
            anchor = nearest(name, from)
            local _, root = parts(anchor)
            spot = root and root.CFrame or nil
            scanned = 0
        end
        if not spot then table.clear(list) return nil, nil end
        if os.clock() - scanned > 0.3 then
            scanned = os.clock()
            claimRadius()
            scan(name)
        end
        return spot, anchor
    end

    function Bring.height()
        local height = heights[anchor]
        if not height then
            local ok, size = pcall(anchor.GetExtentsSize, anchor)
            height = (ok and size.Y or 10) * 0.5
            heights[anchor] = height
        end
        if CFG.Weapon == "Blox Fruit" then return math.clamp(height + 6, 10, 20) end
        return math.max(CFG.FarmY, height + 5)
    end

    -- a far mob is visited first so this client gets its physics; returns it and its position
    function Bring.collect(height)
        if not CFG.Bring then return end
        local now = os.clock()
        for _, mob in ipairs(list) do
            local hum, root = parts(mob)
            if hum and mob ~= anchor and now >= (ghosts[mob] or 0) then
                local state = stateOf(mob, hum)
                if not state.collected and (root.Position - spot.Position).Magnitude > 12 then
                    if near(root.Position, height + 12) then
                        if not state.arrived then state.arrived, state.arrivedHp = now, hum.Health end
                        if owns(root) or hum.Health < state.arrivedHp or now - state.arrived >= CFG.ClaimTime then
                            state.collected = true
                        end
                    else
                        state.arrived = nil
                    end
                    if not state.collected then return mob, root.Position end
                end
            end
        end
    end

    function Bring.targets()
        local out = {}
        for _, mob in ipairs(list) do
            if parts(mob) then out[#out + 1] = mob end
        end
        return out
    end

    function Bring.hold()
        if not (spot and CFG.Bring) then return end
        if not near(spot.Position, CFG.BringRadius + 50) then releaseAll() return end
        local now = os.clock()
        for _, mob in ipairs(list) do
            local hum, root = parts(mob)
            if hum and now >= (ghosts[mob] or 0) then
                local state = stateOf(mob, hum)
                local mine = owns(root)
                if state.owned and not mine then
                    state.lost = (now - state.lostAt < 5) and state.lost + 1 or 1
                    state.lostAt = now
                end
                state.owned = mine
                if state.lost >= 3 then
                    ghosts[mob] = now + 15
                    release(mob)
                elseif not mine then
                    state.changed = now
                else
                    local atSpot = (root.Position - spot.Position).Magnitude <= 12
                    if hum.Health ~= state.health or not atSpot or not near(spot.Position, 60) then
                        state.health, state.changed = hum.Health, now
                    end
                    if now - state.changed > 4 then
                        ghosts[mob] = now + 10
                        release(mob)
                    else
                        if not state.frozen then
                            state.frozen = true
                            hum.WalkSpeed = 0
                        end
                        if (root.Position - spot.Position).Magnitude >= 1 then
                            root.CFrame = spot
                            root.AssemblyLinearVelocity = Vector3.zero
                            root.AssemblyAngularVelocity = Vector3.zero
                        end
                    end
                end
            end
        end
    end
end

---------------------------------------------------------------- QUESTS
local Quests, Guide
local function loadData()
    Quests = require(need(RS:FindFirstChild(CFG.Game.QuestModule), CFG.Game.QuestModule))
    Guide = require(need(RS:FindFirstChild(CFG.Game.GuideModule), CFG.Game.GuideModule))
    need(Guide.Data and Guide.Data.NPCList, "GuideModule.Data.NPCList")
end

local function pickQuest(level)
    local best
    for group, list in pairs(Quests) do
        for index, q in pairs(list) do
            if type(q) == "table" and type(q.LevelReq) == "number" and type(q.Task) == "table"
                and q.LevelReq <= level and group ~= "CitizenQuest" then
                local mob, count = next(q.Task)
                if mob and count > 1 and mob ~= CFG.SkipByTeam[team]
                    and (not best or q.LevelReq > best.level) then
                    best = { group = group, index = index, level = q.LevelReq, mob = mob, count = count, team = team }
                end
            end
        end
    end
    return best
end

-- the other mob quest of the same island, or nil
local function otherQuest(base, level)
    local best
    for index, q in pairs(Quests[base.group] or {}) do
        if index ~= base.index and type(q) == "table" and type(q.LevelReq) == "number" and type(q.Task) == "table"
            and q.LevelReq <= level then
            local mob, count = next(q.Task)
            if mob and count > 1 and mob ~= CFG.SkipByTeam[team] and (not best or q.LevelReq > best.level) then
                best = { group = base.group, index = index, level = q.LevelReq, mob = mob, count = count, team = team }
            end
        end
    end
    return best
end

-- Boss models may sit in ReplicatedStorage while far away (from memory, verify).
local bossSeen, bossBlocked = {}, {}
local function bossModel(name)
    local enemies = workspace:FindFirstChild("Enemies")
    for _, folder in ipairs({ enemies or RS, RS }) do
        for _, m in ipairs(folder:GetChildren()) do
            if m:IsA("Model") and bareName(m.Name) == name then
                local hum = m:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 and m:FindFirstChild("HumanoidRootPart") then return m end
            end
        end
    end
end
local bossScan = {} -- last time each boss was searched for
local function bossAlive(name)
    local now = os.clock()
    if now - (bossScan[name] or -10) >= 0.5 then
        bossScan[name] = now
        if bossModel(name) then bossSeen[name] = now end
    end
    return now - (bossSeen[name] or -10) < 3 -- grace, so the kill is credited first
end
local bossTold = {} -- bosses already reported as above our level
-- boss quest (kill count 1) of the island being farmed, only while that boss is up
local function bossQuest(base, level)
    for index, q in pairs(Quests[base.group] or {}) do
        if type(q) == "table" and type(q.LevelReq) == "number" and type(q.Task) == "table" then
            local mob, count = next(q.Task)
            if mob and count == 1 and q.LevelReq > level then
                if not bossTold[mob] and bossAlive(mob) then
                    bossTold[mob] = true
                    popup("Boss " .. mob .. " cần cấp " .. q.LevelReq .. ", bạn đang cấp " .. level)
                end
            elseif mob and count == 1 and os.clock() >= (bossBlocked[mob] or 0) and bossAlive(mob) then
                return { group = base.group, index = index, level = q.LevelReq, mob = mob, count = 1, team = team, boss = true }
            end
        end
    end
end

local function spawnPosition(mob)
    local origin = workspace:FindFirstChild("_WorldOrigin")
    local spawns = origin and origin:FindFirstChild("EnemySpawns")
    if not spawns then return end
    for _, p in ipairs(spawns:GetChildren()) do
        if bareName(p.Name) == mob and p:IsA("BasePart") then return p.Position end
    end
end

local function giverPosition(quest)
    if CFG.QuestPos[quest.group] then return CFG.QuestPos[quest.group] end
    local near = spawnPosition(quest.mob)
    if not near and quest.boss then
        local m = bossModel(quest.mob)
        near = m and m.HumanoidRootPart.Position
    end
    local best, bestDist
    for npc, info in pairs(Guide.Data.NPCList) do
        if type(info) == "table" and type(info.Levels) == "table" and table.find(info.Levels, quest.level) then
            local pos
            if typeof(npc) == "Instance" and npc:IsA("BasePart") then pos = npc.Position
            elseif typeof(npc) == "Instance" and npc:IsA("Model") then pos = npc:GetPivot().Position
            elseif typeof(info.Position) == "Vector3" then pos = info.Position end
            if pos then
                local dist = near and (pos - near).Magnitude or 0
                if not best or dist < bestDist then best, bestDist = pos, dist end
            end
        end
    end
    return best
end

---------------------------------------------------------------- ATTACK
local function equip()
    local char = LP.Character
    local hum = parts(char)
    if not hum then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if not (tool and tool.ToolTip == CFG.Weapon) then
        tool = nil
        for _, item in ipairs(LP.Backpack:GetChildren()) do
            if item:IsA("Tool") and item.ToolTip == CFG.Weapon then tool = item break end
        end
        if not tool then log("No weapon of type", CFG.Weapon) return end
        hum:EquipTool(tool)
    end
end

-- Fast attack ported from the redz hub file (Melee and Sword): plain RegisterHit plus the obfuscated copy.
local warnedNet, warnedSecure = false, false
local secure = { remote = nil, id = nil } -- RemoteEvent that carries an "Id" attribute
do
    local function watch(child)
        if child:IsA("RemoteEvent") and child:GetAttribute("Id") then
            secure.remote, secure.id = child, child:GetAttribute("Id")
        end
    end
    for _, folderName in ipairs({ "Util", "Common", "Remotes", "Assets", "FX" }) do
        local folder = RS:FindFirstChild(folderName)
        if folder then
            for _, child in ipairs(folder:GetChildren()) do watch(child) end
            conns[#conns + 1] = folder.ChildAdded:Connect(watch)
        end
    end
end
local inFlight = 0 -- secure hits still waiting for their seed
local attackList = {} -- the only mobs that may be hit
local aimed = nil -- the mob the last hit went to
local netReady = false
-- one complete hit (plain and secure) on one mob
local function hitOne(net, registerAttack, registerHit, head, hits)
    registerAttack:FireServer()
    local session = tostring(LP.UserId):sub(2, 4) .. tostring(coroutine.running()):sub(11, 15)
    registerHit:FireServer(head, hits, {}, session)
    local seed = net:FindFirstChild("seed")
    if secure.remote and seed then
        if inFlight < CFG.ParallelHits then
            inFlight = inFlight + 1
            task.spawn(function()
                local ok, err = pcall(function()
                    local value = seed:InvokeServer()
                    local key = math.floor(workspace:GetServerTimeNow() / 10 % 10) + 1
                    local name = string.gsub("RE/RegisterHit", ".", function(c)
                        return string.char(bit32.bxor(string.byte(c), key))
                    end)
                    local code = bit32.bxor(secure.id + 909090, value * 2)
                    local remote = cloneref and cloneref(secure.remote) or secure.remote
                    remote:FireServer(name, code, head, hits)
                end)
                inFlight = inFlight - 1
                if not ok then log("secure hit error:", err) end
            end)
        end
    elseif not warnedSecure then
        warnedSecure = true
        notify("Fast attack: Id remote or seed not found, sending plain hits only")
    end
end
local function fastHit(times)
    local char = LP.Character
    local _, myRoot = parts(char)
    local tool = char and char:FindFirstChildOfClass("Tool")
    if not (myRoot and tool) or (tool.ToolTip ~= "Melee" and tool.ToolTip ~= "Sword") then return end
    local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
    local registerAttack = net and net:FindFirstChild("RE/RegisterAttack")
    local registerHit = net and net:FindFirstChild("RE/RegisterHit")
    if not (registerAttack and registerHit) then
        if not warnedNet then warnedNet = true notify("Fast attack: Net remotes not found") end
        return
    end
    if not netReady then
        require(net):RemoteEvent("RegisterHit", true)
        netReady = true
    end
    for _ = 1, times do
        local alive2 = {}
        for _, mob in ipairs(attackList) do
            local hum, root = parts(mob)
            local head = hum and mob:FindFirstChild("Head")
            if head and (root.Position - myRoot.Position).Magnitude <= CFG.HitRange then
                alive2[#alive2 + 1] = { mob = mob, head = head }
            end
        end
        if #alive2 == 0 then return end
        -- the server only took health from one mob per hit in testing: alternate (hit the one
        -- with more health), but once one is in the red, stay on it until it dies
        local pick, most, finish, least = nil, 0, nil, math.huge
        for _, entry in ipairs(alive2) do
            local hum = parts(entry.mob)
            if hum then
                if hum.Health > most then pick, most = entry, hum.Health end
                if (doomed[entry.mob] or hum.Health <= hum.MaxHealth * CFG.FinishBelow) and hum.Health < least then
                    finish, least = entry, hum.Health
                end
            end
        end
        pick = finish or pick
        if not pick then return end
        local hits = {}
        for _, p in ipairs(pick.mob:GetChildren()) do
            if p:IsA("BasePart") then hits[#hits + 1] = { pick.mob, p } end
        end
        aimed = pick.mob
        hitOne(net, registerAttack, registerHit, pick.head, hits)
    end
end

---------------------------------------------------------------- FARM LOOP
local hitTarget, hitUntil = nil, 0
local unwatchAll

local function stopFarm()
    goal, face, hitTarget = nil, nil, nil
    table.clear(attackList)
    Bring.reset()
    if unwatchAll then unwatchAll() end
end

-- The quest panel is found by its "(2/5)" progress text, not by a fixed GUI path.
local questLabel, nextScan, lastSeen = nil, 0, 0
local function isProgress(o)
    if not (o.Parent and (o:IsA("TextLabel") or o:IsA("TextButton"))) then return false end
    if not o.Text:match("%(%s*%d+%s*/%s*%d+%s*%)") then return false end
    local node = o
    while node and not node:IsA("LayerCollector") do
        if node:IsA("GuiObject") and not node.Visible then return false end
        node = node.Parent
    end
    return node ~= nil and node.Enabled
end
local function questActive()
    if questLabel and isProgress(questLabel) then return true end
    questLabel = nil
    if os.clock() < nextScan then return false end
    nextScan = os.clock() + 0.3
    local playerGui = LP:FindFirstChildOfClass("PlayerGui")
    if not playerGui then return false end
    for _, o in ipairs(playerGui:GetDescendants()) do
        if o ~= status and isProgress(o) then questLabel = o return true end
    end
    return false
end
local function questTotal()
    return questLabel and tonumber(questLabel.Text:match("%(%s*%d+%s*/%s*(%d+)%s*%)"))
end

-- BEGIN quest memory
-- env.BF_Quest survives OFF/ON and re-executing, so a quest in progress is finished, even after a level up.
local cachedLevel, cachedQuest
local function chooseQuest(active, total, level)
    local saved = env.BF_Quest
    if saved and saved.team ~= team then saved = nil end
    if level ~= cachedLevel or not cachedQuest then cachedLevel, cachedQuest = level, pickQuest(level) end
    local picked = need(cachedQuest, "quest for level " .. level)
    local left = false -- holding the boss quest of an island we have moved on from
    if saved and saved.boss then
        left = saved.group ~= picked.group
        if not left and active and total == 1 and bossAlive(saved.mob) then return saved, true end
        saved = nil -- boss dead, gone or left behind: back to level farming
    end
    -- only the boss of the island that fits the current level
    local boss = bossQuest(picked, level)
    if left then return boss or picked, false end
    if boss then
        if active and not saved and total == 1 then env.BF_Quest = boss return boss, true end
        return boss, false -- drops the mob quest at once
    end
    if active and saved and saved.count == total then return saved, true end
    -- nothing remembered: keep a quest already on screen if its kill count matches
    if active and not saved and picked.count == total then
        env.BF_Quest = picked
        return picked, true
    end
    local last = env.BF_Last
    if CFG.Alternate and last == picked.group .. ":" .. picked.index then
        return otherQuest(picked, level) or picked, false
    end
    return picked, false
end
-- END quest memory

-- BEGIN travel and dodge (values and timing from the Night Hub level farm)
-- requestEntrance points found in BTnZRa.txt
local SKY_GATE = Vector3.new(-7894, 5547, -380)
local SEA_GATE = Vector3.new(61163.85, 11.68, 1819.78) -- Underwater City
local SEA_EXIT = Vector3.new(3864.69, 6.74, -1926.21)  -- back up to the whirlpool
local gateAt = 0
-- true while a teleport was just asked for
local function useGate(from, to)
    local below = (to - SEA_GATE).Magnitude < 3000
    local inside = (from - SEA_GATE).Magnitude < 3000
    local gate
    if below and not inside then gate = SEA_GATE
    elseif inside and not below then gate = SEA_EXIT
    elseif to.Y > 4000 and from.Y < 4000 then gate = SKY_GATE end
    if not gate then return false end
    if os.clock() - gateAt > 5 then
        gateAt = os.clock()
        invoke("requestEntrance", gate)
        task.wait(1)
    end
    return true
end

local patrolMob, patrolIndex, patrolSince, patrolList = nil, 1, 0, {}
-- no quest mob alive: visit its spawn points one after another
local function patrol(mob, from)
    if patrolMob ~= mob or #patrolList == 0 then
        patrolMob, patrolIndex, patrolSince = mob, 1, os.clock()
        table.clear(patrolList)
        local origin = workspace:FindFirstChild("_WorldOrigin")
        local spawns = origin and origin:FindFirstChild("EnemySpawns")
        for _, p in ipairs(spawns and spawns:GetChildren() or {}) do
            if bareName(p.Name) == mob and p:IsA("BasePart") then patrolList[#patrolList + 1] = p.Position end
        end
    end
    if #patrolList == 0 then return nil end
    local point = patrolList[patrolIndex]
    local flat = Vector3.new(point.X - from.X, 0, point.Z - from.Z)
    if flat.Magnitude <= 40 or os.clock() - patrolSince > 15 then
        patrolIndex, patrolSince = patrolIndex % #patrolList + 1, os.clock()
    end
    return point
end

local dodgeUntil, mobDodgeUntil = 0, 0
local watching = setmetatable({}, { __mode = "k" })
local IGNORE_ANIMS = { ["8349216001"] = true, ["8349203203"] = true }
local function watchAnims(model, boss)
    if watching[model] then return end
    local animator = model:FindFirstChildWhichIsA("Animator", true)
    if not animator then return end
    watching[model] = animator.AnimationPlayed:Connect(function(track)
        if track.Looped or track.Length < 1 then return end
        local hold = math.clamp(track.Length, 1, 2.5)
        if boss then
            local value = track.Priority.Value
            if value < 2 or value > 5 then return end
            if IGNORE_ANIMS[string.match(track.Animation.AnimationId, "%d+$") or ""] then return end
            dodgeUntil = math.max(dodgeUntil, os.clock() + hold)
        elseif CFG.MobDodge and track.Priority == Enum.AnimationPriority.Action then
            local _, mine = parts(LP.Character)
            local _, root = parts(model)
            if mine and root and (mine.Position - root.Position).Magnitude <= 80 then
                mobDodgeUntil = math.max(mobDodgeUntil, os.clock() + hold)
            end
        end
    end)
end
local function unwatch()
    for model, conn in pairs(watching) do conn:Disconnect() watching[model] = nil end
    dodgeUntil, mobDodgeUntil = 0, 0
end
unwatchAll = unwatch

local function bossHeight(model)
    local ok, size = pcall(model.GetExtentsSize, model)
    return math.max(CFG.FarmY, (ok and size.Y or 10) * 0.5 + 5)
end

local busoAt = 0
local function ensureBuso()
    local char = LP.Character
    if CFG.AutoBuso and char and not char:FindFirstChild("HasBuso") and os.clock() - busoAt > 10 then
        busoAt = os.clock()
        invoke("Buso")
    end
end
-- END travel and dodge

local cachedGiver, giverKey
local function farmTick()
    local hum, root = parts(LP.Character)
    if not hum then stopFarm() return end
    local level = LP.Data.Level.Value
    if level >= CFG.MaxLevel then stopFarm() log("Max level reached") return end

    local active = questActive()
    if active then
        lastSeen = os.clock()
    elseif env.BF_Quest and os.clock() - lastSeen < 0.5 then
        return -- panel may be hidden for a moment
    end

    local quest, holding = chooseQuest(active, questTotal(), level)
    local key = quest.group .. ":" .. quest.index

    if not holding then
        hitTarget = nil
        table.clear(attackList)
        Bring.reset()
        if active then env.BF_Quest = nil invoke("AbandonQuest") task.wait(0.5) return end
        env.BF_Quest = nil
        if giverKey ~= key then giverKey, cachedGiver = key, nil end
        cachedGiver = cachedGiver or giverPosition(quest)
        local giver = need(cachedGiver, "quest giver position for " .. quest.group)
        if useGate(root.Position, giver) then return end
        goal, face = giver, root.CFrame.LookVector
        log("Going to quest:", quest.mob)
        if (root.Position - giver).Magnitude < 8 then
            local ok, reply = invoke("StartQuest", quest.group, quest.index)
            -- wait only until the quest panel shows up, 2 s at most
            local started, limit = false, os.clock() + 2
            repeat
                task.wait(0.1)
                nextScan = 0
                started = questActive()
            until started or not (alive and enabled) or os.clock() >= limit
            if ok and started then
                env.BF_Quest, lastSeen = quest, os.clock()
                if not quest.boss then env.BF_Last = key end
            elseif enabled and quest.boss then
                bossBlocked[quest.mob] = os.clock() + 60
                log("boss quest refused:", quest.mob, tostring(reply))
            elseif enabled then
                error("quest not detected: " .. key .. " reply=" .. tostring(reply), 0)
            end
        end
        return
    end

    local spawnPos = spawnPosition(quest.mob)
    if spawnPos and useGate(root.Position, spawnPos) then return end
    ensureBuso()

    local height = CFG.Height
    local target, spot
    if quest.boss then
        Bring.reset()
        target = bossModel(quest.mob)
        local _, mobRoot = parts(target)
        if mobRoot then spot = mobRoot.CFrame end
    else
        spot, target = Bring.step(quest.mob, root.Position)
        if target then height = Bring.height() end
    end
    if not (target and spot) then
        hitTarget = nil
        table.clear(attackList)
        local rest = patrol(quest.mob, root.Position) or spawnPos
        goal = rest and rest + Vector3.new(0, height, 0) or goal or root.Position
        face = root.CFrame.LookVector
        log("Waiting for:", quest.mob)
        return
    end

    if not quest.boss then
        local mob, at = Bring.collect(height)
        if mob then
            goal, face = at + Vector3.new(0, height, 0), spot.LookVector
            table.clear(attackList)
            attackList[1] = mob
            hitTarget, hitUntil = mob, os.clock() + 0.3
            log("Collecting:", quest.mob)
            return
        end
    end

    if quest.boss then
        watchAnims(target, true)
        height = bossHeight(target) + (os.clock() < dodgeUntil and 35 or 0)
    else
        for _, mob in ipairs(Bring.targets()) do watchAnims(mob, false) end
        if os.clock() < mobDodgeUntil then height = height + 20 end
    end
    goal, face = spot.Position + Vector3.new(0, height, 0), spot.LookVector
    -- attack without waiting to arrive: fastHit itself skips mobs beyond HitRange
    table.clear(attackList)
    for i, mob in ipairs(quest.boss and { target } or Bring.targets()) do attackList[i] = mob end
    hitTarget, hitUntil = target, os.clock() + 0.3
    if (root.Position - spot.Position).Magnitude <= height + CFG.AttackReach then
        log("Farming:", quest.mob, "Lv", level)
    end
end

-- BEGIN glide
-- distance to move this frame: full speed far away, slowing down on arrival
local function glide(dist, dt)
    local eased = math.min(dist * math.min(1, 10 * dt), (dist >= 200 and CFG.Speed or CFG.NearSpeed) * dt)
    return math.max(eased, math.min(dist, 20 * dt))
end
-- END glide
conns[#conns + 1] = Run.Heartbeat:Connect(function(dt)
    if not (enabled and goal) then return end
    local hum, root = parts(LP.Character)
    if not hum then return end
    local delta = goal - root.Position
    local step = glide(delta.Magnitude, dt)
    local pos = delta.Magnitude > 0.01 and root.Position + delta.Unit * step or goal
    hum.PlatformStand, hum.Sit = false, false
    local look = root.CFrame.LookVector
    local want = face or look
    if look:Dot(want) > -0.95 then want = look:Lerp(want, math.min(1, 10 * dt)) end
    root.CFrame = upright(pos, want)
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
end)

local bodyParts, bodyOwner, bodyTime = {}, nil, 0
conns[#conns + 1] = Run.Stepped:Connect(function()
    local char = LP.Character
    if not (enabled and char) then return end
    Bring.hold()
    if char ~= bodyOwner or os.clock() - bodyTime > 1 then
        bodyOwner, bodyTime = char, os.clock()
        table.clear(bodyParts)
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then bodyParts[#bodyParts + 1] = p end
        end
    end
    for _, p in ipairs(bodyParts) do p.CanCollide = false end
end)

task.spawn(function()
    local failures, carry = 0, 0
    while alive do
        task.wait(CFG.AttackDelay)
        if not CFG.FastAttack and enabled and hitTarget and os.clock() < hitUntil then
            pcall(function()
                equip()
                VU:CaptureController()
                VU:Button1Down(Vector2.new(1280, 672))
                VU:Button1Up(Vector2.new(1280, 672))
            end)
            task.wait(0.2)
        end
        if CFG.FastAttack and enabled and hitTarget and hitTarget.Parent and os.clock() < hitUntil then
            local speed = CFG.FastAttackSpeed
            carry = carry + (speed <= 200 and speed / 200 or 1 + (speed - 200) / 50)
            local times = math.floor(carry)
            carry = carry - times
            local ok, err = pcall(function()
                equip()
                if times > 0 then fastHit(times) end
            end)
            if ok then
                failures = 0
            else
                failures = failures + 1
                if failures == 1 then notify("Fast attack error: " .. tostring(err)) end
                if failures >= 20 then CFG.FastAttack = false notify("Fast attack off: " .. tostring(err)) end
                task.wait(0.2)
            end
        end
    end
end)

---------------------------------------------------------------- ANTI LAG
-- While farming: no animations on the character or mobs, no particles, trails, shadows or
-- post effects. Everything changed is remembered and put back when farming stops.
local boost
do
    local Lighting = game:GetService("Lighting")
    local OFF = { ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true,
        Sparkles = true, BloomEffect = true, BlurEffect = true, SunRaysEffect = true,
        DepthOfFieldEffect = true, ColorCorrectionEffect = true }
    local saved = setmetatable({}, { __mode = "k" }) -- object -> what it was
    local hooks, shadows, active = {}, nil, false

    local function stop(track) pcall(track.Stop, track, 0) end

    local function quiet(o)
        if OFF[o.ClassName] then
            if saved[o] == nil and o.Enabled then
                saved[o] = { Enabled = true }
                o.Enabled = false
                if o.ClassName == "ParticleEmitter" then -- scripts can still call Emit()
                    saved[o].Lifetime = o.Lifetime
                    o.Lifetime = NumberRange.new(0)
                end
            end
        elseif o.ClassName == "Animator" then
            local model = o.Parent and o.Parent.Parent
            local enemies = workspace:FindFirstChild("Enemies")
            if model and (model == LP.Character or model.Parent == enemies) and saved[o] == nil then
                saved[o] = {}
                for _, track in ipairs(o:GetPlayingAnimationTracks()) do stop(track) end
                hooks[#hooks + 1] = o.AnimationPlayed:Connect(stop)
            end
        end
    end

    function boost(on)
        if on == active then return end
        active = on
        if on then
            shadows = Lighting.GlobalShadows
            Lighting.GlobalShadows = false
            hooks[#hooks + 1] = workspace.DescendantAdded:Connect(function(o) pcall(quiet, o) end)
            task.spawn(function() -- in slices, so turning farm on does not freeze the screen
                for _, root in ipairs({ workspace, Lighting }) do
                    for i, o in ipairs(root:GetDescendants()) do
                        if not active then return end
                        pcall(quiet, o)
                        if i % 2000 == 0 then task.wait() end
                    end
                end
            end)
        else
            for _, hook in ipairs(hooks) do hook:Disconnect() end
            table.clear(hooks)
            Lighting.GlobalShadows = shadows
            for o, was in pairs(saved) do
                pcall(function() for key, value in pairs(was) do o[key] = value end end)
            end
            table.clear(saved)
        end
    end
end

---------------------------------------------------------------- CONTROLS
local function setEnabled(on)
    enabled = on
    boost(on)
    toggle.BackgroundColor3 = on and ACCENT or Color3.fromRGB(90, 90, 95)
    knob.Position = on and O(24, 2) or O(2, 2)
    if on then nextScan, lastSeen = 0, os.clock() else stopFarm() end
end

toggle.Activated:Connect(function()
    if enabled then setEnabled(false) log("Stopped") return end
    team = currentTeam()
    if not team then log("No team yet, wait or pick one") notify("No team: " .. tostring(LP.Team)) return end
    local ok, err = pcall(loadData)
    if not ok then log("Load failed:", err) notify("Load failed: " .. tostring(err)) return end
    cachedQuest = nil
    setEnabled(true)
end)

local minimized, big = false, false
minBtn.Activated:Connect(function()
    minimized = not minimized
    win.Size = minimized and UDim2.fromOffset(win.Size.X.Offset, 36) or (big and BIG or NORMAL)
end)
maxBtn.Activated:Connect(function()
    big, minimized = not big, false
    win.Size = big and BIG or NORMAL
end)

local dragStart, winStart
bar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragStart, winStart = input.Position, win.Position
        local changed
        changed = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragStart = nil
                changed:Disconnect()
            end
        end)
    end
end)
conns[#conns + 1] = UIS.InputChanged:Connect(function(input)
    if dragStart and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = input.Position - dragStart
        win.Position = U(winStart.X.Scale, winStart.X.Offset + d.X, winStart.Y.Scale, winStart.Y.Offset + d.Y)
    end
end)

---------------------------------------------------------------- TABS
local pages = { page }
local function openTab(index)
    for i, p in ipairs(pages) do p.Visible = i == index end
    game:GetService("TweenService"):Create(marker, TweenInfo.new(0.15), { Position = O(8, 54 + (index - 1) * 38) }):Play()
end

---------------------------------------------------------------- STATS
-- Stat ids, "AddPoint" and Data.Points are from memory: verify on your build.
do
    local STATS = {
        { id = "Melee", text = "Cận chiến" },
        { id = "Defense", text = "Phòng thủ" },
        { id = "Sword", text = "Kiếm" },
        { id = "Gun", text = "Súng" },
        { id = "Demon Fruit", text = "Trái Blox" },
    }
    local selected = {}

    local statTab = round(make("TextButton", win, O(8, 84), O(120, 32), { Text = "    Stats", AutoButtonColor = false }))
    local mainHit = make("TextButton", tab, O(0, 0), U(1, 0, 1, 0), { BackgroundTransparency = 1 })
    local statPage = make("Frame", win, O(140, 42), U(1, -148, 1, -50), { BackgroundTransparency = 1, Visible = false })
    make("TextLabel", statPage, O(0, 0), U(1, 0, 0, 30), { Text = "Stats", TextSize = 18, Font = Enum.Font.GothamBold, BackgroundTransparency = 1 })

    local perTick = 1 -- points added to each chosen stat every second
    make("TextLabel", statPage, O(12, 24), U(1, -90, 0, 24), { Text = "Số điểm mỗi giây", BackgroundTransparency = 1 })
    local box = round(make("TextBox", statPage, U(1, -70, 0, 24), O(70, 24), {
        Text = "1", ClearTextOnFocus = false, TextColor3 = Color3.new(1, 1, 1), TextSize = 14, Font = Enum.Font.GothamMedium }))
    box.FocusLost:Connect(function()
        local value = tonumber(box.Text)
        if value and value >= 1 and value <= 1000 then perTick = math.floor(value) end
        box.Text = tostring(perTick)
    end)

    for index, stat in ipairs(STATS) do
        local row = round(make("Frame", statPage, O(0, 52 + (index - 1) * 29), U(1, 0, 0, 26)))
        make("TextLabel", row, O(12, 0), U(1, -70, 1, 0), { Text = stat.text, BackgroundTransparency = 1 })
        local switch = round(make("TextButton", row, U(1, -52, 0.5, -10), O(40, 20),
            { BackgroundColor3 = Color3.fromRGB(90, 90, 95), AutoButtonColor = false }), 10)
        local dot = round(make("Frame", switch, O(2, 2), O(16, 16), { BackgroundColor3 = Color3.new(1, 1, 1) }), 8)
        switch.Activated:Connect(function()
            selected[stat.id] = not selected[stat.id] or nil
            switch.BackgroundColor3 = selected[stat.id] and ACCENT or Color3.fromRGB(90, 90, 95)
            dot.Position = selected[stat.id] and O(22, 2) or O(2, 2)
        end)
    end

    pages[2] = statPage
    statTab.Activated:Connect(function() openTab(2) end)
    mainHit.Activated:Connect(function() openTab(1) end)

    local warned, turn = false, 0
    task.spawn(function()
        while alive do
            task.wait(1)
            local data = LP:FindFirstChild("Data")
            local points = data and data:FindFirstChild("Points")
            local chosen = {}
            for _, stat in ipairs(STATS) do
                if selected[stat.id] then chosen[#chosen + 1] = stat.id end
            end
            if commF and #chosen > 0 then
                if not points then
                    if not warned then warned = true notify("Stats: Data.Points not found") end
                elseif points.Value > 0 then
                    local before = points.Value
                    -- a few points per second; rotate the start so a lone point is shared fairly
                    local left = before
                    turn = turn + 1
                    for i = 0, #chosen - 1 do
                        local id = chosen[(turn + i) % #chosen + 1]
                        local amount = math.min(perTick, left)
                        if amount > 0 then
                            invoke("AddPoint", id, amount)
                            left = left - amount
                        end
                    end
                    task.wait(1)
                    if points.Value >= before and not warned then
                        warned = true
                        notify("Stats: server did not add points")
                    end
                end
            end
        end
    end)
end

---------------------------------------------------------------- FRUIT
-- "Cousin"/"Buy" and "StoreFruit" are the calls the redz file makes.
do
    local fruitTab = round(make("TextButton", win, O(8, 122), O(120, 32), { Text = "    Fruit", AutoButtonColor = false }))
    local fruitPage = make("Frame", win, O(140, 42), U(1, -148, 1, -50), { BackgroundTransparency = 1, Visible = false })
    pages[3] = fruitPage
    fruitTab.Activated:Connect(function() openTab(3) end)

    local roll = round(make("TextButton", fruitPage, O(0, 0), U(1, 0, 0, 36),
        { Text = "Random Fruit", Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Center }))
    -- remote and arguments measured with lttb_remote_log (Sea 1, buying by hand at Zioles)
    local BOX = "ZiolesGacha"
    local function show(v, depth)
        if type(v) ~= "table" then return tostring(v) end
        if depth > 2 then return "{...}" end
        local parts = {}
        for k, x in pairs(v) do parts[#parts + 1] = tostring(k) .. "=" .. show(x, depth + 1) end
        return "{" .. table.concat(parts, ", ") .. "}"
    end
    -- NPC path measured in the remote log; the ReplicatedStorage copy is an assumption for when it is streamed out
    local function findNpc()
        for _, root in ipairs({ workspace, RS }) do
            local folder = root:FindFirstChild("NPCs")
            local npc = folder and folder:FindFirstChild("Blox Fruit Gacha")
            if npc then return npc end
        end
    end
    local function flyTo(target)
        local last = os.clock()
        local limit = last + 180
        while alive and os.clock() < limit do
            local dt = Run.Heartbeat:Wait()
            local hum, root = parts(LP.Character)
            if not hum then return false end
            for _, p in ipairs(LP.Character:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
            local delta = target - root.Position
            if delta.Magnitude < 3 then return true end
            local pos = root.Position + delta.Unit * math.min(glide(delta.Magnitude, dt), delta.Magnitude)
            hum.Sit = false
            root.CFrame = upright(pos, root.CFrame.LookVector)
            root.AssemblyLinearVelocity = Vector3.zero
        end
        return false
    end
    local function travel(target) -- up, across, down, so the path stays out of the sea
        local _, root = parts(LP.Character)
        if not root then return false end
        local from = root.Position
        local high = math.max(from.Y, target.Y) + 80
        return flyTo(Vector3.new(from.X, high, from.Z)) and flyTo(Vector3.new(target.X, high, target.Z)) and flyTo(target)
    end

    -- where to stand, learned from the live NPC and kept on disk (never a hard-coded coordinate)
    local SAVE = "lttb_zioles_" .. game.PlaceId .. ".txt"
    -- stand position measured in game at PlaceId 85211729168715
    local DEFAULT = { ["85211729168715"] = Vector3.new(-1000.8362426757812, 8.363012313842773, 1723.67041015625) }
    local known = DEFAULT[string.format("%.0f", game.PlaceId)]
    pcall(function()
        local x, y, z = readfile(SAVE):match("^([^,]+),([^,]+),([^,]+)$")
        known = Vector3.new(tonumber(x), tonumber(y), tonumber(z))
    end)
    local function learn(npc)
        local pivot = npc:GetPivot()
        local spot = pivot.Position + pivot.LookVector * 5
        if known and (known - spot).Magnitude < 2 then return spot end
        known = spot
        pcall(writefile, SAVE, spot.X .. "," .. spot.Y .. "," .. spot.Z)
        popup("Đã ghi nhớ vị trí Zioles. Giờ bấm Random ở đâu cũng được.")
        return spot
    end
    task.spawn(function()
        while alive do
            local npc = findNpc()
            if npc then pcall(learn, npc) end
            task.wait(2)
        end
    end)

    -- COOLDOWN is read from the NPC's dialogue, not from the server; a refused buy retries after RETRY
    local COOLDOWN, RETRY = 2 * 3600 + 30, 15 * 60
    local TIMER = "lttb_roll_" .. LP.UserId .. "_" .. game.PlaceId .. ".txt"
    local nextAt = 0
    pcall(function() nextAt = tonumber(readfile(TIMER)) or 0 end)

    local rolling = false
    local function doRoll()
        if rolling then return end
        local npc = findNpc()
        if not npc and not known then popup("Lần đầu: hãy đến đứng gần Zioles để script ghi nhớ vị trí.") return end
        local _, root = parts(LP.Character)
        if not root then return end
        rolling = true
        local home = root.CFrame
        local farming = enabled
        if farming then setEnabled(false) end
        local got = false
        local bag = LP:FindFirstChild("Backpack")
        local added = bag and bag.ChildAdded:Connect(function(t)
            if t:IsA("Tool") and t.Name:find("Fruit") then got = true end
        end)
        local ok, err = pcall(function()
            local net = RS:WaitForChild("Modules", 10):WaitForChild("Net", 10)
            local gacha = net:WaitForChild("RF/GachaNetworkRF", 10)
            popup("Đang bay đến Zioles...")
            if not travel(npc and learn(npc) or known) then error("không bay đến được NPC", 0) end
            local waitEnd = os.clock() + 10
            repeat task.wait(0.5) npc = findNpc() until npc or os.clock() > waitEnd
            if not npc then error("đến nơi nhưng NPC chưa tải", 0) end
            if not travel(learn(npc)) then error("không bay đến được NPC", 0) end
            task.wait(1)
            RS.Remotes.OnTalkToNPC:FireServer(npc)
            gacha:InvokeServer({ SpokeNPC = "Blox Fruit Gacha", Context = "Check", BoxName = BOX })
            local check = gacha:InvokeServer({ Context = "Check", BoxName = BOX })
            print("[LTTB] Gacha Check", show(check, 1))
            local reply = gacha:InvokeServer({ Context = "Purchase", BoxName = BOX })
            print("[LTTB] Gacha Purchase", show(reply, 1))
            popup("Purchase: " .. show(reply, 1):sub(1, 160))
            task.wait(3)
            -- the reply of a successful buy was never captured, so this test is an assumption
            if reply == true or (reply ~= nil and reply ~= false and not show(reply, 1):find("Error")) then got = true end
        end)
        if added then added:Disconnect() end
        if got then
            nextAt = os.time() + COOLDOWN
            pcall(writefile, TIMER, tostring(nextAt))
        else
            nextAt = os.time() + RETRY
        end
        if not ok then popup("Random fruit lỗi: " .. tostring(err)) warn(err) end
        if not travel(home.Position) then popup("Không bay về được chỗ cũ") end
        if farming and alive then setEnabled(true) end
        rolling = false
    end
    roll.Activated:Connect(doRoll)

    local autoRow = round(make("Frame", fruitPage, O(0, 44), U(1, 0, 0, 36)))
    make("TextLabel", autoRow, O(12, 0), U(1, -70, 1, 0), { Text = "Auto Random Fruit", BackgroundTransparency = 1 })
    local autoSwitch = round(make("TextButton", autoRow, U(1, -52, 0.5, -10), O(40, 20),
        { Text = "", BackgroundColor3 = Color3.fromRGB(90, 90, 95), AutoButtonColor = false }), 10)
    local autoDot = round(make("Frame", autoSwitch, O(2, 2), O(16, 16), { BackgroundColor3 = Color3.new(1, 1, 1) }), 8)
    local autoRoll = false
    autoSwitch.Activated:Connect(function()
        autoRoll = not autoRoll
        autoSwitch.BackgroundColor3 = autoRoll and ACCENT or Color3.fromRGB(90, 90, 95)
        autoDot.Position = autoRoll and O(22, 2) or O(2, 2)
        local left = nextAt - os.time()
        if autoRoll and left > 0 then popup("Random tiếp theo sau " .. math.ceil(left / 60) .. " phút") end
    end)
    task.spawn(function()
        while alive do
            task.wait(1)
            if autoRoll and not rolling and os.time() >= nextAt and parts(LP.Character) then
                if findNpc() or known then
                    local ok, err = pcall(doRoll)
                    if not ok then
                        warn("[LTTB] auto random", err)
                        rolling, nextAt = false, os.time() + RETRY
                    end
                else
                    nextAt = os.time() + RETRY
                    popup("Auto Random: chưa biết vị trí Zioles")
                end
            end
        end
    end)

    local row = round(make("Frame", fruitPage, O(0, 88), U(1, 0, 0, 36)))
    make("TextLabel", row, O(12, 0), U(1, -70, 1, 0), { Text = "Auto Store Fruit", BackgroundTransparency = 1 })
    local switch = round(make("TextButton", row, U(1, -52, 0.5, -10), O(40, 20),
        { BackgroundColor3 = Color3.fromRGB(90, 90, 95), AutoButtonColor = false }), 10)
    local dot = round(make("Frame", switch, O(2, 2), O(16, 16), { BackgroundColor3 = Color3.new(1, 1, 1) }), 8)
    local storing = false
    local tried = setmetatable({}, { __mode = "k" }) -- one attempt per fruit, no spamming
    switch.Activated:Connect(function()
        storing = not storing
        if storing then table.clear(tried) end
        switch.BackgroundColor3 = storing and ACCENT or Color3.fromRGB(90, 90, 95)
        dot.Position = storing and O(22, 2) or O(2, 2)
    end)

    local function fruitsIn(container, list)
        for _, tool in ipairs(container and container:GetChildren() or {}) do
            if tool:IsA("Tool") and tool.Name:find("Fruit") and not tried[tool] then list[#list + 1] = tool end
        end
    end

    task.spawn(function()
        while alive do
            task.wait(1)
            local held = {}
            if storing and commF then
                fruitsIn(LP:FindFirstChild("Backpack"), held)
                fruitsIn(LP.Character, held)
            end
            if #held > 0 then
                -- every fruit is offered to the server, which refuses what it cannot take. No inventory
                -- check here: a skinned fruit may share its id with the plain one and be skipped wrongly.
                for _, tool in ipairs(held) do
                    local id = tool:GetAttribute("OriginalName")
                    if not id then
                        local base = tool.Name:gsub(" Fruit$", "")
                        id = base .. "-" .. base
                    end
                    tried[tool] = true
                    local sent, reply = invoke("StoreFruit", id, tool)
                    task.wait(0.5)
                    if sent and not tool.Parent then
                        notify("Stored: " .. tool.Name)
                    else
                        notify("Not stored: " .. tool.Name .. " [" .. id .. "] " .. tostring(reply))
                    end
                end
            end
        end
    end)
end

local function unload()
    alive = false
    setEnabled(false)
    for _, c in ipairs(conns) do c:Disconnect() end
    gui:Destroy()
    env.BF_Unload = nil
end
env.BF_Unload = unload
closeBtn.Activated:Connect(unload)

task.spawn(function()
    local ok, result = pcall(ensureTeam)
    if ok and result then log("Team:", result) else log("Team not set:", result) end
    local failures = 0
    while alive do
        if enabled then
            local fine, err = pcall(farmTick)
            if fine then
                failures = 0
            else
                failures = failures + 1
                log("Error:", err)
                if failures == 1 then notify("Error: " .. tostring(err)) end
                if failures >= 5 then setEnabled(false) notify("Stopped: " .. tostring(err)) end
                task.wait(1)
            end
        end
        task.wait(0.05)
    end
end)
end

local ok, err = pcall(main)
if not ok then notify("Error: " .. tostring(err)) warn(err) end
