--// UI สไตล์ Linoria ภาษาไทย (ทำตามรูป)
--// ฟังก์ชันที่ใช้งานได้: Crosshair, Color Correction, Bloom, Gun/Hand Chams, Visualize LocalPlayer
--// (ทั้งหมดเป็นเอฟเฟกต์บนจอของตัวเองเท่านั้น)

local repo = "https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/"

--// แก้ปัญหา "กดอะไรไม่ได้" บนมือถือ:
--// Linoria ดั้งเดิมรับแค่ MouseButton1 แต่การแตะจอเป็น Touch จึงกดไม่ติด
--// เลยแพตช์ซอร์สให้นับ Touch เป็นการคลิกด้วย (ก่อน loadstring)
local UIS = game:GetService("UserInputService")
local env = (getgenv and getgenv()) or _G
env.__DragonTouchDown = false
env.__DragonCursorOn = true   -- เปิด/ปิดเคอร์เซอร์เมาส์ของเมนู (สวิตช์ในแท็บ การตั้งค่า)
UIS.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then env.__DragonTouchDown = true end
end)
UIS.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch then env.__DragonTouchDown = false end
end)

-- รันซ้ำ: ปิดตัวเก่าก่อน ไม่ให้ลูปซ้อนกันจนแลค
if env.__DragonLibrary then pcall(function() env.__DragonLibrary:Unload() end) end

local function loadLinoria()
    local src = game:HttpGet(repo .. "Library.lua")
    local patched = src
    -- X.UserInputType == MouseButton1  ->  (… หรือ Touch)
    patched = patched:gsub("([%w_%.]+)%.UserInputType == Enum%.UserInputType%.MouseButton1", function(v)
        return "(" .. v .. ".UserInputType == Enum.UserInputType.MouseButton1 or "
            .. v .. ".UserInputType == Enum.UserInputType.Touch)"
    end)
    -- สไลเดอร์/ลากที่ใช้ IsMouseButtonPressed
    patched = patched:gsub("([%w_]+):IsMouseButtonPressed%(Enum%.UserInputType%.MouseButton1%)", function(v)
        return "(" .. v .. ":IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or getgenv().__DragonTouchDown)"
    end)
    -- เคอร์เซอร์เมาส์ของ Linoria เป็นสีขาวเสมอ
    patched = patched:gsub("Cursor%.Color%s*=%s*Library%.AccentColor", "Cursor.Color = Color3.new(1, 1, 1)")
    -- สวิตช์เปิด/ปิดเคอร์เซอร์: ทุกเฟรมที่เมนูเปิด ให้ลูกศรของเมนูโชว์/ซ่อนตาม __DragonCursorOn
    patched = patched:gsub("CursorOutline%.PointC = Cursor%.PointC;", function()
        return "CursorOutline.PointC = Cursor.PointC;\n"
            .. "local __curOn = getgenv().__DragonCursorOn ~= false; Cursor.Visible = __curOn; CursorOutline.Visible = __curOn;"
    end)
    local fn = loadstring(patched)
    if not fn then fn = loadstring(src) end   -- ถ้าแพตช์พัง ใช้ของเดิม
    return fn()
end

local Library = loadLinoria()
env.__DragonLibrary = Library

local Toggles = getgenv().Toggles or Library.Toggles
local Options = getgenv().Options or Library.Options

local Players          = game:GetService("Players")
local Lighting         = game:GetService("Lighting")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera

-- ฟอนต์ที่แสดงภาษาไทยได้
Library.Font = Enum.Font.SourceSans

--------------------------------------------------
-- หน้าต่างหลัก
--------------------------------------------------
-- ปิดระบบลากของ Linoria ชั่วคราวตอนสร้างหน้าต่าง
-- (ไม่งั้นจะมี 2 ระบบลากแย่งกันตั้งตำแหน่ง -> UI เด้งไปมา)
local _origMakeDraggable = Library.MakeDraggable
Library.MakeDraggable = function() end

local Window = Library:CreateWindow({
    Title = "DRAGON HUB",
    Center = true,
    AutoShow = false,   -- ไม่โชว์ UI ตอนรัน ต้องเรียกเอง (แตะ 3 นิ้ว 2 ครั้ง)
    TabPadding = 8,
    MenuFadeTime = 0,
})

Library.MakeDraggable = _origMakeDraggable

--------------------------------------------------
-- ขยายขนาด UI (ปรับตัวเลขได้ที่ UI_SCALE: 1 = ขนาดเดิม, 1.25 = ใหญ่ขึ้น)
--------------------------------------------------
local UI_SCALE = 1.25
local uiScale = 1
local scaleObj
do
    local holder = Window.Holder
    if holder then
        local vpY = workspace.CurrentCamera.ViewportSize.Y
        -- กันไม่ให้สูงเกินจอ (หน้าต่างเดิมสูงประมาณ 600)
        uiScale = math.clamp(math.min(UI_SCALE, (vpY - 40) / 600), 0.6, 2)
        local s = Instance.new("UIScale")
        s.Name = "DRAGON_Scale"
        s.Scale = uiScale
        s.Parent = holder
        scaleObj = s
        -- ให้ขยาย/ย่อจากกึ่งกลางจอ (ไม่งั้นหน้าต่างจะเลื่อนไปมุมขวาล่าง)
        holder.AnchorPoint = Vector2.new(0.5, 0.5)
        holder.Position = UDim2.fromScale(0.5, 0.5)
    end
end

--------------------------------------------------
-- ลากย้ายหน้าต่าง (เมาส์ + นิ้ว) : ลากที่แถบชื่อด้านบน
--------------------------------------------------
do
    local holder = Window.Holder
    if not holder then return end
    local TITLE_H = 30
    local dragging, startInput, startPos, startMouse

    local function isPress(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch
    end

    -- กันหน้าต่างหลุดขอบจอ
    local function clampPos(x, y)
        local par = holder.Parent
        local vp = (par and par:IsA("GuiBase2d")) and par.AbsoluteSize or workspace.CurrentCamera.ViewportSize
        local sz = holder.AbsoluteSize
        local ax, ay = holder.AnchorPoint.X, holder.AnchorPoint.Y
        x = math.clamp(x, sz.X * ax, math.max(sz.X * ax, vp.X - sz.X * (1 - ax)))
        y = math.clamp(y, sz.Y * ay, math.max(sz.Y * ay, vp.Y - sz.Y * (1 - ay)))
        return x, y
    end

    holder.InputBegan:Connect(function(i)
        if not isPress(i) or dragging then return end
        if Toggles.LockUI and Toggles.LockUI.Value then return end
        local rel = i.Position.Y - holder.AbsolutePosition.Y
        if rel > TITLE_H * uiScale then return end
        dragging, startInput = true, i
        -- เก็บตำแหน่งเป็นพิกเซลล้วน (ไม่ผสม Scale) จะได้ไม่กระโดดตอนเริ่มลาก
        local par = holder.Parent
        local origin = (par and par:IsA("GuiBase2d")) and par.AbsolutePosition or Vector2.zero
        local abs = holder.AbsolutePosition - origin + holder.AbsoluteSize * holder.AnchorPoint
        startPos = Vector2.new(abs.X, abs.Y)
        startMouse = Vector2.new(i.Position.X, i.Position.Y)
    end)

    UserInputService.InputChanged:Connect(function(i)
        if not dragging then return end
        if Toggles.LockUI and Toggles.LockUI.Value then dragging = false return end
        -- รับเฉพาะนิ้ว/เมาส์ตัวเดียวกับที่เริ่มลาก (กันนิ้วอื่นหรือเมาส์จำลองมาแทรก)
        if startInput.UserInputType == Enum.UserInputType.Touch then
            if i ~= startInput then return end
        elseif i.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end
        local d = Vector2.new(i.Position.X, i.Position.Y) - startMouse
        local x, y = clampPos(startPos.X + d.X, startPos.Y + d.Y)
        holder.Position = UDim2.fromOffset(x, y)
    end)

    UserInputService.InputEnded:Connect(function(i)
        if not dragging then return end
        if i == startInput or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
end

local Tabs = {
    Legit    = Window:AddTab("หน้าหลัก"),
    Test1    = Window:AddTab("ทดสอบ1"),
    Test2    = Window:AddTab("ทดสอบ2"),
    Test3    = Window:AddTab("ทดสอบ3"),
    Test4    = Window:AddTab("ทดสอบ4"),
    Visuals  = Window:AddTab("ภาพ"),
    Settings = Window:AddTab("การตั้งค่า"),
}

--------------------------------------------------
-- ซ้ายบน : [อีเอสพีศัตรู | การตั้งค่าอีเอสพี]  (หน้าตา UI เท่านั้น)
--------------------------------------------------
local EspBox      = Tabs.Visuals:AddLeftTabbox()
local EnemyESP    = EspBox:AddTab("อีเอสพีศัตรู")
local ESPSettings = EspBox:AddTab("การตั้งค่าอีเอสพี")

EnemyESP:AddToggle("Nametags", { Text = "ป้ายชื่อ", Default = false })
    :AddColorPicker("NametagsColor", { Default = Color3.fromRGB(255, 255, 255), Title = "ป้ายชื่อ" })

EnemyESP:AddToggle("DisplayDistance", { Text = "แสดงระยะทาง", Default = false })

EnemyESP:AddToggle("Boxes", { Text = "กล่อง", Default = false })
    :AddColorPicker("BoxesColor", { Default = Color3.fromRGB(255, 255, 255), Title = "กล่อง" })
    :AddColorPicker("BoxesOutline", { Default = Color3.fromRGB(255, 255, 255), Title = "ขอบกล่อง" })

EnemyESP:AddToggle("Healthbars", { Text = "แถบสุขภาพ", Default = false })
    :AddColorPicker("HealthbarsColor", { Default = Color3.fromRGB(140, 170, 255), Title = "แถบสุขภาพ" })

EnemyESP:AddToggle("OffscreenArrows", { Text = "ลูกศรนอกจอ", Default = false })
    :AddColorPicker("OffscreenArrowsColor", { Default = Color3.fromRGB(255, 0, 255), Title = "ลูกศรนอกจอ" })

--------------------------------------------------
-- ซ้ายล่าง : [ท้องถิ่น | ศัตรู]
--------------------------------------------------
local ChamsBox = Tabs.Visuals:AddLeftTabbox()
local LocalTab = ChamsBox:AddTab("ท้องถิ่น")
local EnemyTab = ChamsBox:AddTab("ศัตรู")

LocalTab:AddToggle("GunChams", { Text = "กัน ชัมส์", Default = false })
    :AddColorPicker("GunChamsColor", { Default = Color3.fromRGB(110, 40, 255), Title = "กัน ชัมส์" })
LocalTab:AddSlider("GunChamsTransparency", {
    Text = "ความโปร่งใสของ Gun Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("HandChams", { Text = "จามมือ", Default = false })
    :AddColorPicker("HandChamsColor", { Default = Color3.fromRGB(80, 30, 255), Title = "จามมือ" })
LocalTab:AddSlider("HandChamsTransparency", {
    Text = "ความโปร่งใสของ Hand Chams", Default = 33, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("VisualizeLocalPlayer", { Text = "เห็นภาพ LocalPlayer", Default = false })
    :AddColorPicker("VisualizeLocalPlayerColor", { Default = Color3.fromRGB(80, 30, 255), Title = "LocalPlayer" })
LocalTab:AddSlider("LocalPlayerTransparency", {
    Text = "ความโปร่งใสของ LocalPlayer", Default = 78, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

LocalTab:AddToggle("UseCustomCharacterModel", { Text = "ใช้โมเดลตัวละครแบบกำหนดเอง", Default = false })
LocalTab:AddDropdown("SelectedCharacterModel", {
    Text = "โมเดลตัวละครที่เลือก",
    Values = { "เสื้อคลุม (กำหนดเอง)" },
    Default = 1,
    Multi = false,
})
LocalTab:AddSlider("CharacterModelTransparency", {
    Text = "ความโปร่งใสของโมเดลตัวละคร", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

--------------------------------------------------
-- ขวาบน : ครอสแฮร์
--------------------------------------------------
local Crosshair = Tabs.Visuals:AddRightGroupbox("ครอสแฮร์")

Crosshair:AddToggle("EnableCrosshair", { Text = "เปิดใช้งาน Crosshair", Default = false })
    :AddColorPicker("CrosshairColor", { Default = Color3.fromRGB(140, 0, 255), Title = "Crosshair" })
Crosshair:AddToggle("AttachToMouse", { Text = "แนบไปกับเมาส์", Default = false })
Crosshair:AddToggle("ShowCrosshairDot", { Text = "แสดงจุดเล็ง", Default = false })
Crosshair:AddSlider("CrosshairSize", {
    Text = "ขนาดเป้าเล็ง", Default = 7, Min = 0, Max = 100, Rounding = 0, Suffix = "px",
})
Crosshair:AddSlider("CrosshairSpacing", {
    Text = "ระยะห่างของ Crosshair", Default = 2, Min = 0, Max = 20, Rounding = 0, Suffix = "px",
})

--------------------------------------------------
-- ขวาล่าง : [เรนเดอร์ | โลก]
--------------------------------------------------
local WorldBox  = Tabs.Visuals:AddRightTabbox()
local RenderTab = WorldBox:AddTab("เรนเดอร์")
local WorldTab  = WorldBox:AddTab("โลก")

RenderTab:AddToggle("ColorCorrection", { Text = "การแก้ไขสี", Default = false })
    :AddColorPicker("ColorCorrectionColor", { Default = Color3.fromRGB(170, 150, 220), Title = "การแก้ไขสี" })
RenderTab:AddSlider("Brightness", {
    Text = "ความสว่าง", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Contrast", {
    Text = "ตัดกัน", Default = 0, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})
RenderTab:AddSlider("Saturation", {
    Text = "ความอิ่มตัว", Default = 65, Min = 0, Max = 100, Rounding = 0, Suffix = "%",
})

RenderTab:AddToggle("Bloom", { Text = "บลูม", Default = false })
RenderTab:AddSlider("BloomIntensity", { Text = "ความเข้ม", Default = 12, Min = 0, Max = 40, Rounding = 0 })
RenderTab:AddSlider("BloomSize",      { Text = "ขนาด",     Default = 24, Min = 0, Max = 56, Rounding = 0 })
RenderTab:AddSlider("BloomThreshold", { Text = "เกณฑ์",    Default = 8,  Min = 0, Max = 40, Rounding = 0 })

--------------------------------------------------
-- แท็บ การตั้งค่า : ล็อก UI + ปรับขนาด UI
--------------------------------------------------
local UIGroup = Tabs.Settings:AddLeftGroupbox("ตั้งค่า UI")

-- แผ่นโปร่งใสคลุมแถบชื่อ เพื่อกันการลากย้ายของ Linoria ตอนล็อก
local lockOverlay = Instance.new("TextButton")
lockOverlay.Name = "DRAGON_LockOverlay"
lockOverlay.Size = UDim2.new(1, 0, 0, 26)
lockOverlay.BackgroundTransparency = 1
lockOverlay.Text = ""
lockOverlay.AutoButtonColor = false
lockOverlay.Active = true
lockOverlay.ZIndex = 1000
lockOverlay.Visible = false
if Window.Holder then lockOverlay.Parent = Window.Holder end

UIGroup:AddToggle("LockUI", { Text = "ล็อก UI (กันเผลอลากย้าย)", Default = false })
Toggles.LockUI:OnChanged(function()
    lockOverlay.Visible = Toggles.LockUI.Value
end)

UIGroup:AddSlider("UISize", {
    Text = "ขนาด UI", Default = uiScale, Min = 0.5, Max = 2, Rounding = 2, Suffix = "x",
})
Options.UISize:OnChanged(function()
    uiScale = Options.UISize.Value
    if scaleObj then scaleObj.Scale = uiScale end
end)

UIGroup:AddButton({
    Text = "รีเซ็ตขนาด / ตำแหน่ง",
    Func = function()
        Options.UISize:SetValue(1.25)
        if Window.Holder then Window.Holder.Position = UDim2.fromScale(0.5, 0.5) end
    end,
})

--==================================================
-- ฟังก์ชันการทำงาน
--==================================================
local connections, cleanups = {}, {}
local function connect(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end

--------------------------------------------------
-- แท็บ การตั้งค่า : สี UI🎨 (เลือกได้ทุกสี + โหมดสายรุ้ง)
--   กดช่องสี -> ตัวเลือกสีเต็มรูปแบบ (ลากเลือกสี/ความสว่าง หรือพิมพ์ค่า RGB / Hex ได้)
--------------------------------------------------
local ColorGroup = Tabs.Settings:AddLeftGroupbox("สี UI🎨")

-- ตัวช่วย: สีเข้มขึ้น + สั่ง Linoria ทาสีใหม่ทั้ง UI (กันกรณี Linoria รุ่นนี้ไม่มีฟังก์ชันนั้น)
local function darker(c)
    if Library.GetDarkerColor then return Library:GetDarkerColor(c) end
    local h, sat, v = Color3.toHSV(c)
    return Color3.fromHSV(h, sat, v / 1.5)
end
local function refreshTheme()
    if Library.UpdateColorsUsingRegistry then Library:UpdateColorsUsingRegistry() end
end

local defAccent = Color3.fromRGB(255, 0, 0)   -- สีหลักเริ่มต้น = แดง (เปิดมาก็เป็นสีแดงเลย)
local defMain   = Library.MainColor
local defFont   = Library.FontColor

ColorGroup:AddLabel("สีหลักของ UI")
    :AddColorPicker("UIAccentColor", { Default = defAccent, Title = "สีหลักของ UI" })
ColorGroup:AddLabel("สีพื้นหลัง")
    :AddColorPicker("UIBackColor", { Default = defMain, Title = "สีพื้นหลัง" })
ColorGroup:AddLabel("สีตัวอักษร")
    :AddColorPicker("UIFontColor", { Default = defFont, Title = "สีตัวอักษร" })

ColorGroup:AddToggle("UIRainbow", { Text = "สีสายรุ้ง🌈", Default = false })
ColorGroup:AddSlider("UIRainbowSpeed", {
    Text = "ความเร็วสายรุ้ง", Default = 3, Min = 1, Max = 20, Rounding = 0,
})

local function setAccent(c)
    Library.AccentColor = c
    Library.AccentColorDark = darker(c)
    refreshTheme()
end
setAccent(defAccent)   -- ทาสีแดงให้ทั้ง UI ตั้งแต่เปิดสคริปต์

Options.UIAccentColor:OnChanged(function()
    if Toggles.UIRainbow.Value then return end      -- ตอนสายรุ้งเปิดอยู่ สายรุ้งคุมสีหลัก
    setAccent(Options.UIAccentColor.Value)
end)

Options.UIBackColor:OnChanged(function()
    Library.MainColor = Options.UIBackColor.Value
    Library.BackgroundColor = darker(Library.MainColor)
    refreshTheme()
end)

Options.UIFontColor:OnChanged(function()
    Library.FontColor = Options.UIFontColor.Value
    refreshTheme()
end)

-- ปิดสายรุ้ง -> กลับไปใช้สีที่เลือกไว้ในช่องสีหลัก
Toggles.UIRainbow:OnChanged(function()
    if not Toggles.UIRainbow.Value then setAccent(Options.UIAccentColor.Value) end
end)

do
    local hue, acc = 0, 0
    connect(RunService.RenderStepped, function(dt)
        if not Toggles.UIRainbow.Value then return end
        hue = (hue + dt * Options.UIRainbowSpeed.Value / 20) % 1
        acc += dt
        if acc < 1 / 30 then return end          -- อัปเดตสี ~30 ครั้ง/วินาที พอลื่นและไม่หนักเครื่อง
        acc = 0
        setAccent(Color3.fromHSV(hue, 1, 1))
    end)
end

ColorGroup:AddButton({
    Text = "รีเซ็ตสีเดิม",
    Func = function()
        Toggles.UIRainbow:SetValue(false)
        pcall(function() Options.UIAccentColor:SetValueRGB(defAccent) end)
        pcall(function() Options.UIBackColor:SetValueRGB(defMain) end)
        pcall(function() Options.UIFontColor:SetValueRGB(defFont) end)
        setAccent(defAccent)
    end,
})

--------------------------------------------------
-- แท็บ การตั้งค่า : เคอร์เซอร์เมาส์ (เปิด/ปิด)
--   เปิด = ตอนเปิดเมนูจะเห็นลูกศรเคอร์เซอร์ของเมนู
--   ปิด  = ซ่อนเคอร์เซอร์ตอนเปิดเมนู (ยังกด/ลากได้ตามปกติ แค่มองไม่เห็นลูกศร)
--------------------------------------------------
local CursorGroup = Tabs.Settings:AddLeftGroupbox("เคอร์เซอร์เมาส์🖱️")

CursorGroup:AddToggle("ShowCursor", { Text = "แสดงเคอร์เซอร์เมาส์", Default = true })
Toggles.ShowCursor:OnChanged(function()
    env.__DragonCursorOn = Toggles.ShowCursor.Value
end)
table.insert(cleanups, function() env.__DragonCursorOn = true end)

--------------------------------------------------
-- แท็บ การตั้งค่า : กันโปรดีด🖕🏻 (กันโดนผู้เล่นอื่นดีด/หวี่ยงออกแมพ)
--   1) ปิดการชนกับผู้เล่นคนอื่น (ฝั่งเรา) -> ตัวเขาทะลุตัวเรา ไม่มีแรงชนมาดีดเรา
--   2) ถ้าความเร็ว/การหมุนผิดปกติ -> ตัดความเร็วทิ้งทันที (ไม่นับความเร็วจากวิ่งเร็ว/บิน/กระโดดสูงของเราเอง)
--   3) ดึงกลับไปจุดเดิมเมื่อ ~0.3 วินาทีก่อนโดนดีด และกันตกลงนอกแมพ (ใต้เส้น void)
--------------------------------------------------
local AntiGroup = Tabs.Settings:AddRightGroupbox("กันโปรดีด🖕🏻")

AntiGroup:AddToggle("AntiFling", { Text = "กันโปรดีด🖕🏻", Default = true })
AntiGroup:AddToggle("AntiFlingBack", { Text = "ดึงกลับจุดเดิมเมื่อโดนดีด", Default = false })
AntiGroup:AddLabel("เปิดแล้วจะไม่ชนผู้เล่นคนอื่น และตัดแรงดีด/แรงหมุนผิดปกติทิ้ง กันตกนอกแมพด้วย", true)

do
    local HISTORY = 20          -- เก็บตำแหน่งล่าสุดราว 0.3 วินาที
    local SPIN_LIMIT = 60       -- หมุนเร็วเกินนี้ (rad/s) ถือว่าโดนปั่น
    local history = {}

    local function getParts()
        local ch = LocalPlayer.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then return hum, hrp end
        return nil, nil
    end

    -- ความเร็วสูงสุดที่ "เราทำเองได้" (วิ่งเร็ว / กระโดดสูง / บิน) เกินกว่านี้ถือว่าโดนดีด
    local function speedLimit(hum)
        local lim = math.max(150, hum.WalkSpeed * 1.5 + 60)
        local jumpV = hum.UseJumpPower and hum.JumpPower or math.sqrt(2 * workspace.Gravity * hum.JumpHeight)
        lim = math.max(lim, jumpV * 1.5 + 60)
        if Toggles.Fly and Toggles.Fly.Value and Options.FlySpeed then
            local n = tonumber(Options.FlySpeed.Value)
            if n and n == n then lim = math.max(lim, n * 1.5 + 60) end
        end
        return lim
    end

    -- 1) ไม่ชนกับผู้เล่นคนอื่น (ตั้งก่อนฟิสิกส์คำนวณทุกเฟรม)
    connect(RunService.Stepped, function()
        if not Toggles.AntiFling.Value then return end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and plr.Character then
                for _, p in ipairs(plr.Character:GetDescendants()) do
                    if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
                end
            end
        end
    end)

    -- 2) + 3) ตัดแรงผิดปกติ / ดึงกลับ / กันตกแมพ
    connect(RunService.Heartbeat, function()
        if not Toggles.AntiFling.Value then
            if #history > 0 then history = {} end
            return
        end
        local hum, hrp = getParts()
        if not hum then history = {} return end

        local v = hrp.AssemblyLinearVelocity
        local horiz = Vector3.new(v.X, 0, v.Z).Magnitude
        local flung = false
        if not hum.SeatPart then                       -- นั่งยานพาหนะ ปล่อยผ่าน
            local lim = speedLimit(hum)
            if horiz > lim or v.Y > lim then flung = true end   -- ตกลงเร็ว ๆ ไม่นับ
        end
        if hrp.AssemblyAngularVelocity.Magnitude > SPIN_LIMIT then flung = true end

        local inVoid = hrp.Position.Y < workspace.FallenPartsDestroyHeight + 80

        if flung or inVoid then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            if (inVoid or Toggles.AntiFlingBack.Value) and history[1] then
                hrp.CFrame = history[1]
            end
        else
            table.insert(history, hrp.CFrame)
            if #history > HISTORY then table.remove(history, 1) end
        end
    end)

    Toggles.AntiFling:OnChanged(function() history = {} end)
    connect(LocalPlayer.CharacterAdded, function() history = {} end)
end

--------------------------------------------------
-- แท็บ การตั้งค่า : AFK🤖 (กันเด้งออกจากแมพตอน AFK นาน ๆ)
--   Roblox จะเตะผู้เล่นที่ไม่ขยับ/ไม่กดอะไรครบ 20 นาที -> สคริปต์จะจำลองการกดให้เกมนับว่ายังเล่นอยู่
--------------------------------------------------
local AfkGroup = Tabs.Settings:AddRightGroupbox("AFK🤖")
AfkGroup:AddToggle("AntiAFK", { Text = "AFK🤖", Default = true })

do
    local VirtualUser = game:GetService("VirtualUser")
    -- Roblox ยิง Idled เมื่อผู้เล่นนิ่งนาน (ก่อนถึง 20 นาที) -> ตอบกลับด้วยการกดจำลอง รีเซ็ตเวลา AFK
    connect(LocalPlayer.Idled, function()
        if not Toggles.AntiAFK.Value then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end)
end

--------------------------------------------------
-- แท็บ การตั้งค่า : ปลดล็อคมุมมอง👁️ (ซูมเข้า/ออกได้ไม่จำกัด ปลดล็อคโหมดกล้อง)
--------------------------------------------------
local CamGroup = Tabs.Settings:AddRightGroupbox("ปลดล็อคมุมมอง👁️")
CamGroup:AddToggle("UnlockCamera", { Text = "ปลดล็อคมุมมอง👁️", Default = false })

do
    local saved = nil
    local MAX_ZOOM = 100000

    local function restore()
        if not saved then return end
        pcall(function()
            LocalPlayer.CameraMinZoomDistance = saved.min
            LocalPlayer.CameraMaxZoomDistance = saved.max
            LocalPlayer.CameraMode = saved.mode
        end)
        saved = nil
    end

    -- ย้ำค่าทุกเฟรม กันเกมล็อกมุมมองกลับ ปิดสวิตช์แล้วคืนค่าเดิมของเกม
    connect(RunService.Heartbeat, function()
        if Toggles.UnlockCamera.Value then
            if not saved then
                saved = {
                    min = LocalPlayer.CameraMinZoomDistance,
                    max = LocalPlayer.CameraMaxZoomDistance,
                    mode = LocalPlayer.CameraMode,
                }
            end
            pcall(function()
                if LocalPlayer.CameraMaxZoomDistance ~= MAX_ZOOM then LocalPlayer.CameraMaxZoomDistance = MAX_ZOOM end
                if LocalPlayer.CameraMinZoomDistance ~= 0.5 then LocalPlayer.CameraMinZoomDistance = 0.5 end
                if LocalPlayer.CameraMode ~= Enum.CameraMode.Classic then LocalPlayer.CameraMode = Enum.CameraMode.Classic end
            end)
        else
            restore()
        end
    end)

    table.insert(cleanups, restore)
end

--------------------------------------------------
-- แท็บ การตั้งค่า : เซิร์ฟเวอร์ปิงน้อยสุด🌍 (ปุ่มกดครั้งเดียว ย้ายไปเซิร์ฟเวอร์ที่ปิงต่ำที่สุด)
--------------------------------------------------
local PingGroup = Tabs.Settings:AddRightGroupbox("เซิร์ฟเวอร์ปิงน้อยสุด🌍")

do
    local HttpService     = game:GetService("HttpService")
    local TeleportService = game:GetService("TeleportService")
    local busy = false

    local function say(msg)
        pcall(function() Library:Notify(msg, 5) end)
    end

    -- ฟังก์ชันขอข้อมูลเว็บ ลองทุกแบบที่ตัวรันมี
    local function httpGet(url)
        local req = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
        if req then
            local r = req({ Url = url, Method = "GET" })
            if not r then error("ไม่มีคำตอบจากเว็บ") end
            if r.StatusCode and r.StatusCode ~= 200 then error("เว็บตอบ " .. tostring(r.StatusCode)) end
            return r.Body
        end
        return game:HttpGet(url)
    end

    -- ลอง games.roblox.com ก่อน ถ้าถูกบล็อก ใช้ตัวสำรอง games.roproxy.com
    local HOSTS = { "games.roblox.com", "games.roproxy.com" }

    local function fetchServers(pages)
        local lastErr = "ไม่ทราบสาเหตุ"
        for _, host in ipairs(HOSTS) do
            local out, cursor = {}, nil
            local ok, err = pcall(function()
                for _ = 1, pages do
                    local url = ("https://%s/v1/games/%d/servers/Public?sortOrder=Desc&excludeFullGames=true&limit=100")
                        :format(host, game.PlaceId)
                    if cursor then url = url .. "&cursor=" .. cursor end
                    local data = HttpService:JSONDecode(httpGet(url))
                    for _, sv in ipairs(data.data or {}) do table.insert(out, sv) end
                    cursor = data.nextPageCursor
                    if not cursor then break end
                end
            end)
            if ok and #out > 0 then return out end
            if not ok then lastErr = tostring(err) end
        end
        return nil, lastErr
    end

    -- ถ้า Roblox ปฏิเสธการย้าย ให้บอกเหตุผล
    connect(TeleportService.TeleportInitFailed, function(_, result, errMsg)
        say("ย้ายเซิร์ฟไม่สำเร็จ: " .. tostring(errMsg or result))
    end)

    PingGroup:AddButton({
        Text = "เซิร์ฟเวอร์ปิงน้อยสุด🌍",
        Func = function()
            if busy then return end
            busy = true
            task.spawn(function()
                local servers, err = fetchServers(3)
                if not servers then
                    say("ดึงรายการเซิร์ฟไม่สำเร็จ: " .. tostring(err))
                else
                    -- เลือกเซิร์ฟที่ Roblox รายงานปิงต่ำสุด ไม่เอาเซิร์ฟที่อยู่ตอนนี้/เซิร์ฟเต็ม
                    local best
                    for _, sv in ipairs(servers) do
                        if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers then
                            if not best or (sv.ping or 9999) < (best.ping or 9999) then best = sv end
                        end
                    end
                    if not best then
                        say("ไม่พบเซิร์ฟเวอร์อื่นที่เข้าได้")
                    else
                        say("กำลังย้ายไปเซิร์ฟเวอร์ปิง " .. tostring(best.ping or "?") .. " ms")
                        local ok, e = pcall(function()
                            TeleportService:TeleportToPlaceInstance(game.PlaceId, best.id, LocalPlayer)
                        end)
                        if not ok then say("ย้ายเซิร์ฟไม่สำเร็จ: " .. tostring(e)) end
                    end
                end
                task.delay(4, function() busy = false end)
            end)
        end,
    })
end

--------------------------------------------------
-- Crosshair (ใช้ Drawing API)
--------------------------------------------------
local lines = {}
for i = 1, 4 do
    local l = Drawing.new("Line")
    l.Thickness = 1.5
    l.Visible = false
    lines[i] = l
end
local dot = Drawing.new("Circle")
dot.Radius = 2
dot.Filled = true
dot.NumSides = 16
dot.Visible = false

connect(RunService.RenderStepped, function()
    if not Toggles.EnableCrosshair.Value then
        for _, l in ipairs(lines) do l.Visible = false end
        dot.Visible = false
        return
    end

    local center = Toggles.AttachToMouse.Value
        and UserInputService:GetMouseLocation()
        or (Camera.ViewportSize / 2)

    local size  = Options.CrosshairSize.Value
    local gap   = Options.CrosshairSpacing.Value
    local color = Options.CrosshairColor.Value

    local dirs = { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) }
    for i, d in ipairs(dirs) do
        local l = lines[i]
        l.From = center + d * gap
        l.To   = center + d * (gap + size)
        l.Color = color
        l.Visible = size > 0
    end

    dot.Position = center
    dot.Color = color
    dot.Visible = Toggles.ShowCrosshairDot.Value
end)

table.insert(cleanups, function()
    for _, l in ipairs(lines) do l:Remove() end
    dot:Remove()
end)

--------------------------------------------------
-- Color Correction + Bloom (Lighting)
--------------------------------------------------
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "UI_ColorCorrection"
cc.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Name = "UI_Bloom"
bloom.Parent = Lighting

local function updateRender()
    cc.Enabled = Toggles.ColorCorrection.Value
    cc.Brightness = Options.Brightness.Value / 100
    cc.Contrast   = Options.Contrast.Value / 100
    cc.Saturation = Options.Saturation.Value / 100
    cc.TintColor  = Options.ColorCorrectionColor.Value

    bloom.Enabled   = Toggles.Bloom.Value
    bloom.Intensity = Options.BloomIntensity.Value / 10
    bloom.Size      = Options.BloomSize.Value
    bloom.Threshold = Options.BloomThreshold.Value / 10
end

for _, id in ipairs({ "ColorCorrection", "Bloom" }) do
    Toggles[id]:OnChanged(updateRender)
end
for _, id in ipairs({ "Brightness", "Contrast", "Saturation", "ColorCorrectionColor",
                      "BloomIntensity", "BloomSize", "BloomThreshold" }) do
    Options[id]:OnChanged(updateRender)
end
updateRender()

table.insert(cleanups, function()
    cc:Destroy()
    bloom:Destroy()
end)

--------------------------------------------------
-- Gun Chams / Hand Chams (viewmodel ของตัวเองบน Camera)
--------------------------------------------------
local original = setmetatable({}, { __mode = "k" })

local function isHandPart(part)
    local m = part:FindFirstAncestorWhichIsA("Model")
    while m do
        if m.Name:lower():find("arm") or m.Name:lower():find("hand") then return true end
        m = m:FindFirstAncestorWhichIsA("Model")
    end
    return false
end

local function paint(part, enabled, color, transparency)
    if enabled then
        if not original[part] then
            original[part] = { part.Material, part.Color, part.Transparency }
        end
        part.Material = Enum.Material.ForceField
        part.Color = color
        part.Transparency = transparency
    elseif original[part] then
        local o = original[part]
        part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        original[part] = nil
    end
end

local nextChams = 0
connect(RunService.Heartbeat, function()
    -- ไม่ได้เปิด Chams และไม่มีอะไรต้องคืนค่า = ไม่ต้องสแกน
    if not (Toggles.GunChams.Value or Toggles.HandChams.Value or next(original)) then return end
    -- สแกนทุก 0.2 วินาทีพอ ไม่ต้องทุกเฟรม
    local now = os.clock()
    if now < nextChams then return end
    nextChams = now + 0.2
    for _, obj in ipairs(Camera:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Name ~= "HumanoidRootPart" then
            if isHandPart(obj) then
                paint(obj, Toggles.HandChams.Value,
                    Options.HandChamsColor.Value, Options.HandChamsTransparency.Value / 100)
            else
                paint(obj, Toggles.GunChams.Value,
                    Options.GunChamsColor.Value, Options.GunChamsTransparency.Value / 100)
            end
        end
    end
end)

table.insert(cleanups, function()
    for part, o in pairs(original) do
        if part and part.Parent then
            part.Material, part.Color, part.Transparency = o[1], o[2], o[3]
        end
    end
end)

--------------------------------------------------
-- Visualize LocalPlayer (Highlight บนตัวละครตัวเอง)
--------------------------------------------------
local hl = Instance.new("Highlight")
hl.Name = "UI_LocalHighlight"
hl.DepthMode = Enum.HighlightDepthMode.Occluded
hl.OutlineTransparency = 1

connect(RunService.RenderStepped, function()
    local char = LocalPlayer.Character
    if Toggles.VisualizeLocalPlayer.Value and char then
        hl.Adornee = char
        hl.Parent = char
        hl.FillColor = Options.VisualizeLocalPlayerColor.Value
        hl.FillTransparency = Options.LocalPlayerTransparency.Value / 100
        hl.Enabled = true
    else
        hl.Enabled = false
    end
end)
table.insert(cleanups, function() hl:Destroy() end)

--------------------------------------------------
-- แท็บ หน้าหลัก : วิ่งเร็ว (ปรับความเร็วได้ไม่จำกัด พิมพ์เป็นตัวเลข)
--------------------------------------------------
local RunGroup = Tabs.Legit:AddLeftGroupbox("วิ่งเร็ว⚡")

RunGroup:AddToggle("RunFast", { Text = "วิ่งเร็ว⚡", Default = false })
RunGroup:AddInput("RunSpeed", {
    Default = "50",
    Numeric = true,          -- พิมพ์ได้เฉพาะตัวเลข
    Finished = true,         -- ค่าใหม่มีผลเมื่อกด Enter / แตะนอกช่อง
    Text = "ความเร็ว (พิมพ์ตัวเลขได้ไม่จำกัด)",
    Placeholder = "พิมพ์ตัวเลข",
})

do
    local original = nil

    local function getHum()
        local ch = LocalPlayer.Character
        return ch and ch:FindFirstChildOfClass("Humanoid")
    end

    -- ย้ำค่าความเร็วทุกเฟรม กันเกมรีเซ็ตกลับ ปิดสวิตช์แล้วคืนค่าเดิม
    connect(RunService.Heartbeat, function()
        local hum = getHum()
        if not hum then return end
        if Toggles.RunFast.Value then
            local n = tonumber(Options.RunSpeed.Value)
            if n and n == n and n ~= math.huge and n >= 0 then
                if not original then original = hum.WalkSpeed end
                if hum.WalkSpeed ~= n then hum.WalkSpeed = n end
            end
        elseif original then
            hum.WalkSpeed = original
            original = nil
        end
    end)

    connect(LocalPlayer.CharacterAdded, function() original = nil end)

    table.insert(cleanups, function()
        local hum = getHum()
        if hum and original then hum.WalkSpeed = original end
        original = nil
    end)
end

--------------------------------------------------
-- แท็บ หน้าหลัก : เดินทะลุ🧱
--------------------------------------------------
local ClipGroup = Tabs.Legit:AddLeftGroupbox("เดินทะลุ🧱")
ClipGroup:AddToggle("Noclip", { Text = "เดินทะลุ🧱", Default = false })

do
    local changed = {}   -- ชิ้นส่วนที่เราปิดการชนไว้ (ใช้คืนค่าตอนปิด)

    local function restore()
        for part in pairs(changed) do
            if part.Parent then part.CanCollide = true end
        end
        table.clear(changed)
    end

    -- ต้องย้ำทุกเฟรมก่อนคำนวณฟิสิกส์ เพราะ Humanoid เปิดการชนกลับเอง
    connect(RunService.Stepped, function()
        if not Toggles.Noclip.Value then
            if next(changed) then restore() end
            return
        end
        local char = LocalPlayer.Character
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then
                changed[part] = true
                part.CanCollide = false
            end
        end
    end)

    connect(LocalPlayer.CharacterAdded, function() table.clear(changed) end)
    table.insert(cleanups, restore)
end

--------------------------------------------------
-- แท็บ หน้าหลัก : กระโดดไม่จำกัด⚡
--------------------------------------------------
local JumpGroup = Tabs.Legit:AddLeftGroupbox("กระโดดไม่จำกัด⚡")
JumpGroup:AddToggle("InfiniteJump", { Text = "กระโดดไม่จำกัด⚡", Default = false })

do
    local lastJump = 0

    -- กดปุ่มกระโดดกลางอากาศก็กระโดดต่อได้
    connect(UserInputService.JumpRequest, function()
        if not Toggles.InfiniteJump.Value then return end
        local now = os.clock()
        if now - lastJump < 0.2 then return end   -- กันยิงรัวตอนกดปุ่มค้าง
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return end
        lastJump = now
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end)
end

--------------------------------------------------
-- แท็บ หน้าหลัก : บิน🦸🏻 (ปรับความเร็วได้ไม่จำกัด พิมพ์เป็นตัวเลข)
--   ดันจอยไปข้างหน้า = บินไปทางที่กล้องมอง (เงยกล้องขึ้นก็บินขึ้น ก้มก็บินลง)
--   ปุ่มกระโดด/Space = ลอยขึ้น   LeftControl = ลดลง (คีย์บอร์ด)
--------------------------------------------------
local FlyGroup = Tabs.Legit:AddLeftGroupbox("บิน🦸🏻")

FlyGroup:AddToggle("Fly", { Text = "บิน🦸🏻", Default = false })
FlyGroup:AddInput("FlySpeed", {
    Default = "50",
    Numeric = true,          -- พิมพ์ได้เฉพาะตัวเลข
    Finished = true,         -- ค่าใหม่มีผลเมื่อกด Enter / แตะนอกช่อง
    Text = "ความเร็วบิน (พิมพ์ตัวเลขได้ไม่จำกัด)",
    Placeholder = "พิมพ์ตัวเลข",
})

do
    local bv, bg, flying = nil, nil, false
    local MAX_SPEED = 1e7    -- กันฟิสิกส์พังถ้าพิมพ์เลขใหญ่เกินจริง (ปกติไม่มีทางถึง)

    local function getParts()
        local ch = LocalPlayer.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then return hum, hrp end
        return nil, nil
    end

    local function stopFly()
        flying = false
        if bv then bv:Destroy() bv = nil end
        if bg then bg:Destroy() bg = nil end
        local hum = getParts()
        if hum then hum.PlatformStand = false end
    end

    local function startFly(hum, hrp)
        flying = true
        bv = Instance.new("BodyVelocity")
        bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        bv.Velocity = Vector3.zero
        bv.Parent = hrp
        bg = Instance.new("BodyGyro")
        bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        bg.P = 9e4
        bg.CFrame = hrp.CFrame
        bg.Parent = hrp
        hum.PlatformStand = true      -- ปิดท่าเดิน ลอยตัวนิ่ง ๆ
    end

    connect(RunService.RenderStepped, function()
        local hum, hrp = getParts()
        if not Toggles.Fly.Value or not hum then
            if flying then stopFly() end
            return
        end
        -- เริ่มบิน (หรือเริ่มใหม่หลังเกิดใหม่ที่ตัวเก่าหาย)
        if not flying or not bv or bv.Parent ~= hrp then
            stopFly()
            startFly(hum, hrp)
        end

        local n = tonumber(Options.FlySpeed.Value)
        if not n or n ~= n or n < 0 then n = 0 end
        if n > MAX_SPEED then n = MAX_SPEED end

        local cam = workspace.CurrentCamera
        local look = cam.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        flat = (flat.Magnitude > 0.001) and flat.Unit or Vector3.zero

        local vel = Vector3.zero
        local move = hum.MoveDirection              -- ทิศที่ดันจอยสติ๊ก/WASD
        if move.Magnitude > 0.01 then
            local fwd = move:Dot(flat)              -- + ไปข้างหน้า, - ถอยหลัง
            vel = (move - flat * fwd) + look * fwd  -- ข้าง = ตามที่ดัน, หน้า/หลัง = ตามที่กล้องมอง
        end
        local up = 0
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) or hum.Jump then up += 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then up -= 1 end
        vel = vel + Vector3.new(0, up, 0)
        if vel.Magnitude > 1 then vel = vel.Unit end

        bv.Velocity = vel * n
        if flat.Magnitude > 0 then
            bg.CFrame = CFrame.new(hrp.Position, hrp.Position + flat)   -- หันหน้าไปทางกล้อง
        end
    end)

    connect(LocalPlayer.CharacterAdded, function() bv, bg, flying = nil, nil, false end)
    table.insert(cleanups, stopFly)
end

--------------------------------------------------
-- แท็บ หน้าหลัก : กระโดดสูง⚡ (ปรับความสูงได้ไม่จำกัด พิมพ์เป็นตัวเลข)
--   ตัวเลข = ความสูงกระโดดเป็นสตั๊ด (ปกติของเกมอยู่ราว 7)
--------------------------------------------------
local HighJumpGroup = Tabs.Legit:AddLeftGroupbox("กระโดดสูง⚡")

HighJumpGroup:AddToggle("HighJump", { Text = "กระโดดสูง⚡", Default = false })
HighJumpGroup:AddInput("JumpHeight", {
    Default = "50",
    Numeric = true,          -- พิมพ์ได้เฉพาะตัวเลข
    Finished = true,         -- ค่าใหม่มีผลเมื่อกด Enter / แตะนอกช่อง
    Text = "ความสูง (พิมพ์ตัวเลขได้ไม่จำกัด)",
    Placeholder = "พิมพ์ตัวเลข",
})

do
    local orig = nil          -- ค่าเดิมของตัวละคร ไว้คืนตอนปิด
    local MAX_HEIGHT = 1e6    -- กันฟิสิกส์พังถ้าพิมพ์เลขใหญ่เกินจริง

    local function getHum()
        local ch = LocalPlayer.Character
        return ch and ch:FindFirstChildOfClass("Humanoid")
    end

    local function restore(hum)
        if hum and orig then
            hum.UseJumpPower = orig.use
            hum.JumpHeight = orig.height
            hum.JumpPower = orig.power
        end
        orig = nil
    end

    -- ย้ำค่าทุกเฟรม กันเกมรีเซ็ตกลับ ปิดสวิตช์แล้วคืนค่าเดิม
    connect(RunService.Heartbeat, function()
        local hum = getHum()
        if not hum then return end
        if Toggles.HighJump.Value then
            local n = tonumber(Options.JumpHeight.Value)
            if n and n == n and n >= 0 then
                if n > MAX_HEIGHT then n = MAX_HEIGHT end
                if not orig then
                    orig = { use = hum.UseJumpPower, height = hum.JumpHeight, power = hum.JumpPower }
                end
                if hum.UseJumpPower then hum.UseJumpPower = false end
                if hum.JumpHeight ~= n then hum.JumpHeight = n end
            end
        elseif orig then
            restore(hum)
        end
    end)

    connect(LocalPlayer.CharacterAdded, function() orig = nil end)
    table.insert(cleanups, function() restore(getHum()) end)
end

--------------------------------------------------
-- แท็บ หน้าหลัก : กดครั้งเดียว🖕🏻
--   ปุ่มในแมพที่ต้อง "กดค้าง" (ProximityPrompt) -> ปรับให้กดครั้งเดียวติดเลย (ลดเวลากดค้างเป็น 0)
--   ปิดสวิตช์แล้วคืนเวลากดค้างเดิมให้ทุกปุ่ม
--------------------------------------------------
local OnceGroup = Tabs.Legit:AddLeftGroupbox("กดครั้งเดียว🖕🏻")
OnceGroup:AddToggle("InstantPrompt", { Text = "กดครั้งเดียว🖕🏻", Default = false })

do
    local PromptService = game:GetService("ProximityPromptService")
    local orig = setmetatable({}, { __mode = "k" })   -- ปุ่ม -> เวลากดค้างเดิม
    local scanId = 0
    local lastOn = false

    local function patch(p)
        if p:IsA("ProximityPrompt") and p.HoldDuration > 0 then
            if orig[p] == nil then orig[p] = p.HoldDuration end
            p.HoldDuration = 0
        end
    end

    local function restore()
        scanId += 1                                   -- หยุดการสแกนที่ค้างอยู่
        for p, d in pairs(orig) do
            if p.Parent then p.HoldDuration = d end
            orig[p] = nil
        end
    end

    -- สแกนปุ่มทั้งแมพครั้งเดียวตอนเปิดสวิตช์ (พักเป็นช่วง ๆ กันจอค้างในแมพใหญ่)
    local function scanAll()
        scanId += 1
        local my = scanId
        local list = workspace:GetDescendants()
        for i = 1, #list do
            if my ~= scanId or not Toggles.InstantPrompt.Value then return end
            patch(list[i])
            if i % 3000 == 0 then task.wait() end
        end
    end

    -- ปุ่มที่เพิ่งโผล่มาใหม่ / ปุ่มที่เกมตั้งเวลากดค้างกลับมาตอนแสดงขึ้นจอ
    connect(workspace.DescendantAdded, function(o)
        if Toggles.InstantPrompt.Value then patch(o) end
    end)
    connect(PromptService.PromptShown, function(p)
        if Toggles.InstantPrompt.Value then patch(p) end
    end)

    -- ดูว่าสวิตช์เพิ่งถูกเปิด/ปิดหรือเปล่า
    connect(RunService.Heartbeat, function()
        local on = Toggles.InstantPrompt.Value
        if on == lastOn then return end
        lastOn = on
        if on then task.spawn(scanAll) else restore() end
    end)

    table.insert(cleanups, restore)
end

--------------------------------------------------
-- แตะ 3 นิ้ว 2 ครั้ง เพื่อเปิด/ปิดเมนู (มือถือ)
--   ต้องวาง 3 นิ้ว "พร้อมกัน" แล้วยกออกเร็ว ๆ ถึงจะนับ 1 ครั้ง
--   ใช้ได้ขณะเดิน: นิ้วที่ค้างจอยสติ๊กไม่นับ (แตะ 3 นิ้วใหม่ หรือ 2 นิ้วใหม่ + นิ้วเดิน)
--------------------------------------------------
local REQUIRED_FINGERS = 3
local REQUIRED_TAPS    = 2
local SIMUL_WINDOW     = 0.2   -- 3 นิ้วต้องลงจอห่างกันไม่เกินกี่วินาที
local MAX_HOLD         = 0.5   -- แตะค้างได้นานสุดกี่วินาที (นานกว่านี้ไม่นับ)
local TAP_GAP          = 1.0   -- แตะครั้งที่ 2 ต้องตามมาภายในกี่วินาที

local live = {}      -- นิ้วที่แตะจออยู่ตอนนี้ (รวมนิ้วที่ค้างจอยสติ๊ก)
local owner = {}     -- นิ้ว -> กลุ่มแตะที่นิ้วนั้นอยู่
local burst = nil    -- กลุ่มนิ้วที่ลงพร้อมกัน (ไม่นับนิ้วที่ค้างอยู่ก่อน เช่นนิ้วเดิน)
local tapCount, lastTap = 0, 0

local function liveCount()
    local n = 0
    for input in pairs(live) do
        if input.UserInputState == Enum.UserInputState.End
            or input.UserInputState == Enum.UserInputState.Cancel then
            live[input] = nil
        else
            n += 1
        end
    end
    return n
end

-- ครบเงื่อนไข: นิ้วใหม่ 3 นิ้ว หรือ นิ้วค้างอยู่ 1 (เช่นจอยสติ๊ก) + นิ้วใหม่ 2 นิ้ว
local function qualified(b)
    return b.new == REQUIRED_FINGERS or (b.held >= 1 and b.new == REQUIRED_FINGERS - 1)
end

connect(UserInputService.InputBegan, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    local now = os.clock()
    local held = liveCount()          -- นิ้วที่ลงจออยู่ก่อนหน้านิ้วนี้
    live[input] = true

    if not burst or now - burst.start > SIMUL_WINDOW then
        burst = { start = now, held = held, new = 0, set = {}, left = 0 }
    end
    burst.new += 1
    burst.set[input] = true
    burst.left += 1
    owner[input] = burst

    -- แตะครั้งที่ 2: สั่งเปิด/ปิดเมนูทันทีที่นิ้วลงครบ ไม่รอยกนิ้ว
    if tapCount == 1 and not burst.fired and qualified(burst)
        and now - lastTap <= TAP_GAP then
        burst.fired = true
        tapCount = 0
        Library:Toggle()
    end
end)

connect(UserInputService.InputEnded, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    live[input] = nil
    local b = owner[input]
    owner[input] = nil
    if not b then return end          -- นิ้วค้างจอยสติ๊กยกขึ้น ไม่เกี่ยว
    b.left -= 1
    if b.left > 0 then return end     -- รอให้นิ้วในกลุ่มยกครบก่อน

    local now = os.clock()
    if burst == b then burst = nil end
    if b.fired then return end

    if not (qualified(b) and (now - b.start) <= MAX_HOLD) then
        tapCount = 0
        return
    end

    if now - lastTap > TAP_GAP then tapCount = 0 end
    lastTap = now
    tapCount += 1

    if tapCount >= REQUIRED_TAPS then
        tapCount = 0
        Library:Toggle()
    end
end)

--------------------------------------------------
-- เก็บกวาดตอนปิดสคริปต์
--------------------------------------------------
Library:OnUnload(function()
    for _, c in ipairs(connections) do c:Disconnect() end
    for _, f in ipairs(cleanups) do pcall(f) end
end)
