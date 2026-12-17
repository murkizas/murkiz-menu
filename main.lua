--[[
	Murkiz Menu — Monochrome Black & White Edition (Sidebar Layout, Low-Lag)
	No Secondary Weapon | Upgraded Aimbot, ESP, Fixed Bullet Spot & Fullbright
]]
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local Lighting         = game:GetService("Lighting")
local SoundService     = game:GetService("SoundService")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera

------------------------------------------------------------------
-- RANDOMIZED NAMES (reduces static name/instance lookups)
------------------------------------------------------------------
local function randTag(len)
	local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	local out = table.create(len or 10)
	for i = 1, (len or 10) do
		local idx = math.random(1, #chars)
		out[i] = chars:sub(idx, idx)
	end
	return table.concat(out)
end

local GUI_NAME       = "UI_" .. randTag(10)
local CHAM_NAME      = "HL_" .. randTag(8)
local ESP_NAME       = "BB_" .. randTag(8)
local SPOT_NAME      = "SP_" .. randTag(8)
local SOUND_FOLDER   = "SND_" .. randTag(8)
local AIM_BIND_NAME  = "CAM_" .. randTag(10)

------------------------------------------------------------------
-- CONFIG (everything here is editable live from the menu)
------------------------------------------------------------------
local Config = {
	Aimbot = {
		Enabled             = true,
		AlwaysOn            = false,
		FreeLookWhileFiring = true,
		TeamCheck           = true,
		AimKey              = Enum.UserInputType.MouseButton2,
		TargetPart          = "Head",
		Smoothness          = 2,
		Prediction          = 0.12,
		FOV                 = 400,
		ShowFOV             = true,
		WallCheck           = true,
		MaxDistance         = 2000,
	},
	Combat = {
		FixedSpotEnabled = false,
		ShowSpotMarker   = true,
	},
	Chams = {
		Enabled             = true,
		ShowTeammates       = false,
		ShowEnemies         = true,
		TeamColor           = Color3.fromRGB(165, 165, 165),
		EnemyColor          = Color3.fromRGB(255, 255, 255),
		FillTransparency    = 0.55,
		OutlineTransparency = 0.05,
		AlwaysOnTop         = true,
	},
	Visuals = {
		FullbrightEnabled = true,
		Brightness        = 5.0,
		ESP = {
			ShowHP       = true,
			ShowArmour   = true,
			ShowWeapon   = true,
			ShowDistance = true,
		},
	},
	MonoTheme = {
		SnowflakesEnabled = true,
		PulseEnabled      = true,
	},
	Menu = {
		ToggleKey     = Enum.KeyCode.RightShift,
		SoundsEnabled = true,
	},
}

local TARGET_PARTS = { "Head", "UpperTorso", "Torso", "HumanoidRootPart" }

------------------------------------------------------------------
-- PAID VERSION ACCESS CONTROL
------------------------------------------------------------------
local PaidAccess = {
	Unlocked = false, -- pakeisk į true tik tada, kai aktyvuota Paid versija
	KeyInput = "",
	StatusText = "LOCKED (FREE / TRIAL)",
}

local VALID_PAID_KEYS = {
	["MURKIZ-PAID-VIP"] = true,
	["MURKIZ-PRO-2026"] = true,
}

local function hasPaidAccess()
	return PaidAccess.Unlocked == true
end


------------------------------------------------------------------
-- SOUND FEEDBACK (ON / OFF)
------------------------------------------------------------------
local soundFolder = Instance.new("Folder")
soundFolder.Name = SOUND_FOLDER
soundFolder.Parent = SoundService

local onSound = Instance.new("Sound")
onSound.Name = randTag(6)
onSound.SoundId = "rbxassetid://6042053626"
onSound.Volume = 0.45
onSound.Pitch = 1.25
onSound.Parent = soundFolder

local offSound = Instance.new("Sound")
offSound.Name = randTag(6)
offSound.SoundId = "rbxassetid://6042053626"
offSound.Volume = 0.4
offSound.Pitch = 0.85
offSound.Parent = soundFolder

local function playToggleSound(isOn)
	if not Config.Menu.SoundsEnabled then return end
	local s = isOn and onSound or offSound
	pcall(function()
		s.TimePosition = 0
		s:Play()
	end)
end

------------------------------------------------------------------
-- FULLBRIGHT EVERYWHERE / LIGHTING BACKUP & RESTORE
------------------------------------------------------------------
local originalLighting = {
	Brightness           = Lighting.Brightness,
	Ambient              = Lighting.Ambient,
	OutdoorAmbient       = Lighting.OutdoorAmbient,
	GlobalShadows        = Lighting.GlobalShadows,
	FogEnd               = Lighting.FogEnd,
	FogStart             = Lighting.FogStart,
	FogColor             = Lighting.FogColor,
	ClockTime            = Lighting.ClockTime,
	ExposureCompensation = Lighting.ExposureCompensation,
	ColorShift_Top       = Lighting.ColorShift_Top,
	ColorShift_Bottom    = Lighting.ColorShift_Bottom,
	EnvironmentDiffuseScale  = Lighting.EnvironmentDiffuseScale,
	EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
}

local atmospheres = {}
local colorCorrections = {}
local blurs = {}
local depthOfFields = {}

local function registerLightingEffect(inst)
	if inst:IsA("Atmosphere") and not atmospheres[inst] then
		atmospheres[inst] = {
			Density = inst.Density,
			Offset  = inst.Offset,
			Haze    = inst.Haze,
			Glare   = inst.Glare,
			Color   = inst.Color,
			Decay   = inst.Decay,
		}
	elseif inst:IsA("ColorCorrectionEffect") and not colorCorrections[inst] then
		colorCorrections[inst] = {
			Enabled    = inst.Enabled,
			Brightness = inst.Brightness,
			Contrast   = inst.Contrast,
			Saturation = inst.Saturation,
			TintColor  = inst.TintColor,
		}
	elseif inst:IsA("BlurEffect") and not blurs[inst] then
		blurs[inst] = {
			Enabled = inst.Enabled,
			Size    = inst.Size,
		}
	elseif inst:IsA("DepthOfFieldEffect") and not depthOfFields[inst] then
		depthOfFields[inst] = {
			Enabled = inst.Enabled,
		}
	end
end

for _, inst in ipairs(Lighting:GetDescendants()) do
	registerLightingEffect(inst)
end

local function applyFullbright()
	local v = Config.Visuals
	if not v.FullbrightEnabled then
		return
	end

	local b = math.clamp(v.Brightness, 0.5, 5)
	local brightVal = 4 + (b * 1.4)
	local fullWhite = Color3.fromRGB(255, 255, 255)

	pcall(function()
		Lighting.ClockTime = 14
		Lighting.Brightness = brightVal
		Lighting.GlobalShadows = false
		Lighting.Ambient = fullWhite
		Lighting.OutdoorAmbient = fullWhite
		Lighting.ColorShift_Top = fullWhite
		Lighting.ColorShift_Bottom = fullWhite
		Lighting.FogColor = fullWhite
		Lighting.FogStart = 1000000
		Lighting.FogEnd = 1000000
		Lighting.EnvironmentDiffuseScale = 1
		Lighting.EnvironmentSpecularScale = 1
		Lighting.ExposureCompensation = math.clamp(0.45 + ((b - 1) * 0.2), 0.35, 1.4)
	end)

	for inst in pairs(atmospheres) do
		if inst and inst.Parent then
			pcall(function()
				inst.Density = 0
				inst.Offset = 0
				inst.Haze = 0
				inst.Glare = 0
				inst.Color = fullWhite
				inst.Decay = fullWhite
			end)
		else
			atmospheres[inst] = nil
		end
	end

	for inst in pairs(colorCorrections) do
		if inst and inst.Parent then
			pcall(function()
				inst.Enabled = true
				inst.Brightness = math.clamp((b - 1) * 0.05, 0, 0.2)
				inst.Contrast = 0
				inst.Saturation = 0
				inst.TintColor = fullWhite
			end)
		else
			colorCorrections[inst] = nil
		end
	end

	for inst in pairs(blurs) do
		if inst and inst.Parent then
			pcall(function()
				inst.Enabled = false
				inst.Size = 0
			end)
		else
			blurs[inst] = nil
		end
	end

	for inst in pairs(depthOfFields) do
		if inst and inst.Parent then
			pcall(function()
				inst.Enabled = false
			end)
		else
			depthOfFields[inst] = nil
		end
	end
end

local function restoreLighting()
	pcall(function()
		Lighting.Brightness = originalLighting.Brightness
		Lighting.Ambient = originalLighting.Ambient
		Lighting.OutdoorAmbient = originalLighting.OutdoorAmbient
		Lighting.GlobalShadows = originalLighting.GlobalShadows
		Lighting.FogEnd = originalLighting.FogEnd
		Lighting.FogStart = originalLighting.FogStart
		Lighting.FogColor = originalLighting.FogColor
		Lighting.ClockTime = originalLighting.ClockTime
		Lighting.ExposureCompensation = originalLighting.ExposureCompensation
		Lighting.ColorShift_Top = originalLighting.ColorShift_Top
		Lighting.ColorShift_Bottom = originalLighting.ColorShift_Bottom
		Lighting.EnvironmentDiffuseScale = originalLighting.EnvironmentDiffuseScale
		Lighting.EnvironmentSpecularScale = originalLighting.EnvironmentSpecularScale
	end)

	for inst, props in pairs(atmospheres) do
		if inst and inst.Parent then
			pcall(function()
				inst.Density = props.Density
				inst.Offset = props.Offset
				inst.Haze = props.Haze
				inst.Glare = props.Glare
				inst.Color = props.Color
				inst.Decay = props.Decay
			end)
		end
	end

	for inst, props in pairs(colorCorrections) do
		if inst and inst.Parent then
			pcall(function()
				inst.Enabled = props.Enabled
				inst.Brightness = props.Brightness
				inst.Contrast = props.Contrast
				inst.Saturation = props.Saturation
				inst.TintColor = props.TintColor
			end)
		end
	end

	for inst, props in pairs(blurs) do
		if inst and inst.Parent then
			pcall(function()
				inst.Enabled = props.Enabled
				inst.Size = props.Size
			end)
		end
	end

	for inst, props in pairs(depthOfFields) do
		if inst and inst.Parent then
			pcall(function()
				inst.Enabled = props.Enabled
			end)
		end
	end
end

------------------------------------------------------------------
-- FIXED SPOT MARKER
------------------------------------------------------------------
local lockedSpotPos = nil
local spotPart = nil

local function ensureSpotMarker()
	if spotPart and spotPart.Parent then
		return spotPart
	end
	local p = Instance.new("Part")
	p.Name = SPOT_NAME
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.45, 0.45, 0.45)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 255, 255)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 0.2
	p.Parent = workspace
	spotPart = p
	return spotPart
end

local function clearSpotMarker()
	if spotPart then
		pcall(function() spotPart:Destroy() end)
		spotPart = nil
	end
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function captureCurrentAimSpot()
	if not Camera then return nil end
	rayParams.FilterDescendantsInstances = { LocalPlayer.Character, Camera, spotPart }
	local mouse = UserInputService:GetMouseLocation()
	local ray = Camera:ViewportPointToRay(mouse.X, mouse.Y)
	local result = workspace:Raycast(ray.Origin, ray.Direction * Config.Aimbot.MaxDistance, rayParams)
	local pos = result and result.Position or (ray.Origin + ray.Direction * 120)
	lockedSpotPos = pos
	return pos
end

local function updateSpotMarker()
	if not Config.Combat.FixedSpotEnabled or not Config.Combat.ShowSpotMarker or not lockedSpotPos then
		if spotPart then
			spotPart.Transparency = 1
		end
		return
	end
	local m = ensureSpotMarker()
	m.Position = lockedSpotPos
	m.Transparency = 0.2
end

------------------------------------------------------------------
-- LIFECYCLE / CLEANUP
------------------------------------------------------------------
local isDestroyed = false
local connections = {}
local highlights = {}
local espBillboards = {}

local function track(conn)
	table.insert(connections, conn)
	return conn
end

track(Lighting.DescendantAdded:Connect(function(inst)
	registerLightingEffect(inst)
	if Config.Visuals.FullbrightEnabled then
		applyFullbright()
	end
end))

local function removeHighlight(plr)
	local h = highlights[plr]
	if h then
		pcall(function() h:Destroy() end)
		highlights[plr] = nil
	end
end

local function clearAllHighlights()
	for plr in pairs(highlights) do
		removeHighlight(plr)
	end
end

local function removeEsp(plr)
	local e = espBillboards[plr]
	if e then
		if e.gui then pcall(function() e.gui:Destroy() end) end
		espBillboards[plr] = nil
	end
end

local function clearAllEsp()
	for plr in pairs(espBillboards) do
		removeEsp(plr)
	end
end

------------------------------------------------------------------
-- HELPERS
------------------------------------------------------------------
local function isEnemy(plr)
	if plr == LocalPlayer then return false end
	if not Config.Aimbot.TeamCheck then return true end
	if not LocalPlayer.Team or not plr.Team then return true end
	return plr.Team ~= LocalPlayer.Team
end

local function isTeammate(plr)
	if plr == LocalPlayer then return false end
	return LocalPlayer.Team ~= nil and plr.Team == LocalPlayer.Team
end

local function getAlive(plr)
	local char = plr.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	return char, hum, root
end

local function getPart(char)
	local name = Config.Aimbot.TargetPart
	return char:FindFirstChild(name)
		or char:FindFirstChild("Head")
		or char:FindFirstChild("UpperTorso")
		or char:FindFirstChild("Torso")
		or char:FindFirstChild("HumanoidRootPart")
end

------------------------------------------------------------------
-- UPGRADED ESP (NAME + HP + ARMOUR + WEAPON + DISTANCE)
------------------------------------------------------------------
local function getArmourValue(plr, char, hum)
	local candidates = { "Armor", "Armour", "Shield", "Kevlar", "Protection" }
	for _, key in ipairs(candidates) do
		local attr = char:GetAttribute(key) or (hum and hum:GetAttribute(key)) or plr:GetAttribute(key)
		if type(attr) == "number" then
			return math.floor(attr + 0.5)
		end
		local valObj = char:FindFirstChild(key, true)
			or (hum and hum:FindFirstChild(key, true))
			or plr:FindFirstChild(key, true)
		if valObj and (valObj:IsA("NumberValue") or valObj:IsA("IntValue")) then
			return math.floor(valObj.Value + 0.5)
		end
	end
	return nil
end

local function getEquippedWeaponName(char)
	if not char then return "None" end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") then
			return tostring(child.Name)
		end
	end
	local attrWep = char:GetAttribute("EquippedWeapon") or char:GetAttribute("Weapon")
	if type(attrWep) == "string" and attrWep ~= "" then
		return attrWep
	end
	return "None"
end

local function ensureEspGui(plr, adorneePart)
	local entry = espBillboards[plr]
	if entry and entry.gui and entry.gui.Parent and entry.gui.Adornee == adorneePart then
		return entry
	end
	removeEsp(plr)

	local bb = Instance.new("BillboardGui")
	bb.Name = ESP_NAME
	bb.Adornee = adorneePart
	bb.Size = UDim2.fromOffset(188, 66)
	bb.StudsOffset = Vector3.new(0, 3.1, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = Config.Aimbot.MaxDistance
	bb.Parent = LocalPlayer:WaitForChild("PlayerGui")

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(12, 12, 12)
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	frame.Parent = bb

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = frame

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(255, 255, 255)
	st.Thickness = 1
	st.Transparency = 0.35
	st.Parent = frame

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.new(1, -8, 1, -4)
	txt.Position = UDim2.fromOffset(4, 2)
	txt.BackgroundTransparency = 1
	txt.TextColor3 = Color3.fromRGB(255, 255, 255)
	txt.Font = Enum.Font.GothamBold
	txt.TextSize = 11
	txt.TextWrapped = true
	txt.RichText = true
	txt.TextYAlignment = Enum.TextYAlignment.Center
	txt.Parent = frame

	entry = { gui = bb, label = txt, stroke = st }
	espBillboards[plr] = entry
	return entry
end

local function updateEsp()
	if isDestroyed then return end
	local espCfg = Config.Visuals.ESP
	local anyEsp = espCfg.ShowHP or espCfg.ShowArmour or espCfg.ShowWeapon or espCfg.ShowDistance
	if not anyEsp then
		clearAllEsp()
		return
	end

	local camPos = Camera and Camera.CFrame.Position or Vector3.zero

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local char, hum, root = getAlive(plr)
			local head = char and (char:FindFirstChild("Head") or root)
			if char and hum and head then
				local dist = root and math.floor((root.Position - camPos).Magnitude + 0.5) or 0
				if dist <= Config.Aimbot.MaxDistance then
					local entry = ensureEspGui(plr, head)
					local enemy = isEnemy(plr)
					local nameHex = enemy and "#FFFFFF" or "#B8B8B8"
					local lines = { string.format('<font color="%s">%s</font>', nameHex, plr.DisplayName) }

					if espCfg.ShowHP then
						local hp = math.max(0, math.floor(hum.Health + 0.5))
						local maxHp = math.max(1, math.floor(hum.MaxHealth + 0.5))
						table.insert(lines, string.format('<font color="#F2F2F2">HP: %d/%d</font>', hp, maxHp))
					end

					if espCfg.ShowArmour then
						local arm = getArmourValue(plr, char, hum)
						if arm ~= nil then
							table.insert(lines, string.format('<font color="#D4D4D4">ARMOUR: %d</font>', arm))
						else
							table.insert(lines, '<font color="#9A9A9A">ARMOUR: N/A</font>')
						end
					end

					if espCfg.ShowWeapon then
						local wep = getEquippedWeaponName(char)
						table.insert(lines, string.format('<font color="#E5E5E5">WPN: %s</font>', wep))
					end

					if espCfg.ShowDistance then
						table.insert(lines, string.format('<font color="#C4C4C4">DIST: %dm</font>', dist))
					end

					entry.stroke.Color = enemy and Config.Chams.EnemyColor or Config.Chams.TeamColor
					entry.gui.MaxDistance = Config.Aimbot.MaxDistance
					entry.label.Text = table.concat(lines, "  |  ")
					entry.gui.Enabled = true
				else
					removeEsp(plr)
				end
			else
				removeEsp(plr)
			end
		end
	end
end

track(Players.PlayerRemoving:Connect(function(plr)
	removeHighlight(plr)
	removeEsp(plr)
end))

------------------------------------------------------------------
-- CHAMS
------------------------------------------------------------------
local function updateChams()
	if isDestroyed then return end
	local cfg = Config.Chams
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local char = getAlive(plr)
			local team, enemy = isTeammate(plr), isEnemy(plr)
			local want = cfg.Enabled and char
				and ((team and cfg.ShowTeammates) or (enemy and cfg.ShowEnemies))

			if want then
				local h = highlights[plr]
				if not h or h.Parent ~= char then
					if h then pcall(function() h:Destroy() end) end
					h = Instance.new("Highlight")
					h.Name = CHAM_NAME
					h.Parent = char
					highlights[plr] = h
				end
				h.Adornee = char
				h.FillColor = team and cfg.TeamColor or cfg.EnemyColor
				h.OutlineColor = team and cfg.TeamColor or cfg.EnemyColor
				h.FillTransparency = cfg.FillTransparency
				h.OutlineTransparency = cfg.OutlineTransparency
				h.DepthMode = cfg.AlwaysOnTop
					and Enum.HighlightDepthMode.AlwaysOnTop
					or Enum.HighlightDepthMode.Occluded
			else
				removeHighlight(plr)
			end
		end
	end
end

------------------------------------------------------------------
-- UPGRADED AIMBOT + NO RECOIL + FIXED SPOT
------------------------------------------------------------------
local aimHeld = false
local firingHeld = false
local menuOpenFlag = true
local lastCamLook = nil

local function matchesAimKey(input)
	local key = Config.Aimbot.AimKey
	return input.KeyCode == key or input.UserInputType == key
end

local function visible(targetPos, char)
	rayParams.FilterDescendantsInstances = { LocalPlayer.Character, Camera, spotPart }
	local origin = Camera.CFrame.Position
	local dir = targetPos - origin
	local result = workspace:Raycast(origin, dir, rayParams)
	return result == nil or result.Instance:IsDescendantOf(char)
end

local function getPredictedPos(part)
	local pos = part.Position
	local pred = Config.Aimbot.Prediction
	if pred > 0 and part:IsA("BasePart") then
		local vel = part.AssemblyLinearVelocity
		if vel.Magnitude > 0.5 then
			pos = pos + (vel * pred)
		end
	end
	return pos
end

local function getTarget()
	local cfg = Config.Aimbot
	local mouse = UserInputService:GetMouseLocation()
	local maxDistSq = cfg.MaxDistance * cfg.MaxDistance
	local camPos = Camera.CFrame.Position
	local bestPos, bestDist

	for _, plr in ipairs(Players:GetPlayers()) do
		if isEnemy(plr) then
			local char = getAlive(plr)
			local part = char and getPart(char)
			if part then
				local aimPos = getPredictedPos(part)
				local delta = aimPos - camPos
				if delta:Dot(delta) <= maxDistSq then
					local screenPos, onScreen = Camera:WorldToViewportPoint(aimPos)
					if onScreen and screenPos.Z > 0 then
						local d = (Vector2.new(screenPos.X, screenPos.Y) - mouse).Magnitude
						if d <= cfg.FOV and (not bestDist or d < bestDist) then
							if not cfg.WallCheck or visible(aimPos, char) then
								bestPos, bestDist = aimPos, d
							end
						end
					end
				end
			end
		end
	end
	return bestPos
end

local function aimAtPos(targetPos, smoothness, dt)
	if not targetPos or not Camera then return end
	local camPos = Camera.CFrame.Position
	local goal = CFrame.lookAt(camPos, targetPos)
	pcall(function()
		if smoothness <= 1 then
			Camera.CFrame = goal
		else
			local alpha = 1 - math.exp(-(14 / smoothness) * math.clamp(dt, 0.001, 0.05))
			Camera.CFrame = Camera.CFrame:Lerp(goal, alpha)
		end
	end)
end

RunService:BindToRenderStep(AIM_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt)
	if isDestroyed then return end
	Camera = workspace.CurrentCamera
	if not Camera or menuOpenFlag then return end

	updateSpotMarker()

	local cfg = Config.Aimbot
	if not cfg.Enabled then return end
	if not (cfg.AlwaysOn or aimHeld) then return end

	if cfg.FreeLookWhileFiring and firingHeld then
		return
	end

	if not hasPaidAccess() then
		PaidConfig.SilentLockAssist = false
		PaidConfig.RadarOverlay = false
		PaidConfig.AutoLootPing = false
		PaidConfig.PriorityTarget = false
	end
	local targetPos = (Config.Combat.FixedSpotEnabled and lockedSpotPos) or getTarget()
	if not targetPos then return end

	aimAtPos(targetPos, cfg.Smoothness, dt)
	lastCamLook = Camera.CFrame.LookVector
end)

------------------------------------------------------------------
-- MONOCHROME MASTER-GRID SIDEBAR MENU (BLACK & WHITE, COMPACT GRID)
------------------------------------------------------------------
local ACCENT      = Color3.fromRGB(255, 255, 255)
local SILVER_SOFT = Color3.fromRGB(200, 200, 200)
local MUTED_TEXT  = Color3.fromRGB(130, 130, 130)
local BG          = Color3.fromRGB(11, 11, 11)
local SIDEBAR_BG  = Color3.fromRGB(16, 16, 16)
local TILE_BG     = Color3.fromRGB(22, 22, 22)
local TILE_ACTIVE = Color3.fromRGB(255, 255, 255)
local BORDER_DIM  = Color3.fromRGB(48, 48, 48)
local TEXT        = Color3.fromRGB(255, 255, 255)
local SUBTEXT     = Color3.fromRGB(165, 165, 165)

local gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local function corner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 6)
	c.Parent = inst
	return c
end

local function stroke(inst, color, th, transp)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = th or 1
	s.Transparency = transp or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local function label(parent, text, size, color, font)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size or 12
	l.TextColor3 = color or TEXT
	l.Font = font or Enum.Font.GothamMedium
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local fovCircle = Instance.new("Frame")
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.BackgroundTransparency = 1
fovCircle.Parent = gui
corner(fovCircle, 9999)
stroke(fovCircle, ACCENT, 1.5, 0.25)

local main = Instance.new("Frame")
main.Name = randTag(8)
main.Size = UDim2.fromOffset(820, 490)
main.Position = UDim2.new(0.5, -410, 0.5, -245)
main.BackgroundColor3 = BG
main.BackgroundTransparency = 0.04
main.BorderSizePixel = 0
main.Parent = gui
corner(main, 10)
local mainStroke = stroke(main, SILVER_SOFT, 1.2, 0.38)

-- Top window bar
local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 32)
topBar.Position = UDim2.fromOffset(0, 0)
topBar.BackgroundColor3 = SIDEBAR_BG
topBar.BackgroundTransparency = 0.1
topBar.BorderSizePixel = 0
topBar.ZIndex = 4
topBar.Parent = main
corner(topBar, 10)

local topBarFill = Instance.new("Frame")
topBarFill.Size = UDim2.new(1, 0, 0, 10)
topBarFill.Position = UDim2.new(0, 0, 1, -10)
topBarFill.BackgroundColor3 = SIDEBAR_BG
topBarFill.BackgroundTransparency = 0.1
topBarFill.BorderSizePixel = 0
topBarFill.ZIndex = 4
topBarFill.Parent = topBar

local brandTitle = label(topBar, "MURKIZ  CTRL", 12, TEXT, Enum.Font.GothamBlack)
brandTitle.Size = UDim2.fromOffset(130, 20)
brandTitle.Position = UDim2.fromOffset(14, 6)
brandTitle.ZIndex = 5

local topSub = label(topBar, "Home  /  Home", 11, SUBTEXT, Enum.Font.GothamMedium)
topSub.Size = UDim2.new(1, -240, 0, 20)
topSub.Position = UDim2.fromOffset(142, 6)
topSub.RichText = true
topSub.ZIndex = 5

local hideTopBtn = Instance.new("TextButton")
hideTopBtn.Size = UDim2.fromOffset(56, 20)
hideTopBtn.Position = UDim2.new(1, -66, 0.5, -10)
hideTopBtn.BackgroundColor3 = TILE_BG
hideTopBtn.Text = "HIDE"
hideTopBtn.TextColor3 = TEXT
hideTopBtn.Font = Enum.Font.GothamBold
hideTopBtn.TextSize = 10
hideTopBtn.ZIndex = 5
hideTopBtn.Parent = topBar
corner(hideTopBtn, 5)
stroke(hideTopBtn, BORDER_DIM, 1, 0.3)

-- Left Sidebar
local sidebar = Instance.new("Frame")
sidebar.Name = randTag(8)
sidebar.Size = UDim2.new(0, 134, 1, -32)
sidebar.Position = UDim2.fromOffset(0, 32)
sidebar.BackgroundColor3 = SIDEBAR_BG
sidebar.BackgroundTransparency = 0.1
sidebar.BorderSizePixel = 0
sidebar.ZIndex = 3
sidebar.Parent = main
corner(sidebar, 10)
stroke(sidebar, BORDER_DIM, 1, 0.4)

local navContainer = Instance.new("Frame")
navContainer.Size = UDim2.new(1, -12, 1, -60)
navContainer.Position = UDim2.fromOffset(6, 10)
navContainer.BackgroundTransparency = 1
navContainer.ZIndex = 4
navContainer.Parent = sidebar

local navLayout = Instance.new("UIListLayout")
navLayout.Padding = UDim.new(0, 6)
navLayout.SortOrder = Enum.SortOrder.LayoutOrder
navLayout.Parent = navContainer

local bottomNav = Instance.new("Frame")
bottomNav.Size = UDim2.new(1, -12, 0, 42)
bottomNav.Position = UDim2.new(0, 6, 1, -48)
bottomNav.BackgroundTransparency = 1
bottomNav.ZIndex = 4
bottomNav.Parent = sidebar

-- Main Content Area
local contentScroll = Instance.new("ScrollingFrame")
contentScroll.Name = randTag(8)
contentScroll.Size = UDim2.new(1, -146, 1, -40)
contentScroll.Position = UDim2.fromOffset(140, 36)
contentScroll.BackgroundTransparency = 1
contentScroll.BorderSizePixel = 0
contentScroll.ScrollBarThickness = 4
contentScroll.ScrollBarImageColor3 = TEXT
contentScroll.CanvasSize = UDim2.new()
contentScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
contentScroll.ZIndex = 3
contentScroll.Parent = main

local contentPad = Instance.new("UIPadding")
contentPad.PaddingTop = UDim.new(0, 8)
contentPad.PaddingBottom = UDim.new(0, 26)
contentPad.PaddingLeft = UDim.new(0, 6)
contentPad.PaddingRight = UDim.new(0, 10)
contentPad.Parent = contentScroll

local contentList = Instance.new("UIListLayout")
contentList.Padding = UDim.new(0, 16)
contentList.SortOrder = Enum.SortOrder.LayoutOrder
contentList.Parent = contentScroll

-- Subtle monochrome particles
local snowContainer = Instance.new("Frame")
snowContainer.Size = UDim2.new(1, 0, 1, 0)
snowContainer.BackgroundTransparency = 1
snowContainer.ClipsDescendants = true
snowContainer.ZIndex = 1
snowContainer.Parent = main

local snowflakes = {}
for i = 1, 14 do
	local flake = Instance.new("Frame")
	local sz = math.random(2, 4)
	flake.Size = UDim2.fromOffset(sz, sz)
	flake.Position = UDim2.new(math.random(), 0, math.random(), 0)
	flake.BackgroundColor3 = TEXT
	flake.BackgroundTransparency = 0.72 + (math.random() * 0.2)
	flake.BorderSizePixel = 0
	flake.ZIndex = 1
	flake.Parent = snowContainer
	corner(flake, 999)
	table.insert(snowflakes, {
		obj = flake,
		speedY = 14 + math.random() * 20,
		driftX = (math.random() - 0.5) * 14,
		phase = math.random() * math.pi * 2,
	})
end

local modalBtn = Instance.new("TextButton")
modalBtn.Size = UDim2.fromOffset(1, 1)
modalBtn.BackgroundTransparency = 1
modalBtn.Text = ""
modalBtn.Modal = true
modalBtn.Parent = main

local savedMouseBehavior = nil
local savedMouseIconEnabled = nil
local menuMouseActive = false

local function setMenuMouse(active)
	if active then
		if not menuMouseActive then
			savedMouseBehavior = UserInputService.MouseBehavior
			savedMouseIconEnabled = UserInputService.MouseIconEnabled
			menuMouseActive = true
		end
		pcall(function()
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end)
	elseif menuMouseActive then
		menuMouseActive = false
		pcall(function()
			if savedMouseBehavior ~= nil then
				UserInputService.MouseBehavior = savedMouseBehavior
			end
			if savedMouseIconEnabled ~= nil then
				UserInputService.MouseIconEnabled = savedMouseIconEnabled
			end
		end)
		savedMouseBehavior = nil
		savedMouseIconEnabled = nil
	end
end

do
	local dragging, dragStart, startPos
	local function beginDrag(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging, dragStart, startPos = true, i.Position, main.Position
		end
	end
	track(topBar.InputBegan:Connect(beginDrag))
	track(UserInputService.InputChanged:Connect(function(i)
		if dragging and i.UserInputType == Enum.UserInputType.MouseMovement then
			local d = i.Position - dragStart
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
				startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
	end))
end

------------------------------------------------------------------
-- MASTER-CTRL STYLE BUILDERS (3-COLUMN DENSE TILE GRID)
------------------------------------------------------------------
local sectionOrder = 0
local function nextSectionOrder()
	sectionOrder += 1
	return sectionOrder
end

local pages = {}
local navButtons = {}
local activeTabName = "Home"

local function selectTab(name)
	activeTabName = name
	topSub.Text = string.format('Home  /  <font color="#FFFFFF">%s</font>', name)
	for n, p in pairs(pages) do
		p.Visible = (n == name)
		local btn = navButtons[n]
		if btn then
			local active = (n == name)
			btn.BackgroundColor3 = active and TILE_ACTIVE or TILE_BG
			btn.BackgroundTransparency = active and 0 or 0.45
			btn.TextColor3 = active and Color3.fromRGB(0, 0, 0) or SUBTEXT
			stroke(btn, active and TEXT or BORDER_DIM, 1, active and 0 or 0.45)
		end
	end
end

local function createPage(name, labelText, orderNum, parentContainer)
	local page = Instance.new("Frame")
	page.Name = "Page_" .. name
	page.Size = UDim2.new(1, 0, 0, 0)
	page.AutomaticSize = Enum.AutomaticSize.Y
	page.BackgroundTransparency = 1
	page.Visible = false
	page.ZIndex = 3
	page.Parent = contentScroll
	pages[name] = page

	local pageList = Instance.new("UIListLayout")
	pageList.Padding = UDim.new(0, 14)
	pageList.SortOrder = Enum.SortOrder.LayoutOrder
	pageList.Parent = page

	local navBtn = Instance.new("TextButton")
	navBtn.Name = "Nav_" .. name
	navBtn.Size = UDim2.new(1, 0, 0, 32)
	navBtn.LayoutOrder = orderNum
	navBtn.BackgroundColor3 = TILE_BG
	navBtn.BackgroundTransparency = 0.45
	navBtn.Text = "  " .. labelText
	navBtn.TextXAlignment = Enum.TextXAlignment.Left
	navBtn.TextSize = 11.5
	navBtn.TextColor3 = SUBTEXT
	navBtn.Font = Enum.Font.GothamBold
	navBtn.ZIndex = 4
	navBtn.Parent = parentContainer or navContainer
	corner(navBtn, 6)
	stroke(navBtn, BORDER_DIM, 1, 0.45)
	navButtons[name] = navBtn

	track(navBtn.MouseButton1Click:Connect(function()
		selectTab(name)
	end))

	return page
end

local function createBlock(parent, titleText, pillsList, defaultPill, onPillSelect, cols)
	local numCols = cols or 3
	local block = Instance.new("Frame")
	block.Size = UDim2.new(1, 0, 0, 0)
	block.AutomaticSize = Enum.AutomaticSize.Y
	block.BackgroundTransparency = 1
	block.LayoutOrder = nextSectionOrder()
	block.ZIndex = 3
	block.Parent = parent

	local vList = Instance.new("UIListLayout")
	vList.Padding = UDim.new(0, 8)
	vList.SortOrder = Enum.SortOrder.LayoutOrder
	vList.Parent = block

	local titleLbl = label(block, titleText, 13.5, TEXT, Enum.Font.GothamBold)
	titleLbl.Size = UDim2.new(1, 0, 0, 18)
	titleLbl.LayoutOrder = 1
	titleLbl.ZIndex = 4

	if pillsList and #pillsList > 0 then
		local pillRow = Instance.new("Frame")
		pillRow.Size = UDim2.new(1, 0, 0, 26)
		pillRow.BackgroundTransparency = 1
		pillRow.LayoutOrder = 2
		pillRow.ZIndex = 4
		pillRow.Parent = block

		local hList = Instance.new("UIListLayout")
		hList.FillDirection = Enum.FillDirection.Horizontal
		hList.Padding = UDim.new(0, 6)
		hList.SortOrder = Enum.SortOrder.LayoutOrder
		hList.Parent = pillRow

		local pillBtns = {}
		local function applyPillState(chosen)
			for _, pName in ipairs(pillsList) do
				local b = pillBtns[pName]
				local isSel = (pName == chosen)
				b.BackgroundColor3 = isSel and TEXT or TILE_BG
				b.TextColor3 = isSel and Color3.fromRGB(0, 0, 0) or SUBTEXT
				stroke(b, isSel and TEXT or BORDER_DIM, 1, isSel and 0 or 0.4)
			end
			if onPillSelect then
				onPillSelect(chosen)
			end
		end

		for idx, pName in ipairs(pillsList) do
			local pb = Instance.new("TextButton")
			pb.Size = UDim2.fromOffset(88, 24)
			pb.LayoutOrder = idx
			pb.BackgroundColor3 = TILE_BG
			pb.Text = pName
			pb.TextSize = 11
			pb.Font = Enum.Font.GothamBold
			pb.ZIndex = 5
			pb.Parent = pillRow
			corner(pb, 5)
			stroke(pb, BORDER_DIM, 1, 0.4)
			pillBtns[pName] = pb

			track(pb.MouseButton1Click:Connect(function()
				playToggleSound(true)
				applyPillState(pName)
			end))
		end

		applyPillState(defaultPill or pillsList[1])
	end

	local grid = Instance.new("Frame")
	grid.Size = UDim2.new(1, 0, 0, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.BackgroundTransparency = 1
	grid.LayoutOrder = 3
	grid.ZIndex = 4
	grid.Parent = block

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(1 / numCols, -6, 0, 56)
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.FillDirectionMaxCells = numCols
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid

	return grid
end

local function makeTileToggle(grid, title, subText, default, cb)
	local tile = Instance.new("TextButton")
	tile.BackgroundColor3 = default and TEXT or TILE_BG
	tile.Text = ""
	tile.AutoButtonColor = false
	tile.ZIndex = 4
	tile.Parent = grid
	corner(tile, 6)
	local tileStroke = stroke(tile, default and TEXT or BORDER_DIM, 1, default and 0 or 0.4)

	local tLbl = label(tile, title, 11.5, default and Color3.fromRGB(0, 0, 0) or TEXT, Enum.Font.GothamBold)
	tLbl.Size = UDim2.new(1, -56, 0, 16)
	tLbl.Position = UDim2.fromOffset(9, 8)
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd
	tLbl.ZIndex = 5

	local sLbl = label(tile, subText, 9.5, default and Color3.fromRGB(50, 50, 50) or SUBTEXT, Enum.Font.GothamMedium)
	sLbl.Size = UDim2.new(1, -56, 0, 15)
	sLbl.Position = UDim2.fromOffset(9, 28)
	sLbl.TextTruncate = Enum.TextTruncate.AtEnd
	sLbl.ZIndex = 5

	local statusTag = Instance.new("TextLabel")
	statusTag.Size = UDim2.fromOffset(38, 18)
	statusTag.Position = UDim2.new(1, -46, 0.5, -9)
	statusTag.BackgroundColor3 = default and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(36, 36, 36)
	statusTag.Text = default and "ON" or "OFF"
	statusTag.TextColor3 = TEXT
	statusTag.Font = Enum.Font.GothamBold
	statusTag.TextSize = 9.5
	statusTag.ZIndex = 5
	statusTag.Parent = tile
	corner(statusTag, 4)

	local state = default
	local function setState(v, silent)
		state = v
		tile.BackgroundColor3 = state and TEXT or TILE_BG
		tileStroke.Color = state and TEXT or BORDER_DIM
		tileStroke.Transparency = state and 0 or 0.4
		tLbl.TextColor3 = state and Color3.fromRGB(0, 0, 0) or TEXT
		sLbl.TextColor3 = state and Color3.fromRGB(50, 50, 50) or SUBTEXT
		statusTag.Text = state and "ON" or "OFF"
		statusTag.BackgroundColor3 = state and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(36, 36, 36)
		statusTag.TextColor3 = TEXT
		if not silent then
			playToggleSound(state)
		end
		if cb then cb(state) end
	end

	track(tile.MouseButton1Click:Connect(function()
		setState(not state, false)
	end))

	return setState
end

local function makeTileAction(grid, title, subText, cb)
	local tile = Instance.new("TextButton")
	tile.BackgroundColor3 = TILE_BG
	tile.Text = ""
	tile.AutoButtonColor = false
	tile.ZIndex = 4
	tile.Parent = grid
	corner(tile, 6)
	stroke(tile, BORDER_DIM, 1, 0.4)

	local tLbl = label(tile, title, 11.5, TEXT, Enum.Font.GothamBold)
	tLbl.Size = UDim2.new(1, -56, 0, 16)
	tLbl.Position = UDim2.fromOffset(9, 8)
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd
	tLbl.ZIndex = 5

	local sLbl = label(tile, subText, 9.5, SUBTEXT, Enum.Font.GothamMedium)
	sLbl.Size = UDim2.new(1, -56, 0, 15)
	sLbl.Position = UDim2.fromOffset(9, 28)
	sLbl.TextTruncate = Enum.TextTruncate.AtEnd
	sLbl.ZIndex = 5

	local actTag = Instance.new("TextLabel")
	actTag.Size = UDim2.fromOffset(38, 18)
	actTag.Position = UDim2.new(1, -46, 0.5, -9)
	actTag.BackgroundColor3 = TEXT
	actTag.Text = "RUN"
	actTag.TextColor3 = Color3.fromRGB(0, 0, 0)
	actTag.Font = Enum.Font.GothamBold
	actTag.TextSize = 9.5
	actTag.ZIndex = 5
	actTag.Parent = tile
	corner(actTag, 4)

	track(tile.MouseButton1Click:Connect(function()
		playToggleSound(true)
		if cb then cb(tLbl, sLbl) end
	end))
end

local function makeTileCycle(grid, title, values, initial, cb)
	local idx = 1
	for i, v in ipairs(values) do
		if v == initial then idx = i; break end
	end

	local tile = Instance.new("TextButton")
	tile.BackgroundColor3 = TILE_BG
	tile.Text = ""
	tile.AutoButtonColor = false
	tile.ZIndex = 4
	tile.Parent = grid
	corner(tile, 6)
	stroke(tile, BORDER_DIM, 1, 0.4)

	local tLbl = label(tile, title, 11.5, TEXT, Enum.Font.GothamBold)
	tLbl.Size = UDim2.new(1, -16, 0, 16)
	tLbl.Position = UDim2.fromOffset(9, 8)
	tLbl.ZIndex = 5

	local sLbl = label(tile, tostring(values[idx]), 10.5, SUBTEXT, Enum.Font.GothamBold)
	sLbl.Size = UDim2.new(1, -16, 0, 16)
	sLbl.Position = UDim2.fromOffset(9, 28)
	sLbl.ZIndex = 5

	track(tile.MouseButton1Click:Connect(function()
		idx = (idx % #values) + 1
		local val = values[idx]
		sLbl.Text = tostring(val)
		playToggleSound(true)
		if cb then cb(val) end
	end))
end

local function makeTileSlider(grid, title, min, max, default, step, cb)
	local curVal = default
	local tile = Instance.new("Frame")
	tile.BackgroundColor3 = TILE_BG
	tile.BorderSizePixel = 0
	tile.ZIndex = 4
	tile.Parent = grid
	corner(tile, 6)
	stroke(tile, BORDER_DIM, 1, 0.4)

	local tLbl = label(tile, title, 11, SUBTEXT, Enum.Font.GothamBold)
	tLbl.Size = UDim2.new(0.68, 0, 0, 16)
	tLbl.Position = UDim2.fromOffset(9, 7)
	tLbl.ZIndex = 5

	local vLbl = label(tile, tostring(curVal), 11, TEXT, Enum.Font.GothamBold)
	vLbl.Size = UDim2.new(0.28, -8, 0, 16)
	vLbl.Position = UDim2.new(0.72, 0, 0, 7)
	vLbl.TextXAlignment = Enum.TextXAlignment.Right
	vLbl.ZIndex = 5

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, -18, 0, 6)
	bar.Position = UDim2.fromOffset(9, 34)
	bar.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	bar.BorderSizePixel = 0
	bar.ZIndex = 5
	bar.Parent = tile
	corner(bar, 999)

	local rel0 = math.clamp((default - min) / (max - min), 0, 1)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(rel0, 0, 1, 0)
	fill.BackgroundColor3 = TEXT
	fill.BorderSizePixel = 0
	fill.ZIndex = 6
	fill.Parent = bar
	corner(fill, 999)

	local sliding = false
	local function updateFromX(x)
		local r = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		local raw = min + r * (max - min)
		local v = math.clamp(math.floor(raw / step + 0.5) * step, min, max)
		local sr = (v - min) / (max - min)
		fill.Size = UDim2.new(sr, 0, 1, 0)
		vLbl.Text = tostring(v)
		if cb then cb(v) end
	end

	track(bar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then
			sliding = true
			updateFromX(i.Position.X)
		end
	end))
	track(UserInputService.InputChanged:Connect(function(i)
		if sliding and i.UserInputType == Enum.UserInputType.MouseMovement then
			updateFromX(i.Position.X)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 then
			sliding = false
		end
	end))
end

-- PAID VERSION ONLY kortelės
local paidFeatureSetters = {}

local function makePaidTileToggle(grid, title, subText, cb)
	local tile = Instance.new("TextButton")
	tile.BackgroundColor3 = TILE_BG
	tile.Text = ""
	tile.AutoButtonColor = false
	tile.ZIndex = 4
	tile.Parent = grid
	corner(tile, 6)
	local tileStroke = stroke(tile, BORDER_DIM, 1, 0.5)

	local tLbl = label(tile, title, 11.5, SUBTEXT, Enum.Font.GothamBold)
	tLbl.Size = UDim2.new(1, -66, 0, 16)
	tLbl.Position = UDim2.fromOffset(9, 8)
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd
	tLbl.ZIndex = 5

	local sLbl = label(tile, subText, 9.5, MUTED_TEXT, Enum.Font.GothamMedium)
	sLbl.Size = UDim2.new(1, -66, 0, 15)
	sLbl.Position = UDim2.fromOffset(9, 28)
	sLbl.TextTruncate = Enum.TextTruncate.AtEnd
	sLbl.ZIndex = 5

	local badge = Instance.new("TextLabel")
	badge.Size = UDim2.fromOffset(48, 18)
	badge.Position = UDim2.new(1, -56, 0.5, -9)
	badge.BackgroundColor3 = Color3.fromRGB(32, 32, 32)
	badge.Text = hasPaidAccess() and "OFF" or "LOCK"
	badge.TextColor3 = hasPaidAccess() and TEXT or SUBTEXT
	badge.Font = Enum.Font.GothamBold
	badge.TextSize = 9.5
	badge.ZIndex = 5
	badge.Parent = tile
	corner(badge, 4)

	local state = false

	local function refreshLock()
		local unlocked = hasPaidAccess()
		if not unlocked and state then
			state = false
			if cb then cb(false) end
		end
		tile.BackgroundColor3 = state and TEXT or TILE_BG
		tileStroke.Color = state and TEXT or BORDER_DIM
		tLbl.TextColor3 = state and Color3.fromRGB(0, 0, 0) or (unlocked and TEXT or SUBTEXT)
		sLbl.TextColor3 = state and Color3.fromRGB(45, 45, 45) or (unlocked and SUBTEXT or MUTED_TEXT)
		if not unlocked then
			badge.Text = "LOCK"
			badge.BackgroundColor3 = Color3.fromRGB(32, 32, 32)
			badge.TextColor3 = SUBTEXT
		else
			badge.Text = state and "ON" or "OFF"
			badge.BackgroundColor3 = state and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(38, 38, 38)
			badge.TextColor3 = TEXT
		end
	end

	local function setState(v, silent)
		if not hasPaidAccess() then
			state = false
			refreshLock()
			playToggleSound(false)
			return
		end
		state = v
		refreshLock()
		if not silent then
			playToggleSound(state)
		end
		if cb then cb(state) end
	end

	track(tile.MouseButton1Click:Connect(function()
		setState(not state, false)
	end))

	table.insert(paidFeatureSetters, {
		refresh = refreshLock,
		disable = function()
			state = false
			refreshLock()
		end,
	})

	refreshLock()
	return setState
end

------------------------------------------------------------------
-- CREATE PAGES & SECTIONS
------------------------------------------------------------------
local homePage = createPage("Home", "Home", 1, navContainer)
local combatPage = createPage("Combat", "Combat", 2, navContainer)
local visualsPage = createPage("Visuals", "Visuals", 3, navContainer)
local configPage = createPage("Config", "Config", 4, navContainer)
local paidPage = createPage("Paid", "PAID ONLY", 5, navContainer)
local settingsPage = createPage("Settings", "Settings", 1, bottomNav)

local setAimEnabled, setAlwaysOn, setShowFov, setFixedSpot, setChamsEnabled, setFullbright

local function applyPresetConfig(presetName)
	if presetName == "LEGIT" then
		Config.Aimbot.Enabled = true
		Config.Aimbot.AlwaysOn = false
		Config.Aimbot.Smoothness = 7
		Config.Aimbot.FOV = 150
		Config.Aimbot.WallCheck = true
		Config.Aimbot.Prediction = 0.08
		Config.Chams.Enabled = true
		Config.Chams.ShowEnemies = true
		Config.Chams.ShowTeammates = false
	elseif presetName == "50/50" then
		Config.Aimbot.Enabled = true
		Config.Aimbot.AlwaysOn = false
		Config.Aimbot.Smoothness = 3
		Config.Aimbot.FOV = 340
		Config.Aimbot.WallCheck = true
		Config.Aimbot.Prediction = 0.14
		Config.Chams.Enabled = true
		Config.Chams.ShowEnemies = true
		Config.Chams.ShowTeammates = false
	elseif presetName == "DETECTED" then
		Config.Aimbot.Enabled = true
		Config.Aimbot.AlwaysOn = true
		Config.Aimbot.Smoothness = 1
		Config.Aimbot.FOV = 750
		Config.Aimbot.WallCheck = false
		Config.Aimbot.Prediction = 0.20
		Config.Chams.Enabled = true
		Config.Chams.ShowEnemies = true
		Config.Chams.ShowTeammates = true
	end

	if setAimEnabled then setAimEnabled(Config.Aimbot.Enabled, true) end
	if setAlwaysOn then setAlwaysOn(Config.Aimbot.AlwaysOn, true) end
	if setShowFov then setShowFov(Config.Aimbot.ShowFOV, true) end
	if setChamsEnabled then setChamsEnabled(Config.Chams.Enabled, true) end
	updateChams()
	updateEsp()
end

-- HOME PAGE
local sceneGrid = createBlock(homePage, "Scene", { "Default", "LEGIT", "50/50", "DETECTED" }, "Default", function(preset)
	if preset == "Default" then
		Config.Aimbot.Smoothness = 2
		Config.Aimbot.FOV = 400
		Config.Aimbot.WallCheck = true
		if setAimEnabled then setAimEnabled(true, true) end
		if setShowFov then setShowFov(true, true) end
		if setChamsEnabled then setChamsEnabled(true, true) end
		if setFullbright then setFullbright(true, true) end
	else
		applyPresetConfig(preset)
	end
end, 3)
makeTileToggle(sceneGrid, "Aimbot", "Target tracking", Config.Aimbot.Enabled, function(v) Config.Aimbot.Enabled = v end)
makeTileToggle(sceneGrid, "Chams", "Player highlight", Config.Chams.Enabled, function(v) Config.Chams.Enabled = v; updateChams() end)
makeTileToggle(sceneGrid, "Fullbright", "Lighting boost", Config.Visuals.FullbrightEnabled, function(v)
	Config.Visuals.FullbrightEnabled = v
	if v then applyFullbright() else restoreLighting() end
end)

local homeEspGrid = createBlock(homePage, "Visuals & ESP", { "Enemies", "All", "Off" }, "Enemies", function(mode)
	if mode == "Enemies" then
		Config.Chams.ShowEnemies = true
		Config.Chams.ShowTeammates = false
		if setChamsEnabled then setChamsEnabled(true, true) end
	elseif mode == "All" then
		Config.Chams.ShowEnemies = true
		Config.Chams.ShowTeammates = true
		if setChamsEnabled then setChamsEnabled(true, true) end
	elseif mode == "Off" then
		if setChamsEnabled then setChamsEnabled(false, true) end
	end
	updateChams()
end, 3)
makeTileToggle(homeEspGrid, "ESP HP", "Health bar info", Config.Visuals.ESP.ShowHP, function(v) Config.Visuals.ESP.ShowHP = v; updateEsp() end)
makeTileToggle(homeEspGrid, "ESP Armour", "Armour value", Config.Visuals.ESP.ShowArmour, function(v) Config.Visuals.ESP.ShowArmour = v; updateEsp() end)
makeTileToggle(homeEspGrid, "ESP Weapon", "Equipped tool", Config.Visuals.ESP.ShowWeapon, function(v) Config.Visuals.ESP.ShowWeapon = v; updateEsp() end)
makeTileToggle(homeEspGrid, "ESP Distance", "Meters away", Config.Visuals.ESP.ShowDistance, function(v) Config.Visuals.ESP.ShowDistance = v; updateEsp() end)
makeTileToggle(homeEspGrid, "Show FOV", "Aim radius circle", Config.Aimbot.ShowFOV, function(v) Config.Aimbot.ShowFOV = v end)
makeTileToggle(homeEspGrid, "Fixed Spot", "Locked point", Config.Combat.FixedSpotEnabled, function(v)
	Config.Combat.FixedSpotEnabled = v
	if v and not lockedSpotPos then captureCurrentAimSpot() end
	updateSpotMarker()
end)

-- COMBAT PAGE
local aimGrid = createBlock(combatPage, "Aimbot", { "Head", "Torso", "Root" }, "Head", function(partName)
	if partName == "Head" then Config.Aimbot.TargetPart = "Head"
	elseif partName == "Torso" then Config.Aimbot.TargetPart = "UpperTorso"
	elseif partName == "Root" then Config.Aimbot.TargetPart = "HumanoidRootPart"
	end
end, 3)
setAimEnabled = makeTileToggle(aimGrid, "Aimbot Enabled", "Hold or always on", Config.Aimbot.Enabled, function(v) Config.Aimbot.Enabled = v end)
setAlwaysOn = makeTileToggle(aimGrid, "Always On", "Ignore aim key", Config.Aimbot.AlwaysOn, function(v) Config.Aimbot.AlwaysOn = v end)
makeTileToggle(aimGrid, "Team Check", "Skip teammates", Config.Aimbot.TeamCheck, function(v) Config.Aimbot.TeamCheck = v end)
makeTileToggle(aimGrid, "Wall Check", "Visibility raycast", Config.Aimbot.WallCheck, function(v) Config.Aimbot.WallCheck = v end)
setShowFov = makeTileToggle(aimGrid, "Show FOV", "Circle overlay", Config.Aimbot.ShowFOV, function(v) Config.Aimbot.ShowFOV = v end)
makeTileCycle(aimGrid, "Target Part", TARGET_PARTS, Config.Aimbot.TargetPart, function(p) Config.Aimbot.TargetPart = p end)
makeTileSlider(aimGrid, "Smoothness", 1, 20, Config.Aimbot.Smoothness, 1, function(v) Config.Aimbot.Smoothness = v end)
makeTileSlider(aimGrid, "FOV Radius", 30, 800, Config.Aimbot.FOV, 5, function(v) Config.Aimbot.FOV = v end)
makeTileSlider(aimGrid, "Prediction", 0, 0.5, Config.Aimbot.Prediction, 0.01, function(v) Config.Aimbot.Prediction = v end)

local spotGrid = createBlock(combatPage, "Fixed Bullet Spot", nil, nil, nil, 3)
setFixedSpot = makeTileToggle(spotGrid, "Fixed Spot", "Aim locked point", Config.Combat.FixedSpotEnabled, function(v)
	Config.Combat.FixedSpotEnabled = v
	if v and not lockedSpotPos then captureCurrentAimSpot() end
	updateSpotMarker()
end)
makeTileToggle(spotGrid, "Spot Marker", "3D world ball", Config.Combat.ShowSpotMarker, function(v)
	Config.Combat.ShowSpotMarker = v
	updateSpotMarker()
end)
makeTileAction(spotGrid, "Lock Spot", "Save current aim", function(_, sLbl)
	captureCurrentAimSpot()
	Config.Combat.FixedSpotEnabled = true
	if setFixedSpot then setFixedSpot(true, true) end
	updateSpotMarker()
	sLbl.Text = "Locked"
end)
makeTileAction(spotGrid, "Clear Spot", "Remove marker", function(_, sLbl)
	lockedSpotPos = nil
	Config.Combat.FixedSpotEnabled = false
	if setFixedSpot then setFixedSpot(false, true) end
	clearSpotMarker()
	sLbl.Text = "Cleared"
end)

-- VISUALS PAGE
local espGrid = createBlock(visualsPage, "ESP & Chams", { "Enemies", "All", "Off" }, "Enemies", function(mode)
	if mode == "Enemies" then
		Config.Chams.ShowEnemies = true
		Config.Chams.ShowTeammates = false
		if setChamsEnabled then setChamsEnabled(true, true) end
	elseif mode == "All" then
		Config.Chams.ShowEnemies = true
		Config.Chams.ShowTeammates = true
		if setChamsEnabled then setChamsEnabled(true, true) end
	elseif mode == "Off" then
		if setChamsEnabled then setChamsEnabled(false, true) end
	end
	updateChams()
end, 3)
setChamsEnabled = makeTileToggle(espGrid, "Chams", "Player outline", Config.Chams.Enabled, function(v) Config.Chams.Enabled = v; updateChams() end)
makeTileToggle(espGrid, "Teammates", "Friendly chams", Config.Chams.ShowTeammates, function(v) Config.Chams.ShowTeammates = v; updateChams() end)
makeTileToggle(espGrid, "HP & Armour", "Overhead stats", Config.Visuals.ESP.ShowHP, function(v)
	Config.Visuals.ESP.ShowHP = v
	Config.Visuals.ESP.ShowArmour = v
	updateEsp()
end)
makeTileToggle(espGrid, "Weapon & Dist", "Tool & meters", Config.Visuals.ESP.ShowWeapon, function(v)
	Config.Visuals.ESP.ShowWeapon = v
	Config.Visuals.ESP.ShowDistance = v
	updateEsp()
end)
makeTileSlider(espGrid, "Fill Transp.", 0, 1, Config.Chams.FillTransparency, 0.05, function(v) Config.Chams.FillTransparency = v; updateChams() end)
makeTileSlider(espGrid, "Outline Transp.", 0, 1, Config.Chams.OutlineTransparency, 0.05, function(v) Config.Chams.OutlineTransparency = v; updateChams() end)

local lightGrid = createBlock(visualsPage, "Lighting & Theme", nil, nil, nil, 3)
setFullbright = makeTileToggle(lightGrid, "Fullbright", "No shadows/fog", Config.Visuals.FullbrightEnabled, function(v)
	Config.Visuals.FullbrightEnabled = v
	if v then applyFullbright() else restoreLighting() end
end)
makeTileSlider(lightGrid, "Brightness", 0.5, 5, Config.Visuals.Brightness, 0.1, function(v)
	Config.Visuals.Brightness = v
	if Config.Visuals.FullbrightEnabled then applyFullbright() end
end)
makeTileToggle(lightGrid, "Particles", "Mono dots", Config.MonoTheme.SnowflakesEnabled, function(v)
	Config.MonoTheme.SnowflakesEnabled = v
	snowContainer.Visible = v
end)

-- CONFIG PAGE (LEGIT, 50/50, DETECTED + SAVO CONFIG SAVE / LOAD)
local savedCustomConfigs = {}

local function snapshotConfig()
	return {
		Aimbot = {
			Enabled = Config.Aimbot.Enabled,
			AlwaysOn = Config.Aimbot.AlwaysOn,
			TeamCheck = Config.Aimbot.TeamCheck,
			WallCheck = Config.Aimbot.WallCheck,
			ShowFOV = Config.Aimbot.ShowFOV,
			TargetPart = Config.Aimbot.TargetPart,
			Smoothness = Config.Aimbot.Smoothness,
			Prediction = Config.Aimbot.Prediction,
			FOV = Config.Aimbot.FOV,
			MaxDistance = Config.Aimbot.MaxDistance,
		},
		Chams = {
			Enabled = Config.Chams.Enabled,
			ShowEnemies = Config.Chams.ShowEnemies,
			ShowTeammates = Config.Chams.ShowTeammates,
			FillTransparency = Config.Chams.FillTransparency,
			OutlineTransparency = Config.Chams.OutlineTransparency,
		},
		Visuals = {
			FullbrightEnabled = Config.Visuals.FullbrightEnabled,
			Brightness = Config.Visuals.Brightness,
			ShowHP = Config.Visuals.ESP.ShowHP,
			ShowArmour = Config.Visuals.ESP.ShowArmour,
			ShowWeapon = Config.Visuals.ESP.ShowWeapon,
			ShowDistance = Config.Visuals.ESP.ShowDistance,
		},
	}
end

local function restoreSnapshot(snap)
	if not snap then return false end
	Config.Aimbot.Enabled = snap.Aimbot.Enabled
	Config.Aimbot.AlwaysOn = snap.Aimbot.AlwaysOn
	Config.Aimbot.TeamCheck = snap.Aimbot.TeamCheck
	Config.Aimbot.WallCheck = snap.Aimbot.WallCheck
	Config.Aimbot.ShowFOV = snap.Aimbot.ShowFOV
	Config.Aimbot.TargetPart = snap.Aimbot.TargetPart
	Config.Aimbot.Smoothness = snap.Aimbot.Smoothness
	Config.Aimbot.Prediction = snap.Aimbot.Prediction
	Config.Aimbot.FOV = snap.Aimbot.FOV
	Config.Aimbot.MaxDistance = snap.Aimbot.MaxDistance

	Config.Chams.Enabled = snap.Chams.Enabled
	Config.Chams.ShowEnemies = snap.Chams.ShowEnemies
	Config.Chams.ShowTeammates = snap.Chams.ShowTeammates
	Config.Chams.FillTransparency = snap.Chams.FillTransparency
	Config.Chams.OutlineTransparency = snap.Chams.OutlineTransparency

	Config.Visuals.FullbrightEnabled = snap.Visuals.FullbrightEnabled
	Config.Visuals.Brightness = snap.Visuals.Brightness
	Config.Visuals.ESP.ShowHP = snap.Visuals.ShowHP
	Config.Visuals.ESP.ShowArmour = snap.Visuals.ShowArmour
	Config.Visuals.ESP.ShowWeapon = snap.Visuals.ShowWeapon
	Config.Visuals.ESP.ShowDistance = snap.Visuals.ShowDistance

	if setAimEnabled then setAimEnabled(Config.Aimbot.Enabled, true) end
	if setAlwaysOn then setAlwaysOn(Config.Aimbot.AlwaysOn, true) end
	if setShowFov then setShowFov(Config.Aimbot.ShowFOV, true) end
	if setChamsEnabled then setChamsEnabled(Config.Chams.Enabled, true) end
	if setFullbright then setFullbright(Config.Visuals.FullbrightEnabled, true) end
	if Config.Visuals.FullbrightEnabled then applyFullbright() else restoreLighting() end
	updateChams()
	updateEsp()
	return true
end

local presetCfgGrid = createBlock(configPage, "Config Presets", nil, nil, nil, 3)
makeTileAction(presetCfgGrid, "LEGIT", "Smooth aim & wallcheck", function(_, sLbl)
	applyPresetConfig("LEGIT")
	sLbl.Text = "Applied"
end)
makeTileAction(presetCfgGrid, "50/50", "Balanced FOV & smooth", function(_, sLbl)
	applyPresetConfig("50/50")
	sLbl.Text = "Applied"
end)
makeTileAction(presetCfgGrid, "DETECTED", "Full lock & high FOV", function(_, sLbl)
	applyPresetConfig("DETECTED")
	sLbl.Text = "Applied"
end)

local customCfgGrid = createBlock(configPage, "Custom Configs (Savo)", nil, nil, nil, 3)

local cfgNameBox = Instance.new("TextBox")
cfgNameBox.BackgroundColor3 = TILE_BG
cfgNameBox.Text = "MyConfig1"
cfgNameBox.PlaceholderText = "Config name..."
cfgNameBox.TextColor3 = TEXT
cfgNameBox.PlaceholderColor3 = MUTED_TEXT
cfgNameBox.Font = Enum.Font.GothamMedium
cfgNameBox.TextSize = 11.5
cfgNameBox.ClearTextOnFocus = false
cfgNameBox.ZIndex = 4
cfgNameBox.Parent = customCfgGrid
corner(cfgNameBox, 6)
stroke(cfgNameBox, BORDER_DIM, 1, 0.4)

makeTileAction(customCfgGrid, "Save Config", "Save current settings", function(_, sLbl)
	local name = tostring(cfgNameBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" then name = "Custom" end
	savedCustomConfigs[name] = snapshotConfig()
	if writefile then
		pcall(function()
			writefile("murkiz_cfg_" .. name .. ".json", game:GetService("HttpService"):JSONEncode(savedCustomConfigs[name]))
		end)
	end
	sLbl.Text = "Saved: " .. name
end)

makeTileAction(customCfgGrid, "Load Config", "Load by name", function(_, sLbl)
	local name = tostring(cfgNameBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" then name = "Custom" end
	local snap = savedCustomConfigs[name]
	if not snap and isfile and readfile then
		local fileName = "murkiz_cfg_" .. name .. ".json"
		if isfile(fileName) then
			pcall(function()
				snap = game:GetService("HttpService"):JSONDecode(readfile(fileName))
				savedCustomConfigs[name] = snap
			end)
		end
	end
	if snap and restoreSnapshot(snap) then
		sLbl.Text = "Loaded: " .. name
	else
		sLbl.Text = "Not found"
	end
end)

-- PAID VERSION ONLY PAGE
local PaidConfig = {
	SilentLockAssist = false,
	RadarOverlay     = false,
	AutoLootPing     = false,
	PriorityTarget   = false,
}

local paidGrid = createBlock(paidPage, "PAID VERSION ONLY", nil, nil, nil, 2)
makePaidTileToggle(paidGrid, "Priority Target Lock", "Requires Paid License", function(v)
	PaidConfig.PriorityTarget = hasPaidAccess() and v or false
end)
makePaidTileToggle(paidGrid, "Target Assist Mode", "Requires Paid License", function(v)
	PaidConfig.SilentLockAssist = hasPaidAccess() and v or false
end)
makePaidTileToggle(paidGrid, "Extended Radar View", "Requires Paid License", function(v)
	PaidConfig.RadarOverlay = hasPaidAccess() and v or false
end)
makePaidTileToggle(paidGrid, "Auto Spot Highlight", "Requires Paid License", function(v)
	PaidConfig.AutoLootPing = hasPaidAccess() and v or false
end)

local paidAuthGrid = createBlock(paidPage, "License Control", nil, nil, nil, 3)

local keyBox = Instance.new("TextBox")
keyBox.BackgroundColor3 = TILE_BG
keyBox.Text = ""
keyBox.PlaceholderText = "Enter Paid Key..."
keyBox.TextColor3 = TEXT
keyBox.PlaceholderColor3 = MUTED_TEXT
keyBox.Font = Enum.Font.GothamMedium
keyBox.TextSize = 11.5
keyBox.ClearTextOnFocus = false
keyBox.ZIndex = 4
keyBox.Parent = paidAuthGrid
corner(keyBox, 6)
stroke(keyBox, BORDER_DIM, 1, 0.4)

makeTileAction(paidAuthGrid, "Verify Key", "Status: LOCKED", function(tLbl, sLbl)
	local k = tostring(keyBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if VALID_PAID_KEYS[k] then
		PaidAccess.Unlocked = true
		sLbl.Text = "UNLOCKED"
		for _, item in ipairs(paidFeatureSetters) do item.refresh() end
	else
		PaidAccess.Unlocked = false
		for _, item in ipairs(paidFeatureSetters) do item.disable() end
		sLbl.Text = "INVALID KEY"
	end
	tLbl.Text = hasPaidAccess() and "Verified" or "Verify Key"
end)

makeTileAction(paidAuthGrid, "Lock Paid", "Disable features", function(_, sLbl)
	PaidAccess.Unlocked = false
	PaidConfig.SilentLockAssist = false
	PaidConfig.RadarOverlay = false
	PaidConfig.AutoLootPing = false
	PaidConfig.PriorityTarget = false
	for _, item in ipairs(paidFeatureSetters) do item.disable() end
	sLbl.Text = "LOCKED"
end)

-- SETTINGS PAGE
local sysGrid = createBlock(settingsPage, "Menu & Script", nil, nil, nil, 3)
makeTileToggle(sysGrid, "Toggle Sounds", "Click audio", Config.Menu.SoundsEnabled, function(v) Config.Menu.SoundsEnabled = v end)
makeTileAction(sysGrid, "Hide Menu", "RightShift", function()
	setMenuOpen(false)
end)
makeTileAction(sysGrid, "Unload Script", "Destroy UI", function()
	if isDestroyed then return end
	isDestroyed = true
	setMenuMouse(false)
	pcall(function() RunService:UnbindFromRenderStep(AIM_BIND_NAME) end)
	for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
	table.clear(connections)
	clearAllHighlights()
	clearAllEsp()
	clearSpotMarker()
	restoreLighting()
	pcall(function() soundFolder:Destroy() end)
	pcall(function() gui:Destroy() end)
end)

local function setMenuOpen(open)
	if isDestroyed then return end
	menuOpenFlag = open
	main.Visible = open
	setMenuMouse(open)
end

track(hideTopBtn.MouseButton1Click:Connect(function()
	playToggleSound(false)
	setMenuOpen(false)
end))

selectTab(activeTabName)
setMenuOpen(true)
if Config.Visuals.FullbrightEnabled then
	applyFullbright()
end

------------------------------------------------------------------
-- INPUT + LOW-LAG VISUAL LOOP
------------------------------------------------------------------
track(UserInputService.InputBegan:Connect(function(i, gpe)
	if isDestroyed then return end
	if not gpe and i.KeyCode == Config.Menu.ToggleKey then
		setMenuOpen(not menuOpenFlag)
		return
	end
	if matchesAimKey(i) then aimHeld = true end
	if i.UserInputType == Enum.UserInputType.MouseButton1 then
		firingHeld = true
	end
end))

track(UserInputService.InputEnded:Connect(function(i)
	if isDestroyed then return end
	if matchesAimKey(i) then aimHeld = false end
	if i.UserInputType == Enum.UserInputType.MouseButton1 then
		firingHeld = false
	end
end))

local acc = 0
local animClock = 0
track(RunService.RenderStepped:Connect(function(dt)
	if isDestroyed then return end
	animClock += dt

	if main.Visible then
		if Config.MonoTheme.PulseEnabled then
			local pulse = 0.25 + 0.2 * math.sin(animClock * 2.2)
			mainStroke.Transparency = pulse
		else
			mainStroke.Transparency = 0.35
		end

		if Config.MonoTheme.SnowflakesEnabled then
			local mw = math.max(main.AbsoluteSize.X, 1)
			local mh = math.max(main.AbsoluteSize.Y, 1)
			for _, f in ipairs(snowflakes) do
				local curX = f.obj.Position.X.Offset + (math.sin(animClock * 1.4 + f.phase) * f.driftX * dt)
				local curY = f.obj.Position.Y.Offset + (f.speedY * dt)
				if curY > mh + 10 then
					curY = -10
					curX = math.random(10, mw - 10)
				end
				if curX < 4 then curX = mw - 6 elseif curX > mw - 6 then curX = 4 end
				f.obj.Position = UDim2.fromOffset(curX, curY)
			end
		end
	end

	local showFov = Config.Aimbot.ShowFOV and (Config.Aimbot.Enabled or Config.Combat.FixedSpotEnabled)
	fovCircle.Visible = showFov
	if showFov then
		local m = UserInputService:GetMouseLocation()
		local d = Config.Aimbot.FOV * 2
		fovCircle.Position = UDim2.fromOffset(m.X, m.Y)
		fovCircle.Size = UDim2.fromOffset(d, d)
	end

	acc += dt
	if acc >= 0.12 then
		acc = 0
		updateChams()
		updateEsp()
		if Config.Visuals.FullbrightEnabled then
			applyFullbright()
		end
	end
end))
