local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer

-- ===== ที่วาง GUI =====
local HOST
do
    local ok, p = pcall(function()
        return (gethui and gethui()) or game:GetService("CoreGui")
    end)
    HOST = (ok and p) or lp:WaitForChild("PlayerGui")
end

for _, h in ipairs({HOST, lp:WaitForChild("PlayerGui")}) do
    local o = h:FindFirstChild("CustomMenuGui")
    if o then o:Destroy() end
end

-- ===== ตัวเก็บสิ่งที่ต้องล้างตอนปิดเมนู =====
-- ใช้ keep(connection) กับ connection หรือ Instance ที่โค้ดคุณสร้างเอง
local cleanups = {}
local function keep(x)
    table.insert(cleanups, x)
    return x
end
local function cleanupAll()
    for _, x in ipairs(cleanups) do
        pcall(function()
            local t = typeof(x)
            if t == "RBXScriptConnection" then
                x:Disconnect()
            elseif t == "Instance" then
                x:Destroy()
            elseif t == "function" then
                x()
            end
        end)
    end
    table.clear(cleanups)
end

-- ===== หน้าต่าง =====
local WIN_W = 260
local OFF_COLOR = Color3.fromRGB(80, 80, 95)
local ON_COLOR = Color3.fromRGB(90, 140, 255)
local ITEM_COLOR = Color3.fromRGB(44, 44, 56)
local TEXT_COLOR = Color3.fromRGB(235, 235, 240)
local FONT = Enum.Font.SourceSansBold

local sg = Instance.new("ScreenGui")
sg.Name = "CustomMenuGui"
sg.ResetOnSpawn = false
local okParent = pcall(function() sg.Parent = HOST end)
if not okParent or sg.Parent ~= HOST then
    sg.Parent = lp:WaitForChild("PlayerGui")
end

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(WIN_W, 200)
main.Position = UDim2.fromOffset(40, 60)
main.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
main.BorderSizePixel = 0
main.ClipsDescendants = true
main.Parent = sg
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

local bar = Instance.new("Frame")
bar.Size = UDim2.new(1, 0, 0, 32)
bar.BackgroundColor3 = Color3.fromRGB(36, 36, 46)
bar.BorderSizePixel = 0
bar.Active = true
bar.Parent = main

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -80, 1, 0)
title.Position = UDim2.fromOffset(10, 0)
title.BackgroundTransparency = 1
title.Text = "My Menu"
title.TextColor3 = TEXT_COLOR
title.Font = FONT
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = bar

local function smallBtn(text, x, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(30, 22)
    b.Position = UDim2.new(1, x, 0, 5)
    b.BackgroundColor3 = color
    b.Text = text
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = FONT
    b.TextSize = 16
    b.Parent = bar
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    return b
end

local minBtn = smallBtn("-", -66, Color3.fromRGB(60, 60, 76))
local closeBtn = smallBtn("X", -34, Color3.fromRGB(200, 70, 70))

local body = Instance.new("Frame")
body.Size = UDim2.new(1, 0, 1, -32)
body.Position = UDim2.fromOffset(0, 32)
body.BackgroundTransparency = 1
body.Parent = main

local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 8)
pad.PaddingLeft = UDim.new(0, 12)
pad.PaddingRight = UDim.new(0, 12)
pad.Parent = body

local list = Instance.new("UIListLayout")
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 6)
list.Parent = body

local rowCount = 0
local toggles = {}

local function nextOrder()
    rowCount = rowCount + 1
    return rowCount
end

-- ===== ส่วนประกอบ =====

-- สวิตช์เปิด/ปิด: onFn(isActive) ทำงานตอนเปิด, offFn() ทำงานตอนปิด
-- isActive() คืนค่า true ตราบที่สวิตช์ยังเปิดอยู่ (ใช้คุมลูป)
local function addToggle(text, onFn, offFn)
    local state, session = false, 0

    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 38)
    b.BackgroundColor3 = OFF_COLOR
    b.Text = text .. ": OFF"
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = FONT
    b.TextSize = 17
    b.LayoutOrder = nextOrder()
    b.Parent = body
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

    local obj = {}

    local function render()
        b.Text = text .. ": " .. (state and "ON" or "OFF")
        b.BackgroundColor3 = state and ON_COLOR or OFF_COLOR
    end

    function obj.Set(v)
        v = v and true or false
        if v == state then return end
        state = v
        session = session + 1
        render()
        if state then
            local id = session
            local function isActive()
                return state and session == id
            end
            if onFn then
                task.spawn(function()
                    local ok, err = pcall(onFn, isActive)
                    if not ok then warn("[" .. text .. "] on error:", err) end
                end)
            end
        else
            if offFn then
                local ok, err = pcall(offFn)
                if not ok then warn("[" .. text .. "] off error:", err) end
            end
        end
    end

    function obj.Get()
        return state
    end

    b.Activated:Connect(function()
        obj.Set(not state)
    end)

    toggles[#toggles + 1] = obj
    return obj
end

-- ปุ่มกดครั้งเดียว
local function addButton(text, fn)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, 0, 0, 38)
    b.BackgroundColor3 = ON_COLOR
    b.Text = text
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = FONT
    b.TextSize = 17
    b.LayoutOrder = nextOrder()
    b.Parent = body
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    b.Activated:Connect(function()
        if fn then
            task.spawn(function()
                local ok, err = pcall(fn)
                if not ok then warn("[" .. text .. "] error:", err) end
            end)
        end
    end)
    return b
end

-- ค่าตัวเลข: ปุ่ม +/- และพิมพ์เองได้ callback(value) ถูกเรียกเมื่อค่าเปลี่ยน
local function addStepper(text, min, max, step, default, callback)
    local value = math.clamp(default, min, max)

    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 38)
    row.BackgroundColor3 = ITEM_COLOR
    row.LayoutOrder = nextOrder()
    row.Parent = body
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -140, 1, 0)
    lbl.Position = UDim2.fromOffset(12, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = TEXT_COLOR
    lbl.Font = FONT
    lbl.TextSize = 16
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local minus = Instance.new("TextButton")
    minus.Size = UDim2.fromOffset(28, 26)
    minus.Position = UDim2.new(1, -122, 0.5, -13)
    minus.BackgroundColor3 = OFF_COLOR
    minus.Text = "-"
    minus.TextColor3 = TEXT_COLOR
    minus.Font = FONT
    minus.TextSize = 18
    minus.Parent = row
    Instance.new("UICorner", minus).CornerRadius = UDim.new(0, 6)

    local box = Instance.new("TextBox")
    box.Size = UDim2.fromOffset(46, 26)
    box.Position = UDim2.new(1, -90, 0.5, -13)
    box.BackgroundColor3 = Color3.fromRGB(36, 36, 46)
    box.Text = tostring(value)
    box.TextColor3 = TEXT_COLOR
    box.Font = FONT
    box.TextSize = 15
    box.ClearTextOnFocus = false
    box.Parent = row
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)

    local plus = Instance.new("TextButton")
    plus.Size = UDim2.fromOffset(28, 26)
    plus.Position = UDim2.new(1, -38, 0.5, -13)
    plus.BackgroundColor3 = ON_COLOR
    plus.Text = "+"
    plus.TextColor3 = Color3.new(1, 1, 1)
    plus.Font = FONT
    plus.TextSize = 18
    plus.Parent = row
    Instance.new("UICorner", plus).CornerRadius = UDim.new(0, 6)

    local obj = {}
    function obj.Set(v)
        value = math.clamp(v, min, max)
        box.Text = tostring(value)
        if callback then
            local ok, err = pcall(callback, value)
            if not ok then warn("[" .. text .. "] error:", err) end
        end
    end
    function obj.Get()
        return value
    end

    minus.Activated:Connect(function() obj.Set(value - step) end)
    plus.Activated:Connect(function() obj.Set(value + step) end)
    box.FocusLost:Connect(function()
        obj.Set(tonumber(box.Text) or value)
    end)

    return obj
end

--=============== WARZ SIAM | PRO SCRIPT (NO GUI) ===============
-- Aimbot หัว/ตัว + กระสุนตรง (No Spread) + No Recoil + Reload เร็ว + Anti-AFK
--===============

--======== ตั้งค่าตรงนี้ ========
local CONFIG = {
    Aimbot       = true,   -- true = ล็อกเป้าอัตโนมัติ
    AimPart      = "Head", -- "Head" = หัว / "Body" = ตัว
    AimRange     = 400,    -- ระยะล็อกเป้า (studs)
    Smoothness   = 0.55,   -- 0 = ล็อกแข็ง, 1 = หน่วงมาก
    TargetsPlayers = false,-- true = ล็อกผู้เล่นด้วย (PvP)
    NoSpread     = true,
    NoRecoil     = true,
    FastReload   = true,
    ReloadTime   = 0.2,
    AntiAFK      = true,
}
--================================

local Players  = game:GetService("Players")
local RS       = game:GetService("RunService")
local Cam      = workspace.CurrentCamera
local LP       = Players.LocalPlayer

local function unlock(t) pcall(function() if setreadonly then setreadonly(t, false) end end) return t end

--=========== 1) ปรับ Config เกม (กระสุนตรง / แรงดีด) ============
local ok, GP = pcall(require, game.ReplicatedStorage.Config.GameplayParams)
if ok then unlock(GP)
    if CONFIG.NoSpread then
        for _, k in ipairs({"GlobalSpreadMod","SpreadRecoilMod_Moving","SpreadRecoilMod_Running","SpreadRecoilMod_Aim","SpreadModShotgun_Aim","SpreadModShotgun_Crouch","ZeroSpreadDelayBetweenShots"}) do
            if GP[k] ~= nil then pcall(function() GP[k] = 0 end) end
        end
    end
    if CONFIG.NoRecoil then
        for _, k in ipairs({"MaxVerticalRecoil","MaxHorizontalRecoil"}) do
            if GP[k] ~= nil then pcall(function() GP[k] = 0 end) end
        end
    end
end

--=========== 2) ปรับสเตตปืนทุกกระบอก ============
local Wok, Weapons = pcall(require, game.ReplicatedStorage.Config.Items.Weapons)
if Wok then unlock(Weapons)
    for _, w in pairs(Weapons) do
        if type(w) == "table" then unlock(w)
            if CONFIG.NoSpread   and w.spread     ~= nil then pcall(function() w.spread = 0 end) end
            if CONFIG.NoRecoil   and w.recoil     ~= nil then pcall(function() w.recoil = 0 end) end
            if CONFIG.FastReload and w.reloadTime ~= nil then pcall(function() w.reloadTime = CONFIG.ReloadTime end) end
        end
    end
end

--=========== 3) Aimbot ============
local BoneHit = require(game.ReplicatedStorage.Shared.BoneHit)
local function boneName(model)
    if CONFIG.AimPart == "Head" then return "Bip01_Head" end
    local hum = model:FindFirstChildOfClass("Humanoid")
    return (hum and hum.RigType == Enum.HumanoidRigType.R15) and "UpperTorso" or "Bip01_Spine1"
end

local function getTargets()
    local list = {}
    local Z = workspace:FindFirstChild("Zombies")
    if Z then for _, m in ipairs(Z:GetChildren()) do
        local hum = m:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 and (m.PrimaryPart or m:FindFirstChild("Bip01_Head")) then
            table.insert(list, {model = m, hum = hum})
        end
    end end
    if CONFIG.TargetsPlayers then
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= LP and pl.Character and pl.Character:FindFirstChildOfClass("Humanoid") and pl.Character.Humanoid.Health > 0 then
                table.insert(list, {model = pl.Character, hum = pl.Character.Humanoid})
            end
        end
    end
    return list
end

local function pickTarget()
    local best, bestDist = nil, CONFIG.AimRange
    local origin = Cam.CFrame.Position
    local fwd = Cam.CFrame.LookVector
    for _, t in ipairs(getTargets()) do
        local bp = t.model:FindFirstChild(boneName(t.model)) or t.model.PrimaryPart
        if bp and bp:IsA("BasePart") then
            local pos = bp.Position
            local dist = (pos - origin).Magnitude
            if dist <= bestDist then
                local hit = BoneHit.cast(origin, (pos - origin).Unit * dist, {t.model})
                if hit and hit.model == t.model then
                    local ang = math.deg(math.acos(math.clamp(fwd:Dot((pos - origin).Unit), -1, 1)))
                    if ang <= 60 and (not best or ang < best.ang) then
                        best = {model = t.model, pos = pos, ang = ang}
                    end
                end
            end
        end
    end
    return best
end

RS:BindToRenderStep("WarZ_Aimbot", Enum.RenderPriority.Camera.Value + 1, function()
    if not CONFIG.Aimbot then return end
    local t = pickTarget()
    if t and t.pos then
        local smooth = 1 - math.clamp(CONFIG.Smoothness, 0, 0.95)
        Cam.CFrame = Cam.CFrame:Lerp(CFrame.lookAt(Cam.CFrame.Position, t.pos), math.max(smooth, 0.05))
    end
end)

--=========== 4) Anti-AFK ============
if CONFIG.AntiAFK then
    LP.Idled:Connect(function()
        local VU = game:GetService("VirtualUser")
        VU:CaptureController(); VU:ClickButton2(Vector2.new())
    end)
end

getgenv().WarZConfig = CONFIG
print("[WarZ Pro] โหลดสำเร็จ | Aimbot="..tostring(CONFIG.Aimbot).." | Part="..CONFIG.AimPart.." | NoSpread+NoRecoil+FastReload เปิดแล้ว")

-- ช่อง 1: สวิตช์ (เปิด/ปิด)
local feature1 = addToggle("Feature 1", function(isActive)
    -- ===== วางโค้ดตรงนี้ (ทำงานตอน "เปิด") =====
    -- ถ้าต้องการลูป ให้ใช้: while isActive() do ... task.wait(0.1) end


    -- ===========================================
end, function()
    -- ===== วางโค้ดตรงนี้ (ทำงานตอน "ปิด") =====


    -- ===========================================
end)

-- ช่อง 2: สวิตช์ (เปิด/ปิด)
local feature2 = addToggle("Feature 2", function(isActive)
    -- ===== วางโค้ดตรงนี้ (ทำงานตอน "เปิด") =====


    -- ===========================================
end, function()
    -- ===== วางโค้ดตรงนี้ (ทำงานตอน "ปิด") =====


    -- ===========================================
end)

-- ช่อง 3: ปุ่มกดครั้งเดียว
addButton("Run Action", function()
    -- ===== วางโค้ดตรงนี้ (ทำงานเมื่อกดปุ่ม) =====


    -- ===========================================
end)

-- ช่อง 4: ค่าตัวเลข (ชื่อ, ต่ำสุด, สูงสุด, ขั้นละ, ค่าเริ่มต้น)
local value1 = addStepper("Value", 0, 100, 5, 50, function(v)
    -- ===== วางโค้ดตรงนี้ (ทำงานเมื่อค่าเปลี่ยน, v = ค่าปัจจุบัน) =====


    -- ===========================================
end)

-- อ่านค่าจากที่อื่นได้ด้วย: feature1.Get() / value1.Get()

-- ==========================================================
-- ==========================================================

-- ปรับความสูงหน้าต่างตามจำนวนแถว
local FULL_SIZE = UDim2.fromOffset(WIN_W, 32 + 8 + rowCount * 44 + 4)
local MINI_SIZE = UDim2.fromOffset(WIN_W, 32)
main.Size = FULL_SIZE

-- ย่อ/ขยาย
local minimized = false
minBtn.Activated:Connect(function()
    minimized = not minimized
    body.Visible = not minimized
    main.Size = minimized and MINI_SIZE or FULL_SIZE
    minBtn.Text = minimized and "+" or "-"
end)

-- ลากย้ายหน้าต่าง (เมาส์ + สัมผัส)
local dragging, dragStart, startPos
bar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)
keep(UIS.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        main.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + d.X,
            startPos.Y.Scale, startPos.Y.Offset + d.Y
        )
    end
end))

-- ปิดเมนู: ปิดสวิตช์ทั้งหมดก่อน แล้วล้างทุกอย่าง
closeBtn.Activated:Connect(function()
    for _, t in ipairs(toggles) do
        t.Set(false)
    end
    cleanupAll()
    sg:Destroy()
end)
