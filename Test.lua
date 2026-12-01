-- ============================================================
-- PART 1 : CORE (สคริปต์เพียว ไม่มี UI)  |  WarZPVP ESP
-- ESP: ชื่อ / กรอบ / โครงกระดูก / หลอดเลือด / ระยะห่าง (สูงสุด 2000 ปรับได้)
-- Auto Loot | Auto Med | No-Spread (คงแรงถีบปืน)
-- ============================================================
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

if getgenv().WarzCore then pcall(function() getgenv().WarzCore.Destroy() end) end

local Core = { Running = true, Flags = {
	ESP = false,
	Box = true, Name = true, Health = true, Skeleton = true, Distance = true,
	MaxDist = 2000,          -- หน่วยเดียวกับที่โชว์เป็น "m" (ปรับได้)
	AutoLoot = false, LootDist = 80, LootFilter = "",
	AutoMed = false, MedThreshold = 65,
	NoSpread = false,
}}
getgenv().WarzCore = Core
local F = Core.Flags

-- ================= utils =================
local function mk(cls, parent, props)
	local i = Instance.new(cls)
	for k, v in pairs(props) do i[k] = v end
	if parent then i.Parent = parent end
	return i
end

local function hum(pl)
	local ch = pl.Character
	if not ch then return nil end
	return ch:FindFirstChildOfClass("Humanoid")
end

local function getRig(pl)
	local hv = workspace:FindFirstChild("HeroVisualsLocal")
	if hv then
		for _, m in ipairs(hv:GetChildren()) do
			if m:GetAttribute("WarzOwnerUserId") == pl.UserId then
				local rig = m:FindFirstChild("LiveAim")
				if rig then return rig end
			end
		end
	end
	return pl.Character
end

local function w2s(v3)
	local c = workspace.CurrentCamera
	if not c then return nil end
	local s, on = c:WorldToViewportPoint(v3)
	if not on or s.Z < 0 then return nil end
	return Vector2.new(s.X, s.Y)
end

-- ================= ESP GUI =================
local sg = mk("ScreenGui", (gethui and gethui()) or game:GetService("CoreGui"), {
	Name = "WZ_ESP", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100,
})
Core.ESPGui = sg

local BOXPARTS = { "Head","Body","Legs","Arms","HEADHELMET","ARMOR_Rebel_Heavy","RootPart",
	"HumanoidRootPart","UpperTorso","LowerTorso","Torso" }

local function screenBounds(rig)
	local minX, minY, maxX, maxY, found
	for _, name in ipairs(BOXPARTS) do
		local p = rig:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			found = true
			local cf, sz = p.CFrame, p.Size
			for i = 0, 7 do
				local ax = (i % 2 == 0) and -0.5 or 0.5
				local ay = (math.floor(i / 2) % 2 == 0) and -0.5 or 0.5
				local az = (math.floor(i / 4) % 2 == 0) and -0.5 or 0.5
				local v = w2s(cf * Vector3.new(ax * sz.X, ay * sz.Y, az * sz.Z))
				if v then
					minX = math.min(minX or v.X, v.X)
					maxX = math.max(maxX or v.X, v.X)
					minY = math.min(minY or v.Y, v.Y)
					maxY = math.max(maxY or v.Y, v.Y)
				end
			end
		end
	end
	if not found or not minX then return nil end
	if (maxX - minX) < 2 or (maxY - minY) < 2 then return nil end
	return minX, minY, maxX, maxY
end

local function mkLine(parent)
	return mk("Frame", parent, {
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1,1,1),
		BorderSizePixel = 0, Size = UDim2.fromOffset(1,1), Visible = false, ZIndex = 2,
	})
end

local function drawLine(f, a, b, color)
	local d = b - a
	local len = d.Magnitude
	if len < 2 then f.Visible = false return end
	f.Visible = true
	f.Position = UDim2.fromOffset((a.X + b.X) * 0.5, (a.Y + b.Y) * 0.5)
	f.Size = UDim2.fromOffset(len, 1)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.BackgroundColor3 = color
end

local function makeObj()
	local o = {}
	o.box = mk("Frame", sg, { BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromOffset(10,10), Visible = false, ZIndex = 1 })
	o.stroke = mk("UIStroke", o.box, { Thickness = 1.4, Color = Color3.fromRGB(0,255,140) })
	o.name = mk("TextLabel", sg, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5,1),
		Size = UDim2.fromOffset(190,15), Font = Enum.Font.GothamBold, TextSize = 13,
		TextColor3 = Color3.new(1,1,1), TextStrokeTransparency = 0.35, Visible = false, ZIndex = 3, Text = "" })
	o.dist = mk("TextLabel", sg, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5,0),
		Size = UDim2.fromOffset(120,14), Font = Enum.Font.GothamMedium, TextSize = 12,
		TextColor3 = Color3.fromRGB(0,255,140), TextStrokeTransparency = 0.5, Visible = false, ZIndex = 3, Text = "" })
	o.hpBack = mk("Frame", sg, { BackgroundColor3 = Color3.fromRGB(15,15,15),
		BackgroundTransparency = 0.3, BorderSizePixel = 0, Size = UDim2.fromOffset(3,40), Visible = false, ZIndex = 2 })
	o.hpFill = mk("Frame", o.hpBack, { BackgroundColor3 = Color3.fromRGB(0,255,120),
		BorderSizePixel = 0, AnchorPoint = Vector2.new(0,1), Position = UDim2.fromScale(0,1), Size = UDim2.fromScale(1,1) })
	o.lines = {}
	for i = 1, 8 do o.lines[i] = mkLine(sg) end
	function o.destroy()
		o.box:Destroy(); o.name:Destroy(); o.dist:Destroy(); o.hpBack:Destroy()
		for _, l in ipairs(o.lines) do l:Destroy() end
	end
	return o
end

local objs = {}

local function hideObj(o)
	if not o then return end
	o.box.Visible = false
	o.name.Visible = false
	o.dist.Visible = false
	o.hpBack.Visible = false
	for _, l in ipairs(o.lines) do l.Visible = false end
end

local function hideAll()
	for _, o in pairs(objs) do hideObj(o) end
end

local function skelPairs(rig)
	local g = function(n)
		local p = rig:FindFirstChild(n)
		return (p and p:IsA("BasePart")) and p or nil
	end
	local head, body, legs = g("Head"), g("Body"), g("Legs")
	local arms = g("Arms")
	local root = g("RootPart") or g("HumanoidRootPart")
	local list = {}
	local function add(a, b) if a and b then list[#list + 1] = { a, b } end end
	if head and body then add(head.Position, body.Position) end
	if body and legs then add(body.Position, legs.Position) end
	if legs and root then add(legs.Position, root.Position) end
	if arms then
		local half = arms.CFrame:VectorToWorldSpace(Vector3.new(arms.Size.X * 0.5, 0, 0))
		local anchor = head and head.Position or arms.Position
		add(arms.Position - half, anchor)
		add(arms.Position + half, anchor)
	end
	return list
end

local function render()
	if not Core.Running then return end
	if not F.ESP then
		if not Core._hid then hideAll() Core._hid = true end
		return
	end
	Core._hid = false
	local cav = workspace.CurrentCamera
	local camPos = cav and cav.CFrame.Position or Vector3.zero
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= LP then
			local o, valid = objs[pl], false
			local h = hum(pl)
			local rig = getRig(pl)
			if rig and h and h.Health > 0 then
				local root = rig:FindFirstChild("RootPart") or rig:FindFirstChild("HumanoidRootPart") or rig.PrimaryPart
				if root then
					local dist = (root.Position - camPos).Magnitude
					if dist <= F.MaxDist then
						local minX, minY, maxX, maxY = screenBounds(rig)
						if minX then
							valid = true
							if not o then o = makeObj() objs[pl] = o end
							local pct = h.Health / math.max(h.MaxHealth, 1)
							local col = Color3.fromRGB(0,255,140)
							if pct < 0.35 then col = Color3.fromRGB(255,70,70)
							elseif pct < 0.7 then col = Color3.fromRGB(255,200,50) end

							o.box.Visible = F.Box
							if F.Box then
								o.box.Position = UDim2.fromOffset(minX, minY)
								o.box.Size = UDim2.fromOffset(maxX - minX, maxY - minY)
								o.stroke.Color = col
							end

							o.name.Visible = F.Name
							if F.Name then
								o.name.Text = pl.Name
								o.name.TextColor3 = col
								o.name.Position = UDim2.fromOffset((minX + maxX) * 0.5, minY - 2)
							end

							o.dist.Visible = F.Distance
							if F.Distance then
								o.dist.Text = string.format("%d m", math.floor(dist))
								o.dist.TextColor3 = col
								o.dist.Position = UDim2.fromOffset((minX + maxX) * 0.5, maxY + 2)
							end

							o.hpBack.Visible = F.Health
							if F.Health then
								o.hpBack.Position = UDim2.fromOffset(minX - 6, minY)
								o.hpBack.Size = UDim2.fromOffset(3, math.max(maxY - minY, 10))
								o.hpFill.BackgroundColor3 = col
								o.hpFill.Size = UDim2.fromScale(1, math.clamp(pct, 0, 1))
							end

							local idx = 0
							if F.Skeleton then
								for _, pr in ipairs(skelPairs(rig)) do
									local a, b = w2s(pr[1]), w2s(pr[2])
									if a and b then
										idx = idx + 1
										local l = o.lines[idx]
										if l then drawLine(l, a, b, col) end
									end
								end
							end
							for i = idx + 1, #o.lines do o.lines[i].Visible = false end
						end
					end
				end
			end
			if not valid then hideObj(o) end
		end
	end
end

Players.PlayerRemoving:Connect(function(pl)
	local o = objs[pl]
	if o then pcall(o.destroy) objs[pl] = nil end
end)

-- ================= AUTO LOOT =================
local Remotes = RS:WaitForChild("Remotes")
local Pickup = Remotes:WaitForChild("PickupLoot")
local UseItem = Remotes:WaitForChild("UseItem")
local lootSeq = 0
local LootHold = 1.05
pcall(function()
	local sk = RS.Shared:FindFirstChild("WarzSkills")
	if sk then
		local m = require(sk)
		if type(m.LootHoldSec) == "function" then LootHold = tonumber(m.LootHoldSec()) or 1 end
	end
end)
LootHold = math.max(LootHold, 0.4) + 0.05

local function autoLootStep()
	local folder = workspace:FindFirstChild("WarzLoot")
	if not folder then return end
	local h = hum(LP)
	if not h or h.Health <= 0 then return end
	local ch = LP.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local filt = F.LootFilter
	local best, bestD
	for _, m in ipairs(folder:GetChildren()) do
		local uid = m:GetAttribute("LootUid")
		local marker = m:FindFirstChild("LootMarker")
		if uid and marker then
			local nm = tostring(m:GetAttribute("LootName") or m.Name)
			if filt == "" or nm:lower():find(filt:lower(), 1, true) then
				local d = (marker.Position - hrp.Position).Magnitude
				if d <= F.LootDist and (not bestD or d < bestD) then
					best, bestD = uid, d
				end
			end
		end
	end
	if best then
		lootSeq = lootSeq + 1
		pcall(function() Pickup:FireServer(best, "prep", lootSeq) end)
		task.wait(LootHold)
		if not Core.Running then return end
		pcall(function() Pickup:FireServer(best, "use", lootSeq) end)
	end
end

-- ================= AUTO MED =================
local MED_IDS = { "Medkit", "BandagesDX", "Bandage", "MedBag", "FirstAid" }
local medCache, medLast = nil, 0

local function medCdLeft()
	local untilT = tonumber(LP:GetAttribute("WarzMedCooldownUntil")) or 0
	if untilT > 0 then
		local left = untilT - workspace:GetServerTimeNow()
		if left > 0 then return left end
	end
	return math.max(0, tonumber(LP:GetAttribute("WarzMedCdLeft")) or 0)
end

local function autoMedStep()
	local h = hum(LP)
	if not h or h.Health <= 0 then return end
	if (h.Health / math.max(h.MaxHealth, 1)) * 100 > F.MedThreshold then return end
	if medCdLeft() > 0.15 then return end
	if os.clock() - medLast < 0.6 then return end
	medLast = os.clock()
	if medCache then
		pcall(function() UseItem:FireServer(medCache[1], medCache[2], nil, nil, true) end)
		return
	end
	for slot = 3, 6 do
		for _, id in ipairs(MED_IDS) do
			if not Core.Running then return end
			local before = h.Health
			pcall(function() UseItem:FireServer(slot, id, nil, nil, true) end)
			task.wait(0.3)
			local h2 = hum(LP)
			if h2 and h2.Health > before + 0.01 then
				medCache = { slot, id }
				return
			end
		end
	end
end

-- ================= NO-SPREAD (คงแรงถีบ) =================
local spreadMod, origSpread
pcall(function()
	local m = RS.Shared:FindFirstChild("WarzSpread")
	if m then
		spreadMod = require(m)
		origSpread = spreadMod.ApplySpread
	end
end)

local function applySpread(on)
	if not spreadMod or not origSpread then return end
	if on then
		spreadMod.ApplySpread = function(dir, ...)
			if typeof(dir) == "Vector3" and dir.Magnitude > 0.0001 then return dir.Unit end
			return dir
		end
	else
		spreadMod.ApplySpread = origSpread
	end
end

-- ================= LOOPS =================
local conn = RunService.RenderStepped:Connect(function()
	if not Core.Running then return end
	pcall(render)
end)

task.spawn(function()
	while Core.Running do
		if F.AutoLoot then pcall(autoLootStep) end
		if F.AutoMed then pcall(autoMedStep) end
		if Core._spread ~= F.NoSpread then
			Core._spread = F.NoSpread
			pcall(applySpread, F.NoSpread)
		end
		task.wait(0.1)
	end
end)

-- ================= DESTROY =================
function Core.Destroy()
	Core.Running = false
	pcall(applySpread, false)
	if conn then pcall(function() conn:Disconnect() end) end
	for pl, o in pairs(objs) do pcall(o.destroy) objs[pl] = nil end
	if sg then pcall(function() sg:Destroy() end) end
	if getgenv().WarzCore == Core then getgenv().WarzCore = nil end
end
-- ============================================================
-- PART 2 : UI (ต้องรัน PART 1 ก่อน)  |  วางต่อ PART 1 = โหมดรวม
-- ============================================================
local Core = getgenv().WarzCore
if not Core then return warn("[WZ] ต้องรัน PART 1 (CORE) ก่อน แล้วค่อยรัน UI") end
local F = Core.Flags

local function mk(cls, parent, props)
	local i = Instance.new(cls)
	for k, v in pairs(props) do i[k] = v end
	if parent then i.Parent = parent end
	return i
end

local ON, OFF = Color3.fromRGB(0,200,110), Color3.fromRGB(45,48,58)

if Core.UIGui then pcall(function() Core.UIGui:Destroy() end) end
local ui = mk("ScreenGui", (gethui and gethui()) or game:GetService("CoreGui"), {
	Name = "WZ_UI", ResetOnSpawn = false, DisplayOrder = 101,
})
Core.UIGui = ui

local win = mk("Frame", ui, {
	Size = UDim2.fromOffset(292, 420), Position = UDim2.fromOffset(24, 70),
	BackgroundColor3 = Color3.fromRGB(18,20,26), BorderSizePixel = 0, Active = true,
})
mk("UICorner", win, { CornerRadius = UDim.new(0,10) })
mk("UIStroke", win, { Color = Color3.fromRGB(0,255,140), Thickness = 1, Transparency = 0.5 })

local bar = mk("Frame", win, {
	Size = UDim2.new(1,0,0,34), BackgroundColor3 = Color3.fromRGB(26,30,38), BorderSizePixel = 0,
})
mk("UICorner", bar, { CornerRadius = UDim.new(0,10) })
mk("TextLabel", bar, {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(12,0), Size = UDim2.new(1,-100,1,0),
	Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.fromRGB(0,255,150),
	TextXAlignment = Enum.TextXAlignment.Left, Text = "WZ ESP • PANEL",
})

local body = mk("ScrollingFrame", win, {
	Position = UDim2.fromOffset(0,38), Size = UDim2.new(1,-8,1,-46), BackgroundTransparency = 1,
	BorderSizePixel = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 3, ScrollBarImageColor3 = Color3.fromRGB(0,255,140),
})
mk("UIListLayout", body, { Padding = UDim.new(0,4), SortOrder = Enum.SortOrder.LayoutOrder })
mk("UIPadding", body, { PaddingLeft = UDim.new(0,8), PaddingRight = UDim.new(0,8), PaddingTop = UDim.new(0,6) })

local minBtn = mk("TextButton", bar, {
	Size = UDim2.fromOffset(26,22), Position = UDim2.new(1,-58,0.5,-11), BackgroundColor3 = OFF,
	BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.new(1,1,1), Text = "−",
})
mk("UICorner", minBtn, { CornerRadius = UDim.new(0,6) })

local closeBtn = mk("TextButton", bar, {
	Size = UDim2.fromOffset(26,22), Position = UDim2.new(1,-28,0.5,-11), BackgroundColor3 = Color3.fromRGB(150,45,45),
	BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.new(1,1,1), Text = "×",
})
mk("UICorner", closeBtn, { CornerRadius = UDim.new(0,6) })

local function label(t)
	return mk("TextLabel", body, {
		Size = UDim2.new(1,0,0,20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
		TextSize = 12, TextColor3 = Color3.fromRGB(0,255,150),
		TextXAlignment = Enum.TextXAlignment.Left, Text = t,
	})
end

local function toggle(t, key)
	local row = mk("Frame", body, { Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1 })
	mk("TextLabel", row, {
		Size = UDim2.new(1,-60,1,0), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
		TextSize = 13, TextColor3 = Color3.fromRGB(225,230,240),
		TextXAlignment = Enum.TextXAlignment.Left, Text = t,
	})
	local b = mk("TextButton", row, {
		Size = UDim2.fromOffset(50,22), Position = UDim2.new(1,-50,0.5,-11), BorderSizePixel = 0,
		Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = Color3.new(1,1,1), Text = "OFF",
	})
	mk("UICorner", b, { CornerRadius = UDim.new(0,6) })
	local function sync()
		b.Text = F[key] and "ON" or "OFF"
		b.BackgroundColor3 = F[key] and ON or OFF
	end
	b.MouseButton1Click:Connect(function() F[key] = not F[key] sync() end)
	sync()
end

local function step(t, key, inc, mn, mx, suffix)
	local row = mk("Frame", body, { Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1 })
	mk("TextLabel", row, {
		Size = UDim2.new(1,-140,1,0), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
		TextSize = 13, TextColor3 = Color3.fromRGB(225,230,240),
		TextXAlignment = Enum.TextXAlignment.Left, Text = t,
	})
	local val = mk("TextLabel", row, {
		Size = UDim2.fromOffset(64,22), Position = UDim2.new(1,-124,0.5,-11), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromRGB(0,255,150), Text = "",
	})
	local function mkb(txt, x)
		local b = mk("TextButton", row, {
			Size = UDim2.fromOffset(26,22), Position = UDim2.new(1,x,0.5,-11), BackgroundColor3 = OFF,
			BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.new(1,1,1), Text = txt,
		})
		mk("UICorner", b, { CornerRadius = UDim.new(0,6) })
		return b
	end
	local minus, plus = mkb("−", -56), mkb("+", -26)
	local function sync() val.Text = tostring(F[key]) .. (suffix or "") end
	minus.MouseButton1Click:Connect(function() F[key] = math.clamp(F[key] - inc, mn, mx) sync() end)
	plus.MouseButton1Click:Connect(function() F[key] = math.clamp(F[key] + inc, mn, mx) sync() end)
	sync()
end

local function button(t, cb, col)
	local b = mk("TextButton", body, {
		Size = UDim2.new(1,0,0,32), BackgroundColor3 = col or Color3.fromRGB(36,40,50), BorderSizePixel = 0,
		Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.new(1,1,1), Text = t,
	})
	mk("UICorner", b, { CornerRadius = UDim.new(0,7) })
	b.MouseButton1Click:Connect(function() pcall(cb) end)
end

-- ===== ESP =====
label("ESP / มองเห็น")
toggle("เปิด ESP", "ESP")
toggle("กรอบ", "Box")
toggle("ชื่อ", "Name")
toggle("หลอดเลือด", "Health")
toggle("โครงกระดูก", "Skeleton")
toggle("ระยะห่าง", "Distance")
step("ระยะไกลสุด", "MaxDist", 100, 100, 5000, " m")

-- ===== LOOT =====
label("เก็บของออโต้")
toggle("Auto Loot", "AutoLoot")
step("ระยะเก็บ", "LootDist", 10, 10, 300, " m")

local row = mk("Frame", body, { Size = UDim2.new(1,0,0,30), BackgroundTransparency = 1 })
mk("TextLabel", row, {
	Size = UDim2.new(1,-110,1,0), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
	TextSize = 13, TextColor3 = Color3.fromRGB(225,230,240),
	TextXAlignment = Enum.TextXAlignment.Left, Text = "กรองไอเทม",
})
local tb = mk("TextBox", row, {
	Size = UDim2.fromOffset(100,22), Position = UDim2.new(1,-100,0.5,-11),
	BackgroundColor3 = Color3.fromRGB(30,33,42), BorderSizePixel = 0,
	Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Color3.new(1,1,1),
	PlaceholderText = "ว่าง = ทั้งหมด", Text = F.LootFilter, ClearTextOnFocus = false,
})
mk("UICorner", tb, { CornerRadius = UDim.new(0,6) })
tb:GetPropertyChangedSignal("Text"):Connect(function() F.LootFilter = tb.Text end)

-- ===== MED =====
label("ปั้มยาออโต้")
toggle("Auto Med", "AutoMed")
step("ปั๊มเมื่อ HP ต่ำกว่า", "MedThreshold", 5, 10, 95, "%")

-- ===== GUN =====
label("ปืน")
toggle("กระสุนตรง (คงแรงถีบ)", "NoSpread")

button("ปิดสคริปต์ทั้งหมด", function()
	Core.Destroy()
	pcall(function() ui:Destroy() end)
end, Color3.fromRGB(150,45,45))

-- minimize
local collapsed = false
minBtn.MouseButton1Click:Connect(function()
	collapsed = not collapsed
	body.Visible = not collapsed
	win.Size = collapsed and UDim2.fromOffset(292, 34) or UDim2.fromOffset(292, 420)
end)
closeBtn.MouseButton1Click:Connect(function()
	Core.Destroy()
	pcall(function() ui:Destroy() end)
end)

-- drag (PC + มือถือ)
local UIS = game:GetService("UserInputService")
local dragging, dragStart, startPos
local function beginDrag(input)
	dragging = true
	dragStart = input.Position
	startPos = win.Position
end
bar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		beginDrag(input)
	end
end)
UIS.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = input.Position - dragStart
		win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)

Core.UI = ui
