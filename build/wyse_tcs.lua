-- TCS standalone - UI nativa Sirocco + motor TCS (Luau)
-- Jogo: GameId 4743794878 / PlaceId 17028263624 (Servidor Privado / guigoals).
-- Janela unica na UI Sirocco: abas Bola, Auto, GK, Silent Aim, Skin, Misc,
-- Configs e Settings.
-- Lib Sirocco = linhas 2..3145 de build/script mps.txt; motor = build/tcs_engine.txt
-- Reexecutar encerra a instancia anterior (TCS.stop).
do
	local env = (getgenv and getgenv()) or _G
	local t = env.TCS or _G.TCS
	if type(t) == "table" and type(t.stop) == "function" then pcall(t.stop) end
end

local __siroccoCache
local function __loadSirocco()
    if __siroccoCache then return __siroccoCache end
    __siroccoCache = (function()
--[[
    SIROCCO UI  -  port para Luau (Roblox) do menu "Sirocco" (C++ / ImGui / DX11, design por typex)

    Uso rapido (no fim do arquivo tem um demo completo que recria o print):

        local Sirocco = loadstring(readfile("Sirocco_UI.lua"))()
        local win  = Sirocco.new({ name = "sirocco", accentFrom = 4 })
        local tab  = win:Tab("Aimbot", "aimbot")
        local card = tab:Card("Aimbot", "Section description", { toggle = true, default = true, side = "left" })
        card:Keybind("Aim key", { default = Enum.UserInputType.MouseButton2, mode = "Hold" })
        card:Slider("FOV size", { min = 10, max = 500, default = 120, step = 5, format = "%.0f px" })

    Tudo (cores, medidas, animacoes) segue theme/colors.h, layout.h e anim.h do projeto original.
]]

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService       = game:GetService("RunService")
local TextService      = game:GetService("TextService")
local Lighting         = game:GetService("Lighting")
local HttpService      = game:GetService("HttpService")

local Sirocco = {}
Sirocco.__index = Sirocco

local Tab = {}
Tab.__index = Tab

local Card = {}
Card.__index = Card

--------------------------------------------------------------------------------
-- tema (theme/config.h, colors.h, layout.h)
--------------------------------------------------------------------------------
local COL = {
    accent = Color3.fromRGB(0xF6, 0xC0, 0x6A),
    panel  = Color3.fromRGB(0x16, 0x18, 0x1C),
    text   = Color3.fromRGB(255, 255, 255),
    soft   = Color3.fromRGB(0xC3, 0xC5, 0xC9),
    muted  = Color3.fromRGB(0xA9, 0xAC, 0xB2),
    ink    = Color3.fromRGB(0x1B, 0x1C, 0x20),
    danger = Color3.fromRGB(0xFF, 0x8A, 0x7A),
    bubble = Color3.fromRGB(0x11, 0x11, 0x14),
    white  = Color3.new(1, 1, 1),
    black  = Color3.new(0, 0, 0),
}

-- alphas do original convertidos para Transparency do Roblox (1 - alpha)
local TR = {
    card      = 0.82, -- preto 18%
    line      = 0.93, -- branco 7%
    edge      = 0.89, -- branco 11%
    fill      = 0.92, -- branco 8%
    fillHot   = 0.87, -- branco 13%
    track     = 0.86, -- branco 14%
    switchOff = 0.82, -- branco 18%
    ring      = 0.70, -- branco 30%
}

local L = {
    menuW = 640, menuH = 546, radius = 12, margin = 14,
    headerH = 66, headerPad = 20, logo = 30, headerBtn = 34,
    railW = 52, railPad = 5, tile = 42, railGap = 6,
    gap = 12, cardR = 9, cardPad = 14, cardHead = 60, padTop = 10, padBottom = 14,
    checkH = 36, valueH = 40, sliderH = 51, segLabelH = 30,
    fieldH = 36, fieldPad = 14, fieldR = 8, itemR = 6, buttonH = 44,
    configRowH = 54, configGap = 8, toolbarGap = 8, rowBtn = 30,
    checkSize = 18, switchW = 34, switchH = 20, chipH = 24, ddItemH = 32,
}

local TEXT_SIZE = { body = 13, strong = 13, title = 14, caption = 12, wordmark = 19 }

--------------------------------------------------------------------------------
-- utilitarios
--------------------------------------------------------------------------------
local ATAN2 = math.atan2 or function(y, x) return math.atan(y, x) end
local function clamp(x, a, b) if x < a then return a elseif x > b then return b end return x end
local function sat(x) return clamp(x, 0, 1) end
local function lerp(a, b, t) return a + (b - a) * t end
local function easeOutCubic(t) t = 1 - sat(t); return 1 - t * t * t end
local function mixColor(a, b, t) return a:Lerp(b, sat(t)) end
local function round(x) return math.floor(x + 0.5) end

local function new(class, props, parent)
    local o = Instance.new(class)
    if props then
        for k, v in pairs(props) do o[k] = v end
    end
    if parent then o.Parent = parent end
    return o
end

local function corner(o, r)
    return new("UICorner", { CornerRadius = (r == "full") and UDim.new(1, 0) or UDim.new(0, r) }, o)
end

local function stroke(o, color, transparency, thickness)
    return new("UIStroke", {
        Color = color, Transparency = transparency, Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, o)
end

local function padding(o, t, r, b, l)
    return new("UIPadding", {
        PaddingTop = UDim.new(0, t or 0), PaddingRight = UDim.new(0, r or 0),
        PaddingBottom = UDim.new(0, b or 0), PaddingLeft = UDim.new(0, l or 0),
    }, o)
end

local function listLayout(o, gap, order)
    return new("UIListLayout", {
        Padding = UDim.new(0, gap or 0), SortOrder = order or Enum.SortOrder.LayoutOrder,
        FillDirection = Enum.FillDirection.Vertical,
    }, o)
end

local function frame(props, parent)
    local p = { BorderSizePixel = 0, BackgroundColor3 = COL.white, BackgroundTransparency = 1 }
    for k, v in pairs(props or {}) do p[k] = v end
    return new("Frame", p, parent)
end

local function px(x, y) return UDim2.fromOffset(x, y) end

-- fontes: Gotham (a Onest original nao existe no Roblox)
local FONT_FAMILY = "rbxasset://fonts/families/GothamSSm.json"
local FONT_CACHE = {}
local function fontFace(kind)
    if FONT_CACHE[kind] ~= nil then return FONT_CACHE[kind] or nil end
    local weight = (kind == "title" or kind == "wordmark") and Enum.FontWeight.SemiBold
        or (kind == "strong") and Enum.FontWeight.Medium or Enum.FontWeight.Regular
    local ok, f = pcall(function() return Font.new(FONT_FAMILY, weight) end)
    FONT_CACHE[kind] = ok and f or false
    return ok and f or nil
end

local function setFont(obj, kind)
    local f = fontFace(kind)
    local okSet = false
    if f then okSet = pcall(function() obj.FontFace = f end) end
    if not okSet then
        pcall(function()
            obj.Font = (kind == "title" or kind == "wordmark") and Enum.Font.GothamBold
                or (kind == "strong") and Enum.Font.GothamMedium or Enum.Font.Gotham
        end)
    end
    obj.TextSize = TEXT_SIZE[kind] or 13
end

local function textLabel(parent, p)
    local l = new("TextLabel", {
        BackgroundTransparency = 1, BorderSizePixel = 0,
        Text = p.Text or "", TextColor3 = p.Color or COL.text,
        TextXAlignment = p.XAlign or Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = p.Truncate == false and Enum.TextTruncate.None or Enum.TextTruncate.AtEnd,
        Position = p.Position or px(0, 0), Size = p.Size or UDim2.new(1, 0, 1, 0),
        AnchorPoint = p.AnchorPoint or Vector2.new(0, 0),
        RichText = p.RichText or false, ZIndex = p.ZIndex or 1, Name = p.Name or "Text",
        TextWrapped = false,
    }, nil)
    setFont(l, p.Kind or "body")
    if p.TextSize then l.TextSize = p.TextSize end
    l.Parent = parent
    return l
end

local function measure(str, kind)
    local size = TEXT_SIZE[kind or "body"] or 13
    local font = (kind == "title" or kind == "wordmark") and Enum.Font.GothamBold
        or (kind == "strong") and Enum.Font.GothamMedium or Enum.Font.Gotham
    local ok, v = pcall(function() return TextService:GetTextSize(str, size, font, Vector2.new(100000, 100000)) end)
    if ok and v then return v.X end
    return #str * size * 0.55
end

-- botao transparente que cobre uma area
local function hitbox(parent, p)
    return new("TextButton", {
        Name = p.Name or "Hit", BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
        AutoButtonColor = false, Position = p.Position or px(0, 0), Size = p.Size or UDim2.new(1, 0, 1, 0),
        ZIndex = p.ZIndex or 1, AnchorPoint = p.AnchorPoint or Vector2.new(0, 0),
    }, parent)
end

local function pressInput(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

--------------------------------------------------------------------------------
-- animacao (theme/anim.h): follow, spring e glide (borda traseira atrasada)
--------------------------------------------------------------------------------
local Anim = { active = {}, conn = nil }

local Follower = {}
Follower.__index = Follower
function Follower.new(value, speed, fn)
    local s = setmetatable({ value = value, target = value, speed = speed, fn = fn }, Follower)
    if fn then fn(value) end
    return s
end
function Follower:to(target, speed)
    if speed then self.speed = speed end
    if self.target == target and self.value == target then return end
    self.target = target
    Anim.active[self] = true
end
function Follower:snap(v)
    self.value, self.target = v, v
    Anim.active[self] = nil
    if self.fn then self.fn(v) end
end
function Follower:step(dt)
    local v = self.value + (self.target - self.value) * (1 - math.exp(-self.speed * dt))
    if math.abs(self.target - v) < 0.0005 then
        v = self.target
        Anim.active[self] = nil
    end
    self.value = v
    if self.fn then self.fn(v) end
end

local Spring = {}
Spring.__index = Spring
function Spring.new(value, stiffness, damping, fn)
    local s = setmetatable({ value = value, target = value, vel = 0, k = stiffness or 420, d = damping or 27, fn = fn }, Spring)
    if fn then fn(value) end
    return s
end
function Spring:to(target, k, d)
    if k then self.k = k end
    if d then self.d = d end
    if self.target == target and self.value == target and self.vel == 0 then return end
    self.target = target
    Anim.active[self] = true
end
function Spring:snap(v)
    self.value, self.target, self.vel = v, v, 0
    Anim.active[self] = nil
    if self.fn then self.fn(v) end
end
function Spring:step(dt)
    local slice = 1 / 480
    local left = math.min(dt, 0.05)
    while left > 0 do
        local h = math.min(left, slice)
        self.vel = self.vel + ((self.target - self.value) * self.k - self.vel * self.d) * h
        self.value = self.value + self.vel * h
        left = left - slice
    end
    if math.abs(self.target - self.value) < 0.001 and math.abs(self.vel) < 0.01 then
        self.value, self.vel = self.target, 0
        Anim.active[self] = nil
    end
    if self.fn then self.fn(self.value) end
end

-- duas bordas (from/to) com a de tras mais lenta, igual anim::slide
local Glide = {}
Glide.__index = Glide
function Glide.new(from, to, fn)
    local g = setmetatable({}, Glide)
    g.fn = fn
    g.a = Follower.new(from, 13, function() if g.a and g.b then fn(g.a.value, g.b.value) end end)
    g.b = Follower.new(to, 28, function() if g.a and g.b then fn(g.a.value, g.b.value) end end)
    fn(from, to)
    return g
end
function Glide:to(from, to, speed)
    speed = speed or 1
    local forward = from + to > self.a.value + self.b.value
    self.a:to(from, (forward and 13 or 28) * speed)
    self.b:to(to, (forward and 28 or 13) * speed)
end
function Glide:snap(from, to)
    self.a:snap(from)
    self.b:snap(to)
end

local function ensureAnimLoop()
    if Anim.conn then return end
    local list = {}
    Anim.conn = RunService.RenderStepped:Connect(function(dt)
        local n = 0
        for a in pairs(Anim.active) do
            n = n + 1
            list[n] = a
        end
        for i = 1, n do
            local a = list[i]
            list[i] = nil
            if Anim.active[a] then a:step(dt) end
        end
    end)
end

--------------------------------------------------------------------------------
-- base64 + assets embutidos (logo e icones PNG do projeto original, mascaras brancas)
--------------------------------------------------------------------------------
local ASSETS_B64 = {
    logo = "iVBORw0KGgoAAAANSUhEUgAAAB4AAAAeCAYAAAA7MK6iAAACPklEQVR4nMWUsW7TYBhFv3+EBSO6UsqAxIBEYGUgSyeGBPEABFaQ0j4B8RPghZmwIiHSgQUGYMiERNKNbG67FmEWOoZz29hyYjtJWzs90ulNReJjO6bOlmQ8HteYp6j1sIZiiBEO8Z1zTruQuWFiHtPGLfRwGSIMOAGfLcRhLkSbzGvcsLMRmtk2J9BjMzjMQFTBLSyDDnGfncLhFETfMi0rly7xZ2yCwwSiAdPGKvCdcx2bkISJNpmPWCWPiffYkzBRjxnghlVLSPgmaw4V7pjZK1wFvuOWx+E/jK56FUSErzqidTP7iqvklsIBL9pYNXuoVpcrjhT+ZmYPsSr+YkCsYykUHrA1rILv2CIa2gwKj9kq2CYYsBlIrik85PVdLItd1FXquAl0LjP3cBPXHT+O4R/qZtaceANPyx52CHZtBo79gGngGooDx48MvLHGtMysbovvxi4G2CMasQkcR6HneBvTjHLDafiwx9QmeigiHGJILLQc+JxuaQN1i2f5ou/4Ci/u4IiDHLLnguMVXWWa5E/mG+YS/sI+DjiJf+zScAxd2SY2cB5HHPtFHNabZYyiA/yJuhP6PRc+u87o4ZGKL+IDx/sUh/UBH69hHvt4gPFXodup92rlMvzG90R/sObwGOL3mZdYNkf4meAOm5CEBfEGI8uijztED9kppsKC+CPmCZ6HESqohzWXTDiGE9BDo+/vOuq/hn7Xk1+EvkM9jH2CeibmUhguYnJCehjT7BMrfPLzOHW4LC4s/B9TqcpPNTEyUgAAAABJRU5ErkJggg==",
    configs = "iVBORw0KGgoAAAANSUhEUgAAABIAAAASCAYAAABWzo5XAAAAdElEQVR4nO3MwQ1AQABE0ZmOqMDqiArUoAQd6MCqgFJ0sIaERLAIhz34yWRuj/iogCHnXKEz2NaTzPWXzZCQSNdpR5XCMr23BTIAGu0si32DVpGs9bchX7Gw/gsoJWl/yFvKcKEpYRZAoj2pJWmgVuht4UEjPjg+EwQGavoAAAAASUVORK5CYII=",
    save = "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAxklEQVR4nKWRiw2DMBBD7U26CiN0AsIkzU1SukG7SUfoCGyQOmmC+JWPeJJ1Er48ECFO0gtCCLXGBeu8SL41e6jEww7AXdmiUyoOJEXgAdyUiClLlL5TKmYJlZFARXo2RTtBo9ApFSVJy+o8jgkiRtKnZXUeWSA8lvEYY/wj2Itxh+ChRGplinFD0JBsIdQ7zK/ZuCZQmbqCdoLGEOOaQFy18NSMvcPRL8i0+OEwxzgQOMzfsEVD/aMkiGTJBfv4xMMQVE7xBQLvYxHAT0N/AAAAAElFTkSuQmCC",
    load = "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAA3ElEQVR4nMWO7Q2CMBRF35tARnADcQIZgRFwA5kEN5ARGAEmUDdwBJignpa0gVj8CD88yc0tr30nqKzkrcAYU1GiqiUV5ZPAUFaw+G7xwsL+HwTs5JRdajgHAccwpwIxQU9tyJFciMWfBwQJHVAyA0FKtTJKpgwkQ3CjAy8CS0QSXbY4AQuFiOx4UNIOZinVyshsmbuKujOrvaAVkQMD9+1hvhVg/JAJzA3VqWrmFvhuJSJYgvdxAdkzDL8ag7cpdSWdTgQnqiK/UCI4e0FCFSKSk29oSI2gd4I1PAHdmGgRjpmhgwAAAABJRU5ErkJggg==",
    copy = "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAz0lEQVR4nK2MMQ6CQBRE55/AxAuIsbS25xa2cg3PYG+pLaUtFYklrS0RCltiaYcPEhLANUbXlwyzZHeeyZP/Ceq6XlBrMiVjMjOL6Rf6gi3lGnfESDJ6QF+wozoe5EIq0pEjyOkBLkEz3vP4Rn/EJTgzPvEfSjqQQEMKSZGZpQIjLQw6QcJlwv+VcyA3BW/mtIy0MBgLas5v4U27bT8NvPcWRNSS/CZoYLOiKu5yzt8L+rC/UxPiojSzQGDECYJQ0lHSjPQpyQZBKjDihbfgCS5lXBG7HvckAAAAAElFTkSuQmCC",
    paste = "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf8/9hAAAAnklEQVR4nO2NUQ3CQBBEZx1UQi0gASc4AAcUB+AAJ0jAAhLq4HhT6IZLQ0noBz+8ZDOTNvMutJC3glLKlmg400fEiZxQCRh50OoxvHCvrDhzQ9aTA8ElCK6EX1vTd/SGM/525Jv/iz7KJoJCmLN4STWtpI0AQRADWQz7UTAL+9xlMez/AiA+wj53WQz73ws6SXtujkNEdHpSCb5hseAOG0REEdb3dT0AAAAASUVORK5CYII=",
    footprints = "iVBORw0KGgoAAAANSUhEUgAAAEgAAABICAYAAABV7bNHAAAABmJLR0QA/wD/AP+gvaeTAAAGd0lEQVR4nO1bXYhVVRT+to4pieaMf2VF1mimRVJomeRgaRGUQRSSD/VQQS+Wr71VDxIZhfQQjBX0UiNWKtmDhaaOfyFKieYPimX+ZIr9jYo5Ol8v+9rter519j73nLn3xnwgyDp3rb32d/Y5e31rnwH60Ic+FAiXRxCS1wF4CsD9ACYDGAVgCICjAH4CsBVAu3PucB7jNQxITiK5nORFpuMiyU9IXlPrvAsHyQEk3wgkphL7SN5W6zkUBpItJDdnIKYch0m21HouuYPkcJK7qiSnhC9qPZ9cQXIgyY05kVPCg7WeV24g+XbKZP8i+Q7JNpIjSDaRbCX5Fske4fN1reeVC0hOJ3nJIGclyVGG/2vCr4fktb07mwJAstMg512SZj1FchDJX4T/c703kwJA8lGDnM9J9guMs1jE+LD4WRQIkjvExE6QbI6IM0fE2VTsDAoEyTuM1TM/MtY4EedocTOoHk0p158W9h8BLIkc61dhHxoZByTHAngRwDQAYwHcAKALwEkA3wPYDOBT59yJ2NgxSTiSB8VdfyVDvCYRqzsixjCSHRHa7zOSE6MnH5hMqxi4x9/B2HgjRLxTgf4TSe4PICaJqIUkB2QiwkhorhhwW8Z4E0S8/QG+w0n+nIGccnTGbColWFv0VGHfGjuIx2hhPx3g+xGAGzOOW8IMAOtjRbJF0GRh3x6X12XcJezHLSeSswE8lnHMStwJYAXJq0IdLILUHd8dnxcAYIqw70jxUxsCASwC0ApgAICRAGYCWAzgjBGvDcDCwJw1SB4Vz3KmpU7ygIj3kOFzvSF0XzX8RpNcZbyPLpGclmUe5YOcE8GvzhBrvIjVY704Sb4g/I6RHJgyZj+S7xkkrQvJ3XrEVBF5ISRwBeYI+07n3O+G33RhX+qc+9sa0DnXA2A+gJXiJzNJPmLFQApB54Q9egUZBK1K8Zsg7N+EDOpJet6o4l8PiZMIoz0R9Q4iOcboJd2T4ntc+N0SmcNLxqNmVtrWClLbb2tMcgDminGOB5QMQ4T9ZGQO7f58LglKbwIpBB0Q9tvD8wIAzBP2Zf4RsDBI2M/HJOCcuwDgA3E5M0F7hT240U6y1ajIlwaE+FPYsxw+dvjaqRK3krxJOVkErRf2B0j2D0xqnjjePgQgRNMpGTIicPzLcM4dAvCduKyKWJOgb8VO1gzg7sC81OPV4ZxLupuVUASpKj8NSkeqVa4J8nXGZnFZVr8l+OPlSeJyR5q/h9oolK5Lg9oUlO40VxAArBH21ALLEJi7nXM/BPjD0GnykUiB0pHy6CmNIHWwd1/AVxqPC/vyFL9yqDueVUep5tzwTNF821UVa08YfoNJdgs/+bwnxGk2xOr4DPMZLGIp1WCvIP8i/UpcXq5KU99uSNJyJ2L6SV6n7RSXlXyxoHSk3JVDDv3Udp8FWwJ3r3IovZaFIKUjzyqHEIJ2ZUhEIUs/+0thbyM5JjKWaq1URdCRyCQsZGnXbhfbfT+v82KgRK5s+4YQpMr9LDD7z0nwem2ZuKwKUQWlIw8qh1SCvNDLC0FnYAlQum2q13uhUDpyn3II+jJDwQkAuCRcrO6hhW1ev12RQugq8vpxpri8QflVRZCBxG3TOaeIM+F3PiVPQh+zKQCGJdjPet2ZiKIIKgIfC/skkqo1W46HhX2T9RppGIKcc3sNLRVSEymCzP52wxDksULYTYJIDgVwr7i8uuqsDEmRy+8j8pgqQneTHGz4PSn8jqV9X5n2AVUJXUkNdJLDnHN/VNjUxwFdgWNZ2O71XGV7ognAmQz3YHWa9Al9xFSB92yC7Rnx22OBY0n4yWypNk4ZUnVmKEGdwr6I5Mu+LdFCcgGANyNjxCLT90kC+ehMkrPVeyUCs3LKZVYOuZSQ2vwPWkHOuTWhx70CG5xza6vwL0e0njOQn84keTPJUxnu0uks3T8jj5F5LZ+8cipPro3kb5HkzMg5h/5irIuGT+8QhH+/9VkXQM46kuMKyiFqwtUQlPmPev1Ld67/OLL0xccRABv9uXte75yksRMn5zsJVf/+P7/JkF/N0ZsENZoW63X0EZSCRiUoUdeRvKIhVq02bFSC6kIb1i1Ivi927vMkF3ht2Oz/f178tr3W8ygM9aQN6xYk11ZBTp7H6fUJX9HHyJ4SThdV4dcd6kEb1j38SlofQE5h2rAh4BtpS0juIdnl/+0h2f6/fyH3oQ+Ni38AAgAf/B7DXZwAAAAASUVORK5CYII=",
    volleyball = "iVBORw0KGgoAAAANSUhEUgAAAEgAAABICAYAAABV7bNHAAAABmJLR0QA/wD/AP+gvaeTAAAJCklEQVR4nO2ca4xdVRXH/7sldhD7ABoQ+9KRlj4oBaoQFWgpUsVILFFQaqQ0ARUDGhNTCCGKD6wVI1JKkRpFq4APIEaDgvJwYo1SbQsWU/qgOO0gINOHpc9hZn5+YN32zulZ++xz752Zfph/0jTZZ73uOmfvvdbaa480gAEMoBcR+lohMFbS+yRNljTB/g2XdJKkJiPbL+klSTslbZS0XtI6SStCCFv72uZeBTAYmA0sAzZRPzYCdwMXAoP6+/fVDGAssAhoa4BTPLSZjrH9/XuTATQDtwP7e9ExWXQAy4FT+vv3uwCOAW4GDvShY7J43V7OsP72Rw8A37C3eKSgDZjTiN9W1y4GNElaLunSEmzdktZKapE0VNL8HJpXbacbJekUSVMknSdpqqQyC/MSSV8KIRwowdMYAOOANYlvtAt4HJgHHF8l44cO/R2OzpHAlcATJjMFq4Axfe2cKcDWBOP2AUuBdzhynnf4PpJgQzNwV+JmsAWY3CvOyDHsbGBbglEPAidF5Ixx+LqA40rYM8p2sO4Ce7YBZzXMEY4xUxKdsxuIrm/Ahx3e1TXaNsOCyBjay35JyQseMFrS7ySlvN3VIQQKaCY446tSbapGCKFF0pmS7o+QHS/pD8C4VLlJDrLd6reSUiPWZxJoxjvjGxN1HIYQwmshhLmSrpfkvaBRkh4EhqTITP2CbpN0erqpej6BxvuCNpTQk4sQwrctfOh0SKZL+k69eqQ3vp6PJqw5WVyeIHetw3taQwx/Q8e8gsW7MJgsWkiHWZnhbQ7JZknNOeMXhBCeKJDd6kzZTZJ2SNpq021TpeQRQng5+mvy9SyQtMh53CZpUghhd1m5FeG3Rbz/C2Cd8+zUBNn7SnyRFbxgW/pVZRJT4GcRmbfW6pwJlvzlYT0wFPi387xwMa/BOXloBW4F3lWga1gkBOgA3lmLg37kCOwGZhrNC/3soGpsBL7u6QbOjaxHy8o6Z0ykbHFPFd1mh6YwzqhxiqWgw6bUGTk6vanWUSY2klXp8rCvOn2I5FJvT9DR2iCHxPAYMKNK5+hI7rYw1TmDIono0gztBofOi3Gqeb1tfo5Nh/nALbYZPAN01uCgCh4Amk3v3Q5NGzA4xUGzHQFdFSVVtH91aM9L0POYw3uJQz8c+BCw0PSmljsq2G+8p0XWolkpDlrmMD+eQ/uQQ/vxBD13ObzXFxp5KIv/ArAiIZOvRivwtPNsaVZPXqrheXF5zthLDq1b5qiCl3N5OVoPhBBeDCHcHkI4R9JESXdK2pPAOlaSF61fkB3o4SDbIvNigm5JD+eMew4alWCol3OdmcDbAyGEDSGEayWNk3STpFeKWJzxCVa1OIjsF3SOw7g2hNCeM+6dck4tMFCRjH9amYJZNUII20IIt1j6c4OkWlKIHj7IOmiiw9TijP/TGZ9eZIUdIW/OeTTICvQ1I4SwN4SwSNIkST+NlD7y0MMHWQd5+c2/nPFn7Rw9i5HZT9XBk874+xN4CxFCaAshXCHposhykEUPH2Qd5C2Q6x0DXo84L2Ut8b7MS4GjEviTEEJ41BbmXyeQR6fYsQ5Ta0SgV0NO+Qr+KKkrZ/wESfcCnwPe0whnhRDaQwiXSPqspI4I6Ynuk0hB3l007ZwqDylVRQGPJMQuO4BfWnT91hS5BTpnAtsdXXkv7CCjl6C+KcJzQiSqLTxBiASbHjqB3wAXJ6UGvt6pnvyGOsj4Vjp8Cwr4PlkyCs6iDbiplmYFYIgjM2/TOchUeooZ31ccPi8MEPCxBjY8tFtnyTElHDTSkfVqjMkrgEXLF8D0iPHvzaH/RKRaWQ86ge8mOqjZkdEjNsvuYtsdeVEHhRBWWUyUh6szhl0n6V5J3s60VdKVkr5sB5V7Y7ozGCzpi0BLQk3Ke77N5bDaSx4+XWQZ8HmHdy9wLNAU6eaoYBcwNSP3aOADwJLEY+8KXgOuidh7jcN3X+xHfs1hWpzgoBHAHod/ibWhxLAzbzpmdDQBc4EnSzjqJ8DRObKWOPQ3xwyY6zA9XeQg4/+xw1+0U+0Azk7RYXrGl+yBXJNtwYlUNP1aVqQlpRsYmWD49Bq27f8Cycfatj17YUUMrwDTdCh28+yM55CR86O8Vrk8/j+VMHpNtoybIP8HEXlFdesd1t90lfP8uRQDvKK2e5RctTaUcc7yvLWhwLarI/L2WHP56gK9OyKtg3emGHGhw9yjaG+7y0U17C67Y7tLxK5zC87Srqt6WUW7pYfzUwyJHfs8YlHz7237Los/p5yZ5dh0ur15D4c1TVlBv8zJR1vy1YbIwWGt6AIWF7XlObZMtVTCwzpgqMN7eYmI/ZtljIodPZdBO/BV4C1lHWN2TANejsjfCURPQYDLEnK+ckfPivcwp6DmLLtK/2zgfxEdB4APJsq6osDe79di4PiSTmlInUaHinCxt96ZcjhZJW94wRpWKtSoFvz3Aqdst/xtPuCXKtP1NdlllBi6gE+VlPtARN7f6jH4OEv6PNxQs/DDdU2xJoUYuoHPlJR7Y0TeLmBEvYbPKTB4Xp3yB1sloChs2AdcVlL2/EhK0Q1cXI/t1Yq8zBfbRmtyEnAW8FSBY7BAtNRhojkntsV/rxabPWVDCsoV3aldGTp0U+j+xMR2U0q/UUb+jQWyVxbV2UvD2k28ps0KHorNaeBUy/VSSxW/Aryzujz5w4CfF8jc2mt3XIHJBVEtVg2YWcVzlOVsD5cohewqO22BWZGWwAraAa//oDGwdaMoOe0GHgXusXpPGawo05ZrUf99CXLbgXf3qnOqjJpsl9Qaif9YxJuUrwEnWzdcSkrUCkzqfc/0NHAM8I8GOOYA8C0v4czoPNGKXS0lputKIKWhKxf1XuodYrdmrq2BvVPSXyQtk/SU3c+oNDwNtUaKsVWXemfY/6k2I2mxpAUhhFizQu/DgsmUO6x9hS0NCwIbBeDNVtqo56y9XnRYLlc4XfsNwBnAs33sqANW407qkD0iYIv4wl6eeltMR0q735EJq3HPssbx9Q1wynN2F//8vvjzOP3xB5ZGWx/gRNuhTrab1CMkVUqzu+2PK223G4fVf2Dpxb62eQADGECv4f/P1LLXEuWBxwAAAABJRU5ErkJggg==",
    user = "iVBORw0KGgoAAAANSUhEUgAAAEgAAABICAYAAABV7bNHAAAABmJLR0QA/wD/AP+gvaeTAAADS0lEQVR4nO2ay04UQRSGT0NCJLCBjUZdg67FhRduPoDGcHkBL0+g6NIYoyZGEl/BjcDOJeJCiNGF+gDgios6sGBDXDqfC2sMt6rqmT7VRZP6ktkcMn+fc5juqjr9iyQSiUQiUVWyWBcG2kXkiojcEJEBETkpImfNn9dFZEtEvojIWxH5lGXZn1i5lgrQCTwEtsjPJvAA6Iydf1CASWCjicbsZw0Yi12HOkAGPALqBZrToA48B9pi16UC0AbMKjRmPzPHoknAswDNafAkdn2FACZy3FbzwC2gH+gynz7gNvDO8916ZZ9JZrVadxS3DAzm0BkCVhw6q8CJcqpSxCzlNj4APU1o9QCLDr2psNUoA7Q79jnLzTRnl2av45dUMxvPagAMO/7bIwV0hxy6V3WrCAjw0lLEvIL2gkX7hU72ewm1jxiwxGcVtOcs8QsK2gcI1aBTlvhHBe0lS/y0gnY5ADuW26BbQbvbor2jk/1eqrhVt+VcL/NiRflpiZ9R0LbdSr8UtA8QqkG2ZL075xwMW+I/FLQPEKpBXy3xSQXtCUv8m4J2OQCDjg3dtQK6Iw7dy7pVBMQcNTYthawUOGp8t2jWKjcbMjNkG4tNHlZ7gSWH3v2w1QQgx7hjJc+5DBh1/HKo7LhD/hU3nmNgtgDcAc6ZYVk3cB64C7z3fLcO3IxdZyGAp54ii/A4dn2FMUP7mQDNeVO5B7ON9NonJ8CYefnXKquVf+b4MKvblNm75KUG3IuxWsU2L1wSkesictHMkBrmhQ0Rqe0yL3zOsizIaT2RSCQSieNLkGV+l/+wsYQ3/IddSpf4bbYCm5XyMbboP9TiaPsYjf/QNf8pi3VgPHY//qN8ENXkVfQDbUD/oRZxfYyB/YdaxPExmmeOj4b/sA/QWsHEjGb7j6yP0axWLkN4Lv+hYj7DHh/jWqmrm6b/UDGno+FjDOE/VMzN93IxvI/R4z8cDZ6AP7+4PsaQ/kMtNH2MrewRQvoPtVDzMbbSoJD+Qy3i+RhD+g+10PQxNj3uADhUKMuivSE5DK08j9/bSWVSgzykBnlIDfKQGuShlQZt54zFRiXPVhr0OmcsNnHyBDqAaWDbfKaBjuAXbpKq5JlIJBKJRDj+AsVCrvi60TdmAAAAAElFTkSuQmCC",
    eye = "iVBORw0KGgoAAAANSUhEUgAAAEgAAABICAYAAABV7bNHAAAABmJLR0QA/wD/AP+gvaeTAAAFuUlEQVR4nO2bS2wWVRiG36mUi7QKEhdSKhAIIgSoghaNLjSG4AU0aEJCJESJishVRYlxZdQlAXQhIgvdmLgAo9xCjOIlxgUFQVIwQrwAFRUKpUJKkT5uPvRP03Nmzvlvm3mSP2nn/8/7vfPNzLmPlJOTk5OTk5OTk5OTk1NpkkoGA66SNElSk6QpksZIapQ0XFKtpCH207OSLklqk3RM0lFJ+yXtk3QwSZLLlfJc9gQBwyTNkTRT0r0FSYjljKTPJe2UtDlJkvYSWa0cQA0wG9gGdFM+LgKfAg8BNdU+71SAWmARcKSMSXHxE/AMUFvtPPQJMA84WoXE9OYIMLfa+fgPYBzwWbWz0ge7gLHFnl9RlTSwSNIaSYMCil2Q9K2kFkkHJP0i6Vc7ftZ+M0TSYEkjJY2SNFnSVEl3RsRakSTJxsBTKw6gHtgccDVPAe8A9wEDiog70DQ2AKcD4n8E1JU2C26TI4H9GY21APOB/mXwMQBYAOzN6GUf0FhqH71NTQDaMpg5CDwCVKKflQBzgNYMvo4D48tlZDLwR4qB88CqajS11sV42Tz4+B2YWOrgo03Yxx5gXEkDx3m9yR5tH23AqFIFvA44nBJwQ0w9AzQCS4AdFuNv+xyyY8/F1BtWP21K8dwKDA3V7h2oxoy66AFeiNBtsKReSjkJgMvWCgVfcXvkejzaW4uqJ4FXU4w/HaH5MNCZITG9OQfMjoi3OCVJq0M1rwhPTbnCyyI0l1liY7kMLI2I+7xHsxtoChWsBb73iK6JMPkA8E8RySlMUsydtNajuRfoFyLmy/juILH/65yYx8rFOWB4oId+wFcezeVZhYZ6uvGngBtCjJnmex5jXcA6oBkYbJ9mYL195+LdCB8NQLtD7y8gfTIPeNNjan6EqUbPo3UcmOIp22S/6YtLwIgIP094zu/1tML1wBlH4S9CzZjmEodely85BeWbbOawLxZH+Ek8j1o7UO8rvNJRsAeYFmrGNLc7NNcFaLzl0Nga6anZ0/Sv8BXc5Si0JcaIaf7o0Lw9QGO6Q+NwEb4+cWju8hU66Sh0VxFGXK1X5vkZoM6h0VmEr7sdmicLf1fNlYCQLr7LZ0+JvGQO7LplXywiRpvj+IQADddvXdpZeMlx/EDhP70T5KprZgO3RRo56jg+L0Dj8UBtL8B0SQ86vt7uK1jv6UjtjjTja+ZTx0DALWVo5r926LWn1o3AG47CAAsiDKV1FJ1JsuT4OooNEX6e9Jzfa1kEhtiQoi9Oh46BTHOjx9RF6+fcYa1Vnf39tufOAdgQ4WOEpyP8J3BtVqEVHmNfRg5Wz3k0Q+kIHRPaDMU3Hs3s0ygmts8jtjbEnGneX8LpjlkR8dd7NFtCL7qAW1MmzFZGmFxapQmzVR7N7ixjQpfwKx7hHuDZCM1Z9oiE0hF55yxNmXJ19YcyidfYHh9fkoIDANfbHFDWSfsPIuehfBcYG48Vt7hpE2hpq5abYtbcrVVZbBeh1cZtnfb3NvsupikfCLyf4vlg0cs+vU7ktwwBJ5UkYHFex6c0MAAngJGlDjwxw+rqeWB1lZae+9sjdSHFYxtwc7lMjPf0bAs5BDxWwc0Lcz3zToUcK/vyuA0d0m7hK+y3rv3AMvgYBCwEfsjopSWmPos1V2fLwVlpt5WNGUDIDrHecQeZxibPkKEvPgSujolZ7Ba8pyStlRQSvEvSd5L22Obwn22zeKekDvN0jaR6STdKGm2bzqdJapYUcjeel7Q8SZJNEadXGoCxwM6Aq1kpdgBjqpaY3lilnKWiLDeHgUernY8+seXdhRn2E5WDQ9YghA06q4E1vTOBj1PmdIqly3bbzihXl6IS/ZShBS+z3CNpWJGSp+1llh2StiRJcjZDmWgq/TpUjaSJBa9DjbXXoRok9Zd0ZUavQ1K3pBPWwh0peB2qNUmSsi/35OTk5OTk5OTk5OTk5FSPfwF/Dl5seg2iVgAAAABJRU5ErkJggg==",
    settings = "iVBORw0KGgoAAAANSUhEUgAAAEgAAABICAYAAABV7bNHAAAABmJLR0QA/wD/AP+gvaeTAAAHdUlEQVR4nO2cW4ydVRXH/6sXA8xMMNQRynSCFYihRi0vLTSCotgLUMrNaNQWUJ4IqC+WvqFYjQGjcnkQBB4IoghIUlpAMH3CtpRASqUFC6XQlpuXxGkHaB1nfjy4JpxMv7W/6zmnqfNPJjn59l5r/fc6+3x77bXXHmkSk5hEG2HdNA5MkbRE0lJJ8ySd4E1vS3pa0iOSHjezsW7y7AqAJcA28vECsKjbfDsGwIDVwFgB54xjDLih29w7AuAnJRwzET/uNv+2wn9WdXFBt8fRFgDTgV0NOOhVYFqneE/plCFJF0r6RNC2S9JySQP+t0LSa0Hf2ZKOvFkE3B/MiJeBj2X07wd2BjK/684o2gh3RBYuTshcGsjs6Cz7NgP4KDCaMdD/Aj0JuR7vMxGjwLGd4N6pd9Clga3tZvZuJORt2zOapkgKZ16TqLQaAB+XtEDSTEm9knZL2mZmL2T0/ZSknwWqNhUw94ykz2Q8vxHYYGaH/NyAz0qaI2lQ0n7fumw0s3cKDbAqgKXA+uC9ALADuAE4B/iifx5K9D+3gM1FCfkh4Edu60tub0ei//q2xFHADOChhOEqKDJ7xu1vbtj2Q8CMppxzAvDXhgkeAOaX4HCmyzSJrcDxdZ0zDdjQMDGAyytw+XYbeGyoFZUD1zVMaD/wzRp8lruOJrEqZTNMmAHHSHpd0iFRrmOPpHWS3pd0hv9F+kYlrZW0ysxeKuWVQ3md5qviBYkwBUkbJG2WdLSk831Fy8I/JZ1kZu9lNaYctFzSPUHzryStNLORlv6zPDaZ707tk7TD45gHzWxXauBlAcyWdJmkT0s61Zfzf0naKOlhM3ujpe90STdK+n6gbrmZ3VuWwN3BlPxT3cF1C8DjwZjuimRSkfSc4Pkt9al2DbcFz6OxJiPpaK/zSjlOMYBBScv8HTFb0ixv2uPpjrWS1pjZnoZM7gyel9/XAZuC6biwLktgALgdGCmwyowCfwCiXFIZuwsDGxurKLsvUHZ/TZLLKi7V+4ALa9p+MND92yrKrkyQXVmR4HeDtEdRjALXVrSdiumuqKJwRs43/Us/+Cuq77wgt1PFSYVnEjDFuUbYBxxX2kGufHUO2TsK6hloOALeB5xY0PadObqqn7d5Rm9rjoFLapI8ANwMzHd7Pf75lpwNau6XA1yWw32L7xiqAzgZeD1h5B3gqIT8YOKntRf4XEJ2rvfJwohH75HsUc4twmvAJ2s5p8XYicCzCWNfS8heE8gcSDmnRX4ucDDQcXVC7usJvs8CM+v4JMtgH/B8YHBNQu7RQObmErZvDXSsTcisDWS2AL1VfFCE6FcCo1GEKuBvgcy8EnbPCHSEmQE/gc3Cl8uMuVR9kO+K35c0dULTiKSjzWw0Q2a/J/Ynos/Mhgva7fXd+kQMm1lfRv+pznP6hKZR5zkyUSZC2WOfJguuyuiKeLa9sKqsg87JmD2StCdr9jjeDJ6HO+gSfTN1O5e9GU1TfQyFUSYS7pN0U9C8LSEavZ++UdS2pG+V1J3idJOPpTn4Mv9c8NKjxjI/t4Dt09uwzD9XNBLPBXAKsDth7O2agWLoJHdOKlAcSMjmBYq7gZPrOqe3wJnYRQX0/CYhf9DjnDPdXq9/vi0xcwBuL2D3khzuz6eKJ4o46Kc5Bn5dUM+AbzCbwlDRSBi4I0fX6qrO6QeGE4p/ARReqr0+sal0x9ISdvPSHcOV0h3AVQmlPyit8H86r+1iwmxlQu+VVRT+PlBWq/zNK0RSFR8RhsrMnMB2VAZYfkzAM4GyUnuZQHe/54CKJu3vaWL3DZwb2ChcadKq7KVA2al1ibbYmAVcDawDtnvWcb9/Xudt4VJewd5pwZiyqthylT0dKFvSFOFOw3/eWQiPfVJbjReD59+rT7Xz8BX3mqA5nEGpk9X1krLqeBYB48UL/2khMOjFmvMl9Uvq8VPYbZIeMLPUvqk0PF361ZbihWGv1Ngk6Y+tp7HARyT9XFJ06Lk+spOq7ujx8peoVG2vpMckveelL/MS+sa8VOY6M4tmZiGUKH/Z7M7qkbS45Vh7IpLlL3lkVuWsMGUxDKwoTeRDPitygtcqSBZQ5RGaBvylYUIA36nAJRW4VsVTtS/GAMcXOBsri4PAghIcFuRsXKtgi9d71wdwXOLgvyo2l7AfBa1V8UDl4+YcoucDf05cp3zRC7vPBs4Crgf+nSCaW0oDLE7IDwE/dHtfcNtRgDsGPAmcV2bMlZLwQL+vXDN9ldjrVxEOiSc88n5KUtZ0vsvMrsqxdbekrM3k3yV93sxezpCZ48v/LEnvSnpL0iYz+0fZsXYEwOXBt7q1gGyUsKu8Gh52AI5NXIcKTzk9u3jkX4cysyFJr2Y0TZWUuhO/ODhm2uk6jxwk8ks7s5ZbDy+iS8D3dWcUbQRwcTBYvBTlCk9/DHr5X+okZVm3x9M4/Fp4VFBQBq908lp4R5ET0xRF7TLkwxp+K7Aqru82/47AI94ypxuj/zfOGYcn0Itsgrc0cVBQFYfDP1ha2PIPlsYLCt7w285rJD1hZnST5yQmMYm24QOy9+87YEPC4QAAAABJRU5ErkJggg==",
    target = "iVBORw0KGgoAAAANSUhEUgAAAEgAAABICAYAAABV7bNHAAAABmJLR0QA/wD/AP+gvaeTAAAIx0lEQVR4nO2ca4xVVxXH/6dNGRChHUpnagrTSoFR0FbEYoN2aGkh8YMJBhONiSJpNakt5YMNJk0j9ou11tqiLQg+06B9+KqPmkZtYYyJpilKrVDoYCzD1KQyM2CHBu4M3J8fXJO5c9lrn33m3juDyfyTE4Z19n+vtdc5Zz/WXvtKk5jEJBqIbLwVAm2SPiBpkaSFds2U1CxpuhV7U9IxSf+R1CXpoKSXJf0xy7Ij421zQwGcD6wGdgCHqB1dwHZgFXDeRLdvzADagPuAnjo4xUOP6Wib6PYmA5gHbAFONdAx1RgEHgXaJ7r9LoDpwJeA0jg6phpD9nBmTrQ/RgFYC7w2gY6pRg+wph5tq2kUA6ZK+rqkWwvQypJektQpaZ+kVyR126j1ppWZbqNam6R2SYsldUh6t6QiHfPDku7MsqxUsGm1A7gc+GviEz0DPAusAy6uQeds4NPAc1ZnCvYAc+vb+nxDFwNHEow7CWwF3t4AG+YB2xIHg25gUb1t8Ax7P9CXY1AZ+AHwtnGw5zIbwco5NvUByxptzOIE5xwErmuoIWHbVtgkMobehr1JwBzgcI4BPwEubIgBaTbOAH6UY2MPcHm9FU/N6ZDLwOcL1NcEXA/cA/wc2Af02xxq0P7eb/fusbJNBerflPPJvVCkvhSF2yLKhoBPJdaz1NZRx3KecgjHjLskUdc6s83DN2t2jEYmgR7KKc4BlgDPjMEpHn4DXJ3opNibVNtkEpiZM0O+M4c/zab+p+vonGEMAQ8C03Js2BSp4wjw1loc9GCk8idyuO3A3xrgmGrsBRbm2LIzwr9/rM5ZGPmGDwIzItxrgKMNckgIfcDyiD0zI1OAQeDKsTjoe06FZeD6CO9aYCChUadslLrNJp8twAV2tVg9twO/SIwQDMQmgsB1kf5oR1HnzI0Y9f0Ir90mYzH0AXcDswrYczHwRRv+YzgKLIjU431qg4XmRhalC+Gkt3ywDjmvz9kJzE425GwdLcBjOTr2WpQhxJ8TWbvdm2rEeZGF6NYIb0vE6CHgs2N1TEDXrTkj4wMR7naH0wOcn6J8tVPBGWCew1kSMXgI+EiNPgnpXJuj8yqHd2WkL1qZoniHQ342wolNAj9Toy9itn4uovfpCG+3w3G/kEqytzWzzim/NGLkDxP03WQP5QBwwq4DwLeBmxL4jzu6y96yBLjZ4RzMU9bmEM94nWvkjesDLonoWgh0Rpw7jN05I1NrZG23zeG0RD6zOTEHfcIh7XXKN0WMuzuipyNhyK5EP9ARqW+zw+sDpjgcb8T9eGW56gD4OxwbOh35ckkXBeQlSd7Ta5f0lAXlU9Es6anIm/SIpMGAfJakax2O16ZRPqh2kLfxts+RezPqZ7Is63PubSvonGE0S/pO6EaWZb2SfuvwbnDk+x35KB9UO8h7Ql7n5YUcfhcSWqfrGZyCDuDGIjolBYf7SJtG+aDaQd6TPezIvVX0Hkf+MUdeknSH6W+WtNFkRep4wZF7X8WrjtxfAkUC8kFSZN0VHL0sChDChkDZjU7Zl526W53yR53ys1PKZ1WkkqRQr9+UZdlZneAYyr8hKRQmac6y7HhV2WZJ/YGyA1mWnbX3bjHmU4HypSzLzlqbpZY/l/Nrxj25K4RqB51wynlhyQFH7m39/MuRh+Lan3TKvubIQ9MNRWz0An6jylc76A2H5KWTvO7IvQjdHxz5V4E7gGZgFrBR0n0F65hf0EavTVEHhb55SbrCkb/iyJc68icdeZOkLaa/T9JDJitSx/scuTece20aNX+rdtAhh+QN5y868lUhYZZlv5f0nMNJQWeWZV5UIagzYqM3/HdV/qfaQZ633+XIdzvyD0XSXG6R1Ovci6FfUjB0Ygvp1Q5vlyNf7MhHfRXVDjrgkLyF4p8s8akaUyTdFiJkWfZPSWsdnod+SWuyLOty7m+QdEFA3ifpzw5nhSMPzrOkkWB9COVIuMMLYfYDLRFdC4BdDrcSuwCvAxZwKXDc4QYDYGMOdxjZ2z9a75R/b0TZY1Fl/+PfaE7eb1s3A/b39si6q5L/pKO7DLzH4dzicLwvaBTZeyPcztX2yj0UyV8sBNs38/DLCM8L1D2SonSVQ44F7a+O7MKeBtbW6IuQzo9GgvaDQHBgAeZH3vj8SEPOtk8wCKb8ffzT9XyTgA052z7ufnskRNyTfLQhsnF4CrjM4UwDXowYDfAE0FqDYy4FfpyjY4+XHJWzY/zlIobEKno0wluQkLRwzGLIyTuswCWWaeaNVsN43esGrB5vV7bY1rNV9t2IIe63CixLTF4oAb+yNdhyi+dMsavVZBuBp60BeRgAronY1RHpe75VyDkaeRu8jrcrdh7C0l/+ndCoeiEv/eVC4B8OdzD21uU56YGIUd6isdLBqZn4teAvefk9ln3r4Stjco5G0mpj57025fCnmpNjyZRjxSBwv5fJUWHDXZE6uoHpMX6Kk9ZEFJS9LemqOq4Cfp2QDZ+CsvVd3gK6Uu/6iM4y8OGanFOh6OGIwUMpTtJIFsjWhGz9EPqMG1w+BHStz3lzH6rZMRXKmmx+4aEMfKFAfVMsJW4z8FPg77ZDUrKrF3jJ7m22sqHVulf/XTlv6/PelvSYYYdGXs15yj8DvNhww2HJml62xzCONOyMK7AoIQexK5bk2SgAKyND+TB6AS//oG6GLEs8DrUzN7ZSH3vmJhxgGXaOO5Gst1GLbIjMQ8nCJ8XzkPNtmG8Lz5QU4cPAO+ttQ56Bc+3UTArKFoO5ORZlTNDZasGuzgJThue9BXYKaj3U2yTpa5JuL0KzdJrdFYd6D1uMenjjckbgUO8K+zfVZiR9Q9Km0Db4uMImkylnWMcL3XWbBNYLwFvOgR8WGLR8bfccyYQDuMKMPDmOjinZwV432fOcg3Xi9zb40+s2HQ2fTjQMFuNeacc6vQSqIjhga7IbxuPncSbiB5bmSPqgZZO2W1bGLEtfGU6zOSHpuO2oHqr6gSUv/WUSk5jE/x/+C50f/2M1vsHtAAAAAElFTkSuQmCC",
}

local B64CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64REV = {}
for i = 1, 64 do B64REV[B64CHARS:sub(i, i)] = i - 1 end

local function b64decode(data)
    local out, acc, bits = {}, 0, 0
    for i = 1, #data do
        local v = B64REV[data:sub(i, i)]
        if v then
            acc = acc * 64 + v
            bits = bits + 6
            if bits >= 8 then
                bits = bits - 8
                local div = 2 ^ bits
                out[#out + 1] = string.char(math.floor(acc / div) % 256)
                acc = acc % div
            end
        end
    end
    return table.concat(out)
end

-- escreve os PNGs na pasta do executor e pega o asset (se o executor nao suportar, usa fallback)
local function loadAssets()
    local assets = {}
    if not (writefile and getcustomasset) then return assets end
    pcall(function()
        if makefolder and not (isfolder and isfolder("Sirocco")) then makefolder("Sirocco") end
    end)
    for name, data in pairs(ASSETS_B64) do
        local ok, id = pcall(function()
            local path = "Sirocco/" .. name .. ".png"
            writefile(path, b64decode(data))
            return getcustomasset(path)
        end)
        if ok and id then assets[name] = id end
    end
    return assets
end

--------------------------------------------------------------------------------
-- nomes de teclas (widgets.cpp key_name)
--------------------------------------------------------------------------------
local KEY_LABELS = {
    LeftShift = "Shift", RightShift = "Right Shift", LeftControl = "Ctrl", RightControl = "Right Ctrl",
    LeftAlt = "Alt", RightAlt = "Right Alt", CapsLock = "Caps Lock", Return = "Enter", Space = "Space",
    PageUp = "Page Up", PageDown = "Page Down", Zero = "0", One = "1", Two = "2", Three = "3", Four = "4",
    Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
}
local MOUSE_LABELS = { MouseButton2 = "Mouse 2", MouseButton3 = "Mouse 3" }

local function keyName(key)
    if key == nil then return "None" end
    if typeof(key) == "EnumItem" then
        if key.EnumType == Enum.UserInputType then return MOUSE_LABELS[key.Name] or key.Name end
        return KEY_LABELS[key.Name] or key.Name
    end
    return tostring(key)
end

-- serializacao de tecla (para configs)
local function keyToString(key)
    if key == nil then return nil end
    return (key.EnumType == Enum.UserInputType and "UIT:" or "KC:") .. key.Name
end
local function keyFromString(s)
    if type(s) ~= "string" then return nil end
    local kind, name = s:match("^(%a+):(.+)$")
    if kind == "UIT" then return Enum.UserInputType[name] end
    if kind == "KC" then return Enum.KeyCode[name] end
    return nil
end

local function inputMatches(key, input)
    if key == nil then return false end
    if key.EnumType == Enum.UserInputType then return input.UserInputType == key end
    return input.KeyCode == key
end

--------------------------------------------------------------------------------
-- pecas de desenho reutilizaveis
--------------------------------------------------------------------------------

-- segmento de reta entre dois pontos (coordenadas do pai) usando um Frame rotacionado
local function newLine(parent, color, thickness)
    local f = frame({
        AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = color, BackgroundTransparency = 0,
        Size = px(0, thickness),
    }, parent)
    corner(f, thickness / 2)
    return f, thickness
end

local function setLine(f, thickness, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    f.Size = px(math.sqrt(dx * dx + dy * dy), thickness)
    f.Position = px((ax + bx) / 2, (ay + by) / 2)
    f.Rotation = math.deg(ATAN2(dy, dx))
end

-- circulo centrado em (0,0) do holder
local function circle(parent, color, diameter, transparency)
    local c = frame({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = px(0, 0), Size = px(diameter, diameter),
        BackgroundColor3 = color, BackgroundTransparency = transparency or 0,
    }, parent)
    corner(c, "full")
    return c
end

-- caixa de marcar (draw::check_box). cx, cy = centro dentro do pai
local function newCheckBox(parent, cx, cy)
    local obj = {}
    obj.ring = frame({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = px(cx, cy), Size = px(17.5, 17.5),
        BackgroundTransparency = 1,
    }, parent)
    corner(obj.ring, 5)
    obj.ringStroke = stroke(obj.ring, COL.white, TR.ring, 1.5)
    obj.fill = frame({
        AnchorPoint = Vector2.new(0.5, 0.5), Position = px(cx, cy), Size = px(5, 5),
        BackgroundColor3 = COL.white, BackgroundTransparency = 1,
    }, parent)
    corner(obj.fill, 5)
    obj.l1, obj.t1 = newLine(parent, COL.ink, 1.9)
    obj.l2, obj.t2 = newLine(parent, COL.ink, 1.9)
    obj.l1.BackgroundTransparency, obj.l2.BackgroundTransparency = 1, 1
    obj.cx, obj.cy = cx, cy

    function obj:set(pop, hover, alpha)
        alpha = alpha or 1
        local on = sat(pop)
        local ringAlpha = 0.30 + 0.35 * hover
        self.ringStroke.Transparency = 1 - ringAlpha * (1 - on) * alpha
        if on < 0.02 then
            self.fill.BackgroundTransparency = 1
            self.l1.BackgroundTransparency = 1
            self.l2.BackgroundTransparency = 1
            return
        end
        local size = 9 * (0.3 + 0.7 * pop) * 2
        self.fill.Size = px(size, size)
        self.fill.BackgroundTransparency = 1 - on * alpha
        local p0x, p0y = -3.8, 0.3
        local p1x, p1y = -1.1, 2.9
        local p2x, p2y = 3.9, -2.7
        local first, second = sat(on / 0.4), sat((on - 0.4) / 0.6)
        local ex, ey = lerp(p0x, p1x, first), lerp(p0y, p1y, first)
        self.l1.BackgroundTransparency = 1 - alpha
        setLine(self.l1, self.t1, self.cx + p0x, self.cy + p0y, self.cx + ex, self.cy + ey)
        if second > 0.02 then
            self.l2.BackgroundTransparency = 1 - alpha
            setLine(self.l2, self.t2, self.cx + p1x, self.cy + p1y, self.cx + lerp(p1x, p2x, second), self.cy + lerp(p1y, p2y, second))
        else
            self.l2.BackgroundTransparency = 1
        end
    end
    obj:set(0, 0, 1)
    return obj
end

-- seta de dropdown (draw::chevron). flip 0 = para baixo, 1 = para cima
local function newChevron(parent, cx, cy, color)
    local obj = { cx = cx, cy = cy }
    obj.a, obj.ta = newLine(parent, color, 1.4)
    obj.b, obj.tb = newLine(parent, color, 1.4)
    function obj:set(flip, c, transparency)
        local dy = 2 * (1 - 2 * flip)
        local x, y = self.cx, self.cy
        setLine(self.a, self.ta, x - 4, y - dy, x, y + dy)
        setLine(self.b, self.tb, x, y + dy, x + 4, y - dy)
        if c then self.a.BackgroundColor3, self.b.BackgroundColor3 = c, c end
        if transparency then self.a.BackgroundTransparency, self.b.BackgroundTransparency = transparency, transparency end
    end
    obj:set(0)
    return obj
end

-- interruptor (widgets.cpp draw_switch). Retorna objeto com :set(value, hover, held)
local function newSwitch(parent, x, y, getAccent)
    local obj = { value = false, hover = 0, held = false, on = 0 }
    obj.root = frame({ Position = px(x, y), Size = px(L.switchW, L.switchH), BackgroundColor3 = COL.white, BackgroundTransparency = 0.82 }, parent)
    corner(obj.root, "full")
    obj.knob = frame({ BackgroundColor3 = COL.white, BackgroundTransparency = 0, Position = px(2, 2), Size = px(L.switchH - 4, L.switchH - 4), ZIndex = 2 }, obj.root)
    corner(obj.knob, "full")
    obj.glide = Glide.new(0, L.switchH, function(from, to)
        obj.knob.Position = px(from + 2, 2)
        obj.knob.Size = px(math.max(to - from - 4, 2), L.switchH - 4)
    end)

    function obj:paint()
        local offAlpha = 0.18 + 0.06 * self.hover
        local a = lerp(offAlpha, 1, self.on)
        self.root.BackgroundColor3 = mixColor(COL.white, getAccent(), self.on)
        self.root.BackgroundTransparency = 1 - a
    end

    function obj:set(value, hover, held)
        self.hover = hover or self.hover
        if held ~= nil then self.held = held end
        local lean = self.held and 5 or 0
        local left = value and (L.switchW - L.switchH) or 0
        if value ~= self.value or held ~= nil then
            self.value = value
            self.glide:to(left - (value and lean or 0), left + L.switchH + (value and 0 or lean))
        end
        self:paint()
    end

    function obj:setOn(v) self.on = v; self:paint() end
    obj:set(false, 0, false)
    return obj
end

-- celula de "ink": pilula branca que desliza com o texto invertido por dentro (segment_pill)
-- items: lista de strings; cellW/cellH em px; retorna {frame, update(from,to)}
local function newInkPill(parent, items, cellW, cellH, textKind, radius)
    local pill = frame({
        BackgroundColor3 = COL.white, BackgroundTransparency = 0, ClipsDescendants = true,
        Size = px(cellW, cellH), ZIndex = 5,
    }, parent)
    corner(pill, radius or L.itemR)
    local inks = {}
    for i, name in ipairs(items) do
        inks[i] = textLabel(pill, {
            Text = name, Color = COL.ink, Kind = textKind or "body", XAlign = Enum.TextXAlignment.Center,
            Size = px(cellW, cellH), Position = px((i - 1) * cellW, 0), ZIndex = 6,
        })
    end
    local obj = { frame = pill, inks = inks }
    -- from/to em unidades de celula
    function obj:place(from, to, originX, originY, cellWidth)
        local x0 = from * cellWidth
        pill.Position = px(originX + x0, originY)
        pill.Size = px((to - from) * cellWidth, cellH)
        for i, ink in ipairs(inks) do
            ink.Position = px((i - 1) * cellWidth - x0, 0)
            ink.Size = px(cellWidth, cellH)
        end
    end
    return obj
end

--------------------------------------------------------------------------------
-- sombra em camadas (draw::shadow)
--------------------------------------------------------------------------------
local function newShadow(parent, w, h, radius, spread, offY, strength)
    local layers = 8
    local obj = { items = {}, x = 0, y = 0, w = w, h = h, offY = offY, spread = spread }
    for i = layers, 1, -1 do
        local t = i / layers
        local g = spread * t
        local f = frame({ BackgroundColor3 = COL.black, ZIndex = 0, Name = "Shadow" }, parent)
        corner(f, radius + g)
        obj.items[#obj.items + 1] = { f = f, g = g, a = (1 - t) * (1 - t) * 0.16 * strength * 2.25 }
    end
    function obj:place(x, y, ww, hh)
        self.x, self.y, self.w, self.h = x, y, ww, hh
        for _, it in ipairs(self.items) do
            it.f.Position = px(x - it.g, y - it.g + self.offY)
            it.f.Size = px(ww + 2 * it.g, hh + 2 * it.g)
        end
    end
    function obj:set(vis)
        for _, it in ipairs(self.items) do it.f.BackgroundTransparency = 1 - it.a * vis end
    end
    function obj:destroy() for _, it in ipairs(self.items) do it.f:Destroy() end self.items = {} end
    obj:place(0, 0, w, h)
    obj:set(1)
    return obj
end

local function hexOf(c) return "#" .. string.upper(c:ToHex()) end

--------------------------------------------------------------------------------
-- janela
--------------------------------------------------------------------------------
function Sirocco.new(opts)
    opts = opts or {}
    pcall(function()
        local env = getgenv and getgenv() or _G
        if env.__SiroccoUI then env.__SiroccoUI:Unload() end
    end)

    local self = setmetatable({}, Sirocco)
    self.name = opts.name or "sirocco"
    self.accentFrom = opts.accentFrom or 4
    self.accent = opts.accent or COL.accent
    self.opacity = opts.opacity or 72
    self.blur = opts.blur or 4
    self.menuKey = opts.menuKey or Enum.KeyCode.Insert
    self.open = true
    self.tabs = {}
    self.flags = {}
    self.conns = {}
    self.accentUsers = {}
    self.popup = nil
    self.listening = nil -- keybind esperando tecla
    self.keybinds = {}
    self.dragFn = nil
    self.current = nil
    self.previous = nil
    self.assets = loadAssets()
    ensureAnimLoop()

    -- ScreenGui ---------------------------------------------------------------
    local gui = new("ScreenGui", {
        Name = "Sirocco", ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 9999,
    })
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
    local okParent = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
    if not okParent or not gui.Parent then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end
    self.gui = gui

    local main = frame({
        Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = px(L.menuW, L.menuH), Visible = true,
    }, gui)
    self.main = main
    self.mainScale = new("UIScale", { Scale = 0.9 }, main)
    self.shadow = newShadow(main, L.menuW, L.menuH, L.radius, 30, 14, 0.48)

    local body = new("CanvasGroup", {
        Name = "Body", Size = UDim2.fromScale(1, 1), BackgroundColor3 = COL.panel,
        BackgroundTransparency = 1 - self.opacity / 100, BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 2,
    }, main)
    corner(body, L.radius)
    self.body = body

    local edge = frame({ Name = "Edge", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, main)
    corner(edge, L.radius)
    self.edgeStroke = stroke(edge, COL.white, 1, 1)

    self.popupLayer = frame({ Name = "Popups", Size = UDim2.fromScale(1, 1), ZIndex = 50 }, gui)
    self.popupLayer.Active = false

    -- animacao de abrir / fechar (gui.cpp render) --------------------------------
    self.openT = Follower.new(0, 11, function(v)
        local a = easeOutCubic(v)
        body.GroupTransparency = 1 - a
        self.shadow:set(a)
        self.edgeStroke.Transparency = 1 - (1 - TR.edge) * a
        main.Visible = v > 0.002 or self.open
    end)
    self.dpi = 1
    self.openScale = Spring.new(0, 260, 21, function(v)
        self.openScaleValue = v
        self.mainScale.Scale = (0.9 + 0.1 * v) * self.dpi
    end)
    self.glass = Follower.new(self.opacity / 100, 16, function(v)
        body.BackgroundTransparency = 1 - v
    end)

    -- cor de destaque que anima ate o alvo ---------------------------------------
    self._accFrom, self._accTo = self.accent, self.accent
    self._accT = Follower.new(1, 14, function(t)
        self.accent = self._accFrom:Lerp(self._accTo, t)
        for _, fn in ipairs(self.accentUsers) do fn(self.accent) end
    end)

    self:_buildHeader()
    self:_buildRail()
    self:_buildInput()
    self:_buildBlur()

    -- paginas fixas: settings ------------------------------------------------------
    self.settingsTab = Tab._new(self, opts.interfaceName or "Interface", nil, true)
    self:_buildSettings()

    pcall(function() (getgenv and getgenv() or _G).__SiroccoUI = self end)
    self:SetOpen(true)
    return self
end

function Sirocco:_accentUser(fn)
    self.accentUsers[#self.accentUsers + 1] = fn
    fn(self.accent)
end

function Sirocco:SetAccent(color)
    self._accFrom = self.accent
    self._accTo = color
    self._accT.value = 0
    self._accT.target = 1
    Anim.active[self._accT] = true
end

-- escala da interface (equivale ao "DPI Scale" do Obsidian)
function Sirocco:SetScale(scale)
    self.dpi = clamp(scale, 0.5, 2)
    self.mainScale.Scale = (0.9 + 0.1 * (self.openScaleValue or 1)) * self.dpi
end

function Sirocco:SetOpacity(percent)
    self.opacity = percent
    self.glass:to(percent / 100)
end

function Sirocco:_buildBlur()
    local ok, blur = pcall(function()
        local b = Lighting:FindFirstChild("SiroccoBlur") or Instance.new("BlurEffect")
        b.Name = "SiroccoBlur"
        b.Size = 0
        b.Parent = Lighting
        return b
    end)
    if ok then
        self.blurEffect = blur
        self.blurT = Follower.new(0, 10, function(v) blur.Size = v end)
    end
end

function Sirocco:SetBlur(v)
    self.blur = v
    if self.blurT and self.open then self.blurT:to(v * 4) end
end

--------------------------------------------------------------------------------
-- header
--------------------------------------------------------------------------------
function Sirocco:_wordmarkText()
    local n, k = self.name, self.accentFrom
    return string.format('%s<font color="%s">%s</font>', n:sub(1, k), hexOf(self.accent), n:sub(k + 1))
end

function Sirocco:_buildHeader()
    local body = self.body
    local header = frame({ Name = "Header", Size = px(L.menuW, L.headerH), ZIndex = 2 }, body)
    self.header = header

    -- arrastar a janela pelo header
    header.Active = true
    header.InputBegan:Connect(function(input)
        if pressInput(input) then
            local start, origin = input.Position, self.main.Position
            self:_beginDrag(function(pos)
                self.main.Position = UDim2.new(origin.X.Scale, origin.X.Offset + (pos.X - start.X), origin.Y.Scale, origin.Y.Offset + (pos.Y - start.Y))
            end)
        end
    end)

    -- logo (png original, tingido com o accent) com "pop" no abrir
    local logoHolder = frame({ Name = "Logo", AnchorPoint = Vector2.new(0.5, 0.5),
        Position = px(L.headerPad + L.logo / 2, L.headerH / 2), Size = px(L.logo, L.logo) }, header)
    self.logoScale = new("UIScale", { Scale = 0 }, logoHolder)
    local logoVisual
    if self.assets.logo then
        logoVisual = new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = self.assets.logo, ImageColor3 = self.accent }, logoHolder)
        self:_accentUser(function(c) logoVisual.ImageColor3 = c end)
    else
        logoVisual = frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = self.accent }, logoHolder)
        corner(logoVisual, "full")
        self:_accentUser(function(c) logoVisual.BackgroundColor3 = c end)
    end
    self.logoSpring = Spring.new(0, 240, 15, function(v) self.logoScale.Scale = math.max(v, 0.001) end)

    -- wordmark + nome da aba (com slide) + aviso
    local wordsX = L.headerPad + L.logo + 14
    local words = frame({ Name = "Words", Position = px(wordsX, (L.headerH - 40) / 2), Size = px(280, 40), ClipsDescendants = true }, header)
    self.wordmark = textLabel(words, { Text = self:_wordmarkText(), RichText = true, Kind = "wordmark", Size = px(280, 22), Position = px(0, 0), Name = "Wordmark" })
    self:_accentUser(function() self.wordmark.Text = self:_wordmarkText() end)
    self.tabLabelA = textLabel(words, { Text = "", Color = COL.muted, Size = px(280, 18), Position = px(0, 22), Name = "TabNameA" })
    self.tabLabelB = textLabel(words, { Text = "", Color = COL.muted, Size = px(280, 18), Position = px(0, 22), Name = "TabNameB" })
    self.tabLabelB.TextTransparency = 1
    self._nameCurrent, self._nameOld = self.tabLabelA, self.tabLabelB
    self.tabSwitch = Follower.new(1, 12, function(t)
        self._nameCurrent.Position = px(0, 22 + 16 * (1 - t))
        self._nameCurrent.TextTransparency = 1 - t
        self._nameOld.Position = px(0, 22 - 16 * t)
        self._nameOld.TextTransparency = t
    end)

    local nameW = measure(self.name, "wordmark")
    local closeX = L.menuW - L.margin - L.headerBtn
    local gearX = closeX - L.headerBtn - 6
    local searchW = 190
    local searchX = gearX - 6 - searchW

    self.notice = textLabel(header, {
        Text = "", Kind = "strong", XAlign = Enum.TextXAlignment.Right,
        Position = px(wordsX + nameW + 20, 0), Size = px(math.max(searchX - 12 - (wordsX + nameW + 20), 40), L.headerH), Name = "Notice",
    })
    self.notice.TextTransparency = 1
    self._noticeAt = -10
    self.noticeT = Follower.new(0, 12, function(t)
        self.notice.TextTransparency = 1 - t
        self.notice.Position = px(wordsX + nameW + 20 + (1 - t) * 10, 0)
    end)

    self:_buildSearch(header, searchX, searchW)
    self:_buildHeaderButtons(header, gearX, closeX)
end

function Sirocco:Notify(text)
    self.notice.Text = text
    self.noticeT:to(1)
    local stamp = os.clock()
    self._noticeAt = stamp
    task.delay(2.6, function()
        if self._noticeAt == stamp then self.noticeT:to(0) end
    end)
end

function Sirocco:_setTabName(name, animate)
    if self._nameCurrent.Text == name then return end
    if animate == false then
        self._nameCurrent.Text = name
        return
    end
    self._nameCurrent, self._nameOld = self._nameOld, self._nameCurrent
    self._nameCurrent.Text = name
    self.tabSwitch:snap(0)
    self.tabSwitch:to(1)
end

function Sirocco:_buildSearch(header, x, w)
    local box = frame({ Name = "Search", Position = px(x, (L.headerH - 34) / 2), Size = px(w, 34), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill }, header)
    corner(box, L.fieldR)
    -- lupa feita de formas
    local lens = frame({ Position = px(13, 10), Size = px(10, 10), BackgroundTransparency = 1 }, box)
    corner(lens, "full")
    local lensStroke = stroke(lens, COL.muted, 0, 1.4)
    local handle = newLine(box, COL.muted, 1.4)
    setLine(handle, 1.4, 22.5, 20.5, 26, 24)

    local input = new("TextBox", {
        Name = "Input", BackgroundTransparency = 1, BorderSizePixel = 0, Position = px(34, 0), Size = px(w - 34 - 56, 34),
        Text = "", PlaceholderText = "Search features", PlaceholderColor3 = COL.muted, TextColor3 = COL.text,
        TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ClipsDescendants = true,
    }, box)
    setFont(input, "body")
    local chip = frame({ Position = px(w - 52, 8), Size = px(44, 18), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill }, box)
    corner(chip, 5)
    textLabel(chip, { Text = "Ctrl F", Color = COL.muted, Size = UDim2.fromScale(1, 1), XAlign = Enum.TextXAlignment.Center, TextSize = 11, Name = "Hint" })

    local hover = Follower.new(0, 16, function(v)
        box.BackgroundTransparency = lerp(TR.fill, TR.fillHot, v)
        lensStroke.Color = mixColor(COL.muted, COL.text, v)
    end)
    input.Focused:Connect(function() hover:to(1) end)
    input.FocusLost:Connect(function() hover:to(0) end)
    box.MouseEnter:Connect(function() if not input:IsFocused() then hover:to(0.6) end end)
    box.MouseLeave:Connect(function() if not input:IsFocused() then hover:to(0) end end)
    input:GetPropertyChangedSignal("Text"):Connect(function()
        chip.Visible = input.Text == ""
        self:_applySearch(input.Text)
    end)
    self.searchBox = input
end

function Sirocco:_buildHeaderButtons(header, gearX, closeX)
    local function button(name, x, draw)
        local b = frame({ Name = name, Position = px(x, (L.headerH - L.headerBtn) / 2), Size = px(L.headerBtn, L.headerBtn), BackgroundColor3 = COL.white, BackgroundTransparency = 1 }, header)
        corner(b, L.fieldR)
        local hit = hitbox(b, { Name = name .. "Hit", ZIndex = 5 })
        local obj = { frame = b, hit = hit, hover = nil, active = 0 }
        obj.hoverF = Follower.new(0, 16, function(v)
            b.BackgroundTransparency = 1 - (1 - TR.fill) * v
            draw(v, obj.active)
        end)
        hit.MouseEnter:Connect(function() obj.hoverF:to(1) end)
        hit.MouseLeave:Connect(function() obj.hoverF:to(0) end)
        obj.activeF = Follower.new(0, 14, function(v)
            obj.active = v
            draw(obj.hoverF.value, v)
        end)
        return obj
    end

    -- engrenagem (dois sliders) -> abre Settings
    local cx, cy = L.headerBtn / 2, L.headerBtn / 2
    local lines, knobs = {}, {}
    local gear
    local function drawGear(t, on)
        local ink = mixColor(mixColor(COL.muted, COL.text, t), self.accent, on)
        for i, row in ipairs({ -1, 1 }) do
            local y = cy + 3.5 * row
            local kx = cx - row * 3 * (1 - 2 * t)
            lines[i].BackgroundColor3 = ink
            setLine(lines[i], 1.6, cx - 7.5, y, cx + 7.5, y)
            knobs[i].BackgroundColor3 = ink
            knobs[i].Position = px(kx, y)
        end
    end
    gear = button("Gear", gearX, function(t, on) if lines[2] then drawGear(t, on) end end)
    for i = 1, 2 do
        lines[i] = newLine(gear.frame, COL.muted, 1.6)
        knobs[i] = circle(gear.frame, COL.muted, 5.6)
    end
    drawGear(0, 0)
    gear.hit.MouseButton1Click:Connect(function() self:SelectTab(self.settingsTab) end)
    self.gearButton = gear
    self:_accentUser(function() drawGear(gear.hoverF.value, gear.active) end)

    -- fechar (X que gira)
    local xl = {}
    local close
    local function drawClose(t)
        local ink = mixColor(COL.muted, COL.text, t)
        for i = 0, 1 do
            local angle = math.pi * (0.25 + 0.5 * i + 0.5 * t)
            local ax, ay = math.cos(angle) * 6.5, math.sin(angle) * 6.5
            xl[i + 1].BackgroundColor3 = ink
            setLine(xl[i + 1], 1.7, cx - ax, cy - ay, cx + ax, cy + ay)
        end
    end
    close = button("Close", closeX, function(t) if xl[2] then drawClose(t) end end)
    xl[1] = newLine(close.frame, COL.muted, 1.7)
    xl[2] = newLine(close.frame, COL.muted, 1.7)
    drawClose(0)
    close.hit.MouseButton1Click:Connect(function() self:SetOpen(false) end)
end

--------------------------------------------------------------------------------
-- trilho de abas (tab_rail.cpp)
--------------------------------------------------------------------------------
function Sirocco:_buildRail()
    local railH = L.menuH - L.headerH - L.margin
    local rail = frame({ Name = "Rail", Position = px(L.margin, L.headerH), Size = px(L.railW, railH), BackgroundColor3 = COL.black, BackgroundTransparency = TR.card, ZIndex = 2 }, self.body)
    corner(rail, L.cardR)
    self.rail = rail
    self.railInner = frame({ Name = "Inner", Position = px(L.railPad, L.railPad), Size = px(L.railW - L.railPad * 2, railH - L.railPad * 2), ZIndex = 2 }, rail)
    local innerW = L.railW - L.railPad * 2

    -- pilula accent (com icones em "ink" por dentro, recortados pela pilula)
    self.pill = frame({ Name = "Pill", BackgroundColor3 = self.accent, BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 5, Size = px(innerW, L.tile) }, self.railInner)
    corner(self.pill, L.itemR)
    self:_accentUser(function(c) self.pill.BackgroundColor3 = c end)
    self.pillOn = Spring.new(0, 420, 27, function(v) self:_placePill() end)
    self.pillGlide = Glide.new(0, L.tile, function() self:_placePill() end)
    self.railTiles = {}
    self.railIcons = {}
    self.railInk = {}
    self.railCount = 0
    self:_placePill()
end

function Sirocco:_placePill()
    if not (self.pill and self.pillGlide and self.pillOn) then return end
    local innerW = L.railW - L.railPad * 2
    local on = sat(self.pillOn.value)
    local thin = (1 - on) * innerW * 0.5
    local from, to = self.pillGlide.a.value, self.pillGlide.b.value
    self.pill.Position = px(thin, from)
    self.pill.Size = px(innerW - 2 * thin, math.max(to - from, 1))
    self.pill.BackgroundTransparency = 1 - on
    for i, ink in ipairs(self.railInk) do
        local tileY = (i - 1) * (L.tile + L.railGap)
        ink.Position = px(L.tile / 2 - thin - 9 + 0, tileY - from + L.tile / 2 - 9)
        ink.ImageTransparency = 1 - on
    end
end

function Sirocco:_addRailTile(tab)
    local i = self.railCount + 1
    self.railCount = i
    local y = (i - 1) * (L.tile + L.railGap)
    local innerW = L.railW - L.railPad * 2
    local tile = frame({ Name = tab.name, Position = px(0, y), Size = px(innerW, L.tile), BackgroundColor3 = COL.white, BackgroundTransparency = 1, ZIndex = 3 }, self.railInner)
    corner(tile, L.itemR)
    local asset = self.assets[tab.icon or ""]
    local icon, ink
    if asset then
        icon = new("ImageLabel", { BackgroundTransparency = 1, Image = asset, ImageColor3 = COL.muted, Size = px(18, 18), Position = px(L.tile / 2 - 9, L.tile / 2 - 9), ZIndex = 4 }, tile)
        ink = new("ImageLabel", { BackgroundTransparency = 1, Image = asset, ImageColor3 = COL.ink, Size = px(18, 18), ZIndex = 6, ImageTransparency = 1 }, self.pill)
    else
        icon = textLabel(tile, { Text = (tab.name or "?"):sub(1, 1), Color = COL.muted, XAlign = Enum.TextXAlignment.Center, Kind = "title", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
        ink = new("ImageLabel", { BackgroundTransparency = 1, Size = px(18, 18), ZIndex = 6, ImageTransparency = 1 }, self.pill)
    end
    local hit = hitbox(tile, { ZIndex = 7 })
    local hoverF = Follower.new(0, 16, function(v)
        tile.BackgroundTransparency = 1 - (1 - TR.fill) * v
        if asset then icon.ImageColor3 = mixColor(COL.muted, COL.text, v) else icon.TextColor3 = mixColor(COL.muted, COL.text, v) end
    end)
    hit.MouseEnter:Connect(function() if self.current ~= tab then hoverF:to(1) end end)
    hit.MouseLeave:Connect(function() hoverF:to(0) end)
    hit.MouseButton1Click:Connect(function() self:SelectTab(tab) end)
    tab.tileHover = hoverF
    tab.railIndex = i
    self.railIcons[i] = icon
    self.railInk[i] = ink
    self.railTiles[i] = tile
    self:_placePill()
end

--------------------------------------------------------------------------------
-- tabs
--------------------------------------------------------------------------------
function Sirocco:Tab(name, icon)
    local tab = Tab._new(self, name, icon, false)
    self.tabs[#self.tabs + 1] = tab
    self:_addRailTile(tab)
    if not self.current then self:SelectTab(tab, true) end
    return tab
end

function Sirocco:SelectTab(tab, instant)
    if self.current == tab then return end
    local prev = self.current
    self:_closePopup()
    pcall(function() self.searchBox:ReleaseFocus() end)
    local forward = true
    if prev and not prev.isSettings and not tab.isSettings then forward = tab.railIndex > prev.railIndex end
    self.previous, self.current = prev, tab
    for _, t in ipairs(self.tabs) do t.page.Visible = (t == tab) end
    self.settingsTab.page.Visible = (tab == self.settingsTab)
    if not instant then
        self:_enterPage(forward and 36 or -36)
    end
    self:_setTabName(tab.name, not instant)

    -- pilula
    if tab.isSettings then
        self.pillOn:to(0)
    else
        local y = (tab.railIndex - 1) * (L.tile + L.railGap)
        self.pillOn:to(1)
        if instant or not prev then
            self.pillGlide:snap(y, y + L.tile)
        else
            self.pillGlide:to(y, y + L.tile)
        end
    end
    for _, t in ipairs(self.tabs) do if t.tileHover then t.tileHover:to(0) end end
    if self.gearButton then self.gearButton.activeF:to(tab.isSettings and 1 or 0) end
    if self.searchBox and self.searchBox.Text ~= "" then self:_applySearch(self.searchBox.Text) end
end

function Sirocco:_enterPage(fromY)
    self.pageFromY = fromY
    if not self.pageAnim then
        self.pageAnim = Follower.new(1, 9, function(t)
            local page = self.current and self.current.page
            if page then
                page.GroupTransparency = 1 - sat(t)
                page.Position = px(L.margin + L.railW + L.gap, L.headerH + (self.pageFromY or 0) * (1 - t))
            end
        end)
    end
    self.pageAnim:snap(0)
    self.pageAnim:to(1)
end

--------------------------------------------------------------------------------
-- busca (filtra linhas e cards da aba atual)
--------------------------------------------------------------------------------
function Sirocco:_applySearch(query)
    local q = (query or ""):lower()
    local tab = self.current
    if not tab then return end
    local anyVisible = false
    for _, card in ipairs(tab.cards) do
        local titleHit = q == "" or card.title:lower():find(q, 1, true) ~= nil
        local rowHit = false
        for _, row in ipairs(card.rowList) do
            local match = q == "" or titleHit or (row.label:lower():find(q, 1, true) ~= nil)
            row.frame.Visible = match
            if match and q ~= "" and not titleHit then rowHit = true end
        end
        card.frame.Visible = titleHit or rowHit
        if card.frame.Visible then anyVisible = true end
    end
    if tab.emptyLabel then tab.emptyLabel.Visible = (q ~= "" and not anyVisible) end
end

--------------------------------------------------------------------------------
-- abrir / fechar
--------------------------------------------------------------------------------
function Sirocco:SetOpen(open)
    self.open = open
    self:_closePopup()
    self.listening = nil
    pcall(function() self.searchBox:ReleaseFocus() end)
    self.openT:to(open and 1 or 0, open and 11 or 18)
    self.openScale:to(open and 1 or 0, 260, open and 21 or 34)
    if open then
        self.main.Visible = true
        self:_enterPage(26)
        self.logoSpring:snap(0)
        task.delay(0.1, function() if self.open then self.logoSpring:to(1) end end)
    end
    if self.blurT then self.blurT:to(open and self.blur * 4 or 0) end
end

--------------------------------------------------------------------------------
-- input global
--------------------------------------------------------------------------------
function Sirocco:_beginDrag(onMove, onEnd)
    self.dragFn = { move = onMove, finish = onEnd }
end

function Sirocco:_buildInput()
    local function hold(c) self.conns[#self.conns + 1] = c end

    hold(UserInputService.InputChanged:Connect(function(input)
        if self.dragFn and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            self.dragFn.move(input.Position)
        end
    end))

    hold(UserInputService.InputEnded:Connect(function(input)
        if pressInput(input) and self.dragFn then
            local d = self.dragFn
            self.dragFn = nil
            if d.finish then d.finish() end
        end
        -- soltar tecla: modo Hold
        for _, kb in ipairs(self.keybinds) do kb:_released(input) end
    end))

    hold(UserInputService.InputBegan:Connect(function(input, processed)
        -- escutando uma tecla para o bind
        if self.listening then
            local kb = self.listening
            local it = input.UserInputType
            if input.KeyCode ~= Enum.KeyCode.Unknown and it == Enum.UserInputType.Keyboard then
                if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then kb:_bind(nil)
                elseif input.KeyCode ~= Enum.KeyCode.Escape then kb:_bind(input.KeyCode) end
                kb:_stopListening()
                return
            elseif it == Enum.UserInputType.MouseButton2 or it == Enum.UserInputType.MouseButton3 then
                kb:_bind(it)
                kb:_stopListening()
                return
            elseif it == Enum.UserInputType.MouseButton1 or it == Enum.UserInputType.Touch then
                -- clique fora do chip cancela
                if not kb:_contains(input.Position) then kb:_stopListening() end
            end
        end

        -- clique fora fecha popup
        if self.popup and (pressInput(input) or input.UserInputType == Enum.UserInputType.MouseButton2) then
            local p = self.popup
            if os.clock() - (p.openedAt or 0) > 0.05 and not p.contains(input.Position) then self:_closePopup() end
        end

        if input.UserInputType == Enum.UserInputType.Keyboard then
            if UserInputService:GetFocusedTextBox() then return end
            if input.KeyCode == Enum.KeyCode.Escape and self.popup then self:_closePopup() return end
            if input.KeyCode == self.menuKey and not self.listening then
                self:SetOpen(not self.open)
                return
            end
            if self.open and input.KeyCode == Enum.KeyCode.F
                and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
                self.searchBox:CaptureFocus()
                task.defer(function() self.searchBox.Text = "" end)
                return
            end
        end

        for _, kb in ipairs(self.keybinds) do kb:_pressed(input) end
    end))
end

function Sirocco:Unload()
    for _, c in ipairs(self.conns) do pcall(function() c:Disconnect() end) end
    self.conns = {}
    pcall(function() if self.blurEffect then self.blurEffect:Destroy() end end)
    pcall(function() self.gui:Destroy() end)
    pcall(function()
        local env = getgenv and getgenv() or _G
        if env.__SiroccoUI == self then env.__SiroccoUI = nil end
    end)
    for a in pairs(Anim.active) do Anim.active[a] = nil end
end

--------------------------------------------------------------------------------
-- popups (popup.cpp, dropdown.cpp, color_picker.cpp, bind_menu.cpp, row_menu.cpp, tooltip.cpp)
--------------------------------------------------------------------------------
local function popupPlace(win, apos, asize, size, gap)
    gap = gap or 8
    local screen = win.gui.AbsoluteSize
    local x = math.max(8, apos.X + asize.X - size.X)
    x = math.min(x, math.max(8, screen.X - 8 - size.X))
    local y = apos.Y + asize.Y + gap
    local above = false
    if y + size.Y > screen.Y - 8 then
        y = apos.Y - gap - size.Y
        above = true
    end
    y = clamp(y, 8, math.max(8, screen.Y - 8 - size.Y))
    return Vector2.new(math.floor(x), math.floor(y)), above
end

local function insideGui(obj, position)
    local ap, as = obj.AbsolutePosition, obj.AbsoluteSize
    return position.X >= ap.X and position.X <= ap.X + as.X and position.Y >= ap.Y and position.Y <= ap.Y + as.Y
end

function Sirocco:_closePopup()
    local p = self.popup
    self.popup = nil
    if p then p.close() end
end

function Sirocco:_registerPopup(p)
    if self.popup and self.popup ~= p then self.popup.close() end
    self.popup = p
    p.openedAt = os.clock()
end

-- casca com vidro, sombra e animacao de entrada (popup::begin / popup::end)
local function newPopup(win, owner, pos, size, above, lift, radius)
    radius = radius or L.cardR
    local p = { owner = owner, open = true, win = win }
    local root = frame({
        Name = "Popup", AnchorPoint = Vector2.new(1, above and 1 or 0),
        Position = px(pos.X + size.X, above and pos.Y + size.Y or pos.Y), Size = px(size.X, size.Y),
    }, win.popupLayer)
    local scale = new("UIScale", { Scale = 0.92 }, root)
    local shadow = newShadow(root, size.X, size.Y, radius, 22, 10, 0.7)
    local glass = new("CanvasGroup", {
        Name = "Glass", Size = UDim2.fromScale(1, 1), BackgroundColor3 = mixColor(COL.panel, COL.white, lift or 0.05),
        BackgroundTransparency = 0.02, BorderSizePixel = 0, ZIndex = 2, GroupTransparency = 1,
    }, root)
    corner(glass, radius)
    local edge = frame({ Size = UDim2.fromScale(1, 1), ZIndex = 3 }, root)
    corner(edge, radius)
    local edgeStroke = stroke(edge, COL.white, 1, 1)
    p.root, p.glass, p.size = root, glass, size

    local baseX, baseY = pos.X + size.X, above and pos.Y + size.Y or pos.Y
    p.spring = Spring.new(0, 340, 25, function(v)
        local a = sat(v * 1.6)
        scale.Scale = 0.92 + 0.08 * math.min(v, 1)
        root.Position = px(baseX, baseY + (above and 6 or -6) * (1 - math.min(v, 1)))
        glass.GroupTransparency = 1 - a
        shadow:set(a)
        edgeStroke.Transparency = 1 - (1 - TR.edge) * a
        if p.onReveal then p.onReveal(v) end
        if not p.open and v < 0.01 then
            Anim.active[p.spring] = nil
            if p.onDestroy then p.onDestroy() end
            shadow:destroy()
            root:Destroy()
        end
    end)
    p.spring:to(1)

    function p.contains(position) return insideGui(root, position) end
    function p.close()
        if not p.open then return end
        p.open = false
        if win.popup == p then win.popup = nil end
        p.spring:to(0, 340, 38)
        if p.onClose then p.onClose() end
    end
    win:_registerPopup(p)
    return p
end

--------------------------------------------------------------------------------
-- conteudo de um "campo" (label muted + valor + seta). Usado na linha e no popup
--------------------------------------------------------------------------------
local function buildFieldContents(parent, label, height)
    local obj = { flip = 0 }
    local labelW = measure(label, "body")
    obj.label = textLabel(parent, { Text = label, Color = COL.muted, Position = px(L.fieldPad, 0), Size = px(labelW + 4, height), Truncate = false, Name = "Label" })
    local valueX = L.fieldPad + labelW + 12
    obj.value = textLabel(parent, { Text = "", Color = COL.text, Position = px(valueX, 0), Size = UDim2.new(1, -(valueX + L.fieldPad + 9 + 8), 1, 0), XAlign = Enum.TextXAlignment.Right, Name = "Value" })
    local holder = frame({ Name = "ChevronHolder", Position = UDim2.new(1, -(L.fieldPad + 9), 0, 0), Size = px(9, height) }, parent)
    obj.chevron = newChevron(holder, 4.5, height / 2, COL.muted)
    function obj:setAlpha(a)
        self.label.TextTransparency = 1 - a
        self.value.TextTransparency = 1 - a
        self.chevron:set(self.flip, nil, 1 - a)
    end
    function obj:setFlip(f) self.flip = f; self.chevron:set(f) end
    return obj
end

--------------------------------------------------------------------------------
-- dropdown (simples e multiplo)
--------------------------------------------------------------------------------
-- cfg = { owner, field(GuiObject), label, items, index(opcional), picked(opcional tabela de bool),
--         onPick(i), onToggle(i, state), summary() }
function Sirocco:_openDropdown(cfg)
    if self.popup and self.popup.owner == cfg.owner then self:_closePopup() return end
    local items = cfg.items
    local count = #items
    local pad, itemPad = 6, 12
    local fpos, fsize = cfg.field.AbsolutePosition, cfg.field.AbsoluteSize
    local fw, fh = fsize.X, fsize.Y
    local body = L.ddItemH * count + pad * 2
    local screen = self.gui.AbsoluteSize
    local upward = fpos.Y + fh + body > screen.Y - 8
    local total = fh + body

    local p = { owner = cfg.owner, open = true, win = self }
    local baseY = upward and (fpos.Y + fh) or fpos.Y

    local shadowHolder = frame({ Name = "DDShadow", Position = px(fpos.X, upward and (fpos.Y + fh - total) or fpos.Y), Size = px(fw, total) }, self.popupLayer)
    local shadow = newShadow(shadowHolder, fw, total, L.fieldR, 22, 10, 0.7)

    local clip = frame({
        Name = "Dropdown", Position = px(fpos.X, baseY), AnchorPoint = Vector2.new(0, upward and 1 or 0),
        Size = px(fw, fh), BackgroundColor3 = mixColor(COL.panel, COL.white, 0.09), BackgroundTransparency = 1,
        ClipsDescendants = true, ZIndex = 2,
    }, self.popupLayer)
    corner(clip, L.fieldR)
    local clipStroke = stroke(clip, COL.white, 1, 1)

    local content = frame({
        Name = "Content", Size = px(fw, total), AnchorPoint = Vector2.new(0, upward and 1 or 0),
        Position = upward and UDim2.new(0, 0, 1, 0) or px(0, 0),
    }, clip)

    local fieldY = upward and body or 0
    local fieldFrame = frame({ Position = px(0, fieldY), Size = px(fw, fh) }, content)
    local fc = buildFieldContents(fieldFrame, cfg.label, fh)
    local fieldHit = hitbox(fieldFrame, { ZIndex = 5 })
    fieldHit.MouseButton1Click:Connect(function() self:_closePopup() end)

    local innerY = upward and pad or (fh + pad)
    local rows = {}
    local innerW = fw - pad * 2
    local multi = cfg.picked ~= nil

    local function summaryText()
        if multi then return cfg.summary() end
        return items[cfg.index()]
    end
    fc.value.Text = summaryText()

    local pillGlide, pillFrame, inks
    if not multi then
        pillFrame = frame({ Name = "Pill", BackgroundColor3 = COL.white, BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 6, Size = px(innerW, L.ddItemH) }, content)
        corner(pillFrame, L.itemR)
        inks = {}
        for i, name in ipairs(items) do
            inks[i] = textLabel(pillFrame, { Text = name, Color = COL.ink, Position = px(itemPad, (i - 1) * L.ddItemH), Size = px(innerW - itemPad, L.ddItemH), ZIndex = 7 })
        end
        local cur = cfg.index() - 1
        pillGlide = Glide.new(cur, cur + 1, function(from, to)
            pillFrame.Position = px(pad, innerY + from * L.ddItemH)
            pillFrame.Size = px(innerW, math.max((to - from) * L.ddItemH, 1))
            for i, ink in ipairs(inks) do ink.Position = px(itemPad, (i - 1 - from) * L.ddItemH) end
        end)
    end

    for i = 1, count do
        local row = frame({ Name = "Item" .. i, Position = px(pad, innerY + (i - 1) * L.ddItemH), Size = px(innerW, L.ddItemH), BackgroundColor3 = COL.white, BackgroundTransparency = 1, ZIndex = 3 }, content)
        corner(row, L.itemR)
        local r = { row = row, hover = 0, alpha = 0 }
        local textX = itemPad
        if multi then
            r.check = newCheckBox(row, itemPad + 9, L.ddItemH / 2)
            r.pop = Spring.new(cfg.picked[i] and 1 or 0, 560, 24, function(v) r.check:set(v, r.hover, r.alpha) end)
            textX = itemPad + L.checkSize + 10
        end
        r.text = textLabel(row, { Text = items[i], Color = COL.soft, Position = px(textX, 0), Size = px(innerW - textX - 8, L.ddItemH), ZIndex = 4 })
        r.baseY = innerY + (i - 1) * L.ddItemH
        r.textX = textX
        local hit = hitbox(row, { ZIndex = 8 })
        r.hoverF = Follower.new(0, 18, function(v)
            r.hover = v
            r.row.BackgroundTransparency = 1 - (1 - TR.fill) * v * r.alpha
            local lit = v
            if multi then lit = math.max(v, sat(r.pop.value)) end
            r.text.TextColor3 = mixColor(COL.soft, COL.text, lit)
            r.text.Position = px(r.textX + 4 * v, (1 - (r.t or 1)) * -10)
            if multi then r.check:set(r.pop.value, v, r.alpha) end
        end)
        hit.MouseEnter:Connect(function() if p.open then r.hoverF:to(1) end end)
        hit.MouseLeave:Connect(function() r.hoverF:to(0) end)
        hit.MouseButton1Click:Connect(function()
            if not p.open then return end
            if multi then
                local st = not cfg.picked[i]
                cfg.picked[i] = st
                r.pop:to(st and 1 or 0)
                if cfg.onToggle then cfg.onToggle(i, st) end
                fc.value.Text = cfg.summary()
            else
                if p.picked then return end
                p.picked = true
                cfg.onPick(i)
                pillGlide:to(i - 1, i, 1.2)
                fc.value.Text = items[i]
                task.delay(0.16, function() if self.popup == p then self:_closePopup() end end)
            end
        end)
        rows[i] = r
    end

    p.spring = Spring.new(0, 300, 25, function(v)
        local t = math.max(v, 0)
        local solid = sat(t * 5)
        local grown = math.floor(body * t)
        clip.Size = px(fw, fh + grown)
        clip.BackgroundTransparency = 1 - solid * 0.98
        clipStroke.Transparency = 1 - (1 - TR.edge) * solid
        shadow:set(sat(t))
        local palpha = sat((t - 0.15) / 0.6)
        fc:setAlpha(sat(v * 5))
        fc:setFlip(sat(v))
        for i, r in ipairs(rows) do
            local ti = sat(v * (1 + 0.14 * count) - 0.14 * i)
            r.t = ti
            r.alpha = palpha * ti
            r.text.TextTransparency = 1 - r.alpha
            r.row.BackgroundTransparency = 1 - (1 - TR.fill) * r.hover * r.alpha
            r.text.Position = px(r.textX + 4 * r.hover, (1 - ti) * -10)
            if multi then r.check:set(r.pop.value, r.hover, r.alpha) end
        end
        if pillFrame then
            pillFrame.BackgroundTransparency = 1 - palpha
            for _, ink in ipairs(inks) do ink.TextTransparency = 1 - palpha end
        end
        if not p.open and v < 0.01 then
            Anim.active[p.spring] = nil
            shadow:destroy()
            shadowHolder:Destroy()
            clip:Destroy()
        end
    end)
    p.spring:to(1)

    function p.contains(position) return insideGui(clip, position) end
    function p.close()
        if not p.open then return end
        p.open = false
        if self.popup == p then self.popup = nil end
        p.spring:to(0, 300, 38)
        if cfg.onClose then cfg.onClose() end
    end
    self:_registerPopup(p)
    return p
end

--------------------------------------------------------------------------------
-- color picker
--------------------------------------------------------------------------------
local PICK = { pad = 10, square = 216, barH = 8, barGap = 9, foot = 28, pct = 56 }

-- cfg = { owner, anchor(GuiObject), color(Color3), alpha(number), opacity(bool), onChange(color, alpha) }
function Sirocco:_openColorPicker(cfg)
    if self.popup and self.popup.owner == cfg.owner then self:_closePopup() return end
    local pad, sq, bh, bg = PICK.pad, PICK.square, PICK.barH, PICK.barGap
    local width = sq + pad * 2
    local bars = (bg + bh) * (cfg.opacity and 2 or 1)
    local height = sq + bars + bg + 2 + PICK.foot + pad * 2
    local apos, asize = cfg.anchor.AbsolutePosition, cfg.anchor.AbsoluteSize
    local pos, above = popupPlace(self, apos, asize, Vector2.new(width, height), 8)
    local p = newPopup(self, cfg.owner, pos, Vector2.new(width, height), above, 0.02)
    local glass = p.glass

    local h, s, v = cfg.color:ToHSV()
    local a = cfg.alpha or 1
    if s <= 0 then h = cfg.lastHue or 0 end
    local function current() return Color3.fromHSV(math.min(h, 0.999), s, v) end

    -- quadrado SV
    local square = frame({ Name = "Square", Position = px(pad, pad), Size = px(sq, sq), BackgroundColor3 = COL.white, BackgroundTransparency = 0, ZIndex = 2 }, glass)
    corner(square, L.itemR)
    local satGrad = new("UIGradient", { Color = ColorSequence.new(COL.white, Color3.fromHSV(math.min(h, 0.999), 1, 1)), Rotation = 0 }, square)
    local shade = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = COL.black, BackgroundTransparency = 0, ZIndex = 3 }, square)
    corner(shade, L.itemR)
    new("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90 }, shade)
    local cursor = frame({ Name = "Cursor", AnchorPoint = Vector2.new(0.5, 0.5), Size = px(13, 13), BackgroundColor3 = current(), BackgroundTransparency = 0, ZIndex = 5 }, square)
    corner(cursor, "full")
    local cursorStroke = stroke(cursor, COL.white, 0, 2)

    -- barra de matiz
    local hueY = pad + sq + bg
    local hue = frame({ Name = "Hue", Position = px(pad, hueY), Size = px(sq, bh), BackgroundColor3 = COL.white, BackgroundTransparency = 0, ZIndex = 2 }, glass)
    corner(hue, bh / 2)
    local keys = {}
    for i = 0, 6 do keys[#keys + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(math.min(i / 6, 0.999), 1, 1)) end
    new("UIGradient", { Color = ColorSequence.new(keys) }, hue)

    local function handle(parentBar, y)
        local hnd = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Size = px(9, 15), BackgroundColor3 = COL.white, BackgroundTransparency = 0, ZIndex = 6 }, glass)
        corner(hnd, 4)
        local inner = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = px(5, 11), BackgroundColor3 = COL.white, BackgroundTransparency = 0 }, hnd)
        corner(inner, 2.5)
        return hnd, inner, y
    end
    local hueHandle, hueInner = handle(hue, hueY + bh / 2)

    -- barra de opacidade
    local alphaBar, alphaHandle, alphaInner, alphaGrad
    local alphaY = hueY + bh + bg
    if cfg.opacity then
        local checker = frame({ Name = "Alpha", Position = px(pad, alphaY), Size = px(sq, bh), BackgroundColor3 = Color3.fromRGB(0x55, 0x55, 0x5A), BackgroundTransparency = 0, ClipsDescendants = true, ZIndex = 2 }, glass)
        corner(checker, bh / 2)
        local cell = bh / 2
        for x = 0, math.floor(sq / cell) - 1 do
            frame({ Position = px(x * cell, (x % 2) * cell), Size = px(cell, cell), BackgroundColor3 = Color3.fromRGB(0x9A, 0x9A, 0xA0), BackgroundTransparency = 0, ZIndex = 3 }, checker)
        end
        alphaBar = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = current(), BackgroundTransparency = 0, ZIndex = 4 }, checker)
        alphaGrad = new("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 0 }, alphaBar)
        alphaHandle, alphaInner = handle(checker, alphaY + bh / 2)
    end

    -- rodape: hex + copiar/colar + porcentagem
    local footY = height - pad - PICK.foot
    local footW = sq
    local pctW = cfg.opacity and (PICK.pct + 8) or 0
    local hexChip = frame({ Name = "Hex", Position = px(pad, footY), Size = px(footW - pctW, PICK.foot), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill, ZIndex = 2 }, glass)
    corner(hexChip, L.itemR)
    local hexLabel = textLabel(hexChip, { Text = "", Color = COL.soft, Position = px(10, 0), Size = px(footW - pctW - 70, PICK.foot), ZIndex = 3, Name = "HexText" })
    local pctLabel
    if cfg.opacity then
        local pctBox = frame({ Position = px(pad + footW - PICK.pct, footY), Size = px(PICK.pct, PICK.foot), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill, ZIndex = 2 }, glass)
        corner(pctBox, L.itemR)
        pctLabel = textLabel(pctBox, { Text = "100%", Color = COL.soft, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 3, Name = "Pct" })
    end
    local chipW = footW - pctW
    frame({ Position = px(chipW - 4 - 24 - 24 - 4, 7), Size = px(1, PICK.foot - 14), BackgroundColor3 = COL.white, BackgroundTransparency = TR.edge, ZIndex = 3 }, hexChip)

    local function footButton(name, x, asset, fallback, enabledFn)
        local b = hitbox(hexChip, { Position = px(x, 0), Size = px(24, PICK.foot), ZIndex = 5, Name = name })
        local img
        if asset then
            img = new("ImageLabel", { BackgroundTransparency = 1, Image = asset, ImageColor3 = COL.soft, Size = px(16, 16), Position = px(4, 6), ZIndex = 6 }, b)
        else
            img = textLabel(b, { Text = fallback, Color = COL.soft, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 6 })
        end
        local hov = Follower.new(0, 18, function(t)
            local col = mixColor(COL.soft, COL.white, t)
            if asset then img.ImageColor3 = col else img.TextColor3 = col end
        end)
        b.MouseEnter:Connect(function() hov:to(1) end)
        b.MouseLeave:Connect(function() hov:to(0) end)
        return b
    end
    local copyBtn = footButton("Copy", chipW - 4 - 24 - 24, self.assets.copy, "C")
    local pasteBtn = footButton("Paste", chipW - 4 - 24, self.assets.paste, "P")

    local function refresh(fire)
        local c = current()
        satGrad.Color = ColorSequence.new(COL.white, Color3.fromHSV(math.min(h, 0.999), 1, 1))
        cursor.BackgroundColor3 = c
        cursor.Position = px(s * sq, (1 - v) * sq)
        hueHandle.Position = px(pad + lerp(bh / 2, sq - bh / 2, math.min(h, 0.999)), hueY + bh / 2)
        hueInner.BackgroundColor3 = Color3.fromHSV(math.min(h, 0.999), 1, 1)
        if cfg.opacity then
            alphaBar.BackgroundColor3 = c
            alphaHandle.Position = px(pad + lerp(bh / 2, sq - bh / 2, a), alphaY + bh / 2)
            alphaInner.BackgroundColor3 = c
            pctLabel.Text = string.format("%d%%", round(a * 100))
        end
        hexLabel.Text = hexOf(c)
        if fire and cfg.onChange then cfg.onChange(c, a, h) end
    end
    refresh(false)

    local sqBtn = hitbox(glass, { Position = px(pad, pad), Size = px(sq, sq), ZIndex = 7 })
    sqBtn.InputBegan:Connect(function(input)
        if not pressInput(input) then return end
        local function update(pos)
            local ap, as = square.AbsolutePosition, square.AbsoluteSize
            s = sat((pos.X - ap.X) / as.X)
            v = 1 - sat((pos.Y - ap.Y) / as.Y)
            refresh(true)
        end
        update(input.Position)
        self:_beginDrag(update)
    end)
    local hueBtn = hitbox(glass, { Position = px(pad, hueY - 4), Size = px(sq, bh + 8), ZIndex = 7 })
    hueBtn.InputBegan:Connect(function(input)
        if not pressInput(input) then return end
        local function update(pos)
            local ap, as = hue.AbsolutePosition, hue.AbsoluteSize
            h = sat((pos.X - ap.X - bh / 2) / (as.X - bh))
            refresh(true)
        end
        update(input.Position)
        self:_beginDrag(update)
    end)
    if cfg.opacity then
        local alphaBtn = hitbox(glass, { Position = px(pad, alphaY - 4), Size = px(sq, bh + 8), ZIndex = 7 })
        alphaBtn.InputBegan:Connect(function(input)
            if not pressInput(input) then return end
            local function update(pos)
                local ap, as = alphaBar.Parent.AbsolutePosition, alphaBar.Parent.AbsoluteSize
                a = sat((pos.X - ap.X - bh / 2) / (as.X - bh))
                refresh(true)
            end
            update(input.Position)
            self:_beginDrag(update)
        end)
    end

    copyBtn.MouseButton1Click:Connect(function()
        pcall(function() if setclipboard then setclipboard(hexOf(current())) end end)
        self:Notify("Cor copiada: " .. hexOf(current()))
    end)
    pasteBtn.MouseButton1Click:Connect(function()
        local ok, text = pcall(function() return getclipboard and getclipboard() or nil end)
        if ok and type(text) == "string" then
            local hex = text:gsub("^%s*#?", ""):gsub("%s*$", "")
            if #hex == 6 and hex:match("^%x+$") then
                local c = Color3.fromHex(hex)
                h, s, v = c:ToHSV()
                refresh(true)
            end
        end
    end)
    p.owner = cfg.owner
    return p
end

--------------------------------------------------------------------------------
-- menu de modo do bind (Hold / Toggle / Always)
--------------------------------------------------------------------------------
function Sirocco:_openBindMenu(owner, anchor, label, getMode, setMode)
    if self.popup and self.popup.owner == owner then self:_closePopup() return end
    local names = { "Hold", "Toggle", "Always" }
    local width, pad, labelH, segH = 248, 12, 24, 30
    local height = pad * 2 + labelH + segH
    local pos, above = popupPlace(self, anchor.AbsolutePosition, anchor.AbsoluteSize, Vector2.new(width, height), 8)
    local p = newPopup(self, owner, pos, Vector2.new(width, height), above, 0.06)
    textLabel(p.glass, { Text = label, Color = COL.muted, Kind = "caption", Position = px(pad + 2, pad - 2), Size = px(width - pad * 2, labelH), ZIndex = 3 })

    local box = frame({ Position = px(pad, pad + labelH), Size = px(width - pad * 2, segH), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill, ZIndex = 2 }, p.glass)
    corner(box, L.fieldR)
    local innerW, innerH = width - pad * 2 - 6, segH - 6
    local cell = innerW / 3
    local texts, hov = {}, {}
    for i, n in ipairs(names) do
        texts[i] = textLabel(box, { Text = n, Color = COL.soft, XAlign = Enum.TextXAlignment.Center, Position = px(3 + (i - 1) * cell, 3), Size = px(cell, innerH), ZIndex = 3 })
        local hit = hitbox(box, { Position = px(3 + (i - 1) * cell, 3), Size = px(cell, innerH), ZIndex = 8 })
        hov[i] = Follower.new(0, 18, function(t) texts[i].TextColor3 = mixColor(COL.soft, COL.text, t) end)
        hit.MouseEnter:Connect(function() hov[i]:to(1) end)
        hit.MouseLeave:Connect(function() hov[i]:to(0) end)
        hit.MouseButton1Click:Connect(function()
            setMode(names[i])
            p.glide:to(i - 1, i)
            task.delay(0.3, function() if self.popup == p then self:_closePopup() end end)
        end)
    end
    local pill = newInkPill(box, names, cell, innerH, "body", L.itemR)
    local cur = 0
    for i, n in ipairs(names) do if n == getMode() then cur = i - 1 end end
    p.glide = Glide.new(cur, cur + 1, function(from, to) pill:place(from, to, 3, 3, cell) end)
    return p
end

--------------------------------------------------------------------------------
-- menu de linha (Rename / Duplicate / Delete)
--------------------------------------------------------------------------------
function Sirocco:_openRowMenu(owner, anchor, items, onPick)
    if self.popup and self.popup.owner == owner then self:_closePopup() return end
    local width, pad = 148, 6
    local height = L.ddItemH * #items + pad * 2
    local pos, above = popupPlace(self, anchor.AbsolutePosition, anchor.AbsoluteSize, Vector2.new(width, height), 8)
    local p = newPopup(self, owner, pos, Vector2.new(width, height), above, 0.09)
    local asked = false
    for i, name in ipairs(items) do
        local last = i == #items
        local row = frame({ Position = px(pad, pad + (i - 1) * L.ddItemH), Size = px(width - pad * 2, L.ddItemH), BackgroundColor3 = COL.white, BackgroundTransparency = 1, ZIndex = 2 }, p.glass)
        corner(row, L.itemR)
        local t = textLabel(row, { Text = name, Color = last and COL.danger or COL.soft, Position = px(10, 0), Size = px(width - pad * 2 - 10, L.ddItemH), ZIndex = 3 })
        local hit = hitbox(row, { ZIndex = 6 })
        local hv = Follower.new(0, 18, function(v)
            row.BackgroundTransparency = 1 - (1 - TR.fill) * v
            t.Position = px(10 + 3 * v, 0)
            if not last then t.TextColor3 = mixColor(COL.soft, COL.text, v) end
        end)
        hit.MouseEnter:Connect(function() hv:to(1) end)
        hit.MouseLeave:Connect(function() hv:to(0) end)
        hit.MouseButton1Click:Connect(function()
            if last and not asked then
                asked = true
                t.Text = "Sure?"
                return
            end
            onPick(i, name)
            self:_closePopup()
        end)
    end
    return p
end

--------------------------------------------------------------------------------
-- tooltip (tooltip.cpp): balao escuro com setinha, aparece apos 0.4s de hover
--------------------------------------------------------------------------------
function Sirocco:Tooltip(obj, text)
    local win = self
    local stamp = 0
    local bubble
    local function hide()
        stamp = stamp + 1
        if bubble then bubble:Destroy() bubble = nil end
    end
    obj.MouseEnter:Connect(function()
        stamp = stamp + 1
        local mine = stamp
        task.delay(0.4, function()
            if stamp ~= mine or win.popup then return end
            local w = math.floor(measure(text, "caption")) + 22
            local ap, as = obj.AbsolutePosition, obj.AbsoluteSize
            local x = clamp(math.floor(ap.X + as.X / 2 - w / 2), 8, math.max(8, win.gui.AbsoluteSize.X - w - 8))
            local below = ap.Y - 5 - 28 < 8
            local y = below and (ap.Y + as.Y + 2 + 5) or (ap.Y - 2 - 5 - 28)
            bubble = frame({ Name = "Tooltip", Position = px(x, y), Size = px(w, 28), BackgroundColor3 = COL.bubble, BackgroundTransparency = 0, ZIndex = 60 }, win.popupLayer)
            corner(bubble, L.itemR)
            textLabel(bubble, { Text = text, Kind = "caption", XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 62 })
            local arrow = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = px(ap.X + as.X / 2 - x, below and 0 or 28), Size = px(8, 8), BackgroundColor3 = COL.bubble, BackgroundTransparency = 0, Rotation = 45, ZIndex = 61 }, bubble)
        end)
    end)
    obj.MouseLeave:Connect(hide)
    obj.InputBegan:Connect(function(input) if pressInput(input) then hide() end end)
end

--------------------------------------------------------------------------------
-- paginas e cards (widgets.cpp begin_page / begin_card)
--------------------------------------------------------------------------------
local PAGE_W = L.menuW - L.margin * 2 - L.railW - L.gap -- 548
local PAGE_H = L.menuH - L.headerH - L.margin           -- 466

function Tab._new(win, name, icon, isSettings)
    local tab = setmetatable({ win = win, name = name, icon = icon, isSettings = isSettings, cards = {}, nextSide = 1, toolbarH = 0 }, Tab)
    local page = new("CanvasGroup", {
        Name = name .. "Page", Position = px(L.margin + L.railW + L.gap, L.headerH), Size = px(PAGE_W + 8, PAGE_H),
        BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 2,
    }, win.body)
    local scroll = new("ScrollingFrame", {
        Name = "Scroll", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = COL.white, ScrollBarImageTransparency = TR.ring,
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
        VerticalScrollBarInset = Enum.ScrollBarInset.None,
    }, page)
    for _, prop in ipairs({ "TopImage", "MidImage", "BottomImage" }) do
        pcall(function() scroll[prop] = "rbxasset://textures/ui/Scroll/scroll-middle.png" end)
    end
    padding(scroll, 0, 8, 0, 0)
    local cols = frame({ Name = "Columns", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, scroll)
    tab.left = frame({ Name = "Left", Size = UDim2.new(0.5, -L.gap / 2, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, cols)
    listLayout(tab.left, L.gap)
    tab.right = frame({ Name = "Right", Position = UDim2.new(0.5, L.gap / 2, 0, 0), Size = UDim2.new(0.5, -L.gap / 2, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, cols)
    listLayout(tab.right, L.gap)
    tab.page, tab.scroll, tab.cols = page, scroll, cols
    tab.emptyLabel = textLabel(page, { Text = "No results", Color = COL.muted, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Name = "Empty" })
    tab.emptyLabel.Visible = false
    return tab
end

-- reserva uma faixa fixa no topo da pagina (toolbar da aba Configs); a rolagem fica abaixo
function Tab:_reserveTop(height)
    self.toolbarH = height + L.gap
    self.scroll.Position = px(0, self.toolbarH)
    self.scroll.Size = UDim2.new(1, 0, 1, -self.toolbarH)
    local bar = frame({ Name = "Toolbar", Size = px(PAGE_W, height), ZIndex = 3 }, self.page)
    return bar
end

local function fire(ctrl, ...)
    if ctrl.callback then
        local ok, err = pcall(ctrl.callback, ...)
        if not ok then warn("[Sirocco] erro no callback de '" .. tostring(ctrl.flag) .. "': " .. tostring(err)) end
    end
    if ctrl.win and ctrl.win.onChange then pcall(ctrl.win.onChange, ctrl) end
end

local function colorToTable(c, a) return { r = c.R, g = c.G, b = c.B, a = a or 1 } end
local function colorFromTable(t) return Color3.new(t.r, t.g, t.b), t.a or 1 end

function Tab:Card(title, description, o)
    o = o or {}
    local win = self.win
    local side = o.side or (self.nextSide == 1 and "left" or "right")
    if not o.side then self.nextSide = 3 - self.nextSide end
    local column = side == "left" and self.left or self.right
    local card = setmetatable({ win = win, tab = self, title = title, rowList = {}, order = 0, toggleable = o.toggle == true }, Card)
    self.cards[#self.cards + 1] = card

    card.frame = frame({
        Name = title, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = COL.black, BackgroundTransparency = TR.card, LayoutOrder = #self.cards,
    }, column)
    corner(card.frame, L.cardR)
    listLayout(card.frame, 0)

    -- cabecalho
    local head = frame({ Name = "Header", Size = UDim2.new(1, 0, 0, L.cardHead), LayoutOrder = 1 }, card.frame)
    local switchW = card.toggleable and (L.switchW + 8) or 0
    textLabel(head, { Text = title, Kind = "title", Position = px(L.cardPad, 13), Size = UDim2.new(1, -(L.cardPad * 2 + switchW), 0, 18), Name = "Title" })
    textLabel(head, { Text = description or "", Kind = "caption", Color = COL.muted, Position = px(L.cardPad, 31), Size = UDim2.new(1, -(L.cardPad * 2 + switchW), 0, 16), Name = "Caption" })
    local divider = frame({ Name = "Divider", Position = px(0, L.cardHead - 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = COL.white, BackgroundTransparency = TR.line }, head)

    -- area de linhas (colapsa quando o card e desligado)
    card.clip = frame({ Name = "RowsClip", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ClipsDescendants = true, LayoutOrder = 2 }, card.frame)
    card.rows = new("CanvasGroup", { Name = "Rows", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0 }, card.clip)
    padding(card.rows, L.padTop, L.cardPad, L.padBottom, L.cardPad)
    listLayout(card.rows, 0)

    card.enabled = o.default ~= false
    card.rowsOn = Follower.new(1, 13, function(v)
        card.rows.GroupTransparency = 1 - v
        divider.BackgroundTransparency = 1 - (1 - TR.line) * v
        if v >= 0.9999 then
            card.clip.AutomaticSize = Enum.AutomaticSize.Y
            card.clip.Size = UDim2.new(1, 0, 0, 0)
            card.clip.Visible = true
        else
            card.clip.AutomaticSize = Enum.AutomaticSize.None
            card.clip.Size = UDim2.new(1, 0, 0, math.floor((card.fullH or 0) * v))
            card.clip.Visible = v > 0.001
        end
    end)

    if card.toggleable then
        local sw = newSwitch(head, 0, (L.cardHead - L.switchH) / 2, function() return win.accent end)
        sw.root.AnchorPoint = Vector2.new(1, 0)
        sw.root.Position = UDim2.new(1, -L.cardPad, 0, (L.cardHead - L.switchH) / 2)
        local hit = hitbox(head, { ZIndex = 4, Name = "ToggleHit" })
        local hoverF = Follower.new(0, 16, function(v) sw.hover = v sw:paint() end)
        local onF = Follower.new(card.enabled and 1 or 0, 16, function(v) sw:setOn(v) end)
        win:_accentUser(function() sw:paint() end)
        sw:set(card.enabled, 0, false)
        local ctrl = { win = win, kind = "card", flag = o.flag or (title .. ":enabled"), callback = o.callback }
        function ctrl:Get() return card.enabled end
        function ctrl:Set(v, silent)
            v = v and true or false
            if v == card.enabled then return end
            card.enabled = v
            card:_applyEnabled()
            sw:set(v, hoverF.value)
            onF:to(v and 1 or 0)
            if not silent then fire(ctrl, v) end
        end
        ctrl.serialize = function() return card.enabled end
        ctrl.deserialize = function(v) ctrl:Set(v, true) end
        hit.MouseEnter:Connect(function() hoverF:to(1) end)
        hit.MouseLeave:Connect(function() hoverF:to(0) sw.held = false end)
        hit.InputBegan:Connect(function(input) if pressInput(input) then sw:set(card.enabled, hoverF.value, true) end end)
        hit.InputEnded:Connect(function(input) if pressInput(input) then sw:set(card.enabled, hoverF.value, false) end end)
        hit.MouseButton1Click:Connect(function() ctrl:Set(not card.enabled) end)
        card.toggle = ctrl
        win.flags[ctrl.flag] = ctrl
        card.enabled = card.enabled
        if not card.enabled then
            card.rowsOn:snap(0)
        end
    end
    function card:_applyEnabled()
        if self.enabled then
            self.rowsOn:to(1)
        else
            self.fullH = self.rows.AbsoluteSize.Y
            self.clip.AutomaticSize = Enum.AutomaticSize.None
            self.clip.Size = UDim2.new(1, 0, 0, self.fullH)
            self.rowsOn:to(0)
        end
    end
    if self.isSettings == nil then end
    return card
end

function Card:_next()
    self.order = self.order + 1
    return self.order
end

function Card:_row(label, height, class)
    local row = new(class or "Frame", {
        Name = label, Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = self:_next(),
    })
    if class == "TextButton" then
        row.Text = ""
        row.AutoButtonColor = false
    end
    row.Parent = self.rows
    self.rowList[#self.rowList + 1] = { frame = row, label = label }
    return row
end

function Card:_register(label, o, ctrl)
    ctrl.win = self.win
    ctrl.flag = o.flag or (self.title .. ":" .. label)
    ctrl.callback = o.callback
    self.win.flags[ctrl.flag] = ctrl
    return ctrl
end

--------------------------------------------------------------------------------
-- Checkbox (opcionalmente com bolinha de cor)
--------------------------------------------------------------------------------
function Card:Checkbox(label, o)
    o = o or {}
    local win = self.win
    local row = self:_row(label, L.checkH, "TextButton")
    local ctrl = self:_register(label, o, { kind = "checkbox", value = o.default == true })
    local hasColor = o.color ~= nil
    local hover, on = 0, ctrl.value and 1 or 0

    local box = newCheckBox(row, L.checkSize / 2, L.checkH / 2)
    local text = textLabel(row, { Text = label, Color = COL.soft, Position = px(L.checkSize + 10, 0), Size = UDim2.new(1, -(L.checkSize + 10 + (hasColor and 26 or 0)), 1, 0) })

    local pop = Spring.new(ctrl.value and 1 or 0, 560, 24, function(v) box:set(v, hover, 1) end)
    local function paint()
        text.Position = px(L.checkSize + 10 + 3 * hover, 0)
        text.TextColor3 = mixColor(COL.soft, COL.text, math.max(on, hover))
        box:set(pop.value, hover, 1)
    end
    local hoverF = Follower.new(0, 16, function(v) hover = v paint() end)
    local onF = Follower.new(on, 18, function(v) on = v paint() end)
    row.MouseEnter:Connect(function() hoverF:to(1) end)
    row.MouseLeave:Connect(function() hoverF:to(0) end)

    local function attachColor()
        text.Size = UDim2.new(1, -(L.checkSize + 10 + 26), 1, 0)
        local holder = frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = px(16, 16), ZIndex = 3 }, row)
        local dot = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = ctrl.color, BackgroundTransparency = 0 }, holder)
        corner(dot, "full")
        local ring = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = px(16, 16), BackgroundTransparency = 1 }, holder)
        corner(ring, "full")
        local ringStroke = stroke(ring, COL.white, 0.82, 1.2)
        local dotHit = hitbox(row, { Position = UDim2.new(1, 6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Size = px(30, 28), ZIndex = 6, Name = "DotHit" })
        local dHover, used = 0, ctrl.value and 1 or 0.45
        local function paintDot()
            dot.BackgroundColor3 = ctrl.color
            dot.BackgroundTransparency = 1 - (0.4 + 0.6 * ctrl.alpha) * used
            local d = 16 + 5 * dHover
            ring.Size = px(d, d)
            ringStroke.Transparency = 1 - (0.18 + 0.5 * dHover)
        end
        local dHoverF = Follower.new(0, 16, function(v) dHover = v paintDot() end)
        local usedF = Follower.new(used, 16, function(v) used = v paintDot() end)
        dotHit.MouseEnter:Connect(function() dHoverF:to(1) end)
        dotHit.MouseLeave:Connect(function() dHoverF:to(0) end)
        dotHit.MouseButton1Click:Connect(function()
            win:_openColorPicker({
                owner = ctrl, anchor = holder, color = ctrl.color, alpha = ctrl.alpha, opacity = true,
                onChange = function(c, a)
                    ctrl.color, ctrl.alpha = c, a
                    paintDot()
                    local cb = ctrl.onColor or o.onColor
                    if cb then pcall(cb, c, a) else fire(ctrl, ctrl.value, c, a) end
                end,
            })
        end)
        ctrl._usedF = usedF
        function ctrl:SetColor(c, a)
            self.color = c
            if a then self.alpha = a end
            paintDot()
        end
        paintDot()
    end
    if hasColor then
        ctrl.color, ctrl.alpha = o.color, o.colorAlpha or 1
        attachColor()
    end
    -- adiciona a bolinha de cor depois da criacao (usado pela camada de compatibilidade)
    function ctrl:AttachColor(color, alpha, onColor)
        if hasColor then return false end
        hasColor = true
        self.color, self.alpha, self.onColor = color, alpha or 1, onColor
        attachColor()
        return true
    end

    function ctrl:Get() return self.value end
    function ctrl:Set(v, silent)
        v = v and true or false
        if v == self.value then return end
        self.value = v
        pop:to(v and 1 or 0)
        onF:to(v and 1 or 0)
        if self._usedF then self._usedF:to(v and 1 or 0.45) end
        if not silent then fire(self, v, self.color, self.alpha) end
    end
    ctrl.serialize = function()
        return { v = ctrl.value, c = hasColor and colorToTable(ctrl.color, ctrl.alpha) or nil }
    end
    ctrl.deserialize = function(t)
        if type(t) ~= "table" then return end
        if hasColor and t.c then ctrl.color, ctrl.alpha = colorFromTable(t.c) end
        ctrl:Set(t.v, true)
        if hasColor and ctrl._usedF then ctrl._usedF:snap(ctrl.value and 1 or 0.45) end
    end
    row.MouseButton1Click:Connect(function() ctrl:Set(not ctrl.value) end)
    paint()
    return ctrl
end

--------------------------------------------------------------------------------
-- Slider
--------------------------------------------------------------------------------
function Card:Slider(label, o)
    o = o or {}
    local win = self.win
    local min, max, step = o.min or 0, o.max or 100, o.step or 1
    local fmt = o.format or "%.0f"
    local row = self:_row(label, L.sliderH, "Frame")
    local ctrl = self:_register(label, o, { kind = "slider", value = clamp(o.default or min, min, max) })

    local function formatValue(v)
        local ok, s = pcall(string.format, fmt, v)
        return ok and s or tostring(v)
    end
    textLabel(row, { Text = label, Position = px(0, 6), Size = UDim2.new(1, 0, 0, 20), Name = "Label" })
    local valueText = textLabel(row, { Text = "", Position = px(0, 6), Size = UDim2.new(1, 0, 0, 20), XAlign = Enum.TextXAlignment.Right, Name = "Value" })

    local track = frame({ Name = "Track", Position = px(0, 36), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = COL.white, BackgroundTransparency = TR.track }, row)
    corner(track, 2)
    local fillBar = frame({ Name = "Fill", Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = win.accent, BackgroundTransparency = 0 }, track)
    corner(fillBar, 2)
    -- bolinha: halo accent, borda branca, miolo ink
    local knob = frame({ Name = "Knob", Position = UDim2.new(0, 7, 0, 38), Size = px(0, 0), ZIndex = 3 }, row)
    local halo = circle(knob, win.accent, 14, 1)
    local white = circle(knob, COL.white, 14, 0)
    local core = circle(knob, COL.ink, 8, 0)

    local fill, shown, grab, hover = 0, ctrl.value, 0, 0
    local function paint()
        valueText.Text = formatValue(shown)
        local kx = fill
        knob.Position = UDim2.new(kx, 7 - 14 * kx, 0, 38)
        fillBar.Size = UDim2.new(kx, 7 - 14 * kx, 1, 0)
        fillBar.Visible = fill > 0.001
        local g = math.max(grab, 0)
        local hd = (7 + 8 * g) * 2
        halo.Size = px(hd, hd)
        halo.BackgroundTransparency = 1 - 0.28 * sat(grab)
        local wd = (7 + hover + grab) * 2
        white.Size = px(wd, wd)
        local cd = (4 + grab * 1.5) * 2
        core.Size = px(cd, cd)
        core.BackgroundColor3 = mixColor(COL.ink, win.accent, sat(grab))
        halo.BackgroundColor3 = win.accent
        fillBar.BackgroundColor3 = win.accent
    end
    local fillF = Follower.new((ctrl.value - min) / (max - min), 22, function(v) fill = v paint() end)
    local shownF = Follower.new(ctrl.value, 20, function(v) shown = v paint() end)
    local grabS = Spring.new(0, 480, 22, function(v) grab = v paint() end)
    local hoverF = Follower.new(0, 16, function(v) hover = v paint() end)
    win:_accentUser(function() paint() end)

    local held = false
    local hit = hitbox(row, { Position = px(-6, 26), Size = UDim2.new(1, 12, 0, 25), ZIndex = 4 })
    local function setFromX(x)
        local ap, as = track.AbsolutePosition, track.AbsoluteSize
        local t = sat((x - ap.X - 7) / math.max(as.X - 14, 1))
        local raw = min + (max - min) * t
        ctrl:Set(clamp(round(raw / step) * step, min, max))
    end
    hit.MouseEnter:Connect(function() hoverF:to(1) end)
    hit.MouseLeave:Connect(function() if not held then hoverF:to(0) end end)
    hit.InputBegan:Connect(function(input)
        if not pressInput(input) then return end
        held = true
        grabS:to(1)
        hoverF:to(1)
        setFromX(input.Position.X)
        win:_beginDrag(function(pos) setFromX(pos.X) end, function()
            held = false
            grabS:to(0)
            hoverF:to(0)
        end)
    end)

    function ctrl:Get() return self.value end
    function ctrl:Set(v, silent)
        v = clamp(v, min, max)
        if v == self.value then return end
        self.value = v
        fillF:to((v - min) / (max - min))
        shownF:to(v)
        if not silent then fire(self, v) end
    end
    ctrl.serialize = function() return ctrl.value end
    ctrl.deserialize = function(v) if type(v) == "number" then ctrl:Set(v, true) fillF:snap((ctrl.value - min) / (max - min)) shownF:snap(ctrl.value) end end
    paint()
    return ctrl
end

--------------------------------------------------------------------------------
-- Keybind (chip com modo Hold/Toggle/Always no clique direito)
--------------------------------------------------------------------------------
function Card:Keybind(label, o)
    o = o or {}
    local win = self.win
    local row = self:_row(label, L.valueH, "Frame")
    local ctrl = self:_register(label, o, {
        kind = "keybind", key = (typeof(o.default) == "EnumItem") and o.default or nil, mode = o.mode or "Hold", state = false, stateless = o.stateless == true,
    })
    textLabel(row, { Text = label, Position = px(0, 0), Size = UDim2.new(1, -120, 1, 0), Name = "Label" })

    local chip = frame({ Name = "Chip", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = px(44, L.chipH), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill, ZIndex = 2 }, row)
    corner(chip, L.itemR)
    local pulseRing = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = px(44, L.chipH), BackgroundTransparency = 1, ZIndex = 3 }, chip)
    corner(pulseRing, L.itemR)
    local pulseStroke = stroke(pulseRing, win.accent, 1, 1.5)
    local chipText = textLabel(chip, { Text = "", XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 4, Truncate = false, Name = "Key" })
    local hit = hitbox(chip, { ZIndex = 6 })
    local rowHit = hitbox(row, { ZIndex = 1, Name = "RowHit" })

    local width = Follower.new(44, 20, function(w)
        chip.Size = px(math.floor(w), L.chipH)
        pulseRing.Size = px(math.floor(w), L.chipH)
    end)
    local hover = 0
    local hoverF = Follower.new(0, 16, function(v)
        hover = v
        chip.BackgroundTransparency = lerp(TR.fill, TR.fillHot, v)
    end)
    local pulse = Follower.new(1, 9, function(t)
        local grow = easeOutCubic(t) * 6
        pulseRing.Size = px(math.floor(width.value) + grow * 2, L.chipH + grow * 2)
        pulseStroke.Transparency = t >= 0.99 and 1 or (1 - (1 - t) * 0.7)
    end)
    local function ping() pulse:snap(0) pulse:to(1) end

    local function refreshText()
        local name = ctrl._listening and "Press a key" or keyName(ctrl.key)
        chipText.Text = name
        chipText.TextColor3 = ctrl.key == nil and COL.muted or COL.text
        width:to(math.max(44, measure(name, "body") + 22))
        hoverF:to((ctrl._listening or ctrl._hovering) and 1 or 0)
        if ctrl._listening then chipText.TextColor3 = win.accent end
    end
    win:_accentUser(function(c) pulseStroke.Color = c if ctrl._listening then chipText.TextColor3 = c end end)

    local function setState(v)
        if ctrl.state == v and not (o.sync and ctrl.mode == "Toggle") then return end
        ctrl.state = v
        if not ctrl.stateless then
            if o.sync then o.sync:Set(v) end -- SyncToggleState: a tecla liga/desliga o toggle
            fire(ctrl, v)
        end
    end
    if ctrl.mode == "Always" then ctrl.state = true end

    function ctrl:Get() return { key = self.key, mode = self.mode } end
    function ctrl:IsActive() return self.mode == "Always" or self.state end
    function ctrl:Set(v, silent)
        if type(v) == "table" then
            self.key = v.key
            if v.mode then self.mode = v.mode end
        else
            self.key = v
        end
        if self.mode == "Always" then self.state = true elseif not self.stateless then self.state = false end
        refreshText()
        if not silent then fire(self, self:IsActive()) end
    end
    function ctrl:_bind(key)
        self.key = key
        ping()
        if self.stateless and self.onBind then self.onBind(key) end
        fire(self, self:IsActive(), key)
    end
    function ctrl:_stopListening()
        self._listening = false
        if win.listening == self then win.listening = nil end
        if self._pulseConn then self._pulseConn:Disconnect() self._pulseConn = nil end
        refreshText()
    end
    function ctrl:_contains(pos) return insideGui(chip, pos) end
    function ctrl:_pressed(input)
        if self.stateless or win.listening or self.mode == "Always" then return end
        if inputMatches(self.key, input) and not UserInputService:GetFocusedTextBox() then
            if self.mode == "Hold" then setState(true)
            elseif o.sync then setState(not o.sync:Get())  -- Toggle sincronizado: inverte o estado real do toggle
            else setState(not self.state) end
        end
    end
    function ctrl:_released(input)
        if self.stateless or self.mode ~= "Hold" then return end
        if inputMatches(self.key, input) then setState(false) end
    end
    function ctrl:SetMode(mode)
        self.mode = mode
        if mode == "Always" then setState(true)
        else
            self.state = false
            if mode == "Hold" and o.sync then o.sync:Set(false) end -- Hold: o toggle passa a seguir a tecla (solta = desligado)
        end
        ping()
        fire(self, self:IsActive())
    end

    local function startListening()
        if win.listening == ctrl then ctrl:_stopListening() return end
        if win.listening then win.listening:_stopListening() end
        win:_closePopup()
        ctrl._listening = true
        win.listening = ctrl
        refreshText()
        ctrl._pulseConn = RunService.RenderStepped:Connect(function()
            chipText.TextTransparency = 1 - (0.65 + 0.35 * math.sin(os.clock() * 6))
        end)
        task.defer(function() end)
    end
    hit.MouseButton1Click:Connect(startListening)
    hit.MouseEnter:Connect(function() ctrl._hovering = true hoverF:to(1) end)
    hit.MouseLeave:Connect(function() ctrl._hovering = false if not ctrl._listening then hoverF:to(0) end end)
    if not ctrl.stateless then
        hit.MouseButton2Click:Connect(function()
            win:_openBindMenu(ctrl, chip, label, function() return ctrl.mode end, function(m) ctrl:SetMode(m) end)
        end)
    end
    win.keybinds[#win.keybinds + 1] = ctrl
    ctrl.serialize = function() return { key = keyToString(ctrl.key), mode = ctrl.mode } end
    ctrl.deserialize = function(t)
        if type(t) ~= "table" then return end
        ctrl:Set({ key = keyFromString(t.key), mode = t.mode or ctrl.mode }, true)
    end
    refreshText()
    width:snap(math.max(44, measure(keyName(ctrl.key), "body") + 22))
    return ctrl
end

--------------------------------------------------------------------------------
-- linhas de "campo" (dropdown, multi, cor)
--------------------------------------------------------------------------------
function Card:_fieldRow(label)
    local row = self:_row(label, L.buttonH, "Frame")
    local field = new("TextButton", {
        Name = "Field", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
        Position = px(0, (L.buttonH - L.fieldH) / 2), Size = UDim2.new(1, 0, 0, L.fieldH),
        BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill,
    }, row)
    corner(field, L.fieldR)
    local f = { row = row, field = field, hoverTarget = 0, open = false }
    f.hoverF = Follower.new(0, 16, function(v) field.BackgroundTransparency = lerp(TR.fill, TR.fillHot, v) end)
    field.MouseEnter:Connect(function() f.hovering = true f.hoverF:to(1) end)
    field.MouseLeave:Connect(function() f.hovering = false f.hoverF:to(f.open and 1 or 0) end)
    function f:setOpen(v) self.open = v self.hoverF:to((v or self.hovering) and 1 or 0) end
    return f
end

function Card:Dropdown(label, o)
    local win = self.win
    local items = o.items or {}
    local default = o.default or 1
    if type(default) == "string" then
        for i, n in ipairs(items) do if n == default then default = i end end
    end
    local f = self:_fieldRow(label)
    local ctrl = self:_register(label, o, { kind = "dropdown", index = clamp(default, 1, math.max(#items, 1)), items = items })
    local fc = buildFieldContents(f.field, label, L.fieldH)
    fc.value.Text = items[ctrl.index] or ""
    local function openIt()
        f:setOpen(true)
        win:_openDropdown({
            owner = ctrl, field = f.field, label = label, items = items,
            index = function() return ctrl.index end,
            onPick = function(i) ctrl:Set(i) end,
            onClose = function() f:setOpen(false) end,
        })
    end
    f.field.MouseButton1Click:Connect(openIt)
    function ctrl:Get() return self.index, items[self.index] end
    function ctrl:Set(i, silent)
        if type(i) == "string" then for k, n in ipairs(items) do if n == i then i = k end end end
        if type(i) ~= "number" then return end
        i = clamp(i, 1, #items)
        if i == self.index then return end
        self.index = i
        fc.value.Text = items[i]
        if not silent then fire(self, i, items[i]) end
    end
    ctrl.serialize = function() return ctrl.index end
    ctrl.deserialize = function(v) if type(v) == "number" then ctrl:Set(v, true) end end
    return ctrl
end

function Card:MultiDropdown(label, o)
    local win = self.win
    local items = o.items or {}
    local picked = {}
    for i = 1, #items do picked[i] = false end
    for i, v in pairs(o.default or {}) do
        if type(i) == "number" then picked[i] = v == true else for k, n in ipairs(items) do if n == i then picked[k] = v == true end end end
    end
    local f = self:_fieldRow(label)
    local ctrl = self:_register(label, o, { kind = "multi", picked = picked, items = items })
    local fc = buildFieldContents(f.field, label, L.fieldH)
    local function summary()
        local names, n = {}, 0
        for i = 1, #items do if picked[i] then n = n + 1 names[#names + 1] = items[i] end end
        if n == 0 then return "None" end
        if n == #items then return "All" end
        return n > 2 and (n .. " selected") or table.concat(names, ", ")
    end
    ctrl.summary = summary
    fc.value.Text = summary()
    f.field.MouseButton1Click:Connect(function()
        f:setOpen(true)
        win:_openDropdown({
            owner = ctrl, field = f.field, label = label, items = items, picked = picked, summary = summary,
            onToggle = function() fc.value.Text = summary() fire(ctrl, picked) end,
            onClose = function() f:setOpen(false) end,
        })
    end)
    function ctrl:Get() return picked end
    function ctrl:Set(i, state, silent)
        if type(i) == "table" then
            for k = 1, #items do picked[k] = i[k] == true end
        else
            picked[i] = state == true
        end
        fc.value.Text = summary()
        if not silent then fire(self, picked) end
    end
    ctrl.serialize = function() local t = {} for i = 1, #items do t[i] = picked[i] end return t end
    ctrl.deserialize = function(t) if type(t) == "table" then ctrl:Set(t, nil, true) end end
    return ctrl
end

function Card:Color(label, o)
    o = o or {}
    local win = self.win
    local f = self:_fieldRow(label)
    local ctrl = self:_register(label, o, { kind = "color", color = o.default or COL.accent, alpha = o.alpha or 1 })
    local useOpacity = o.opacity ~= false
    local labelW = measure(label, "body")
    textLabel(f.field, { Text = label, Color = COL.muted, Position = px(L.fieldPad, 0), Size = px(labelW + 4, L.fieldH), Truncate = false })
    local holder = frame({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -L.fieldPad, 0.5, 0), Size = px(16, 16) }, f.field)
    local dot = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = ctrl.color, BackgroundTransparency = 0 }, holder)
    corner(dot, "full")
    stroke(dot, COL.white, 0.82, 1)
    local hex = textLabel(f.field, { Text = "", Position = px(L.fieldPad + labelW + 12, 0), Size = UDim2.new(1, -(L.fieldPad + labelW + 12 + L.fieldPad + 16 + 9), 1, 0), XAlign = Enum.TextXAlignment.Right })
    local function paint()
        dot.BackgroundColor3 = ctrl.color
        dot.BackgroundTransparency = 1 - (0.4 + 0.6 * ctrl.alpha)
        hex.Text = hexOf(ctrl.color)
    end
    paint()
    f.field.MouseButton1Click:Connect(function()
        f:setOpen(true)
        win:_openColorPicker({
            owner = ctrl, anchor = f.field, color = ctrl.color, alpha = ctrl.alpha, opacity = useOpacity,
            onChange = function(c, a) ctrl.color, ctrl.alpha = c, a paint() fire(ctrl, c, a) end,
        })
        if win.popup then win.popup.onClose = function() f:setOpen(false) end end
    end)
    function ctrl:Get() return self.color, self.alpha end
    function ctrl:Set(c, a, silent)
        self.color = c
        if a then self.alpha = a end
        paint()
        if not silent then fire(self, self.color, self.alpha) end
    end
    ctrl.serialize = function() return colorToTable(ctrl.color, ctrl.alpha) end
    ctrl.deserialize = function(t) if type(t) == "table" then local c, a = colorFromTable(t) ctrl:Set(c, a, true) end end
    return ctrl
end

--------------------------------------------------------------------------------
-- Segment (pilula que desliza entre opcoes)
--------------------------------------------------------------------------------
function Card:Segment(label, o)
    local win = self.win
    local items = o.items or {}
    local count = #items
    local row = self:_row(label, L.segLabelH + L.fieldH, "Frame")
    local ctrl = self:_register(label, o, { kind = "segment", index = clamp(o.default or 1, 1, math.max(count, 1)) })
    textLabel(row, { Text = label, Position = px(0, 0), Size = UDim2.new(1, 0, 0, L.segLabelH), Name = "Label" })
    local box = frame({ Name = "Box", Position = px(0, L.segLabelH), Size = UDim2.new(1, 0, 0, L.fieldH), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill }, row)
    corner(box, L.fieldR)
    local inner = frame({ Name = "Inner", Position = px(3, 3), Size = UDim2.new(1, -6, 1, -6) }, box)

    local texts, hov = {}, {}
    for i, name in ipairs(items) do
        texts[i] = textLabel(inner, { Text = name, Color = COL.soft, XAlign = Enum.TextXAlignment.Center, Position = UDim2.new((i - 1) / count, 0, 0, 0), Size = UDim2.new(1 / count, 0, 1, 0), ZIndex = 2 })
        local hit = hitbox(inner, { Position = UDim2.new((i - 1) / count, 0, 0, 0), Size = UDim2.new(1 / count, 0, 1, 0), ZIndex = 8 })
        hov[i] = Follower.new(0, 16, function(v) texts[i].TextColor3 = mixColor(COL.soft, COL.text, v) end)
        hit.MouseEnter:Connect(function() hov[i]:to(1) end)
        hit.MouseLeave:Connect(function() hov[i]:to(0) end)
        hit.MouseButton1Click:Connect(function() ctrl:Set(i) end)
    end
    local pill = frame({ Name = "Pill", BackgroundColor3 = COL.white, BackgroundTransparency = 0, ClipsDescendants = true, ZIndex = 5 }, inner)
    corner(pill, L.itemR)
    local inks = {}
    for i, name in ipairs(items) do
        inks[i] = textLabel(pill, { Text = name, Color = COL.ink, XAlign = Enum.TextXAlignment.Center, ZIndex = 6 })
    end
    local glide = Glide.new(ctrl.index - 1, ctrl.index, function(from, to)
        local span = math.max(to - from, 0.01)
        pill.Position = UDim2.new(from / count, 0, 0, 0)
        pill.Size = UDim2.new(span / count, 0, 1, 0)
        for i, ink in ipairs(inks) do
            ink.Position = UDim2.new((i - 1 - from) / span, 0, 0, 0)
            ink.Size = UDim2.new(1 / span, 0, 1, 0)
        end
    end)
    function ctrl:Get() return self.index, items[self.index] end
    function ctrl:Set(i, silent)
        if type(i) == "string" then for k, n in ipairs(items) do if n == i then i = k end end end
        if type(i) ~= "number" then return end
        i = clamp(i, 1, count)
        if i == self.index then return end
        self.index = i
        glide:to(i - 1, i)
        if not silent then fire(self, i, items[i]) end
    end
    ctrl.serialize = function() return ctrl.index end
    ctrl.deserialize = function(v) if type(v) == "number" then ctrl:Set(v, true) glide:snap(ctrl.index - 1, ctrl.index) end end
    return ctrl
end

--------------------------------------------------------------------------------
-- Button
--------------------------------------------------------------------------------
function Card:Button(label, callback)
    local row = self:_row(label, L.buttonH, "Frame")
    local btn = new("TextButton", {
        Name = "Button", Text = "", AutoButtonColor = false, BorderSizePixel = 0, Position = px(0, (L.buttonH - L.fieldH) / 2),
        Size = UDim2.new(1, 0, 0, L.fieldH), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill,
    }, row)
    corner(btn, L.fieldR)
    textLabel(btn, { Text = label, Kind = "strong", XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Name = "Text" })
    local scale = new("UIScale", { Scale = 1 }, btn)
    local hover = Follower.new(0, 16, function(v) btn.BackgroundTransparency = lerp(TR.fill, TR.fillHot, v) end)
    local press = Spring.new(0, 520, 22, function(v) scale.Scale = 1 - 0.04 * v end)
    btn.MouseEnter:Connect(function() hover:to(1) end)
    btn.MouseLeave:Connect(function() hover:to(0) press:to(0) end)
    btn.InputBegan:Connect(function(i) if pressInput(i) then press:to(1) end end)
    btn.InputEnded:Connect(function(i) if pressInput(i) then press:to(0) end end)
    btn.MouseButton1Click:Connect(function() if callback then pcall(callback) end end)
    return btn
end


--------------------------------------------------------------------------------
-- Divider, Label, Input e Image (usados pelas groupboxes)
--------------------------------------------------------------------------------
function Card:Divider()
    local row = self:_row("", 13, "Frame")
    frame({ Position = px(0, 6), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = COL.white, BackgroundTransparency = TR.line }, row)
    return row
end

function Card:Label(text)
    local row = self:_row(text, 28, "Frame")
    textLabel(row, { Text = text, Color = COL.muted, Size = UDim2.fromScale(1, 1) })
    return row
end

function Card:Input(label, o)
    o = o or {}
    local win = self.win
    local row = self:_row(label, L.segLabelH + L.fieldH, "Frame")
    local ctrl = self:_register(label, o, { kind = "input", value = o.default or "" })
    textLabel(row, { Text = label, Position = px(0, 0), Size = UDim2.new(1, 0, 0, L.segLabelH), Name = "Label" })
    local box = frame({ Name = "Box", Position = px(0, L.segLabelH), Size = UDim2.new(1, 0, 0, L.fieldH), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill }, row)
    corner(box, L.fieldR)
    local tb = new("TextBox", {
        Name = "Input", BackgroundTransparency = 1, BorderSizePixel = 0, Position = px(L.fieldPad, 0), Size = UDim2.new(1, -L.fieldPad * 2, 1, 0),
        Text = ctrl.value, PlaceholderText = o.placeholder or "", PlaceholderColor3 = COL.muted, TextColor3 = COL.text,
        TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ClipsDescendants = true,
    }, box)
    setFont(tb, "body")
    local hover = Follower.new(0, 16, function(v) box.BackgroundTransparency = lerp(TR.fill, TR.fillHot, v) end)
    tb.Focused:Connect(function() hover:to(1) end)
    tb.FocusLost:Connect(function(enter)
        hover:to(0)
        ctrl:Set(tb.Text) -- confirma mesmo se o usuario clicou fora sem apertar Enter
    end)
    tb:GetPropertyChangedSignal("Text"):Connect(function()
        if o.numeric then
            local clean = tb.Text:gsub("%D", "")
            if clean ~= tb.Text then tb.Text = clean end
        end
        if o.finished == false then ctrl:Set(tb.Text) end
    end)
    ctrl.textbox = tb
    function ctrl:Get() return self.value end
    function ctrl:Set(v, silent)
        v = tostring(v or "")
        tb.Text = v
        if v == self.value then return end
        self.value = v
        if not silent then fire(self, v) end
    end
    ctrl.serialize = function() return ctrl.value end
    ctrl.deserialize = function(v) if type(v) == "string" then ctrl:Set(v, true) end end
    return ctrl
end

function Card:Image(o)
    o = o or {}
    local height = o.height or 140
    local row = self:_row("image", height + 6, "Frame")
    local box = frame({ Name = "ImageBox", Position = px(0, 3), Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill, ClipsDescendants = true }, row)
    corner(box, L.fieldR)
    local img = new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = o.image or "", ScaleType = o.fit and Enum.ScaleType.Fit or Enum.ScaleType.Crop }, box)
    local ctrl = { image = img, frame = row }
    function ctrl:SetImage(id) img.Image = id or "" end
    return ctrl
end

-- Viewport 3D (preview de personagem): gira devagar em volta do modelo
function Card:Viewport(o)
    o = o or {}
    local win = self.win
    local height = o.height or 200
    local row = self:_row("viewport", height + 6, "Frame")
    local box = frame({ Name = "ViewportBox", Position = px(0, 3), Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill, ClipsDescendants = true }, row)
    corner(box, L.fieldR)
    local vp = new("ViewportFrame", {
        Name = "Viewport", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
        Ambient = Color3.fromRGB(190, 190, 190), LightColor = Color3.fromRGB(255, 255, 255), ZIndex = 2,
    }, box)
    local cam = new("Camera", { FieldOfView = 40 }, vp)
    vp.CurrentCamera = cam
    local label = textLabel(box, { Text = o.placeholder or "", Color = COL.muted, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 3, Name = "Hint" })
    local ctrl = { viewport = vp, camera = cam, frame = row, model = nil, angle = 0, center = nil, dist = 8 }
    function ctrl:SetText(text)
        label.Text = text or ""
        label.Visible = self.model == nil or (text ~= nil and text ~= "")
    end
    function ctrl:SetModel(model)
        if self.model then pcall(function() self.model:Destroy() end) end
        self.model = model
        if not model then
            label.Visible = true
            return
        end
        model.Parent = vp
        label.Visible = false
        pcall(function()
            -- enquadra só o corpo: acessório/cabelo não infla a caixa
            local min, max
            for _, d in ipairs(model:GetDescendants()) do
                if d:IsA("BasePart") and not (d.Parent and d.Parent:IsA("Accoutrement")) then
                    local p, h = d.Position, d.Size * 0.5
                    local lo, hi = p - h, p + h
                    if min then
                        min = Vector3.new(math.min(min.X, lo.X), math.min(min.Y, lo.Y), math.min(min.Z, lo.Z))
                        max = Vector3.new(math.max(max.X, hi.X), math.max(max.Y, hi.Y), math.max(max.Z, hi.Z))
                    else
                        min, max = lo, hi
                    end
                end
            end
            if min and max then
                local size = max - min
                self.center = (min + max) * 0.5
                self.dist = math.clamp(math.max(size.Y, size.X, size.Z) * 1.5 + 2, 6, 22)
            else
                local cf, size = model:GetBoundingBox()
                self.center = cf.Position
                self.dist = math.clamp(math.max(size.Y, size.X) * 1.5 + 2, 6, 22)
            end
        end)
        pcall(self.Step, self, 0)
    end
    function ctrl:Step(dt)
        if not self.model or not self.center then return end
        self.angle = self.angle + dt * 0.9
        local c = self.center
        local eye = c + Vector3.new(math.sin(self.angle) * self.dist, self.dist * 0.12, math.cos(self.angle) * self.dist)
        cam.CFrame = CFrame.lookAt(eye, c)
    end
    win.conns[#win.conns + 1] = RunService.RenderStepped:Connect(function(dt)
        if win.open and row.Visible and ctrl.model then ctrl:Step(dt) end
    end)
    return ctrl
end

--------------------------------------------------------------------------------
-- aba Settings (settings_page.cpp)
--------------------------------------------------------------------------------
function Sirocco:_buildSettings()
    local tab = self.settingsTab
    local menu = tab:Card("Menu", "Section description", { side = "left" })
    local key = menu:Keybind("Menu key", { default = self.menuKey, stateless = true, flag = "sirocco:menu_key" })
    key.onBind = function(k) self.menuKey = k end

    local look = tab:Card("Look", "Section description", { side = "right" })
    look:Color("Accent color", { default = self.accent, opacity = false, flag = "sirocco:accent", callback = function(c) self:SetAccent(c) end })
    look:Slider("Glass opacity", { min = 40, max = 100, default = self.opacity, format = "%.0f%%", flag = "sirocco:opacity", callback = function(v) self:SetOpacity(v) end })
    look:Slider("Blur", { min = 2, max = 5, default = self.blur, format = "%.0f", flag = "sirocco:blur", callback = function(v) self:SetBlur(v) end })
end

--------------------------------------------------------------------------------
-- aba Configs (configs_page.cpp + config_service.cpp): salva/carrega estado dos controles em JSON
--------------------------------------------------------------------------------
local CONFIG_DIR = "Sirocco/configs"

local ConfigStore = {}
ConfigStore.__index = ConfigStore

function ConfigStore.new()
    local s = setmetatable({ memory = {}, fs = false }, ConfigStore)
    s.fs = (writefile and readfile and listfiles and isfolder and makefolder) and true or false
    if s.fs then
        pcall(function()
            if not isfolder("Sirocco") then makefolder("Sirocco") end
            if not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
        end)
    end
    return s
end

function ConfigStore:list()
    local names = {}
    if self.fs then
        local ok, files = pcall(listfiles, CONFIG_DIR)
        if ok and type(files) == "table" then
            for _, path in ipairs(files) do
                local name = tostring(path):match("([^/\\]+)%.json$")
                if name then names[#names + 1] = name end
            end
        end
    else
        for name in pairs(self.memory) do names[#names + 1] = name end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

function ConfigStore:write(name, data)
    local json = HttpService:JSONEncode(data)
    if self.fs then
        local ok = pcall(writefile, CONFIG_DIR .. "/" .. name .. ".json", json)
        return ok
    end
    self.memory[name] = json
    return true
end

function ConfigStore:read(name)
    local json
    if self.fs then
        local ok, res = pcall(readfile, CONFIG_DIR .. "/" .. name .. ".json")
        if ok then json = res end
    else
        json = self.memory[name]
    end
    if not json then return nil end
    local ok, data = pcall(HttpService.JSONDecode, HttpService, json)
    return ok and data or nil
end

function ConfigStore:remove(name)
    if self.fs then
        pcall(function() if delfile then delfile(CONFIG_DIR .. "/" .. name .. ".json") end end)
    else
        self.memory[name] = nil
    end
end

function Sirocco:CaptureConfig()
    local data = {}
    for id, ctrl in pairs(self.flags) do
        if ctrl.serialize and not id:find("^sirocco:menu") then
            local ok, v = pcall(ctrl.serialize)
            if ok then data[id] = v end
        end
    end
    return data
end

function Sirocco:ApplyConfig(data)
    for id, v in pairs(data or {}) do
        local ctrl = self.flags[id]
        if ctrl and ctrl.deserialize then pcall(ctrl.deserialize, v) end
    end
end

function Sirocco:ConfigsTab()
    local win = self
    local store = ConfigStore.new()
    local tab = self:Tab("Configs", "configs")
    local bar = tab:_reserveTop(L.fieldH)
    tab.left.Size = UDim2.new(1, 0, 0, 0)
    tab.right.Visible = false

    local loaded = nil
    local autoSave = false
    local rowsByName = {}
    local rebuild

    local function saveCurrent()
        if loaded then store:write(loaded, win:CaptureConfig()) end
    end
    local saveStamp = 0
    win.onChange = function()
        if not (autoSave and loaded) then return end
        saveStamp = saveStamp + 1
        local mine = saveStamp
        task.delay(0.6, function() if mine == saveStamp then saveCurrent() end end)
    end

    -- toolbar: [Create Config][pasta][Auto-Save]
    local autoW, folderW = 132, L.fieldH
    local function barButton(x, w, name)
        local b = new("TextButton", {
            Name = name, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Position = px(x, 0), Size = px(w, L.fieldH),
            BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill,
        }, bar)
        corner(b, L.fieldR)
        local hv = Follower.new(0, 16, function(v) b.BackgroundTransparency = lerp(TR.fill, TR.fillHot, v) end)
        b.MouseEnter:Connect(function() hv:to(1) end)
        b.MouseLeave:Connect(function() hv:to(0) end)
        return b
    end
    local createW = PAGE_W - autoW - folderW - L.toolbarGap * 2
    local create = barButton(0, createW, "Create")
    textLabel(create, { Text = "Create Config", Kind = "strong", XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
    local folder = barButton(createW + L.toolbarGap, folderW, "Folder")
    if self.assets.configs then
        new("ImageLabel", { BackgroundTransparency = 1, Image = self.assets.configs, ImageColor3 = COL.soft, Size = px(18, 18), Position = px(9, 9) }, folder)
    else
        textLabel(folder, { Text = "F", XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
    end
    self:Tooltip(folder, "Open the configs folder")
    folder.MouseButton1Click:Connect(function()
        self:Notify(store.fs and ("Pasta: workspace/" .. CONFIG_DIR) or "Sem acesso a arquivos neste executor")
    end)

    local auto = barButton(createW + folderW + L.toolbarGap * 2, autoW, "AutoSave")
    local autoSw = newSwitch(auto, 0, (L.fieldH - L.switchH) / 2, function() return win.accent end)
    autoSw.root.AnchorPoint = Vector2.new(1, 0)
    autoSw.root.Position = UDim2.new(1, -8, 0, (L.fieldH - L.switchH) / 2)
    textLabel(auto, { Text = "Auto-Save", Color = COL.soft, Position = px(12, 0), Size = px(80, L.fieldH) })
    local autoOn = Follower.new(0, 16, function(v) autoSw:setOn(v) end)
    self:_accentUser(function() autoSw:paint() end)
    auto.MouseButton1Click:Connect(function()
        autoSave = not autoSave
        autoSw:set(autoSave, 0)
        autoOn:to(autoSave and 1 or 0)
    end)
    self:Tooltip(auto, "Saves every change")

    -- lista
    local function uniqueName(base)
        local names, taken = store:list(), {}
        for _, n in ipairs(names) do taken[n] = true end
        if not taken[base] then return base end
        local i = 2
        while taken[base .. " " .. i] do i = i + 1 end
        return base .. " " .. i
    end

    local emptyText = textLabel(tab.left, { Text = "No configs yet", Color = COL.muted, XAlign = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 120), Name = "Empty" })

    local function buildRow(name, index)
        local row = frame({ Name = name, Size = UDim2.new(1, 0, 0, L.configRowH), BackgroundColor3 = COL.black, BackgroundTransparency = TR.card, LayoutOrder = index }, tab.left)
        corner(row, L.cardR)
        local rs = stroke(row, COL.white, TR.line, 1)
        local label = textLabel(row, { Text = name, Color = COL.soft, Position = px(16, 0), Size = UDim2.new(1, -140, 1, 0) })
        local onF = Follower.new(loaded == name and 1 or 0, 16, function(v)
            row.BackgroundColor3 = mixColor(COL.black, COL.white, v)
            row.BackgroundTransparency = lerp(TR.card, TR.fillHot, v)
            rs.Transparency = lerp(TR.line, TR.edge, v)
            label.TextColor3 = mixColor(COL.soft, COL.text, v)
        end)
        row:SetAttribute("on", 0)
        rowsByName[name] = { frame = row, onF = onF }

        local function iconBtn(xRight, assetKey, fallback, tip)
            local b = new("TextButton", {
                Text = "", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -xRight, 0.5, 0), Size = px(L.rowBtn, L.rowBtn), BackgroundColor3 = COL.white, BackgroundTransparency = 1,
            }, row)
            corner(b, L.fieldR)
            local img
            if assetKey and win.assets[assetKey] then
                img = new("ImageLabel", { BackgroundTransparency = 1, Image = win.assets[assetKey], ImageColor3 = COL.soft, Size = px(16, 16), Position = px(7, 7) }, b)
            else
                img = textLabel(b, { Text = fallback, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Color = COL.soft })
            end
            local hv = Follower.new(0, 16, function(v)
                b.BackgroundTransparency = 1 - (1 - TR.fill) * v
                local c = mixColor(COL.soft, COL.text, v)
                if assetKey and win.assets[assetKey] then img.ImageColor3 = c else img.TextColor3 = c end
            end)
            b.MouseEnter:Connect(function() hv:to(1) end)
            b.MouseLeave:Connect(function() hv:to(0) end)
            if tip then win:Tooltip(b, tip) end
            return b, hv
        end

        local more, moreHv = nil, nil
        more = new("TextButton", { Text = "", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = px(L.rowBtn, L.rowBtn), BackgroundColor3 = COL.white, BackgroundTransparency = 1 }, row)
        corner(more, L.fieldR)
        local dots = {}
        for i = -1, 1 do dots[#dots + 1] = circle(more, COL.soft, 3.6) end
        moreHv = Follower.new(0, 16, function(v)
            more.BackgroundTransparency = 1 - (1 - TR.fill) * v
            for i, d in ipairs(dots) do
                d.Position = px(L.rowBtn / 2 + (5 + v) * (i - 2), L.rowBtn / 2)
                d.BackgroundColor3 = mixColor(COL.soft, COL.text, v)
            end
        end)
        more.MouseEnter:Connect(function() moreHv:to(1) end)
        more.MouseLeave:Connect(function() moreHv:to(0) end)
        win:Tooltip(more, "More")

        local saveB = iconBtn(10 + L.rowBtn + 4, "save", "S", "Save")
        local loadB = iconBtn(10 + (L.rowBtn + 4) * 2, "load", "L", "Load")
        saveB.MouseButton1Click:Connect(function()
            store:write(name, win:CaptureConfig())
            win:Notify("Config salva: " .. name)
        end)
        loadB.MouseButton1Click:Connect(function()
            local data = store:read(name)
            if not data then win:Notify("Falha ao carregar " .. name) return end
            win:ApplyConfig(data)
            loaded = name
            for n, r in pairs(rowsByName) do r.onF:to(n == name and 1 or 0) end
            win:Notify("Config carregada: " .. name)
        end)

        local function startRename()
            label.Visible = false
            local box = new("TextBox", {
                Text = name, BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill, BorderSizePixel = 0,
                Position = px(10, (L.configRowH - L.fieldH) / 2), Size = px(260, L.fieldH), TextColor3 = COL.text, ClearTextOnFocus = false,
                TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5,
            }, row)
            setFont(box, "body")
            corner(box, L.fieldR)
            padding(box, 0, 0, 0, 12)
            box:CaptureFocus()
            box.FocusLost:Connect(function(enter)
                local new_ = box.Text:gsub("[^%w _%-]", ""):gsub("^%s+", ""):gsub("%s+$", "")
                box:Destroy()
                if enter and new_ ~= "" and new_ ~= name then
                    local data = store:read(name) or win:CaptureConfig()
                    store:remove(name)
                    local final = uniqueName(new_)
                    store:write(final, data)
                    if loaded == name then loaded = final end
                    win:Notify("Renomeada para " .. final)
                end
                rebuild()
            end)
        end
        more.MouseButton1Click:Connect(function()
            win:_openRowMenu(more, more, { "Rename", "Duplicate", "Delete" }, function(i)
                if i == 1 then startRename()
                elseif i == 2 then
                    local copy = uniqueName(name .. " copy")
                    store:write(copy, store:read(name) or win:CaptureConfig())
                    win:Notify("Duplicada: " .. copy)
                    rebuild()
                else
                    store:remove(name)
                    if loaded == name then loaded = nil end
                    win:Notify("Removida: " .. name)
                    rebuild()
                end
            end)
        end)
        return row
    end

    rebuild = function()
        for _, r in pairs(rowsByName) do r.frame:Destroy() end
        rowsByName = {}
        tab.cards = {}
        local names = store:list()
        emptyText.Visible = #names == 0
        for i, n in ipairs(names) do
            buildRow(n, i)
            -- registra para a busca
            tab.cards[#tab.cards + 1] = { title = n, rowList = {}, frame = rowsByName[n].frame }
        end
        emptyText.LayoutOrder = 0
    end

    create.MouseButton1Click:Connect(function()
        local name = uniqueName("Config")
        store:write(name, win:CaptureConfig())
        loaded = name
        win:Notify("Config criada: " .. name)
        rebuild()
        for n, r in pairs(rowsByName) do r.onF:snap(n == name and 1 or 0) end
    end)
    rebuild()
    tab.store = store
    return tab
end

--------------------------------------------------------------------------------
-- Camada de compatibilidade com a API do Obsidian: o script chama
-- Library:CreateWindow / AddTab / AddLeftGroupbox / AddToggle ... e tudo vira UI Sirocco.
-- Options[idx] / Toggles[idx] mantem .Value, :SetValue(), :OnChanged() como no Obsidian.
--------------------------------------------------------------------------------
local GROUP_DESC = {
    Bigfoot = "Reach settings", ["Reach Ball"] = "Hitbox on the ball", Visualizer = "Reach hitbox preview", ["Ball ESP"] = "Highlight the ball", ["Ball Trail"] = "Trail behind the ball", ["Ball Predict"] = "Predicted ball trajectory", ["Curve Detector"] = "Ball spin and curve direction",
    Humanoid = "Walk speed", Movement = "Jump and fly", Autoguard = "Follow and predict", Boosters = "Performance",
    ["Auto Leg"] = "Switch foot by ball side", Environment = "World and players", ["Char Skin"] = "Copy a player look", Skybox = "Custom sky and preview",
    Character = "Quick actions", Utility = "Misc tools", Menu = "Interface options",
}

local function keyFromName(n)
    if typeof(n) == "EnumItem" then return n end
    if type(n) ~= "string" or n == "" or n == "None" then return nil end
    local ok, k = pcall(function() return Enum.KeyCode[n] end)
    if ok and k then return k end
    return nil
end

function Sirocco.Obsidian()
    local Library = {
        Options = {}, Toggles = {}, Theme = {}, KeybindFrame = { Visible = false },
        ForceCheckbox = false, ShowToggleFrameInKeybinds = true, ShowCustomCursor = true, NotifySide = "Right",
    }
    -- ScreenGui vazio de proposito: o script recolore "tudo que parece accent" nesse gui e isso brigaria com a Sirocco
    Library.ScreenGui = Instance.new("ScreenGui")
    local win
    local Options, Toggles = Library.Options, Library.Toggles

    local function hook(obj, ctrl, userCb, conv)
        obj._changed = {}
        function obj:OnChanged(fn) table.insert(self._changed, fn) return { Disconnect = function() end } end
        ctrl.callback = function(...)
            local v = conv(...)
            obj.Value = v
            if userCb then
                local ok, err = pcall(userCb, v)
                if not ok then warn("[Sirocco] erro no callback de '" .. tostring(ctrl.flag) .. "': " .. tostring(err)) end
            end
            for _, f in ipairs(obj._changed) do pcall(f, v) end
        end
    end

    local Group = {}
    Group.__index = Group

    local function addKeyPicker(group, idx, ko, toggleObj)
        ko = ko or {}
        if ko.NoUI then
            local stub = { Value = ko.Default or "None", Mode = ko.Mode or "Toggle", Type = "KeyPicker" }
            function stub:SetValue(v) if type(v) == "table" then self.Value, self.Mode = v[1] or self.Value, v[2] or self.Mode else self.Value = v end end
            function stub:GetState() return false end
            function stub:OnChanged() end
            function stub:OnClick() end
            Options[idx] = stub
            return toggleObj or group
        end
        local sync = toggleObj and ko.SyncToggleState and toggleObj.ctrl or nil
        local ctrl = group.card:Keybind(ko.Text or idx, { default = keyFromName(ko.Default), mode = ko.Mode or "Toggle", sync = sync, flag = idx })
        local obj = { Value = ko.Default or "None", Mode = ko.Mode or "Toggle", Type = "KeyPicker", ctrl = ctrl, _clicks = {} }
        hook(obj, ctrl, nil, function(state) return state end)
        local base = ctrl.callback
        ctrl.callback = function(state, key)
            if typeof(key) == "EnumItem" then obj.Value = key.Name end
            base(state)
            for _, f in ipairs(obj._clicks) do pcall(f, state) end
        end
        -- seletor de modo visivel (antes so existia no clique direito da tecla)
        local modeCtrl = group.card:Dropdown("Modo da tecla", { items = { "Hold", "Toggle" }, default = (ko.Mode == "Hold") and 1 or 2, flag = idx .. "_Mode" })
        modeCtrl.callback = function(_, name)
            ctrl:SetMode(name)
            obj.Mode = name
        end
        local origSetMode = ctrl.SetMode
        function ctrl:SetMode(m)
            origSetMode(self, m)
            modeCtrl:Set(m, true)
        end
        function obj:GetState() return ctrl:IsActive() end
        function obj:OnClick(fn) table.insert(self._clicks, fn) end
        function obj:SetValue(v)
            if type(v) == "table" then
                local k = keyFromName(v[1])
                ctrl:Set({ key = k, mode = v[2] }, true)
                self.Value, self.Mode = v[1] or "None", v[2] or self.Mode
            end
        end
        Options[idx] = obj
        return toggleObj or group
    end

    function Group:AddToggle(idx, o)
        o = o or {}
        local ctrl = self.card:Checkbox(o.Text or idx, { default = o.Default == true, flag = idx })
        local row = self.card.rowList[#self.card.rowList]
        local obj = { Value = ctrl:Get(), Type = "Toggle", ctrl = ctrl, group = self, _colors = 0 }
        hook(obj, ctrl, o.Callback, function(v) return v end)
        function obj:SetValue(v) ctrl:Set(v) end
        function obj:AddKeyPicker(kidx, ko) return addKeyPicker(self.group, kidx, ko, self) end
        function obj:AddColorPicker(cidx, co)
            co = co or {}
            local default = co.Default or Color3.new(1, 1, 1)
            local cobj = { Value = default, Transparency = co.Transparency or 0, Type = "ColorPicker" }
            local function onColor(c, a)
                cobj.Value, cobj.Transparency = c, 1 - a
                if co.Callback then
                    local ok, err = pcall(co.Callback, c, 1 - a)
                    if not ok then warn("[Sirocco] erro no callback de '" .. cidx .. "': " .. tostring(err)) end
                end
                for _, f in ipairs(cobj._changed) do pcall(f, c) end
            end
            cobj._changed = {}
            function cobj:OnChanged(fn) table.insert(self._changed, fn) end
            if self._colors == 0 then
                ctrl:AttachColor(default, 1 - cobj.Transparency, onColor)
                function cobj:SetValueRGB(c) ctrl:SetColor(c) onColor(c, ctrl.alpha) end
            else
                -- segunda cor no mesmo toggle: vira uma linha propria com o titulo da cor
                local cc = self.group.card:Color(co.Title or cidx, { default = default, alpha = 1 - cobj.Transparency, flag = cidx })
                cc.callback = function(c, a) onColor(c, a) end
                function cobj:SetValueRGB(c) cc:Set(c) end
            end
            function cobj:SetValue(c) if typeof(c) == "Color3" then self:SetValueRGB(c) end end
            self._colors = self._colors + 1
            Options[cidx] = cobj
            return self
        end
        if o.Tooltip then pcall(function() win:Tooltip(row.frame, o.Tooltip) end) end
        Toggles[idx] = obj
        return obj
    end

    function Group:AddSlider(idx, o)
        o = o or {}
        local decimals = math.min(o.Rounding or 0, 2)
        if (o.Rounding or 0) > 2 then decimals = 0 end
        local ctrl = self.card:Slider(o.Text or idx, {
            min = o.Min or 0, max = o.Max or 100, default = o.Default, step = 10 ^ -decimals, format = "%." .. decimals .. "f", flag = idx,
        })
        local obj = { Value = ctrl:Get(), Type = "Slider", ctrl = ctrl, Min = o.Min, Max = o.Max }
        hook(obj, ctrl, o.Callback, function(v) return v end)
        function obj:SetValue(v) ctrl:Set(v) end
        if o.Tooltip then pcall(function() win:Tooltip(self.card.rowList[#self.card.rowList].frame, o.Tooltip) end) end
        Options[idx] = obj
        return obj
    end

    function Group:AddDropdown(idx, o)
        o = o or {}
        local items = o.Values or {}
        local ctrl = self.card:Dropdown(o.Text or idx, { items = items, default = o.Default or 1, flag = idx })
        local obj = { Value = items[ctrl:Get()], Type = "Dropdown", ctrl = ctrl, Values = items }
        hook(obj, ctrl, o.Callback, function(_, name) return name end)
        function obj:SetValue(v) ctrl:Set(v) end
        function obj:SetValues() end
        Options[idx] = obj
        return obj
    end

    function Group:AddInput(idx, o)
        o = o or {}
        local ctrl = self.card:Input(o.Text or idx, { default = o.Default or "", placeholder = o.Placeholder, numeric = o.Numeric, finished = o.Finished ~= false, flag = idx })
        local obj = { Value = ctrl:Get(), Type = "Input", ctrl = ctrl }
        hook(obj, ctrl, o.Callback, function(v) return v end)
        function obj:SetValue(v) ctrl:Set(v) end
        -- Value acompanha o que esta digitado (mesmo antes de confirmar), o callback continua so no Enter/ao sair do campo
        if ctrl.textbox then
            ctrl.textbox:GetPropertyChangedSignal("Text"):Connect(function() obj.Value = ctrl.textbox.Text end)
        end
        Options[idx] = obj
        return obj
    end

    function Group:AddButton(a, b)
        local o
    if type(a) == "table" then o = a
    elseif type(b) == "table" then o = b            -- AddButton(idx, { Text, Func, DoubleClick })
    else o = { Text = a, Func = b } end
        local text = o.Text or "Button"
        local last = -math.huge
        self.card:Button(text, function()
            if o.DoubleClick then
                if os.clock() - last > 2 then
                    last = os.clock()
                    win:Notify(text .. ": clique de novo para confirmar")
                    return
                end
                last = -math.huge
            end
            if o.Func then o.Func() end
        end)
        return self
    end

    function Group:AddViewport(idx, o)
        o = o or {}
        local ctrl = self.card:Viewport({ height = o.Height or 200, placeholder = o.Placeholder })
        Options[idx] = ctrl
        return ctrl
    end

    function Group:AddDivider() self.card:Divider() return self end

    function Group:AddLabel(text)
        self.card:Label(text)
        local lbl = { group = self }
        function lbl:AddKeyPicker(idx, ko) return addKeyPicker(self.group, idx, ko, nil) end
        function lbl:SetText() end
        return lbl
    end

    function Group:AddImage(idx, o)
        o = o or {}
        local ctrl = self.card:Image({ height = o.Height or 140, image = o.Image, fit = true })
        Options[idx] = ctrl
        return ctrl
    end

    local TabObj = {}
    TabObj.__index = TabObj
    local function newGroup(tab, name, side)
        return setmetatable({ card = tab.tab:Card(name, GROUP_DESC[name] or "", { side = side }) }, Group)
    end
    function TabObj:AddLeftGroupbox(name) return newGroup(self, name, "left") end
    function TabObj:AddRightGroupbox(name) return newGroup(self, name, "right") end

    local Window = {}
    function Window:AddTab(name, icon) return setmetatable({ tab = win:Tab(name, icon) }, TabObj) end
    function Window:Toggle() end
    function Window:SetFooter() end

    function Library:CreateWindow(opts)
        opts = opts or {}
        win = Sirocco.new({ name = string.lower(opts.Title or "sirocco"), accentFrom = math.max(1, math.floor(#(opts.Title or "sirocco") / 2)), menuKey = Enum.KeyCode.RightShift, interfaceName = "Interface" })
        self.Window, self.Sirocco = Window, win
        return Window
    end
    function Library:Notify(o)
        if not win then return end
        if type(o) == "string" then win:Notify(o) return end
        o = o or {}
        win:Notify((o.Title or "") .. ((o.Title and o.Description) and ": " or "") .. (o.Description or ""))
    end
    function Library:SetNotifySide(side) self.NotifySide = side end
    function Library:SetDPIScale(n) if win and tonumber(n) then win:SetScale(tonumber(n) / 100) end end
    function Library:Unload() if win then win:Unload() end end
    return Library
end

return Sirocco
    end)()
    return __siroccoCache
end

local Sirocco = __loadSirocco()

local TCSModule = (function()
	local tcsNotify, tcsMod
local plrs, rs = cloneref(game:GetService("Players")), cloneref(game:GetService("RunService"))
local ws, rep = cloneref(game:GetService("Workspace")), cloneref(game:GetService("ReplicatedStorage"))
local hs, lp = cloneref(game:GetService("HttpService")), plrs.LocalPlayer
local uis = cloneref(game:GetService("UserInputService"))
local tw = cloneref(game:GetService("TweenService"))
local hui = (gethui and gethui()) or lp:WaitForChild("PlayerGui")
local up, flat = Vector3.yAxis, Vector3.new(1, 0, 1)
local cfg = {
	r = { on = false, inf = false, vis = false, a = 0.8, c = Color3.new() },
	b = { on = false, vis = false, a = 0.8, c = Color3.new() },
	g = { dive = false, catch = false, legitdive = false },
	l = { on = false },
	p = { on = false, v = "pc" },
	s = { on = false, r = 7 },
	f = { on = false, legit = false, joy = true },
	a = { on = false, n = "" },
	v = { on = false, c = Color3.new(1, 1, 1) },
	t = { on = false, ms = 100, reach = false, rs = 5 },
	d = { on = false, mv = "chest", dist = 15, cd = 0, reach = false, rs = 5 },
	sp = { on = false },
}
local conns, armConns, limbs, ballSet = {}, {}, {}, {}
local chr, hrp, hum, head, ico
local hands = false
local closestBall, isBall, sync
local bag, tm, held, owner
local press, start, keeper, jumping
local function reportError(e) warn("[TCS] " .. (string.gsub(tostring(e), "^.-:%d+: ", ""))) end
local function randTag() return string.lower(string.sub((string.gsub(hs:GenerateGUID(false), "-", "")), 1, math.random(6, 12))) end
do
	local tsz, traps = Vector3.new(2.5, 2.5, 2.5), {}
	local gid = "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$"
	local function fake(o)
		for k in traps do
			if o:GetAttribute(k) ~= nil then return true end
		end
		return false
	end
	isBall = function(o) return o.Parent ~= nil and o.Size == tsz and not o.Anchored and o:FindFirstChild("Owner") ~= nil and not fake(o) end
	local function addb(o)
		if o.Name ~= "TPS" or not o:IsA("BasePart") then return end
		for k, v in o:GetAttributes() do
			if type(v) == "string" and string.match(k, gid) and string.match(v, gid) then traps[k] = true end
		end
		ballSet[o] = true
	end
	local function watch(o)
		addb(o)
		if not (o:IsA("Folder") or o:IsA("Model")) or o:FindFirstChildOfClass("Humanoid") then return end
		for _, c in o:GetChildren() do addb(c) end
		conns[#conns + 1] = o.ChildAdded:Connect(addb)
	end
	for _, o in ws:GetChildren() do watch(o) end
	conns[#conns + 1] = ws.ChildAdded:Connect(watch)
	local nat, nb = 0
	closestBall = function()
		local now = os.clock()
		if nb and now - nat < 0.1 and nb.Parent and not nb.Anchored then return nb end
		nb, nat = nil, now
		if not hrp then return end
		local pos, best = hrp.Position, math.huge
		for b in ballSet do
			if not b.Parent then
				ballSet[b] = nil
			elseif isBall(b) then
				local d = (b.Position - pos).Magnitude
				if d < best then nb, best = b, d end
			end
		end
		return nb
	end
end
do
	local tmm, tml, tmt = nil, nil, 0
	bag = function() return lp:FindFirstChildOfClass("Backpack") end
	tm = function()
		if tmm and tmm.Parent then return tml end
		local now = os.clock()
		if now < tmt then return tml end
		tmt = now + 0.25
		local bp = bag()
		local m = bp and bp:FindFirstChild("ToolManagement")
		if m ~= tmm then tmm, tml = m, m and require(m) end
		return tml
	end
	held = function() return hands end
	local ocv, oct = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
	owner = function(b)
		local now = os.clock()
		if oct[b] and now - oct[b] < 0.1 then return ocv[b] end
		local o = b:FindFirstChild("Owner")
		local v = o and o.Value
		ocv[b], oct[b] = v, now
		return v
	end
	start = function()
		local st = lp.PlayerGui:FindFirstChild("Start")
		return st, st and st:FindFirstChild("ImageLabel")
	end
	press = function(name)
		local _, il = start()
		local btn = il and il:FindFirstChild(name)
		if btn then firesignal(btn.MouseButton1Down) end
	end
	keeper = function()
		local bp = bag()
		return (bp and bp:FindFirstChild("GK") or chr and chr:FindFirstChild("GK")) ~= nil
	end
	jumping = function()
		local bp = bag()
		local mm = bp and bp:FindFirstChild("Module_Management")
		local j = mm and mm:FindFirstChild("Jumping")
		return j ~= nil and j.Value
	end
end
local reachMod = {}
do
	local run, co, cv, rx, sp, sv = coroutine.running, rep:FindFirstChild("ChangeOwner"), rep:FindFirstChild("ChangeValue"), rep:FindFirstChild("React"), {}, {}
	local real, wr = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
	local oi, onc, orb, orb2, cb
	local tg, lb
	local last, kick, snd, clm, lrx = 0, 0, 0, 0, 0
	local lt, lr = 0, 0
	local tchk, tuse = 0, false
	local mb, mt = nil, 0
	local function hk(on)
		if on == (oi ~= nil) then return end
		if not on then
			hookmetamethod(game, "__index", oi)
			hookmetamethod(game, "__namecall", onc)
			oi, onc = nil, nil
			return
		end
		local idx, nc
		idx = hookmetamethod(game, "__index", newcclosure(function(self, k)
			if k ~= "Position" or not sp[self] or real[run()] or checkcaller() then return idx(self, k) end
			local b = tg
			if b then return b.Position end
			return idx(self, k)
		end))
		nc = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
			local m = getnamecallmethod()
			if m ~= "FireServer" and m ~= "GetPartBoundsInBox" or checkcaller() then return nc(self, ...) end
			if m == "FireServer" then
				if (...) ~= "BallSound" then return nc(self, ...) end
				local now = os.clock()
				if now - snd < 0.35 then return end
				snd = now
				return nc(self, ...)
			end
			local res, b = nc(self, ...), tg
			if not b or #res > 0 then return res end
			local _, _, prm = ...
			if typeof(prm) == "OverlapParams" and table.find(prm.FilterDescendantsInstances, b) then return { b } end
			return res
		end))
		oi, onc = idx, nc
	end
	local function rc(f)
		local function w(...)
			local th = run()
			real[th] = true
			local res = table.pack(pcall(f, ...))
			real[th] = nil
			if not res[1] then error(res[2], 0) end
			return table.unpack(res, 2, res.n)
		end
		wr[w] = true
		return w
	end
	local function wrap(root)
		for _, s in root:GetDescendants() do
			if not s:IsA("LocalScript") then continue end
			local env = getsenv(s)
			local f = type(env) == "table" and rawget(env, "AddPowers")
			if type(f) == "function" and not wr[f] then
				sv[env] = f
				rawset(env, "AddPowers", rc(f))
			end
		end
	end
	local function crv(on)
		for env, f in sv do
			if wr[rawget(env, "AddPowers")] then rawset(env, "AddPowers", f) end
		end
		table.clear(sv)
		cb = nil
		if not on then return end
		cb = bag()
		if cb then wrap(cb) end
		if chr then wrap(chr) end
	end
	local function gap(b)
		local p, best = b.Position, math.huge
		for _, l in limbs do
			local d = (p - l.Position).Magnitude
			if d < best then best = d end
		end
		return best
	end
	-- BodyVelocity de chute de outro jogador (o jogo nomeia a BV com o nome de quem chutou)
	local kcv, kct = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
	local function kickbv(b)
		local now = os.clock()
		if kct[b] and now - kct[b] < 0.05 then return kcv[b] end
		local v
		for _, c in b:GetChildren() do
			if c:IsA("BodyVelocity") and c.Name ~= lp.Name and c.Velocity.Magnitude >= 20 then v = c break end
		end
		kcv[b], kct[b] = v, now
		return v
	end
	-- o ima trabalha no alcance de 3x o Reach Size, com piso de 30 studs
	local function mlim(sz)
		return math.max(sz * 3, 30)
	end
	-- bola "quente": chutada por outro jogador (BV dele), em voo com posse rival, ou presa no ima
	local function mhot(now, b, own)
		if kickbv(b) then return true end
		local s = (b.AssemblyLinearVelocity * flat).Magnitude
		if own ~= lp and s >= 18 then return true end
		return mb == b and now < mt and s >= 8
	end
	local function pick(now, b)
		if lb then b = lb end
		if not b or held() then return end
		if cfg.r.inf then return b end
		-- Reach e Reach Ball ligados juntos: precisa caber nos dois limites (membro-bola e corpo-bola)
		local g = gap(b)
		local far = not (cfg.r.on or cfg.b.on)
		local hot = mhot(now, b, owner(b))
		if cfg.r.on and cfg.r.sz and (b.Position - hrp.Position).Magnitude > (hot and mlim(cfg.r.sz) or cfg.r.sz) then far = true end
		if cfg.b.on and cfg.b.sz and g > (hot and mlim(cfg.b.sz) or cfg.b.sz) then far = true end
		if lb and g <= lr then far = false end
		if far and mb == b then mb, mt = nil, 0 end
		if far or g <= 2 then return end
		return b
	end
	-- vector magnet: adota a BV do chutador, reescreve a velocidade para os pes do jogador e pede a posse
	local function magnet(now, b, own)
		local rk = kickbv(b)
		if own ~= lp or rk then mb, mt = b, now + 0.7 end
		local off = hrp.Position - Vector3.new(0, 1.6, 0) - b.Position
		local d = off.Magnitude
		if d < 1 then return end
		local want = off.Unit * math.clamp(math.max(rk and rk.Velocity.Magnitude or 0, d / 0.2), 25, 95)
		if rk then
			rk.MaxForce = Vector3.new(10000000, 10000000, 10000000)
			rk.Velocity = want
		end
		if isnetworkowner and isnetworkowner(b) then b.AssemblyLinearVelocity = want end
		if own == lp or now - lrx < 0.1 then return end
		lrx, clm = now, now
		if co then pcall(function() co:FireServer(b, "Tackle") end) end
		if cv then pcall(function() cv:FireServer(b) end) end
		if rx then pcall(function() rx:FireServer(b, Vector3.new(15000000, 15000000, 15000000), want) end) end
	end
	-- um visualizador por modo: Reach (centrado no corpo) e Reach Ball (centrado na bola) podem aparecer juntos
	local ppos = setmetatable({}, { __mode = "k" })
	local function paint(p, m, at)
		if not (p and at and m.vis and m.sz) or m.a >= 1 then
			if p and p.Parent then p.Parent = nil end
			return
		end
		local s = m.sz * 2
		if p.Size.X ~= s then p.Size = Vector3.one * s end
		if p.Transparency ~= m.a then p.Transparency = m.a end
		if p.Color ~= m.c then
			p.Color = m.c
			local o = p:FindFirstChildOfClass("SelectionBox")
			if o then o.Color3 = m.c end
		end
		local pos = at.Position
		if ppos[p] ~= pos then
			ppos[p] = pos
			p.CFrame = CFrame.new(pos)
		end
		if not p.Parent then p.Parent = ws.CurrentCamera end
	end
	local function draw(b)
		paint(orb, cfg.r, cfg.r.on and hrp or nil)
		paint(orb2, cfg.b, cfg.b.on and (b or hrp) or nil)
	end
	function reachMod.lend(b, till, r)
		if lb ~= b then lt = 0 end
		lb, lt, lr = b, math.max(lt, till), r
	end
	function reachMod.update(now, b)
		if orb then draw(b) end
		if lb and (now > lt or not lb.Parent or held()) then lb = nil end
		if mb and (now > mt or not mb.Parent or held()) then mb, mt = nil, 0 end
		tg = (cfg.r.on or cfg.r.inf or cfg.b.on or lb) and pick(now, b) or nil
		if not tg then return hk(false) end
		local ron = cfg.r.on or cfg.r.inf or cfg.b.on
		local own = owner(tg)
		local bv = tg:FindFirstChild(lp.Name)
		local mine = bv ~= nil and bv:IsA("BodyVelocity") and bv.Velocity.Magnitude >= 45
		if mine then
			kick = now
			if mb == tg then mb, mt = nil, 0 end
		elseif ron and (kickbv(tg) or mhot(now, tg, own)) then
			magnet(now, tg, own)
		elseif (own == nil or (ron and own ~= lp)) and co and now - clm > 0.1 then
			clm = now
			pcall(function() co:FireServer(tg, "Tackle") end)
		end
		local t = tm()
		if not t then return hk(false) end
		if now - tchk >= 0.05 then
			tchk = now
			tuse = t.GetUsing() and true or false
			if tuse and bag() ~= cb then crv(true) end
		end
		if not tuse then return hk(false) end
		hk(true)
		if now - last < 0.03 or now - kick < 0.6 then return end
		last = now
		for _, p in limbs do
			firetouchinterest(p, tg, 0)
			firetouchinterest(p, tg, 1)
		end
	end
	function reachMod.stop()
		tg, lb, mb, mt = nil, nil, nil, 0
		hk(false)
		crv(false)
	end
	local function newOrb()
		local p = Instance.new("Part")
		-- visualizador quadrado igual ao do EMF: caixa (Block) de vidro ForceField + contorno fino (SelectionBox)
		p.Name, p.Shape, p.Material = randTag(), Enum.PartType.Block, Enum.Material.ForceField
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = true, false, false, false, false, true
		local o = Instance.new("SelectionBox")
		o.Name = p.Name
		o.Color3 = Color3.new(1, 1, 1)
		o.LineThickness, o.SurfaceTransparency, o.Transparency = 0.025, 1, 0.15
		o.Adornee = p
		o.Parent = p
		return p
	end
	function reachMod.refresh()
		local on = cfg.r.on or cfg.r.inf or cfg.b.on
		if on and not orb then
			orb, orb2 = newOrb(), newOrb()
		elseif not on and orb then
			orb:Destroy()
			orb = nil
			if orb2 then orb2:Destroy() orb2 = nil end
			reachMod.stop()
		end
	end
	function reachMod.attach()
		tg, cb = nil, nil
		table.clear(sp)
		if hrp then sp[hrp] = true end
		for _, p in limbs do sp[p] = true end
	end
end
local goalGeom = {}
do
	local at, done, list, map = -9, false, nil, nil
	local op, rp = OverlapParams.new(), RaycastParams.new()
	op.FilterType, op.MaxParts = Enum.RaycastFilterType.Exclude, 300
	rp.FilterType, rp.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	local function aabb(p)
		local cf, s = p.CFrame, p.Size
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local e = Vector3.new(
			math.abs(r.X * s.X) + math.abs(u.X * s.Y) + math.abs(l.X * s.Z),
			math.abs(r.Y * s.X) + math.abs(u.Y * s.Y) + math.abs(l.Y * s.Z),
			math.abs(r.Z * s.X) + math.abs(u.Z * s.Y) + math.abs(l.Z * s.Z)
		) / 2
		return p.Position - e, p.Position + e
	end
	local function net(m, stad, anc, ap)
		local lo, hi
		for _, p in ws:GetPartBoundsInBox(CFrame.new(ap), Vector3.one * 50, op) do
			if p == anc or not p.CanCollide or p.Name == "TPS" or (p.Position - ap).Magnitude > 25 then continue end
			if not (p:IsDescendantOf(m) or stad and p:IsDescendantOf(stad)) then continue end
			local l, h = aabb(p)
			local e = h - l
			if e.X > 60 or e.Y > 60 or e.Z > 60 then continue end
			lo, hi = lo and lo:Min(l) or l, hi and hi:Max(h) or h
		end
		return lo, hi
	end
	local function mouth(lo, hi, mid, skip)
		local c = (lo + hi) / 2
		local n, line, hw
		if math.abs(mid.X - c.X) > math.abs(mid.Z - c.Z) then
			local s = c.X > mid.X and 1 or -1
			n, line, hw = Vector3.new(s, 0, 0), Vector3.new(s > 0 and lo.X or hi.X, lo.Y, c.Z), (hi.Z - lo.Z) / 2
		else
			local s = c.Z > mid.Z and 1 or -1
			n, line, hw = Vector3.new(0, 0, s), Vector3.new(c.X, lo.Y, s > 0 and lo.Z or hi.Z), (hi.X - lo.X) / 2
		end
		rp.FilterDescendantsInstances = skip
		local hit = ws:Raycast(line - n * 4 + Vector3.new(0, 12, 0), Vector3.new(0, -30, 0), rp)
		return { c = line, n = n, r = n:Cross(up), hw = hw, top = hi.Y, floor = hit and hit.Position.Y or lo.Y }
	end
	local function cmap()
		local v = rep:FindFirstChild("WorkspaceStadiumMap")
		return v and ws:FindFirstChild("WorkspaceStadiumMap" .. v.Value) or ws:FindFirstChild("WorkspaceStadiumMap")
	end
	local function piv(o) return o:IsA("Model") and o:GetPivot().Position or o.Position end
	local function build()
		local m = cmap()
		map, list, done = m, nil, false
		if not m then return end
		local a, b = m:FindFirstChild("Goal1"), m:FindFirstChild("Goal2")
		if not (a and b) then a, b = m:FindFirstChild("Team1"), m:FindFirstChild("Team2") end
		if not (a and b) then return end
		local skip = { ws.CurrentCamera, ws:FindFirstChild("WorkspaceCharacters") }
		op.FilterDescendantsInstances = skip
		local stad = ws:FindFirstChild("WorkspaceStadiumFolder")
		local pa, pb = piv(a), piv(b)
		local alo, ahi = net(m, stad, a, pa)
		local blo, bhi = net(m, stad, b, pb)
		if not (alo and blo) then return end
		local mid = (pa + pb) / 2
		list, done = { mouth(alo, ahi, mid, skip), mouth(blo, bhi, mid, skip) }, true
	end
	function goalGeom.both()
		local now = os.clock()
		if now - at > 2 then
			at = now
			if not done or cmap() ~= map then build() end
		end
		return list
	end
	function goalGeom.pick(pos)
		local now = os.clock()
		if now - at > 2 then
			at = now
			if not done or cmap() ~= map then build() end
		end
		if not list then return end
		local bd, best = 75
		for _, g in list do
			local d = (pos - g.c).Magnitude
			if d < bd then best, bd = g, d end
		end
		return best
	end
end
local keeperMod = {}
do
	local k = {
		mid = 0.3, depth = 2.6, slide = 0.12, front = 8.5, lane = 1.65, lowy = 0.26, highup = 3.1, highvy = 3.5,
		airvy = 2.25, lift = 0.3, jv = 53.5, jg = 98.1, creach = 3.4, clead = 0.12, startup = 1 / 60,
	}
	local nrm, cls = { speed = 33, dur = 0.75, lag = 0 }, { speed = 31, dur = 0.5, lag = 0.05 }
	local pose = { 0, -3.1, 2.1, 0.3, -3.3, 2.1, 0.45, -2.9, 3, 0.6, -2.2, 2.8 }
	local drag = math.exp(-0.115 / 60)
	local mvs = {
		BodyVelocity = true, BodyAngularVelocity = true, BodyThrust = true, BodyPosition = true,
		LinearVelocity = true, AngularVelocity = true, VectorForce = true,
	}
	local pt, px, py = table.create(130, 0), table.create(130, 0), table.create(130, 0)
	local pz, qy = table.create(130, 0), table.create(130, 0)
	local sm = { n = 0, on = false }
	local fl = { hold = 0, ay = 0, cap = 0, lat = 0, fade = 0, unsure = false, guess = false }
	local st = { rx = 0, rz = 0, lx = 0, lz = 0, h2 = 0, air = false, jump = false, cls = false, spec = nrm }
	local pk = { n = 0, jump = false, tau = 0, score = 0 }
	local bs = { n = 0, jump = false, tau = 0, te = 0, i = 0 }
	local trk, born = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
	local busy, free, last = 0, 0, 0
	local lastPress, lastPressBtn = 0, ""
	local diveLock, diving = 0, false
	local cc, cg, cbusy, cw = {}, 0, false, nil
	local function grav(b)
		for _, c in b:GetChildren() do
			if c:IsA("BodyForce") and c.Name ~= "Curve" then return ws.Gravity - c.Force.Y / b:GetMass() end
		end
		return ws.Gravity
	end
	local function lsq(s, now, span, from, least)
		local n, sumt, sumv = 0, 0, Vector3.zero
		for j = 1, s.n do
			local i = (s.i - j) % 12 + 1
			local t = s.t[i]
			if t < from or now - t > span then break end
			n += 1
			sumt += t
			sumv += s.v[i]
		end
		if n < least then return end
		local mt, mv = sumt / n, sumv / n
		local num, den = Vector3.zero, 0
		for j = 1, n do
			local i = (s.i - j) % 12 + 1
			local d = s.t[i] - mt
			num += (s.v[i] - mv) * d
			den += d * d
		end
		if den < 1e-4 then return end
		return num / den
	end
	local function track(b, now)
		local v = b.AssemblyLinearVelocity
		local s = trk[b]
		if not s then
			s = {
				t = table.create(12, 0), v = table.create(12, Vector3.zero), n = 0, i = 0,
				kick = v.Magnitude > 15 and now - 1 / 60 or -9, seg = now, lt = now, lv = v,
				spin = 0, g = grav(b), gat = now,
			}
			trk[b] = s
		end
		local dt = now - s.lt
		if dt < 0.004 then return s end
		local guess = s.acc and s.lv + s.acc * dt or s.lv
		if dt > 0.1 then
			s.kick, s.spin, s.seg, s.n = v.Magnitude > 15 and now - 1 / 60 or -9, 0, now, 0
		elseif (v - guess).Magnitude > 12 + 60 * dt then
			local pv = s.lv
			if not (pv.Y < -4 and v.Y > 0 and (v * flat).Magnitude <= (pv * flat).Magnitude + 2) then s.kick, s.spin = now, 0 end
			s.seg, s.n = now, 0
		elseif s.seg < s.kick + 0.31 and now - s.kick >= 0.31 then
			s.seg = s.kick + 0.31
		end
		s.i = s.i % 12 + 1
		s.t[s.i], s.v[s.i] = now, v
		s.n = math.min(s.n + 1, 12)
		s.lt, s.lv = now, v
		if now - s.kick < 0.45 then
			local w = b.AssemblyAngularVelocity.Y
			if math.abs(w) > math.abs(s.spin) then s.spin = w end
		end
		if now - s.gat > 1 then s.g, s.gat = grav(b), now end
		s.acc, s.lift = lsq(s, now, 0.15, s.seg, 3), lsq(s, now, 0.07, math.max(s.seg, s.kick + 0.008), 2)
		return s
	end
	local function flight(b, s, now, v)
		local sp, age = (v * flat).Magnitude, now - s.kick
		fl.hold, fl.ay, fl.cap, fl.lat, fl.fade, fl.unsure, fl.guess, fl.bv = 0, 0, v.Y, 0, 0, false, false, nil
		local bv = b:FindFirstChildOfClass("BodyVelocity")
		if bv then
			born[bv] = born[bv] or now
			fl.hold, fl.bv = math.max(0.31 - (now - born[bv]), 0), bv
		elseif age < 0.31 then
			local a = s.lift
			fl.hold = (a and a.Y < -40) and 0 or 0.31 - age
			if not a then
				fl.unsure = true
			else
				fl.ay, fl.cap = a.Y, a.Y > 1 and math.max(v.Y, sp * 0.38) or v.Y
			end
		end
		if sp < 5 then return end
		local a = s.acc
		if fl.hold <= 0 and a and now - s.seg > 0.05 then
			local lat = a:Dot(v:Cross(up).Unit)
			if math.abs(lat) > 4 then fl.lat, fl.fade = lat, 40 end
		elseif math.abs(s.spin) > 20 and age < 1.5 then
			local f, m = s.spin > 0 and 2.5 or -3, b:GetMass()
			fl.lat = f * math.max(sp / 0.94 - 35 * math.max(age, 0.31), 0) / m
			fl.fade, fl.guess = math.abs(f) * 35 / m, true
		end
	end
	local function sim(b, s, now, floor, m, maxn, alt)
		local pos, vel = b.Position, b.AssemblyLinearVelocity
		flight(b, s, now, vel)
		local dt, gv = 1 / 60, Vector3.new(0, s.g, 0)
		local hold, lat, fade, bv = fl.hold, fl.lat, fl.fade, fl.bv
		local capy = alt and vel.Y or fl.cap
		local cap, hv
		if bv then
			local f, mass = bv.MaxForce, b:GetMass()
			cap, hv = Vector3.new(math.abs(f.X), math.abs(f.Y), math.abs(f.Z)) / mass, bv.Velocity
		end
		local d0, t = m and (pos - m.c):Dot(m.n), 0
		if not alt then sm.n, sm.on = 0, false end
		for i = 1, maxn do
			t += dt
			local nv
			if t <= hold then
				if hv then
					local need = (hv - vel) / dt + gv
					nv = vel + (Vector3.new(
						math.clamp(need.X, -cap.X, cap.X),
						math.clamp(need.Y, -cap.Y, cap.Y),
						math.clamp(need.Z, -cap.Z, cap.Z)
					) - gv) * dt
				else
					local vy = vel.Y
					if fl.ay > 0 and vy < capy then
						vy = math.min(vy + fl.ay * dt, capy)
					elseif fl.ay < 0 then
						vy += fl.ay * dt
					end
					nv = Vector3.new(vel.X, vy, vel.Z)
				end
			else
				local acc = -gv
				if lat ~= 0 then
					local side = vel:Cross(up)
					if side.Magnitude > 1e-3 then acc += side.Unit * lat end
					local drop = fade * dt
					lat = math.abs(lat) <= drop and 0 or lat - drop * math.sign(lat)
				end
				nv = vel + acc * dt
				if pos.Y <= floor + 0.05 then
					local h = math.sqrt(nv.X * nv.X + nv.Z * nv.Z)
					if h > 1e-3 then
						local f = math.max(h - (h > 24 and 31 or math.min(0.8 * h, 12)) * dt, 0) / h
						nv = Vector3.new(nv.X * f, nv.Y, nv.Z * f)
					end
				else
					nv = Vector3.new(nv.X * drag, nv.Y, nv.Z * drag)
				end
			end
			pos += (vel + nv) * (dt / 2)
			vel = nv
			if pos.Y < floor and vel.Y < 0 then
				local vy, f = -vel.Y * 0.61, math.max(1 + 0.009 * vel.Y, 0)
				pos = Vector3.new(pos.X, floor, pos.Z)
				vel = vy < 2 and Vector3.new(vel.X, 0, vel.Z) or Vector3.new(vel.X * f, vy, vel.Z * f)
			end
			if alt then
				qy[i] = pos.Y
				if i >= alt then return end
				continue
			end
			sm.n = i
			pt[i], px[i], py[i], pz[i] = t, pos.X, pos.Y, pos.Z
			if m then
				local d1 = (pos - m.c):Dot(m.n)
				if d0 < 0 and d1 >= 0 then
					local wide, high = bv and 0.7 or 0.9, bv and 0.4 or 0.65
					sm.on = math.abs((pos - m.c):Dot(m.r)) <= m.hw + wide and pos.Y <= m.top + high
					return
				end
				d0 = d1
			end
		end
	end
	local function line(b, m)
		local v = b.AssemblyLinearVelocity
		local vin = v:Dot(m.n)
		if vin >= 0.5 * (v * flat).Magnitude then return true end
		local off = b.Position - m.c
		return math.abs(off:Dot(m.r) - v:Dot(m.r) * off:Dot(m.n) / vin) <= m.hw + 0.8
	end
	local function yj(t) return math.max(k.jv * t - k.jg * t * t, 0) end
	local function fit(h, lo, hi) return math.min(h - lo, hi - h, st.h2 - lo, hi - st.h2) end
	local function body(r, tau)
		for i = 4, #pose, 3 do
			if tau <= pose[i] then
				local a = math.max(tau - pose[i - 3], 0) / (pose[i] - pose[i - 3])
				return r + pose[i - 2] + (pose[i + 1] - pose[i - 2]) * a, r + pose[i - 1] + (pose[i + 2] - pose[i - 1]) * a
			end
		end
		return r + pose[#pose - 1], r + pose[#pose]
	end
	local function low(tau, front)
		local r = k.lowy
		if st.cls and not front then
			local f = math.max(tau - 0.05, 0)
			r = math.max(2.5 - k.jg * f * f, -2)
		elseif st.air then
			r = (front and 0 or -3) + 1.5 * tau
		end
		return body(r, tau)
	end
	local function high(tau, base, tj)
		if st.cls and base > 0 then
			return body(math.max(base + 0.4 + (k.jv - 2 * k.jg * tj + 7.2) * tau - 93.75 * tau * tau, -2), tau)
		end
		if st.cls then
			local f = math.max(tau - 0.07, 0)
			return body(math.max(7.5 - k.jg * f * f, -2), tau)
		end
		if base > 0 then return body(base + k.lift + k.airvy * tau, tau) end
		if st.air then return body(k.airvy * tau, tau) end
		return body(k.highup + k.highvy * tau, tau)
	end
	local function try(btn, n, jump, tau, margin, cost, axis)
		if margin < -0.55 then return end
		local score = math.min(margin, 1) - cost
		if pk.btn and score <= pk.score then return end
		pk.btn, pk.n, pk.jump, pk.tau, pk.score, pk.axis = btn, n, jump, tau, score, axis
	end
	local function jcatch(te, h)
		local most, bt = -math.huge
		for tj = 0.1, 0.5, 0.04 do
			if tj > te then break end
			local y = yj(tj)
			local f = fit(h, y - 0.2, y + 3.9)
			if f > most then most, bt = f, tj end
		end
		if bt then try("High Catch", bt, true, math.max(bt - 0.2, 0), most, 0.4, nil) end
	end
	local function jdive(te, h, n, btn, axis, deep)
		for tj = 0.06, 0.27, 0.03 do
			for e = -k.slide, k.slide + 0.001, k.slide do
				local after = n + e
				if after >= 0 and tj + after <= te and after <= st.spec.dur + 0.05 then
					local lo, hi = high(after, yj(tj), tj)
					try(btn, tj + after, true, tj, math.min(fit(h, lo, hi), deep), 0.45 + 2 * math.abs(e), axis)
				end
			end
		end
	end
	local function opts(te, along, ahead, h)
		pk.btn = nil
		local spec = st.spec
		if math.sqrt(along * along + ahead * ahead) <= k.creach then
			local n = k.startup + k.clead
			if te >= n and te <= 0.65 then
				try("Low Catch", n, false, 0, fit(h, -3.6, 1.5), 0, nil)
				try("High Catch", n, false, 0, fit(h, -0.4, 4.2), 0.02, nil)
			end
			if st.jump and not st.cls and h > 3 then jcatch(te, h) end
		end
		if math.abs(along) <= k.lane and ahead > -1.2 and ahead <= k.front then
			local n = math.max(ahead - k.mid, 0) / nrm.speed
			if n <= te and n <= nrm.dur then
				local lo, hi = low(n, true)
				try("GK H", n, false, 0, fit(h, lo, hi), 0.12, "look")
			end
		end
		local side = math.abs(along)
		if math.abs(ahead) > k.depth or side < 0.85 then return end
		local n = spec.lag + math.max(side - k.mid, 0) / spec.speed
		if n > spec.dur then return end
		local left, deep = along < 0, k.depth - math.abs(ahead)
		local axis = left and "left" or "right"
		local lb, hb = left and "GK Z" or "GK C", left and "GK Z2" or "GK C2"
		for e = -k.slide, k.slide + 0.001, k.slide / 2 do
			local tau = math.max(n + e - 0.03, 0)
			if tau <= te then
				local lo, hi = low(tau)
				try(lb, tau, false, 0, math.min(fit(h, lo, hi), deep), 0.1 + 2 * math.abs(e), axis)
				lo, hi = high(tau, 0)
				try(hb, tau, false, 0, math.min(fit(h, lo, hi), deep), 0.25 + 2 * math.abs(e), axis)
			end
		end
		if st.jump and h > 3.8 then jdive(te, h, n, hb, axis, deep) end
	end
	local function cut(b, upto)
		local own = owner(b)
		for _, p in plrs:GetPlayers() do
			if p == lp or p == own then continue end
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			if not r then continue end
			local rp = r.Position
			for i = 2, upto - 1, 2 do
				local dx, dz = px[i] - rp.X, pz[i] - rp.Z
				if dx * dx + dz * dz <= 12.25 then
					local dy = py[i] - rp.Y
					if dy >= -2.5 and dy <= 7 then return true end
				end
			end
		end
		return false
	end
	local function camon(n)
		if n and n ~= cg then return end
		for _, c in cc do c:Enable() end
		table.clear(cc)
		if cw then
			cw:Disconnect()
			cw = nil
		end
	end
	local function camoff()
		camon()
		cg += 1
		for _, c in getconnections(rs.RenderStepped) do
			local f = c.Function
			if type(f) == "function" and not isexecutorclosure(f) and string.find(debug.info(f, "s"), ".Backpack.GK.", 1, true) then
				c:Disable()
				cc[#cc + 1] = c
			end
		end
		local cam, h = ws.CurrentCamera, hum
		cw = cam:GetPropertyChangedSignal("CameraSubject"):Connect(function()
			local s = cam.CameraSubject
			if s ~= h and s and chr and s:IsDescendantOf(chr) then cam.CameraSubject = h end
		end)
		return cg
	end
	local function touchSweep(reach)
		local b = closestBall()
		if not (b and b.Parent and hrp) then return end
		if (b.Position - hrp.Position).Magnitude > reach then return end
		for _, p in limbs do
			if p and p.Parent then
				firetouchinterest(p, b, 0)
				firetouchinterest(p, b, 1)
			end
		end
	end
	local function go(btn, jump, tau, axis)
		busy = os.clock() + 0.9 + tau
		task.spawn(function()
			if jump and hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
			if tau > 0 then
				local t0 = os.clock()
				repeat rs.Heartbeat:Wait() until os.clock() - t0 >= tau - 1 / 120
			end
			local r = hrp
			if not (r and hum and cfg.g.dive) or held() then return end
			local seen = {}
			for _, o in r:GetChildren() do
				if o:IsA("BodyVelocity") then seen[o] = true end
			end
			local t = tm()
			if cfg.g.catch and t then
				t.CatchTheBall()
				touchSweep(cfg.g.cr or 7)
				task.delay(0.15, function()
					if cfg.g.catch and t then t.CatchTheBall() end
					touchSweep(cfg.g.cr or 7)
				end)
				task.delay(0.35, function()
					if cfg.g.catch and t then t.CatchTheBall() end
					touchSweep(cfg.g.cr or 7)
				end)
			end
			task.delay(1.9, camon, camoff())
			press(btn)
			if not axis then return end
			for _ = 1, 4 do
				touchSweep(cfg.g.cr or 7)
				for _, o in r:GetChildren() do
					if o:IsA("BodyVelocity") and not seen[o] then return end
				end
				rs.Heartbeat:Wait()
			end
			busy = os.clock() + 0.15
		end)
	end
	local function legitFlash(btn, isJump)
		if not btn then return end
		local oldBg = btn.BackgroundTransparency
		local oldImg = btn:IsA("ImageButton") and btn.ImageTransparency or nil
		local oldCol = btn.BackgroundColor3
		local oldClip = btn.ClipsDescendants
		for _, ch in btn:GetChildren() do
			if ch.Name == "tcsPress" and ch:IsA("UIScale") then ch:Destroy() end
		end
		local flash = btn:FindFirstChild("tcsFlash")
		if not flash then
			flash = Instance.new("Frame")
			flash.Name = "tcsFlash"
			flash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			flash.BorderSizePixel = 0
			flash.AnchorPoint = Vector2.new(0, 0)
			flash.Position = UDim2.fromScale(0, 0)
			flash.Size = UDim2.fromScale(1, 1)
			flash.ZIndex = (btn.ZIndex or 1) + 10
			flash.BackgroundTransparency = 1
			flash.Active = false
			flash.Parent = btn
			local c = Instance.new("UICorner")
			local corner = btn:FindFirstChildOfClass("UICorner")
			c.CornerRadius = corner and corner.CornerRadius or (isJump and UDim.new(1, 0) or UDim.new(0, 8))
			c.Parent = flash
		end
		btn.ClipsDescendants = true
		flash.Position = UDim2.fromScale(0, 0)
		flash.Size = UDim2.fromScale(1, 1)
		flash.BackgroundTransparency = 0.68
		flash.Visible = true
		if btn:IsA("GuiObject") then
			btn.BackgroundTransparency = math.clamp(oldBg * 0.85, 0, 1)
		end
		if oldImg ~= nil then
			btn.ImageTransparency = math.clamp(oldImg + 0.05, 0, 1)
		end
		pcall(function()
			firesignal(btn.MouseButton1Down)
			if btn.Activated then firesignal(btn.Activated) end
			task.defer(function()
				pcall(function() firesignal(btn.MouseButton1Up) end)
			end)
		end)
		task.delay(0.08, function()
			if flash and flash.Parent then
				flash.BackgroundTransparency = 0.88
			end
		end)
		task.delay(0.14, function()
			if flash and flash.Parent then
				flash.BackgroundTransparency = 1
				flash.Visible = false
			end
			if btn and btn.Parent then
				btn.BackgroundTransparency = oldBg
				btn.BackgroundColor3 = oldCol
				btn.ClipsDescendants = oldClip
				if oldImg ~= nil then btn.ImageTransparency = oldImg end
			end
		end)
	end
	local function legitPress(name)
		local _, il = start()
		local btn = il and il:FindFirstChild(name)
		if btn then legitFlash(btn, false) end
	end
	local function legitJump()
		local pg = lp:FindFirstChildOfClass("PlayerGui")
		if not pg then return end
		local candidates = {}
		local function collect(root)
			if not root then return end
			for _, d in root:GetDescendants() do
				if d:IsA("GuiButton") or d:IsA("ImageButton") or d:IsA("TextButton") then
					local n = string.lower(d.Name)
					if n == "jumpbutton" or n == "jump" or n == "pulo" or string.find(n, "jump", 1, true) then
						candidates[#candidates + 1] = d
					end
				end
			end
		end
		collect(pg:FindFirstChild("TouchGui"))
		collect(pg:FindFirstChild("Start"))
		local _, il = start()
		if il then
			for _, name in ipairs({ "Jump", "JumpButton", "Pulo", "Pular" }) do
				local b = il:FindFirstChild(name)
				if b then candidates[#candidates + 1] = b end
			end
		end
		legitFlash(candidates[1], true)
	end
	local function legitTap(btn, force)
		local now = os.clock()
		if not force then
			if now - lastPress < 0.7 then return false end
			if btn == lastPressBtn and now - lastPress < 1.4 then return false end
			if math.random() > 0.8 then return false end
		end
		lastPress, lastPressBtn = now, btn
		legitPress(btn)
		return true
	end
	local function goLegit(btn, jump, tau, axis)
		local now = os.clock()
		if diving or now < diveLock then return end
		diving = true
		busy = now + 2.6 + tau
		diveLock = now + 2.8 + tau
		task.spawn(function()
			if jump and hum then
				legitJump()
			end
			if tau > 0 then
				local t0 = os.clock()
				repeat rs.Heartbeat:Wait() until os.clock() - t0 >= tau - 1 / 120
			end
			local r = hrp
			if not (r and hum and cfg.g.legitdive) or held() then
				diving = false
				return
			end
			local t = tm()
			if cfg.g.catch and t then
				t.CatchTheBall()
				touchSweep(cfg.g.cr or 7)
				task.delay(0.15, function()
					if cfg.g.catch and t then t.CatchTheBall() end
					touchSweep(cfg.g.cr or 7)
				end)
				task.delay(0.35, function()
					if cfg.g.catch and t then t.CatchTheBall() end
					touchSweep(cfg.g.cr or 7)
				end)
			end
			legitTap(btn, true)
			local tEnd = os.clock() + 2.4
			while os.clock() < tEnd do
				if cfg.g.catch then touchSweep(cfg.g.cr or 7) end
				rs.Heartbeat:Wait()
			end
			busy = math.max(busy, os.clock() + 0.35)
			diveLock = math.max(diveLock, os.clock() + 0.45)
			diving = false
		end)
	end
	local function frame()
		local cf = hrp.CFrame
		local rv, lv = (cf.RightVector * flat).Unit, (cf.LookVector * flat).Unit
		local cgk = rep:FindFirstChild("ClassicGK")
		local grounded = hum.FloorMaterial ~= Enum.Material.Air
		st.rx, st.rz, st.lx, st.lz = rv.X, rv.Z, lv.X, lv.Z
		st.cls = cgk ~= nil and cgk.Value
		st.spec, st.air = st.cls and cls or nrm, not grounded
		st.jump = grounded and hum.JumpPower >= 30
		return grounded or jumping()
	end
	local function threat(m, now)
		local hit, be
		for o in ballSet do
			local v = o.AssemblyLinearVelocity
			if not o.Parent or v.Magnitude < 1 then continue end
			track(o, now)
			local into = v:Dot(m.n)
			if into < 6 then continue end
			local d = -(o.Position - m.c):Dot(m.n)
			if d < -1 or d > 110 then continue end
			local eta = d / into
			if eta > 1.7 or (be and eta >= be) or not isBall(o) or owner(o) == lp then continue end
			hit, be = o, eta
		end
		return hit
	end
	local function effort(r0, gap, isLegit)
		local bsh, bw, bi = 7.5, 0
		local spec = st.spec
		for i = 1, sm.n do
			local te = pt[i]
			if te > spec.dur then continue end
			local fx, fz = px[i] - r0.X, pz[i] - r0.Z
			if math.abs(fx * st.lx + fz * st.lz) > k.depth + 1.2 then continue end
			local need = math.max(math.abs(fx * st.rx + fz * st.rz) - k.mid, 0)
			local short = math.max(need - spec.speed * (te - spec.lag + k.slide), 0)
			if short < bsh then bi, bsh, bw = i, short, te - spec.lag - need / spec.speed end
		end
		if not bi or bsh <= 0 and bw > gap + 0.04 then return end
		local left = (px[bi] - r0.X) * st.rx + (pz[bi] - r0.Z) * st.rz < 0
		local _, hi = low(pt[bi])
		local lowb = py[bi] - r0.Y <= hi + 0.5
		local btn = left and (lowb and "GK Z" or "GK Z2") or (lowb and "GK C" or "GK C2")
		local axis = left and "left" or "right"
		if isLegit then
			goLegit(btn, false, 0, axis)
		else
			go(btn, false, 0, axis)
		end
	end
	local function runDive(now, isLegit)
		local gap = math.clamp(now - last, 1 / 240, 0.05)
		last = now
		if isLegit and (diving or now < diveLock) then return end
		if now < busy or held() or hum.Health <= 0 then return end
		local m = goalGeom.pick(hrp.Position)
		if not m then return end
		local b = threat(m, now)
		if not b or not keeper() then return end
		local t = tm()
		if not t or t.GetUsing() or not frame() then return end
		local s, floor = trk[b], m.floor + 1.25
		sim(b, s, now, floor, m, 110)
		if not sm.on or fl.unsure or fl.guess and not line(b, m) then return end
		local alt = not fl.bv and fl.hold > 0 and fl.ay > 0
		if alt then sim(b, s, now, floor, m, 110, sm.n) end
		local r0 = hrp.Position
		local top, first = -math.huge
		bs.btn = nil
		for i = 1, sm.n do
			local te = pt[i]
			local fx, fz = px[i] - r0.X, pz[i] - r0.Z
			local h = py[i] - r0.Y
			st.h2 = alt and qy[i] - r0.Y or h
			opts(te, fx * st.rx + fz * st.rz, fx * st.lx + fz * st.lz, h)
			if pk.btn then
				first = first or te
				local score = pk.score - 0.5 * (te - first)
				if score > top then
					top = score
					bs.btn, bs.n, bs.jump, bs.tau, bs.axis, bs.te, bs.i = pk.btn, pk.n, pk.jump, pk.tau, pk.axis, te, i
				end
			end
		end
		if not bs.btn then return effort(r0, gap, isLegit) end
		if bs.te - bs.n > gap + 0.04 or cut(b, bs.i) then return end
		if isLegit then
			goLegit(bs.btn, bs.jump, bs.tau, bs.axis)
		else
			go(bs.btn, bs.jump, bs.tau, bs.axis)
		end
	end
	function keeperMod.dive(now)
		runDive(now, false)
	end
	function keeperMod.legitdive(now)
		runDive(now, true)
	end
	local function posed()
		local torso = chr and chr:FindFirstChild("Torso")
		if not torso then return false end
		for _, w in torso:GetChildren() do
			if w:IsA("Weld") and w.Part1 and string.find(w.Part1.Name, "Arm", 1, true) then return true end
		end
		return false
	end
	local function grab(b, t0)
		repeat rs.Heartbeat:Wait() until posed() or os.clock() - t0 > 0.12
		while os.clock() - t0 < 0.65 and posed() and not held() and b.Parent and hrp do
			if (b.Position - hrp.Position).Magnitude <= cfg.g.cr then
				for _, p in limbs do
					firetouchinterest(p, b, 0)
					firetouchinterest(p, b, 1)
				end
			end
			rs.Heartbeat:Wait()
		end
		cbusy = false
	end
	function keeperMod.catch(now, b)
		if cbusy or not (b and cfg.g.cr) or now < free or now < busy or held() then return end
		local off, v = b.Position - hrp.Position, b.AssemblyLinearVelocity
		local d = off.Magnitude
		if d > cfg.g.cr or v:Dot(off) > 4 * d or owner(b) == lp and v.Magnitude > 2 or not keeper() then return end
		local t = tm()
		if not t or t.GetUsing() or lp:FindFirstChild("handsOnCooldown") then return end
		cbusy = true
		reachMod.lend(b, now + 0.6, cfg.g.cr)
		press(off.Y >= 0 and "High Catch" or "Low Catch")
		task.spawn(grab, b, now)
	end
	function keeperMod.onCatch()
		local t = tm()
		local b = t and t.getHeldBall()
		if not b then return end
		local dl = os.clock() + 0.6
		task.spawn(function()
			repeat
				for _, c in b:GetChildren() do
					if mvs[c.ClassName] or c.Name == "Curve" then c:Destroy() end
				end
				if hrp and hum then
					local v = hrp.AssemblyLinearVelocity
					if (v * flat).Magnitude > hum.WalkSpeed + 10 then
						t.DestroyBodyMovers()
						hrp.AssemblyLinearVelocity = Vector3.new(0, math.min(v.Y, 0), 0)
					end
				end
				rs.Heartbeat:Wait()
			until os.clock() > dl or not b.Parent
		end)
	end
	function keeperMod.release() free = os.clock() + 1.2 end
	function keeperMod.solvePath(b, now, floor, m, n)
		sim(b, track(b, now), now, floor, m, n)
		return sm.n, sm.on, pt, px, py, pz
	end
	keeperMod.stop = camon
end
local legSwap = {}
do
	local fn, slot
	local function using(t)
		if fn ~= t.SetUsing then
			fn, slot = t.SetUsing, nil
			for i, v in debug.getupvalues(fn) do
				if type(v) == "boolean" then slot = i end
			end
		end
		if slot then return debug.getupvalue(fn, slot) end
		return t.GetUsing()
	end
	function legSwap.update(b)
		local t = tm()
		if not (t and b) or using(t) then return end
		local d = (b.Position - hrp.Position):Dot(hrp.CFrame.RightVector)
		local f = d > 0 and "R" or "L"
		if math.abs(d) < 0.1 or t.check() == f then return end
		t.Set(f)
		local st, il = start()
		local a, c = st and st:FindFirstChild("Foot"), il and il:FindFirstChild("Foot")
		if a then a.Text = f end
		if c then c.Text = f end
	end
end
local passAssist = {}
do
	local range, force = 55, 29
	local ball, kickT, target, dir0, done, lastClaim = nil, 0, nil, nil, true, 0
	local function myKick(b)
		local bv = b:FindFirstChild(lp.Name)
		if bv and bv:IsA("BodyVelocity") and bv.Velocity.Magnitude >= 40 then return bv end
	end
	local function teamOf(p)
		if not p then return "?" end
		local t = p.Team
		if t then
			local n = string.lower(t.Name or "")
			if n:find("away") or n:find("visit") or n:find("fora") or n:find("vermelh") or n:find("red") then return "away" end
			if n:find("home") or n:find("casa") or n:find("azul") or n:find("blue") then return "home" end
			local tc = t.TeamColor
			if tc then
				local c = tc.Color
				if c.B > c.R and c.B > c.G then return "home" end
				if c.R > c.B and c.R > c.G then return "away" end
			end
		end
		return "?"
	end
	local function pickTarget(b, kickDir)
		if not hrp then return end
		local fwd = kickDir * flat
		fwd = fwd.Magnitude > 0.1 and fwd.Unit or (hrp.CFrame.LookVector * flat).Unit
		local mine = teamOf(lp)
		local best, bs
		for _, p in plrs:GetPlayers() do
			if p == lp then continue end
			if mine ~= "?" and teamOf(p) ~= mine then continue end
			local c2 = p.Character
			local r = c2 and c2:FindFirstChild("HumanoidRootPart")
			local h = c2 and c2:FindFirstChild("Humanoid")
			if not (r and h and h.Health > 0) then continue end
			local off = (r.Position - b.Position) * flat
			local d = off.Magnitude
			if d < 4 or d > range then continue end
			local cs = off.Unit:Dot(fwd)
			if cs < 0.5 then continue end
			local score = cs * 2 - d / range
			if not bs or score > bs then best, bs = p, score end
		end
		return best
	end
	local function claim(b)
		local now = os.clock()
		if now - lastClaim < 0.3 then return end
		lastClaim = now
		local co = rep:FindFirstChild("ChangeOwner")
		if co then pcall(function() co:FireServer(b, "Tackle") end) end
	end
	function passAssist.clear()
		done, ball, target, dir0 = true, nil, nil, nil
	end
	function passAssist.update(b)
		if not hrp then return end
		local bv = b and myKick(b)
		if bv and (b ~= ball or done) then
			ball, kickT, done, dir0 = b, os.clock(), false, nil
			target = pickTarget(b, bv.Velocity)
		end
		if done or not ball or not ball.Parent then return end
		local el = os.clock() - kickT
		if el > 1.6 then
			done = true
			return
		end
		if not target or not target.Character then return end
		if myKick(ball) then return end
		local v = ball.AssemblyLinearVelocity
		local hv = v * flat
		local sp = hv.Magnitude
		if sp < 12 then
			done = true
			return
		end
		if not dir0 then dir0 = hv.Unit end
		if isnetworkowner and not isnetworkowner(ball) then
			claim(ball)
			return
		end
		local tr = target.Character:FindFirstChild("HumanoidRootPart")
		if not tr then return end
		local tv = tr.AssemblyLinearVelocity * flat
		local dist = ((tr.Position - ball.Position) * flat).Magnitude
		local lead = math.clamp(dist / math.max(sp, 1), 0, 0.6)
		local aimv = (tr.Position + tv * lead - ball.Position) * flat
		if aimv.Magnitude < 1 then
			done = true
			return
		end
		local want = dir0:Lerp(aimv.Unit, force / 100).Unit
		local nd = hv.Unit:Lerp(want, 0.3).Unit
		ball.AssemblyLinearVelocity = nd * sp + Vector3.new(0, v.Y, 0)
	end
end
local actionMod = {}
do
	local keys, keyq = {}, nil
	local last, lastwin, lastt = 0, 0, 0
	local moves = {
		["stop ball"] = { key = "f", lead = 0.2, win = 0.33, y = -0.75, h = 2.25, lo = -3.4, hi = 0.25 },
		["precision dribble"] = { key = "q", lead = 0.18, win = 0.35, y = -0.75, h = 2.25, lo = -3.4, hi = 0.25 },
		chest = { btn = "Chest", lead = 0.4, win = 0.7, y = -0.75, h = 2.25, lo = -1, hi = 3 },
		tackle = { btn = "Tackle Right", lead = 0.25, win = 0.7, y = -2, h = 1, lo = -3.5, hi = 0.5, still = true },
	}
	local function mbtn(n)
		local _, il = start()
		return il and il:FindFirstChild(n)
	end
	local function fetch()
		local b = mbtn("Precision Dribble")
		if not b then return false end
		local q
		for _, c in getconnections(b.MouseButton1Down) do
			local f = c.Function
			if type(f) == "function" and debug.info(f, "n") == "KeyQ" then
				q = f
				break
			end
		end
		if not q then return false end
		if q == keyq then return true end
		table.clear(keys)
		for _, f in filtergc("function", { Name = "onInputBegan", IgnoreExecutor = true }) do
			local ups = debug.getupvalues(f)
			if not table.find(ups, q) then continue end
			for _, u in ups do
				local n = type(u) == "function" and debug.info(u, "n")
				if n and string.match(n, "^Key%u$") then keys[string.lower(string.sub(n, 4))] = u end
			end
			break
		end
		keyq = keys.q and q
		return keyq ~= nil
	end
	local function fire(k)
		if not fetch() or not keys[k] then return false end
		task.spawn(keys[k])
		return true
	end
	local function inside(p, mv, far, size)
		local d = math.max(math.abs(p.X) - 1, math.abs(p.Y - mv.y) - mv.h, math.abs(p.Z) - 1)
		if far then return d <= size end
		return d <= 1.25 and p.Y >= mv.lo and p.Y <= mv.hi
	end
	local function arrives(b, mv, far, size)
		local rel = b.Position - hrp.Position
		if mv.still and inside(rel, mv, far, size) then return true end
		if not far and rel.Magnitude > cfg.d.dist then return false end
		local v = b.AssemblyLinearVelocity - hrp.AssemblyLinearVelocity
		local d = rel.Magnitude
		if d > 1 and -rel:Dot(v) / d < 5 then return false end
		local air = math.abs(v.Y) > 1 or rel.Y > -1.25
		for i = 0, 20 do
			local t = mv.lead * i / 20
			local p = rel + v * t
			if air then p = Vector3.new(p.X, math.max(p.Y - 36.55 * t * t, -1.75), p.Z) end
			if inside(p, mv, far, size) then return true end
		end
		return false
	end
	local function try(now, b, name, far, size)
		local mv = moves[name]
		if not (mv and arrives(b, mv, far, size)) then return false end
		local btn = mv.btn and mbtn(mv.btn)
		if mv.btn and not btn then return false end
		last, lastwin = now, mv.win
		if btn then
			firesignal(btn.MouseButton1Down)
			return true
		end
		return fire(mv.key)
	end
	local function side(p)
		local n = p.Team and p.Team.Name or ""
		return string.find(n, "Home", 1, true) and 1 or string.find(n, "Away", 1, true) and 2 or nil
	end
	local function rival(own)
		if not own or own == lp then return false end
		local mine = side(lp)
		return mine == nil or side(own) ~= mine
	end
	local function ready(now, b)
		if not b or now - last < math.max(lastwin, cfg.d.cd) or held() then return false end
		local t = tm()
		return t ~= nil and not t.GetUsing()
	end
	function actionMod.update(now, b)
		if not ready(now, b) or owner(b) == lp then return end
		try(now, b, cfg.d.mv, cfg.d.reach, cfg.d.rs)
	end
	function actionMod.autoTackle(now, b)
		if not (b and rival(owner(b))) or b:FindFirstChild("ReactDecline") or not ready(now, b) then return end
		if now - lastt < cfg.t.ms / 1000 then return end
		if try(now, b, "tackle", cfg.t.reach, cfg.t.rs) then lastt = now end
	end
end
local platformMod = {}
do
	local cl, ids = rep:FindFirstChild("Client"), { pc = 1, mobile = 2, console = 3 }
	local real = uis.GamepadEnabled and 3 or uis.TouchEnabled and 2 or 1
	local con
	local function apply()
		local cur, want = lp:GetAttribute("Platform"), cfg.p.on and ids[cfg.p.v] or real
		if cl and cur ~= nil and cur ~= want then cl:FireServer("Platform", want) end
	end
	function platformMod.refresh()
		if cfg.p.on and not con then
			con = lp:GetAttributeChangedSignal("Platform"):Connect(apply)
		elseif not cfg.p.on and con then
			con:Disconnect()
			con = nil
		end
		apply()
	end
end
local shieldMod = {}
do
	local st, iv = 7, 0.02
	local sbs, sbl = {}, {}
	local acc, run, conA, conR = 0, false, nil, nil
	local function add(d)
		if d:IsA("BasePart") and d.Name == "TPS" and not sbs[d] then
			sbs[d] = true
			table.insert(sbl, d)
		end
	end
	local function ensureWatch()
		if conA then return end
		conA = ws.DescendantAdded:Connect(add)
		conR = ws.DescendantRemoving:Connect(function(d)
			if sbs[d] then
				sbs[d] = nil
				for i, b in ipairs(sbl) do
					if b == d then table.remove(sbl, i) break end
				end
			end
		end)
		for _, d in ipairs(ws:GetDescendants()) do add(d) end
	end
	local function stopWatch()
		if conA then conA:Disconnect(); conA = nil end
		if conR then conR:Disconnect(); conR = nil end
		table.clear(sbs)
		table.clear(sbl)
		acc = 0
	end
	function shieldMod.update(dt)
		if not cfg.s.on then
			if run then run = false; stopWatch() end
			return
		end
		if not run then run = true; ensureWatch() end
		acc += dt
		if acc < iv then return end
		acc = 0
		local c = lp.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local cr, cv = rep:FindFirstChild("ChangeOwner"), rep:FindFirstChild("ChangeValue")
		if not (cr or cv) then return end
		local rad = cfg.s.r or 7
		local pos = root.Position
		for _, b in ipairs(sbl) do
			if b.Parent and (b.Position - pos).Magnitude <= rad then
				for _ = 1, st do
					if cr then pcall(function() cr:FireServer(b) end) end
					if cv then pcall(function() cv:FireServer(b) end) end
				end
			end
		end
	end
	function shieldMod.disable()
		run = false
		stopWatch()
	end
end
local followMod = {}
do
	local tag, bound, ctl = randTag(), false
	local driving, lastDir = false, Vector3.zero
	local jg, jr, jk, k1, k2, jd
	local jc = {}
	local vx, vy, fa, mt = 0, 0, 0, 0
	local jt = { 0.38, 0.5, 0.58, 0.66, 0.74, 0.83, 0.92 }
	local function travel(s, t)
		local d = 0
		if s > 24 then
			local t1 = math.min(t, (s - 24) / 31)
			d, s, t = s * t1 - 15.5 * t1 * t1, s - 31 * t1, t - t1
		end
		local t2 = math.min(t, s / 12)
		return d + s * t2 - 6 * t2 * t2
	end
	local function drive(d)
		if cfg.f.legit and ctl and ctl.Move then
			local ok = pcall(function() ctl:Move(d, false) end)
			if ok then return end
		end
		hum:Move(d, false)
	end
	local function release()
		if driving then
			pcall(function()
				if cfg.f.legit and ctl and ctl.Move then ctl:Move(Vector3.zero, false) end
				if hum then hum:Move(Vector3.zero, false) end
			end)
		end
		driving, lastDir = false, Vector3.zero
	end
	local function joyBuild()
		if jg and jg.Parent then return end
		local cm = ws.CurrentCamera
		local H = cm.ViewportSize.Y > 1 and cm.ViewportSize.Y or 360
		local kd = math.floor(H * 0.114)
		local th = math.max(1, math.floor(kd * 0.024 + 0.5))
		local ig = math.floor(kd * 0.07)
		jc.H, jc.kd = H, kd
		jc.dd = math.max(4, math.floor(H * 0.023 + 0.5))
		jc.d0, jc.sp, jc.ro = H * 0.0778, H * 0.0375, H * 0.036
		jc.lo, jc.hi = H * 0.125, H * 0.64
		vx, vy, fa = 0, 0, 0
		jg = Instance.new("ScreenGui")
		jg.Name, jg.ResetOnSpawn, jg.IgnoreGuiInset, jg.DisplayOrder = randTag(), false, true, 987
		jg.Parent = hui
		jr = Instance.new("Frame", jg)
		jr.AnchorPoint, jr.Position, jr.Size, jr.BackgroundTransparency = Vector2.new(0.5, 0.5), UDim2.fromScale(0.1875, 0.764), UDim2.fromOffset(0, 0), 1
		jd = {}
		for i = 1, 7 do
			local p = Instance.new("Frame", jr)
			p.AnchorPoint, p.BackgroundColor3, p.BorderSizePixel, p.ZIndex, p.Visible = Vector2.new(0.5, 0.5), Color3.new(1, 1, 1), 0, 2, false
			Instance.new("UICorner", p).CornerRadius = UDim.new(1, 0)
			jd[i] = p
		end
		jk = Instance.new("Frame", jr)
		jk.AnchorPoint, jk.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(kd, kd)
		jk.BackgroundColor3, jk.BorderSizePixel, jk.ZIndex, jk.Visible = Color3.new(0, 0, 0), 0, 3, false
		Instance.new("UICorner", jk).CornerRadius = UDim.new(1, 0)
		k1 = Instance.new("UIStroke", jk)
		k1.Color, k1.Thickness = Color3.new(0, 0, 0), th
		local kg = Instance.new("Frame", jk)
		kg.AnchorPoint, kg.Position, kg.Size, kg.BackgroundTransparency = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.new(1, -ig, 1, -ig), 1
		Instance.new("UICorner", kg).CornerRadius = UDim.new(1, 0)
		k2 = Instance.new("UIStroke", kg)
		k2.Color, k2.Thickness = Color3.new(1, 1, 1), th
	end
	local function joyHide()
		if jg then jg:Destroy() end
		jg, jr, jk, k1, k2, jd = nil, nil, nil, nil, nil, nil
	end
	local function joySet(d)
		if not (jk and jk.Parent) then return end
		local cm = ws.CurrentCamera
		local show, tx, ty = false, 0, 0
		if d and cm then
			local r, f = cm.CFrame.RightVector * flat, cm.CFrame.LookVector * flat
			if r.Magnitude > 1e-3 and f.Magnitude > 1e-3 then
				local x, y = d:Dot(r.Unit), -d:Dot(f.Unit)
				local m = math.sqrt(x * x + y * y)
				if m > 1e-3 then
					local sx, sy = cm.ViewportSize.X, cm.ViewportSize.Y
					local ox, oy = sx * 0.1875, sy * 0.764
					local ln = math.clamp(d.Magnitude * jc.H * 0.0167, jc.lo, jc.hi)
					local kx = math.clamp(ox + x / m * ln, jc.kd / 2 + 4, sx - jc.kd / 2 - 4)
					local ky = math.clamp(oy + y / m * ln, jc.kd / 2 + 4, sy - jc.kd / 2 - 4)
					tx, ty, show = kx - ox, ky - oy, true
				end
			end
		end
		if show then
			if fa < 0.02 then vx, vy = 0, 0 end
			vx, vy = vx + (tx - vx) * 0.3, vy + (ty - vy) * 0.3
		end
		fa = fa + ((show and 1 or 0) - fa) * 0.25
		local len = math.sqrt(vx * vx + vy * vy)
		if fa < 0.01 or len < 1 then
			jk.Visible = false
			for _, p in jd do p.Visible = false end
			return
		end
		jk.Visible = true
		jk.Position = UDim2.fromOffset(vx, vy)
		jk.BackgroundTransparency = 1 - 0.42 * fa
		k1.Transparency = 1 - 0.4 * fa
		k2.Transparency = 1 - 0.06 * fa
		local ux, uy = vx / len, vy / len
		local av = len - jc.ro
		local s2 = jc.sp
		if jc.sp * 7 < av then s2 = av / 7 end
		for i, p in jd do
			local dw, cd = jc.d0 + s2 * (i - 2), jc.d0 + s2 * (i - 1)
			local ex = math.clamp(1 - (cd - av) / s2, 0, 1)
			if dw < av and ex > 0 then
				local z = math.max(1, math.floor(jc.dd * ex + 0.5))
				p.Size = UDim2.fromOffset(z, z)
				p.Position = UDim2.fromOffset(vx - ux * cd, vy - uy * cd)
				p.BackgroundTransparency = 1 - (1 - jt[i]) * ex * fa
				p.Visible = true
			else
				p.Visible = false
			end
		end
	end
	local function walk()
		if not (hrp and hum and hrp.Parent) or hum.Health <= 0 or held() then
			release()
			joySet(nil)
			return
		end
		if not ctl then
			local ok, c = pcall(function() return require(lp.PlayerScripts.PlayerModule):GetControls() end)
			if ok then ctl = c end
		end
		local mv = Vector3.zero
		if ctl then
			local ok, v = pcall(function() return ctl:GetMoveVector() end)
			if ok and v then mv = v end
		end
		if mv.Magnitude > 0.05 then
			if not (cfg.f.legit and driving and lastDir.Magnitude > 0 and mv.Unit:Dot(lastDir) > 0.9) then
				mt = os.clock()
			end
		end
		if mv.Magnitude > 0.05 and os.clock() - mt < 0.25 then
			release()
			joySet(nil)
			return
		end
		local b = closestBall()
		if not b then
			release()
			joySet(nil)
			return
		end
		local me, p, v = hrp.Position, b.Position, b.AssemblyLinearVelocity * flat
		local s, q = v.Magnitude, p
		if s > 1 then
			local dir, air = v / s, p.Y > me.Y
			for t = 0.05, 1.5, 0.05 do
				q = p + dir * (air and s * t or travel(s, t))
				if ((q - me) * flat).Magnitude <= hum.WalkSpeed * t then break end
			end
		end
		local d = (q - me) * flat
		if d.Magnitude > 0.5 then
			lastDir = d.Unit
			driving = true
			drive(lastDir)
			joySet(d)
		else
			release()
			joySet(nil)
		end
	end
	function followMod.refresh()
		if cfg.f.on and not bound then
			bound = true
			rs:BindToRenderStep(tag, Enum.RenderPriority.Input.Value + 1, walk)
		elseif not cfg.f.on and bound then
			bound = false
			release()
			rs:UnbindFromRenderStep(tag)
		end
		if cfg.f.on and cfg.f.joy ~= false then joyBuild() else joyHide() end
	end
end
local avatarMod = {}
do
	local kinds = { Shirt = true, Pants = true, ShirtGraphic = true, BodyColors = true, CharacterMesh = true, Accessory = true }
	local mine, worn, looks = {}, {}, {}
	local cur, face, old, watch
	local tok = 0
	local function strip(o)
		if not kinds[o.ClassName] or worn[o] then return end
		mine[o] = o.Parent
		o.Parent = nil
	end
	local function undo()
		if watch then
			watch:Disconnect()
			watch = nil
		end
		for o in worn do o:Destroy() end
		for o, p in mine do
			if p.Parent then o.Parent = p end
		end
		if face and face.Parent then face.Texture = old end
		table.clear(worn)
		table.clear(mine)
		face = nil
	end
	local function uid(n)
		local q = string.lower(n)
		for _, p in plrs:GetPlayers() do
			if string.sub(string.lower(p.Name), 1, #q) == q or string.sub(string.lower(p.DisplayName), 1, #q) == q then return p.UserId end
		end
		return plrs.GetUserIdFromNameAsync(plrs, n)
	end
	local function hat(x, c)
		local h = x:FindFirstChild("Handle")
		if not h then return end
		h.CanCollide, h.CanTouch, h.CanQuery, h.Massless = false, false, false, true
		local a = h:FindFirstChildOfClass("Attachment")
		local to = a and c:FindFirstChild(a.Name, true)
		local w = Instance.new("Weld")
		w.Name, w.Part0, w.Part1 = randTag(), h, to and to.Parent or c.Head
		w.C0, w.C1 = to and a.CFrame or x.AttachmentPoint, to and to.CFrame or CFrame.new(0, 0.5, 0)
		w.Parent = h
		x.Parent = c
	end
	local function dress(c, m)
		for _, o in c:GetChildren() do strip(o) end
		watch = c.ChildAdded:Connect(strip)
		for _, o in m:GetChildren() do
			if kinds[o.ClassName] then
				local x = o:Clone()
				worn[x] = true
				if x:IsA("Accessory") then hat(x, c) else x.Parent = c end
			end
		end
		local f, head = m:FindFirstChild("face"), c:FindFirstChild("Head")
		face = f and f:IsA("Decal") and head and head:FindFirstChild("face")
		if face then face.Texture, old = f.Texture, face.Texture end
	end
	local function wear(n, my)
		local id = uid(n)
		looks[id] = looks[id] or plrs.GetCharacterAppearanceAsync(plrs, id)
		if my == tok and chr and hum then dress(chr, looks[id]) end
	end
	function avatarMod.refresh()
		local want = cfg.a.on and cfg.a.n ~= "" and cfg.a.n or nil
		if want == cur then return end
		cur, tok = want, tok + 1
		undo()
		if want then task.spawn(xpcall, wear, reportError, want, tok) end
	end
	function avatarMod.attach()
		undo()
		cur = nil
		avatarMod.refresh()
	end
end
local predictMod = {}
do
	local rp, tris, hex, pts = RaycastParams.new(), {}, {}, {}
	local bulkp, bulkc, sig, rim = {}, {}, { n = -1 }, {}
	local filt, down60 = { {} }, Vector3.new(0, -60, 0)
	local at, last = 0, 1
	local fold, con
	local lv, spot, shown
	rp.FilterType, rp.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	for q = 1, 6 do rim[q] = Vector3.new(math.cos(q * math.pi / 3), 0, math.sin(q * math.pi / 3)) end
	local function piece(pool, i)
		local p = pool[i]
		if p then return p end
		p = Instance.new("Part")
		p.Name, p.Material, p.Transparency = randTag(), Enum.Material.Neon, 1
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = fold
		pool[i], sig.dirty = p, true
		return p
	end
	local function put(p, a, b) bulkp[#bulkp + 1], bulkc[#bulkc + 1] = p, CFrame.lookAt((a + b) / 2, b) end
	local function hide()
		if not shown then return end
		shown, spot, sig.n = false, nil, -1
		for _, p in tris do p.Transparency = 1 end
		for _, p in hex do p.Transparency = 1 end
	end
	local function trace(b, now)
		local f = filt[1]
		f[1], f[2], f[3], f[4] = fold, b, ws:FindFirstChild("WorkspaceCharacters"), chr
		rp.FilterDescendantsInstances = f
		local bp = b.Position
		local hit = ws:Raycast(bp, down60, rp)
		local floor = (hit and hit.Position.Y or bp.Y - 1.25) + 1.25
		local n, _, _, px, py, pz = keeperMod.solvePath(b, now, floor, nil, 150)
		local c = 1
		pts[1] = bp
		if n < 2 then return c end
		-- um unico ray ate o pouso previsto: com o caminho livre (quase sempre), os passos
		-- saem direto da simulacao sem raycast por segmento; so o caso bloqueado paga o detalhe
		local land = Vector3.new(px[n], py[n], pz[n])
		local step = ws:Raycast(bp, land - bp, rp) and 4 or 6
		local ray = step == 4
		for i = 2, n, step do
			local p = Vector3.new(px[i], py[i], pz[i])
			if ray then
				local w = ws:Raycast(pts[c], p - pts[c], rp)
				c += 1
				pts[c] = w and w.Normal.Y < 0.6 and w.Position or p
				if pts[c] ~= p then break end
			else
				c += 1
				pts[c] = p
			end
			if py[i] <= floor + 0.05 and py[i - 1] > floor + 0.05 then break end
		end
		for i = c + 1, #pts do pts[i] = nil end
		return c
	end
	local function tri(n, p, dir, side, r, sz, col, tr, set)
		local a, b, c = p + dir * r, p + (side * 0.866 - dir * 0.5) * r, p - (side * 0.866 + dir * 0.5) * r
		local e1, e2, e3 = piece(tris, n * 3 - 2), piece(tris, n * 3 - 1), piece(tris, n * 3)
		if set then
			e1.Size, e2.Size, e3.Size = sz, sz, sz
			e1.Color, e2.Color, e3.Color = col, col, col
			e1.Transparency, e2.Transparency, e3.Transparency = tr, tr, tr
		end
		put(e1, a, b)
		put(e2, b, c)
		put(e3, c, a)
	end
	local function ground(spin, r, col, set)
		local sz = Vector3.new(0.12, 0.06, r)
		for q = 1, 6 do
			local p = piece(hex, q)
			p.Size = sz
			if set then p.Color, p.Transparency = col, 0.1 end
			put(p, spin * (rim[q] * r), spin * (rim[q % 6 + 1] * r))
		end
	end
	local function draw(first, land)
		shown = true
		local eye, col = ws.CurrentCamera.CFrame.Position, cfg.v.c
		local total = 0
		for i = first + 1, land do total += (pts[i] - pts[i - 1]).Magnitude end
		local gap = math.max(2.6, total / 24)
		local size = math.floor(math.min(gap / 2.6, 2.5) * 20 + 0.5) / 20
		local w = 0.13 * math.min(size, 1.8)
		local fresh = sig.dirty or sig.n < 0 or sig.size ~= size or sig.col ~= col
		table.clear(bulkp)
		table.clear(bulkc)
		local n, acc, want = 0, 0, gap - (os.clock() * 7 * size) % gap
		for i = first + 1, land do
			local seg = pts[i] - pts[i - 1]
			local len = seg.Magnitude
			while len > 0 and acc + len >= want and n < 24 do
				n += 1
				local p, dir = pts[i - 1] + seg * ((want - acc) / len), seg.Unit
				local side, k = dir:Cross(eye - p), n / 24
				local r = 0.43 * size * (1 - 0.45 * k)
				side = side.Magnitude > 1e-3 and side.Unit or up
				tri(n, p, dir, side, r, Vector3.new(w, w, r * 1.732), col, 0.05 + 0.65 * k, fresh or n > sig.n)
				want += gap
			end
			acc += len
		end
		if fresh or n < sig.n then for i = n * 3 + 1, #tris do tris[i].Transparency = 1 end end
		local g = pts[land] - Vector3.new(0, 1.2, 0)
		spot = spot and spot:Lerp(g, 0.35) or g
		ground(CFrame.new(spot) * CFrame.Angles(0, os.clock() * 0.6, 0), 1.86 + math.sin(os.clock() * 5) * 0.14, col, fresh)
		ws:BulkMoveTo(bulkp, bulkc, Enum.BulkMoveMode.FireCFrameChanged)
		sig.size, sig.col, sig.n, sig.dirty = size, col, n, false
	end
	local ldr = 0
	local function frame()
		local b, now = closestBall(), os.clock()
		local v = b and b.AssemblyLinearVelocity
		if not v or v.Magnitude < 3 or held() then return hide() end
		-- em voo a velocidade muda todo frame; o trace roda no maximo a ~8 Hz (17 Hz se a bola muda de direcao)
		-- e o desenho a 25 Hz
		if now - at >= 0.12 or (now - at >= 0.06 and (v - lv).Magnitude > 8) then at, lv, last = now, v, trace(b, now) end
		local first = math.max(1, math.min(1 + math.floor((now - at) * 30), last - 1))
		pts[first] = b.Position
		if now - ldr < 0.04 then return end
		ldr = now
		draw(first, last)
	end
	function predictMod.refresh()
		if cfg.v.on and not con then
			fold = Instance.new("Folder")
			fold.Name, fold.Parent = randTag(), ws.CurrentCamera
			con = rs.PreRender:Connect(function() xpcall(frame, reportError) end)
		elseif not cfg.v.on and con then
			con:Disconnect()
			fold:Destroy()
			con, fold, shown = nil, nil, false
			table.clear(tris)
			table.clear(hex)
		end
	end
end
local aimCfg, aimHooks, aimRefresh, aimTicker = { curveAim = false, aimpower = 2.5, aimmode = "Legit", arrows = false, perfectangler = false, autocorner = false }, {}, nil, nil
local function setAimOpt(k, v)
	aimCfg[k] = v
end
local hamboloCfg = { HamboloEnabled = false, AlturaHambolo = 3, DistanciaMinima = 7, AutoJump = false, AlturaAutoJump = 8, AutoDomain = false }
local alth = { 2, 3.2, 4.2, 5, 5.8 }
local hamboloUntil, hV, lAJ, lJ, jC = 0, 0, 0, 0
local xdk, xwh = Color3.fromHex("#22252b"), Color3.new(1, 1, 1)
local function xtwp(o, t, p) tw:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), p):Play() end
local function xcrnr(o, r) Instance.new("UICorner", o).CornerRadius = UDim.new(0, r) end
local function xstrk(o, t) local s = Instance.new("UIStroke", o); s.Color, s.Transparency = xdk, t end
local function xdrag(cn, tg, hd)
	local hl, mv, st, op
	cn[#cn + 1] = hd.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			hl, mv, st, op = true, false, i.Position, tg.Position
			local c
			c = i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then
					c:Disconnect()
					hl = false
				end
			end)
		end
	end)
	cn[#cn + 1] = uis.InputChanged:Connect(function(i)
		if hl and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - st
			if d.Magnitude > 5 then mv = true end
			if mv then tg.Position = UDim2.new(op.X.Scale, op.X.Offset + d.X, op.Y.Scale, op.Y.Offset + d.Y) end
		end
	end)
end
local function xonG(b)
	if not b then return false end
	local p = RaycastParams.new()
	p.FilterType, p.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, chr and { chr, b } or { b }
	if ws:Raycast(b.Position, Vector3.new(0, -(b.Size.Y * 0.5 + 0.65), 0), p) then return true end
	return math.abs(b.AssemblyLinearVelocity.Y) < 0.6 and hrp and b.Position.Y < (hrp.Position.Y - 2.2)
end
local function xfallH(b)
	if not (b and hrp) then return false end
	local ref = (head and head.Parent) and head.Position or (hrp.Position + Vector3.new(0, 2.2, 0))
	local vy = b.AssemblyLinearVelocity.Y
	if vy >= -0.5 or b.Position.Y <= (ref.Y - 1.5) then return false end
	local lim = cfg.d.reach and cfg.d.rs or math.max(cfg.d.dist or 15, 7)
	if (b.Position - ref).Magnitude > lim then return false end
	local dh, tq = ((b.Position - ref) * flat).Magnitude, math.max(0.05, (b.Position.Y - ref.Y) / math.max(1, -vy))
	return dh <= math.max(3.5, lim * 0.65) or (((b.Position + b.AssemblyLinearVelocity * tq) - ref) * flat).Magnitude <= 3.5
end
local xhamboloDom
do
	local keys, keyq, last, lastw = {}, nil, 0, 0
	local mvs = { ["stop ball"] = { key = "f", w = 0.25 }, ["precision dribble"] = { key = "q", w = 0.25 }, chest = { btn = "Chest", w = 0.35 } }
	local function mbtn(n)
		if not lp:FindFirstChild("PlayerGui") then return end
		for _, g in lp.PlayerGui:GetDescendants() do
			if (g:IsA("GuiButton") or g:IsA("ImageLabel") or g:IsA("Frame")) and g.Name:lower() == n:lower() then
				if g:IsA("GuiButton") then return g end
				local btn = g:FindFirstChildWhichIsA("GuiButton", true)
				if btn then return btn end
			end
		end
		local _, il = start()
		return il and il:FindFirstChild(n)
	end
	local function fetch()
		local b = mbtn("Precision Dribble")
		if not (b and getconnections and filtergc and debug and debug.info and debug.getupvalues) then return false end
		local q
		for _, c in getconnections(b.MouseButton1Down) do
			if type(c.Function) == "function" and debug.info(c.Function, "n") == "KeyQ" then q = c.Function; break end
		end
		if not q or q == keyq then return q == keyq end
		table.clear(keys)
		for _, f in filtergc("function", { Name = "onInputBegan", IgnoreExecutor = true }) do
			local ups = debug.getupvalues(f)
			if table.find(ups, q) then
				for _, u in ups do
					local n = type(u) == "function" and debug.info(u, "n")
					if n and n:match("^Key%u$") then keys[n:sub(4):lower()] = u end
				end
				break
			end
		end
		keyq = keys.q and q
		return keyq ~= nil
	end
	local function fKey(k)
		if fetch() and keys[k] then task.spawn(keys[k]); return true end
		local vim, kc = game:GetService("VirtualInputManager"), k == "f" and Enum.KeyCode.F or Enum.KeyCode.Q
		pcall(function() vim:SendKeyEvent(true, kc, false, game); task.delay(0.05, function() vim:SendKeyEvent(false, kc, false, game) end) end)
		return true
	end
	xhamboloDom = function(now, b)
		if not (hamboloCfg.HamboloEnabled and hamboloCfg.AutoDomain) then return end
		if not b or now - last < math.max(lastw, cfg.d.cd or 0) or not xfallH(b) then return end
		local m = mvs[cfg.d.mv] or mvs.chest
		local btn = m.btn and mbtn(m.btn)
		if btn and firesignal then
			last, lastw = now, m.w
			pcall(function() firesignal(btn.MouseButton1Down); firesignal(btn.MouseButton1Click) end)
			return
		end
		if m.key then
			last, lastw = now, m.w
			fKey(m.key)
			return
		end
		local qb = mbtn("Precision Dribble")
		if qb and firesignal then
			last, lastw = now, m.w
			pcall(function() firesignal(qb.MouseButton1Down); firesignal(qb.MouseButton1Click) end)
		end
	end
end
local function xstH()
	if not (hamboloCfg.HamboloEnabled and hrp) then return end
	local b = closestBall()
	if not b or xonG(b) or b.Position.Y <= (hrp.Position.Y + 0.5) or (b.Position - hrp.Position).Magnitude > hamboloCfg.DistanciaMinima then return end
	local n = math.clamp(math.floor(hamboloCfg.AlturaHambolo + 0.5), 1, 5)
	hV, hamboloUntil = math.sqrt(math.max(0, 2 * ws.Gravity * (alth[n] or 4.2))), os.clock() + 0.22
end
local function xtrJ()
	if hamboloCfg.HamboloEnabled and os.clock() - lJ >= 0.15 then
		lJ = os.clock()
		xstH()
	end
end
local function xfcJ()
	if not (hum and hrp) or hum.FloorMaterial == Enum.Material.Air then return end
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
	hum.Jump = true
	local v = hrp.AssemblyLinearVelocity
	if v.Y < 5 then hrp.AssemblyLinearVelocity = Vector3.new(v.X, hum.JumpPower > 0 and hum.JumpPower or 50, v.Z) end
end
local function xbndC(c)
	if jC then jC:Disconnect(); jC = nil end
	local h = c and c:FindFirstChildOfClass("Humanoid") or (c and c:WaitForChild("Humanoid", 5))
	if not h then return end
	jC = h.StateChanged:Connect(function(_, ns) if ns == Enum.HumanoidStateType.Jumping then xtrJ() end end)
	h.Jumping:Connect(function(a) if a then xtrJ() end end)
end
conns[#conns + 1] = uis.JumpRequest:Connect(xtrJ)
if lp.Character then task.spawn(xbndC, lp.Character) end
conns[#conns + 1] = lp.CharacterAdded:Connect(xbndC)
local curveAim = {}
do
	local tgt, bl, lbv, kat
	local rays = RaycastParams.new()
	rays.FilterType, rays.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	local function put(pos) tgt = pos end
	-- canto do gol que eu ataco (o mais longe) no lado em que eu estou: o lado sai
	-- do produto escalar da minha posicao com goal.r, a meia-largura de goalGeom.both()
	local function myCorner()
		local s = hrp and goalGeom.both()
		if not (s and #s == 2) then return end
		local p = hrp.Position
		local g, far = s[1], -1
		for _, q in ipairs(s) do
			local d = (q.c - p).Magnitude
			if d > far then far, g = d, q end
		end
		local inset = math.min(2.2, g.hw * 0.5)
		local side = (p - g.c):Dot(g.r) >= 0 and 1 or -1
		local c = g.c + g.r * (side * (g.hw - inset))
		local y = g.floor + math.max(1, (g.top - g.floor) * 0.55)
		return Vector3.new(c.X, y, c.Z)
	end
	function curveAim.lockTarget(sl)
		local cam = ws.CurrentCamera
		local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
		rays.FilterDescendantsInstances = { cam, chr }
		local hit = ws:Raycast(ray.Origin, ray.Direction * 500, rays)
		put(hit and hit.Position or ray.Origin + ray.Direction * 50)
		if not sl and tcsNotify then tcsNotify("Target saved") end
	end
	function curveAim.shiftTarget(d)
		if not tgt then curveAim.lockTarget(true) end
		local f = ws.CurrentCamera.CFrame.LookVector * flat
		f = f.Magnitude < 0.01 and Vector3.new(0, 0, -1) or f.Unit
		local r = Vector3.new(-f.Z, 0, f.X)
		put(tgt + (d == "up" and Vector3.new(0, 1, 0) or d == "down" and Vector3.new(0, -1, 0) or d == "right" and r or -r))
	end
	function curveAim.dropTarget()
		tgt, bl = nil, nil
	end
	function curveAim.update(now, b, dt)
		if aimCfg.autocorner then tgt = myCorner() end
		if not tgt then return end
		local bv = b and b:FindFirstChild(lp.Name)
		if bv and bv ~= lbv and bv:IsA("BodyVelocity") and bv.Velocity.Magnitude >= 45 then lbv, bl, kat = bv, b, now end
		local tb, el = bl, now - (kat or -9)
		if not tb or el > 1.35 or tb:FindFirstChildOfClass("BodyVelocity") then return end
		if not tb.Parent or (isnetworkowner and not isnetworkowner(tb)) then bl = nil; return end
		local v = tb.AssemblyLinearVelocity
		local hv = v * flat
		local sp, to = hv.Magnitude, (tgt - tb.Position) * flat
		if sp < 8 or to.Magnitude < 2.5 or to:Dot(hv) <= 0.15 then
			if sp >= 8 then bl = nil end
			return
		end
		local st = aimCfg.aimmode == "Blatant" and math.min(aimCfg.aimpower * 1.45 * math.max(0.25, 1 - el / 1.35) * dt * 10, 0.45) or math.min(aimCfg.aimpower * 0.37 * math.max(0, 1 - el / 1.35) * dt, 0.039)
		tb.AssemblyLinearVelocity = hv.Unit:Lerp(to.Unit, st).Unit * sp + Vector3.new(0, v.Y, 0)
	end
end
local arrowPanel = {}
do
	local g, fr, cn
	local gr, gd = Color3.fromRGB(165, 165, 172), Color3.fromRGB(115, 115, 122)
	function arrowPanel.toggle(on)
		if on == (g ~= nil) then return end
		if not on then
			for _, c in cn or {} do c:Disconnect() end
			if g then g:Destroy() end
			g, fr, cn = nil, nil, nil
			return
		end
		cn = {}
		g = Instance.new("ScreenGui", hui)
		g.Name, g.ResetOnSpawn, g.IgnoreGuiInset, g.DisplayOrder = "tcsArrows", false, true, 988
		fr = Instance.new("Frame", g)
		fr.Size, fr.Position = UDim2.fromOffset(146, 126), UDim2.new(1, -166, 0.5, -63)
		fr.BackgroundColor3, fr.BorderSizePixel = gr, 0
		xcrnr(fr, 14)
		xstrk(fr, 0.85)
		local hd = Instance.new("Frame", fr)
		hd.Size, hd.BackgroundTransparency = UDim2.new(1, 0, 0, 26), 1
		local lbl = Instance.new("TextLabel", hd)
		lbl.Size, lbl.Position, lbl.BackgroundTransparency = UDim2.new(1, -20, 1, 0), UDim2.fromOffset(10, 0), 1
		lbl.Text, lbl.TextSize, lbl.Font, lbl.TextColor3 = "Adjust Target", 11, Enum.Font.GothamBold, xdk
		local function mk(sym, d, x, y)
			local btn = Instance.new("TextButton", fr)
			btn.Position, btn.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(38, 38)
			btn.BackgroundColor3, btn.Text, btn.TextSize, btn.Font, btn.TextColor3, btn.AutoButtonColor = gr, sym, 18, Enum.Font.GothamBold, xdk, false
			xcrnr(btn, 10)
			xstrk(btn, 0.85)
			cn[#cn + 1] = btn.MouseButton1Click:Connect(function()
				xtwp(btn, 0.08, { BackgroundColor3 = gd, TextColor3 = xwh })
				task.delay(0.12, function() if btn.Parent then xtwp(btn, 0.12, { BackgroundColor3 = gr, TextColor3 = xdk }) end end)
				curveAim.shiftTarget(d)
			end)
		end
		mk("Ã¢â€ â€˜", "up", 54, 30)
		mk("Ã¢â€ Â", "left", 10, 74)
		mk("Ã¢â€ â€œ", "down", 54, 74)
		mk("Ã¢â€ â€™", "right", 98, 74)
		xdrag(cn, fr, hd)
	end
end
local anglerBar = {}
do
	local en, tote, act = false, { [Enum.KeyCode.R] = true, [Enum.KeyCode.T] = true }, {}
	local aV, aB, vC, bV, nv, nb, cn = nil, nil, nil, nil, 0, 0
	local function tgt() return (act[Enum.KeyCode.R] or act[Enum.KeyCode.T]) and 27 or 13 end
	local function sv(o, v) if o and o.Parent and o.Value ~= v then pcall(function() o.Value = v end) end end
	local function bv(v)
		if bV == v and vC then return end
		if vC then pcall(function() vC:Disconnect() end); vC = nil end
		bV = v
		if not v then return end
		vC = v:GetPropertyChangedSignal("Value"):Connect(function() if en then sv(v, tgt()) end end)
	end
	local function gv()
		if aV and aV.Parent then return aV end
		if os.clock() < nv then return end
		nv = os.clock() + 0.5
		local v = rep:FindFirstChild("AngleBarValue", true)
		aV = (v and v:IsA("NumberValue")) and v or nil
		return aV
	end
	local function gb()
		if aB and aB.Parent then return aB end
		if os.clock() < nb then return end
		nb = os.clock() + 0.5
		local v = rep:FindFirstChild("AngleBar", true)
		aB = (v and v:IsA("BoolValue")) and v or nil
		return aB
	end
	local function step()
		if not en then return end
		local t, v, b = tgt(), gv(), gb()
		if v then bv(v); sv(v, t) end
		if b and not b.Value then sv(b, true) end
	end
	function anglerBar.toggle(on)
		on = not not on
		if en == on then return end
		en = on
		for _, c in cn or {} do pcall(function() c:Disconnect() end) end
		cn = nil
		if vC then pcall(function() vC:Disconnect() end); vC = nil end
		bV = nil
		table.clear(act)
		if not en then return end
		cn = {
			uis.InputBegan:Connect(function(i, gp) if not gp and tote[i.KeyCode] then act[i.KeyCode] = true; step() end end),
			uis.InputEnded:Connect(function(i) if tote[i.KeyCode] then act[i.KeyCode] = nil; step() end end),
			rep.DescendantAdded:Connect(function(o)
				if o.Name == "AngleBarValue" and o:IsA("NumberValue") then aV = o; bv(o); sv(o, tgt())
				elseif o.Name == "AngleBar" and o:IsA("BoolValue") then aB = o; if not o.Value then sv(o, true) end end
			end),
			rs.Heartbeat:Connect(step),
		}
		step()
	end
end
aimRefresh = function()
	if aimCfg.curveAim and not aimTicker then
		aimTicker = rs.Heartbeat:Connect(function(dt) if hrp and hum and hrp.Parent then curveAim.update(os.clock(), closestBall(), dt) end end)
	elseif not aimCfg.curveAim and aimTicker then
		aimTicker:Disconnect()
		aimTicker = nil
	end
	if not aimCfg.curveAim then curveAim.dropTarget() end
	arrowPanel.toggle(aimCfg.arrows)
	-- angler automatico junto com o Silent Aim: nao precisa marcar o checkbox
	anglerBar.toggle(aimCfg.perfectangler or aimCfg.curveAim)
end
local function setAimFlag(k, v)
	if aimCfg[k] == v then return end
	setAimOpt(k, v)
	aimRefresh()
	for _, f in aimHooks[k] or {} do f(v) end
end
do
	local hb
	local function step(dt)
		if not (hrp and hum and hrp.Parent) then return end
		local now, b = os.clock(), closestBall()
		if cfg.g.dive then keeperMod.dive(now) end
		if cfg.g.legitdive then keeperMod.legitdive(now) end
		if cfg.g.catch then keeperMod.catch(now, b) end
		if cfg.l.on then legSwap.update(b) end
		if cfg.s.on then shieldMod.update(dt) end
		if cfg.d.on then actionMod.update(now, b) end
		if cfg.t.on then actionMod.autoTackle(now, b) end
		if cfg.sp.on then passAssist.update(b) end
		if hamboloCfg.HamboloEnabled and b and now < hamboloUntil then
			if xonG(b) or b.Position.Y <= (hrp.Position.Y + 0.5) then
				hamboloUntil = 0
			else
				pcall(function() if sethiddenproperty then sethiddenproperty(b, "NetworkIsSleeping", false) end end)
				b.AssemblyLinearVelocity = Vector3.new(b.AssemblyLinearVelocity.X, hV, b.AssemblyLinearVelocity.Z)
			end
		end
		if hamboloCfg.AutoJump and b then
			local dh, ab = ((b.Position - hrp.Position) * flat).Magnitude, b.Position.Y - hrp.Position.Y
			if dh <= hamboloCfg.AlturaAutoJump and ab >= -2 and ab <= hamboloCfg.AlturaAutoJump and now - lAJ >= 0.35 and hum.FloorMaterial ~= Enum.Material.Air then
				lAJ = now
				xfcJ()
			end
		end
		xhamboloDom(now, b)
		reachMod.update(now, b)
	end
	sync = function()
		local on = cfg.r.on or cfg.r.inf or cfg.b.on or cfg.g.dive or cfg.g.legitdive or cfg.g.catch
			or cfg.l.on or cfg.s.on or cfg.d.on or cfg.t.on or cfg.sp.on
			or hamboloCfg.HamboloEnabled or hamboloCfg.AutoJump
		reachMod.refresh()
		predictMod.refresh()
		platformMod.refresh()
		followMod.refresh()
		avatarMod.refresh()
		if not cfg.s.on then shieldMod.disable() end
		if on and not hb then
			hb = rs.Heartbeat:Connect(function(dt) xpcall(step, reportError, dt) end)
		elseif not on and hb then
			hb:Disconnect()
			hb = nil
			reachMod.stop()
		end
	end
end
do
	local lnm = { "Head", "Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
	local function bind(c)
		c = c or lp.Character
		if not c then return end
		chr, hrp, hum, head, hands = c, nil, nil, nil, false
		table.clear(limbs)
		for _, x in armConns do x:Disconnect() end
		table.clear(armConns)
		reachMod.attach()
		local h, r = c:WaitForChild("Humanoid"), c:WaitForChild("HumanoidRootPart")
		for _, n in lnm do
			local p = c:WaitForChild(n, 5)
			if p then limbs[#limbs + 1] = p end
		end
		if chr ~= c then return end
		hum, hrp, head = h, r, c:FindFirstChild("Head")
		reachMod.attach()
		avatarMod.attach()
		local ra = c:FindFirstChild("Right Arm")
		if not ra then return end
		hands = ra:FindFirstChild("handsOn") ~= nil
		armConns[1] = ra.ChildAdded:Connect(function(o) if o.Name == "handsOn" then hands = true; if cfg.g.dive or cfg.g.legitdive or cfg.g.catch then keeperMod.onCatch() end end end)
		armConns[2] = ra.ChildRemoved:Connect(function(o) if o.Name == "handsOn" then hands = false; keeperMod.release() end end)
	end
	if lp.Character then task.spawn(bind, lp.Character) end
	conns[#conns + 1] = lp.CharacterAdded:Connect(bind)
end


	-- === UI nativa Sirocco ======================================================
	do
		local win = Sirocco.new({
			name = "tcs",
			accentFrom = 4,
			menuKey = Enum.KeyCode.Insert,
			interfaceName = "Settings",
		})
		tcsNotify = function(msg) pcall(function() win:Notify(msg) end) end

		-- defaults iniciais lidos pelo motor (os valores nascem nos controles)
		cfg.r.sz = cfg.r.sz or 10
		cfg.b.sz = cfg.b.sz or 10
		cfg.g.cr = cfg.g.cr or 7
		cfg.r.c = Color3.new(1, 1, 1)
		cfg.b.c = Color3.new(1, 1, 1)
		cfg.f.joy = false

		local refs = {}
		local function track(name, ctrl)
			refs[name] = ctrl
			return ctrl
		end

		-- ---------- visuais da bola (Ball ESP / Ball Trail) ----------
		-- o jogo remove Highlight filho direto da bola; por isso o Highlight mora numa pasta da camera com Adornee = bola
		local esp = { on = false, fill = Color3.new(1, 1, 1), fa = 0.5, outline = Color3.fromRGB(200, 200, 200), oa = 1, items = {}, folder = nil }
		-- o jogo destroi Attachment filho da bola; o Trail fica num Part-ancora nosso (pasta da camera) que segue a bola
		local trl = { on = false, color = Color3.new(1, 1, 1), life = 0.5, items = {}, folder = nil }
		local visCon
		local liveList = {}
		local function ballList()
			table.clear(liveList)
			for b in ballSet do
				if b.Parent and isBall(b) then liveList[#liveList + 1] = b end
			end
			return liveList
		end
		local function trlFolder()
			local cam = ws.CurrentCamera
			if trl.folder and trl.folder.Parent == cam then return trl.folder end
			if trl.folder then pcall(function() trl.folder:Destroy() end) end
			local f = Instance.new("Folder")
			f.Name = randTag()
			f.Parent = cam
			trl.folder = f
			return f
		end
		local function trailRemove(b)
			local it = trl.items[b]
			if not it then return end
			pcall(function() it.trail:Destroy() end)
			pcall(function() it.a0:Destroy() end)
			pcall(function() it.a1:Destroy() end)
			pcall(function() it.part:Destroy() end)
			trl.items[b] = nil
		end
		local function trailAdd(b)
			if trl.items[b] then return end
			local ap = Instance.new("Part")
			ap.Name = randTag()
			ap.Anchored, ap.CanCollide, ap.CanTouch, ap.CanQuery, ap.CastShadow, ap.Massless = true, false, false, false, false, true
			ap.Transparency = 1
			ap.Size = Vector3.new(0.01, 0.01, 0.01)
			ap.CFrame = b.CFrame
			ap.Parent = trlFolder()
			local a0 = Instance.new("Attachment")
			a0.Name = "TCS_Trail0"
			a0.Parent = ap
			local a1 = Instance.new("Attachment")
			a1.Name = "TCS_Trail1"
			a1.Position = Vector3.new(0, 0.5, 0)
			a1.Parent = ap
			local t = Instance.new("Trail")
			t.Name = "TCS_Trail"
			t.Attachment0, t.Attachment1 = a0, a1
			t.Lifetime = trl.life
			t.MinLength = 0
			t.FaceCamera = true
			t.LightEmission = 1
			t.LightInfluence = 0
			t.Color = ColorSequence.new(trl.color)
			t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
			t.Parent = ap
			trl.items[b] = { part = ap, a0 = a0, a1 = a1, trail = t }
		end
		local function espFolder()
			local cam = ws.CurrentCamera
			if esp.folder and esp.folder.Parent == cam then return esp.folder end
			if esp.folder then pcall(function() esp.folder:Destroy() end) end
			local f = Instance.new("Folder")
			f.Name = randTag()
			f.Parent = cam
			esp.folder = f
			return f
		end
		local function espAdd(b)
			local h = Instance.new("Highlight")
			h.Name = "TCS_ESP"
			h.Adornee = b
			h.FillColor = esp.fill
			h.FillTransparency = 1 - esp.fa
			h.OutlineColor = esp.outline
			h.OutlineTransparency = 1 - esp.oa
			h.Parent = espFolder()
			esp.items[b] = h
		end
		local function espPaint()
			for _, h in pairs(esp.items) do
				pcall(function()
					h.FillColor, h.FillTransparency = esp.fill, 1 - esp.fa
					h.OutlineColor, h.OutlineTransparency = esp.outline, 1 - esp.oa
				end)
			end
		end
		local function trailPaint()
			for _, it in pairs(trl.items) do
				pcall(function()
					it.trail.Color = ColorSequence.new(trl.color)
					it.trail.Lifetime = trl.life
				end)
			end
		end
		local espLive, trlLive = {}, {}
		local function visStep()
			if esp.on then
				local live = espLive
				table.clear(live)
				for _, b in ipairs(ballList()) do
					live[b] = true
					if not esp.items[b] then espAdd(b) end
				end
				for b, h in pairs(esp.items) do
					if not live[b] or not b.Parent then
						pcall(function() h:Destroy() end)
						esp.items[b] = nil
					end
				end
				if not next(esp.items) and esp.folder then
					pcall(function() esp.folder:Destroy() end)
					esp.folder = nil
				end
			elseif next(esp.items) then
				for b, h in pairs(esp.items) do
					pcall(function() h:Destroy() end)
					esp.items[b] = nil
				end
				if esp.folder then
					pcall(function() esp.folder:Destroy() end)
					esp.folder = nil
				end
			end
			if trl.on then
				local live = trlLive
				table.clear(live)
				for _, b in ipairs(ballList()) do
					live[b] = true
					trailAdd(b)
					local it = trl.items[b]
					if it then it.part.CFrame = b.CFrame end
				end
				for b in pairs(trl.items) do
					if not live[b] or not b.Parent then trailRemove(b) end
				end
				if not next(trl.items) and trl.folder then
					pcall(function() trl.folder:Destroy() end)
					trl.folder = nil
				end
			elseif next(trl.items) then
				for b in pairs(trl.items) do trailRemove(b) end
				if trl.folder then
					pcall(function() trl.folder:Destroy() end)
					trl.folder = nil
				end
			end
		end
		local function visSync()
			if (esp.on or trl.on) and not visCon then
				visCon = rs.Heartbeat:Connect(visStep)
			elseif not (esp.on or trl.on) and visCon then
				visCon:Disconnect()
				visCon = nil
			end
			visStep()
		end

		local allOff, stopTCS

		-- ======================== BOLA ========================
		local tabBola = win:Tab("Bola", "volleyball")

		local reachCtrl, infCtrl, ballReachCtrl
		local reachCard = tabBola:Card("Reach", "Alcanca a bola: hook em Position + GetPartBoundsInBox e firetouchinterest nos membros a cada 0.03 s. Pode ligar junto com o Reach Ball (os dois limites valem junto). Bola chutada por outro jogador (BodyVelocity de outro nome ou em voo): ima (vector magnet) adota a BV, puxa a bola para os pes e pede posse com ChangeOwner/React, em alcance de 3x o Reach Size (minimo 30)", { side = "left" })
		reachCtrl = track("reach", reachCard:Checkbox("Reach", {
			default = false,
			callback = function(v)
				cfg.r.on = v
				if v and cfg.r.inf then cfg.r.inf = false if infCtrl then infCtrl:Set(false, true) end end
				sync()
			end,
		}))
		reachCard:Keybind("Reach Key", { default = nil, mode = "Toggle", sync = reachCtrl })
		infCtrl = track("reachInf", reachCard:Checkbox("Infinite Reach", {
			default = false,
			callback = function(v)
				cfg.r.inf = v
				if v and cfg.r.on then cfg.r.on = false if reachCtrl then reachCtrl:Set(false, true) end end
				sync()
			end,
		}))
		track("reachSz", reachCard:Slider("Reach Size", {
			min = 0.5, max = 100, step = 0.5, default = cfg.r.sz, format = "%.1f st",
			callback = function(v) cfg.r.sz = v sync() end,
		}))
		track("reachVis", reachCard:Checkbox("Visualizer", {
			default = false,
			callback = function(v) cfg.r.vis = v sync() end,
		}))
		track("reachCol", reachCard:Color("Visualizer Color", {
			default = Color3.new(1, 1, 1), alpha = 0.2,
			callback = function(c, a) cfg.r.c, cfg.r.a = c, 1 - a end,
		}))

		local ballCard = tabBola:Card("Reach Ball", "Reach com o alcance e o visualizador na bola (tamanho = distancia maxima membro-bola). Pode ficar ligado junto com o Reach: os dois limites valem ao mesmo tempo (corpo-bola <= Reach Size e membro-bola <= Ball Reach Size) e cada modo desenha o seu visualizador", { side = "left" })
		ballReachCtrl = track("ballReach", ballCard:Checkbox("Ball Reach", {
			default = false,
			callback = function(v)
				cfg.b.on = v
				sync()
			end,
		}))
		ballCard:Keybind("Ball Reach Key", { default = nil, mode = "Toggle", sync = ballReachCtrl })
		track("ballReachSz", ballCard:Slider("Ball Reach Size", {
			min = 0.5, max = 100, step = 0.5, default = cfg.b.sz, format = "%.1f st",
			callback = function(v) cfg.b.sz = v sync() end,
		}))
		track("ballReachVis", ballCard:Checkbox("Visualizer", {
			default = false,
			callback = function(v) cfg.b.vis = v sync() end,
		}))
		track("ballReachCol", ballCard:Color("Visualizer Color", {
			default = Color3.new(1, 1, 1), alpha = 0.2,
			callback = function(c, a) cfg.b.c, cfg.b.a = c, 1 - a end,
		}))

		local shieldCard = tabBola:Card("Shield", "Trava a posse: 7x ChangeOwner + ChangeValue por TPS dentro do raio, a cada 0.02 s", { side = "left" })
		local shieldCtrl = track("shield", shieldCard:Checkbox("Shield", {
			default = false,
			callback = function(v) cfg.s.on = v sync() end,
		}))
		shieldCard:Keybind("Shield Key", { default = nil, mode = "Toggle", sync = shieldCtrl })
		track("shieldRange", shieldCard:Slider("Shield Range", {
			min = 2, max = 12, step = 1, default = cfg.s.r, format = "%.0f st",
			callback = function(v) cfg.s.r = v end,
		}))

		local espCard = tabBola:Card("Ball ESP", "Highlight na bola (contorno cinza + preenchimento branco translucido)", { side = "left" })
		track("esp", espCard:Checkbox("Ball ESP", {
			default = false,
			callback = function(v) esp.on = v visSync() end,
		}))
		track("espFill", espCard:Color("Fill Color", {
			default = Color3.new(1, 1, 1), alpha = 0.5,
			callback = function(c, a) esp.fill, esp.fa = c, a espPaint() end,
		}))
		track("espOutline", espCard:Color("Outline Color", {
			default = Color3.fromRGB(200, 200, 200), alpha = 1,
			callback = function(c, a) esp.outline, esp.oa = c, a espPaint() end,
		}))

		local predCard = tabBola:Card("Ball Predict", "Trajetoria prevista da bola em triangulos + circulo de pouso", { side = "right" })
		track("predict", predCard:Checkbox("Trajectory", {
			default = false,
			callback = function(v) cfg.v.on = v sync() end,
		}))
		track("predictCol", predCard:Color("Predict Color", {
			default = Color3.new(1, 1, 1), opacity = false,
			callback = function(c) cfg.v.c = c end,
		}))

		local trailCard = tabBola:Card("Ball Trail", "Rastro na bola: Trail preso em dois Attachment na bola (TCS_Trail0/1)", { side = "right" })
		track("trail", trailCard:Checkbox("Ball Trail", {
			default = false,
			callback = function(v) trl.on = v visSync() end,
		}))
		track("trailCol", trailCard:Color("Trail Color", {
			default = Color3.new(1, 1, 1), opacity = false,
			callback = function(c) trl.color = c trailPaint() end,
		}))
		track("trailLife", trailCard:Slider("Lifetime", {
			min = 0.1, max = 1, step = 0.05, default = 0.5, format = "%.2f s",
			callback = function(v) trl.life = v trailPaint() end,
		}))

		-- ======================== AUTO ========================
		local tabAuto = win:Tab("Auto", "target")

		local tackleCard = tabAuto:Card("Auto Tackle", "ChangeOwner(bola, \"Tackle\") quando a bola passa perto de um rival", { side = "left" })
		local tackleCtrl = track("tackle", tackleCard:Checkbox("Auto Tackle", {
			default = false,
			callback = function(v) cfg.t.on = v sync() end,
		}))
		tackleCard:Keybind("Auto Tackle Key", { default = nil, mode = "Toggle", sync = tackleCtrl })
		track("tackleMs", tackleCard:Slider("Tackle Ms", {
			min = 1, max = 1000, step = 5, default = cfg.t.ms, format = "%.0f ms",
			callback = function(v) cfg.t.ms = v end,
		}))
		track("tackleReach", tackleCard:Checkbox("Custom Reach", {
			default = false,
			callback = function(v) cfg.t.reach = v end,
		}))
		track("tackleRs", tackleCard:Slider("Reach Size", {
			min = 1, max = 45, step = 0.5, default = cfg.t.rs, format = "%.1f st",
			callback = function(v) cfg.t.rs = v end,
		}))

		local domCard = tabAuto:Card("Auto Domain", "Domina a bola que chega: Chest / Stop Ball / Precision Dribble (firesignal ou KeyF/KeyQ)", { side = "left" })
		local domCtrl = track("domain", domCard:Checkbox("Auto Domain", {
			default = false,
			callback = function(v) cfg.d.on = v sync() end,
		}))
		domCard:Keybind("Auto Domain Key", { default = nil, mode = "Toggle", sync = domCtrl })
		track("domainMove", domCard:Dropdown("Move", {
			items = { "chest", "stop ball", "precision dribble" }, default = cfg.d.mv,
			callback = function(_, name) cfg.d.mv = name end,
		}))
		track("domainDist", domCard:Slider("Distance", {
			min = 1, max = 30, step = 1, default = cfg.d.dist, format = "%.0f st",
			callback = function(v) cfg.d.dist = v end,
		}))
		track("domainCd", domCard:Slider("Cooldown", {
			min = 0, max = 0.5, step = 0.05, default = cfg.d.cd, format = "%.2f s",
			callback = function(v) cfg.d.cd = v end,
		}))
		track("domainReach", domCard:Checkbox("Custom Reach", {
			default = false,
			callback = function(v) cfg.d.reach = v end,
		}))
		track("domainRs", domCard:Slider("Reach Size", {
			min = 1, max = 45, step = 0.5, default = cfg.d.rs, format = "%.1f st",
			callback = function(v) cfg.d.rs = v end,
		}))

		local legCard = tabAuto:Card("Auto Leg", "Troca o pe (ToolManagement R/L + botao Foot) conforme o lado de onde a bola chega", { side = "left" })
		local legCtrl = track("legSwap", legCard:Checkbox("Auto Leg", {
			default = false,
			callback = function(v) cfg.l.on = v sync() end,
		}))
		legCard:Keybind("Auto Leg Key", { default = nil, mode = "Toggle", sync = legCtrl })

		local followCard = tabAuto:Card("Auto Follow", "Humanoid:Move() na direcao da bola com previsao (para quando voce move o controle)", { side = "right" })
		local followCtrl = track("follow", followCard:Checkbox("Follow Ball", {
			default = false,
			callback = function(v) cfg.f.on = v sync() end,
		}))
		followCard:Keybind("Follow Ball Key", { default = nil, mode = "Toggle", sync = followCtrl })
		track("followCtl", followCard:Checkbox("Joystick (PlayerModule)", {
			default = false,
			callback = function(v) cfg.f.legit = v sync() end,
		}))
		track("followJoy", followCard:Checkbox("Show Joystick", {
			default = false,
			callback = function(v) cfg.f.joy = v sync() end,
		}))

		local hamCard = tabAuto:Card("Hambolo", "No pulo: levanta a bola (AssemblyLinearVelocity.Y) por ~0.22 s para passar por cima do rival", { side = "right" })
		local hamCtrl = track("hambolo", hamCard:Checkbox("Hambolo", {
			default = false,
			callback = function(v)
				hamboloCfg.HamboloEnabled = v
				if not v then hamboloUntil = 0 end
				sync()
			end,
		}))
		hamCard:Keybind("Hambolo Key", { default = nil, mode = "Toggle", sync = hamCtrl })
		track("hamboloH", hamCard:Slider("Height", {
			min = 1, max = 5, step = 1, default = hamboloCfg.AlturaHambolo, format = "%.0f",
			callback = function(v) hamboloCfg.AlturaHambolo = v end,
		}))
		track("hamboloJump", hamCard:Checkbox("Auto Jump", {
			default = false,
			callback = function(v) hamboloCfg.AutoJump = v sync() end,
		}))
		track("hamboloDom", hamCard:Checkbox("Auto Domain (falling ball)", {
			default = false,
			callback = function(v) hamboloCfg.AutoDomain = v sync() end,
		}))

		-- ======================== GK ========================
		local tabGK = win:Tab("GK", "user")

		local catchCard = tabGK:Card("GK Catch", "Goleiro: ToolManagement.CatchTheBall() + firetouchinterest quando a bola vem pro gol", { side = "left" })
		local catchCtrl = track("gkCatch", catchCard:Checkbox("Auto Catch", {
			default = false,
			callback = function(v) cfg.g.catch = v sync() end,
		}))
		catchCard:Keybind("Auto Catch Key", { default = nil, mode = "Toggle", sync = catchCtrl })
		track("gkRange", catchCard:Slider("Catch Range", {
			min = 3, max = 45, step = 1, default = cfg.g.cr, format = "%.0f st",
			callback = function(v) cfg.g.cr = v end,
		}))

		local diveCard = tabGK:Card("GK Dive", "Goleiro: calcula a bola e dispara o mergulho (firesignal nos botoes GK do Start.ImageLabel)", { side = "right" })
		local diveCtrl = track("gkDive", diveCard:Checkbox("Auto Dive", {
			default = false,
			callback = function(v) cfg.g.dive = v sync() end,
		}))
		diveCard:Keybind("Auto Dive Key", { default = nil, mode = "Toggle", sync = diveCtrl })
		local legitCtrl = track("gkLegit", diveCard:Checkbox("Auto dive legitclick", {
			default = false,
			callback = function(v) cfg.g.legitdive = v sync() end,
		}))
		diveCard:Keybind("Legit Dive Key", { default = nil, mode = "Toggle", sync = legitCtrl })

		-- ======================== TELEGUIADO (chute guiado) ========================
		-- Chute teleguiado: detecta o BodyVelocity do
		-- chute (nome = lp.Name, >= 45 studs/s) em qualquer bola isBall e dirige a bola
		-- pela propria BodyVelocity do chute ate um ponto dentro de um dos gols do
		-- mapa ativo (o jogo limpa qualquer mover extra posto na bola em ~1 frame).
		local gd = {
			on = false, OnlyShoot = false, Goal = "Auto", Corner = "Auto", Traj = "Normal",
			Power = 1.0, MaxSpeed = 200, Curve = 0, CurveRight = false, Arc = 0,
			Hold = false, HoldTime = 5.0, AimY = 5.0, Verbose = false,
		}
		local Gd = {
			BASE_SPEED = 120, GOAL_INSET = 1.2, MAX_FLIGHT = 6, KICK_SPEED = 45,
			CORNER_INSET = 2.2, MAX_FORCE = Vector3.new(1e6, 1e6, 1e6),
			TRICKS = { "Normal", "Slingshot", "Boomerang", "Helice", "Zigue-zague", "Pulos" },
		}
		local function gdLog(...)
			if gd.Verbose then print("[TCS/Teleguiado]", ...) end
		end
		-- AABB no mundo de uma BasePart (as parts dos gols sao rotacionadas em X/Y)
		local function goalAABB(part)
			local cf, sz = part.CFrame, part.Size
			local r, u, l, p = cf.RightVector, cf.UpVector, cf.LookVector, cf.Position
			local hx = (math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(l.X) * sz.Z) * 0.5
			local hy = (math.abs(r.Y) * sz.X + math.abs(u.Y) * sz.Y + math.abs(l.Y) * sz.Z) * 0.5
			local hz = (math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(l.Z) * sz.Z) * 0.5
			return p.X - hx, p.X + hx, p.Y - hy, p.Y + hy, p.Z - hz, p.Z + hz
		end
		-- Mapa ativo: filho direto do Workspace com Goal1 e Goal2 BasePart. Prefere o que
		-- tem part visivel (so um mapa fica visivel por vez), senao o de mais BaseParts
		-- visiveis, senao o mais perto da bola.
		local function mapVisible(c, grass)
			if grass and grass:IsA("BasePart") and (grass.Transparency < 0.99 or grass.CanCollide) then return true end
			local n = 0
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("BasePart") and d.Transparency < 0.99 then
					n = n + 1
					if n >= 6 then return true end
				end
			end
			return false
		end
		local function buildMap(c, g1, g2)
			local _, _, _, _, z0, z1 = goalAABB(g1)
			local _, _, _, _, w0, w1 = goalAABB(g2)
			local minus, plus = g1, g2
			if (z0 + z1) > (w0 + w1) then minus, plus = g2, g1 end
			local function mk(part, isMinus)
				local x0, x1, y0, y1, m0, m1 = goalAABB(part)
				return {
					x = (x0 + x1) * 0.5, xmin = x0, xmax = x1,
					yBase = y0, yTop = y1, height = y1 - y0,
					mouth = isMinus and m1 or m0,
					dir = isMinus and -1 or 1,
					label = isMinus and "Goal -Z" or "Goal +Z",
				}
			end
			local m = { folder = c, gMinus = mk(minus, true), gPlus = mk(plus, false) }
			local grass = c:FindFirstChild("Grass", true)
			if grass and grass:IsA("BasePart") then
				local gx0, gx1, _, gy1 = goalAABB(grass)
				m.xMin, m.xMax, m.pitchY = gx0 + 6, gx1 - 6, gy1
			else
				local cx, ty = (m.gMinus.x + m.gPlus.x) * 0.5, math.min(m.gMinus.yBase, m.gPlus.yBase)
				m.xMin, m.xMax, m.pitchY = cx - 70, cx + 70, ty
			end
			m.zMin, m.zMax = m.gMinus.mouth + 9, m.gPlus.mouth - 9
			return m
		end
		local function findMap(ballPos)
			local cands = {}
			for _, c in ipairs(ws:GetChildren()) do
				if c:IsA("Model") or c:IsA("Folder") then
					local g1, g2 = c:FindFirstChild("Goal1", true), c:FindFirstChild("Goal2", true)
					if g1 and g2 and g1:IsA("BasePart") and g2:IsA("BasePart") then
						local grass = c:FindFirstChild("Grass", true)
						if mapVisible(c, grass) then return buildMap(c, g1, g2) end
						cands[#cands + 1] = { c = c, g1 = g1, g2 = g2 }
					end
				end
			end
			local best, bestN, bestD = nil, -1, math.huge
			for _, k in ipairs(cands) do
				local n = 0
				for _, d in ipairs(k.c:GetDescendants()) do
					if d:IsA("BasePart") and d.Transparency < 0.99 then n = n + 1 end
				end
				local dist = (k.g1.Position - ballPos).Magnitude
				if n > bestN or (n == bestN and dist < bestD) then best, bestN, bestD = k, n, dist end
			end
			if not best then return nil end
			return buildMap(best.c, best.g1, best.g2)
		end
		local function pickGoal(map, fromPos)
			if gd.Goal == "Gol -Z" then return map.gMinus end
			if gd.Goal == "Gol +Z" then return map.gPlus end
			local t = lp.Team and string.lower(lp.Team.Name or "") or ""
			if t:find("home") then return map.gPlus end
			if t:find("away") then return map.gMinus end
			local z = hrp and hrp.Position.Z or fromPos.Z
			local mid = (map.gMinus.mouth + map.gPlus.mouth) * 0.5
			return if z > mid then map.gPlus else map.gMinus
		end
		local function pickCornerX(goal, ballPos)
			local lowX, highX = goal.xmin + Gd.CORNER_INSET, goal.xmax - Gd.CORNER_INSET
			local mode = gd.Corner
			-- atacando o gol -Z o jogador olha para -Z, entao a direita dele e +X
			local rightIsHigh = goal.dir == -1
			if mode == "Poste esquerdo" then return rightIsHigh and lowX or highX end
			if mode == "Poste direito" then return rightIsHigh and highX or lowX end
			if mode == "Centro" then return goal.x end
			local nearX, nearD = nil, math.huge
			for _, pl in ipairs(plrs:GetPlayers()) do
				if pl ~= lp then
					local c = pl.Character
					local hr = c and c:FindFirstChild("HumanoidRootPart")
					if hr then
						local pos = hr.Position
						if math.abs(pos.Z - goal.mouth) <= 18 and pos.X >= goal.xmin - 8 and pos.X <= goal.xmax + 8 then
							local d = math.abs(pos.X - goal.x)
							if d < nearD then nearD, nearX = d, pos.X end
						end
					end
				end
			end
			if nearX then return if nearX > goal.x then lowX else highX end
			return if ballPos.X < goal.x then highX else lowX
		end
		local function cruiseSpeed(D)
			local speed = Gd.BASE_SPEED * (tonumber(gd.Power) or 1)
			if speed ~= speed then speed = Gd.BASE_SPEED end
			speed = math.clamp(speed, 35, gd.MaxSpeed)
			if D < 30 then speed = math.min(speed, math.max(40, D / 0.22)) end
			return speed
		end
		local function signedBend()
			local bend = tonumber(gd.Curve) or 0
			if not gd.CurveRight then bend = -bend end
			return bend
		end
		-- Ponto da trajetoria no progresso s (0 = origem, 1 = alvo): arco senoidal
		-- lateral (desvio 0 nas pontas, bend studs no meio) + arc vertical.
		local function pathPoint(g, s)
			local pt = g.start:Lerp(g.target, s)
			if g.bend ~= 0 then pt = pt + g.right * (g.bend * math.sin(math.pi * s)) end
			if g.arc ~= 0 then pt = pt + Vector3.new(0, g.arc * math.sin(math.pi * s), 0) end
			return pt
		end
		-- Catmull-Rom pelos pontos de controle (pontas duplicadas).
		local function catmull(pts, u)
			local n = #pts
			if n < 2 then return pts[1] or Vector3.new(0, 0, 0) end
			local f = math.clamp(u, 0, 1) * (n - 1)
			local i = math.min(math.floor(f) + 1, n - 1)
			local t = f - (i - 1)
			local p0, p1, p2, p3 = pts[math.max(i - 1, 1)], pts[i], pts[i + 1], pts[math.min(i + 2, n)]
			local t2 = t * t
			local t3 = t2 * t
			return (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5
		end
		-- Ponto no campo do mapa ativo: X dado, Y dado, Z recuado backDist a partir do
		-- alvo (lado do campo), clampado pra nao sair da quadra nem entrar no gol.
		local function fieldPoint(map, target, axis, backDist, x, y)
			local z = target.Z - axis.Z * backDist
			return Vector3.new(math.clamp(x, map.xMin, map.xMax), y, math.clamp(z, map.zMin, map.zMax))
		end
		-- teto acima do alvo: o Boomerang sobe ate pitchY+66, mas para abaixo do teto
		local function roofAt(map, x, z, ignore)
			local ok, hit = pcall(function()
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Exclude
				rp.FilterDescendantsInstances = { ignore }
				local h = ws:Raycast(Vector3.new(x, map.pitchY + 2, z), Vector3.new(0, 600, 0), rp)
				return h and h.Position.Y or nil
			end)
			return ok and hit or nil
		end
		-- Modos trick: P(u), u em [0,1], do inicio ao alvo. `speed` e a velocidade de
		-- cruzeiro: a curva fechada (helice) abre o raio conforme a velocidade.
		local function buildTrickPath(mode, start, target, right, axis, D, goal, bend, arc, speed, map, apexY)
			local sY, tY = start.Y, target.Y
			local function lift(u)
				return if arc ~= 0 then arc * math.sin(math.pi * u) else 0
			end
			if mode == "Slingshot" then
				local outX = if target.X >= goal.x then 1 else -1
				local pts = {
					start,
					fieldPoint(map, target, axis, 10, target.X + outX * 30, sY + (tY - sY) * 0.35),
					fieldPoint(map, target, axis, 75, target.X + outX * 46, sY + (tY - sY) * 0.55),
					fieldPoint(map, target, axis, 38, target.X - outX * 18, tY + 4),
					target,
				}
				return function(u)
					local p = catmull(pts, u)
					if bend ~= 0 then p = p + right * (bend * math.sin(math.pi * u) * 0.5) end
					return p + Vector3.new(0, lift(u), 0)
				end
			elseif mode == "Boomerang" then
				local outX = if start.X >= target.X then 1 else -1
				local back = math.min(52, math.max(24, D * 0.24))
				local low = math.min(map.pitchY + 26, apexY - 4)
				local pts = {
					start,
					fieldPoint(map, target, axis, D + back, start.X + outX * 8, apexY),
					fieldPoint(map, target, axis, D - math.min(40, D * 0.2), start.X - outX * 10, apexY - 2),
					fieldPoint(map, target, axis, D * 0.30, target.X + outX * 4, low),
					target,
				}
				return function(u)
					local p = catmull(pts, u)
					if bend ~= 0 then p = p + right * (bend * math.sin(math.pi * u) * 0.5) end
					return p + Vector3.new(0, lift(u), 0)
				end
			elseif mode == "Helice" then
				-- raio acompanha a velocidade: em velocidade alta uma helice de raio
				-- fixo viraria um poligono de poucos vertices por volta
				local radius = math.max(6, (speed / 60) * 2.2)
				local rise = math.min(radius, 12)
				return function(u)
					local base = start:Lerp(target, u)
					local ang = 2 * math.pi * 3 * u
					local p = base + right * (radius * math.sin(ang))
					return p + Vector3.new(0, rise * (1 - math.cos(ang)) + lift(u), 0)
				end
			elseif mode == "Zigue-zague" then
				return function(u)
					local base = start:Lerp(target, u)
					local p = base + right * (14 * math.sin(4 * math.pi * u))
					return p + Vector3.new(0, lift(u), 0)
				end
			elseif mode == "Pulos" then
				return function(u)
					local base = start:Lerp(target, u)
					local bump = math.abs(math.sin(3 * math.pi * u)) * 7
					local p = base + right * (bend * math.sin(math.pi * u))
					return p + Vector3.new(0, bump + lift(u), 0)
				end
			end
			return function(u)
				return start:Lerp(target, u)
			end
		end
		local function samplePath(fn, n)
			local pts, lens = {}, { 0 }
			local prev
			for i = 1, n do
				local p = fn((i - 1) / (n - 1))
				pts[i] = p
				if prev then lens[i] = lens[i - 1] + (p - prev).Magnitude end
				prev = p
			end
			return pts, lens
		end
		local function pointAt(pts, lens, d)
			local n = #pts
			if n == 0 then return Vector3.new(0, 0, 0) end
			if d <= 0 then return pts[1] end
			if d >= lens[n] then return pts[n] end
			local lo, hi = 1, n
			while lo < hi do
				local mid = math.floor((lo + hi) * 0.5)
				if lens[mid] < d then lo = mid + 1 else hi = mid end
			end
			local d0, d1 = lens[lo - 1], lens[lo]
			local t = if d1 > d0 then (d - d0) / (d1 - d0) else 0
			return pts[lo - 1]:Lerp(pts[lo], t)
		end
		-- Indice do ponto amostrado mais proximo da bola (varredura completa: 193
		-- pontos por Heartbeat e barato e imune a bola cortar caminho).
		local function closestOnPath(pts, pos)
			local best, bestD = 1, math.huge
			for i = 1, #pts do
				local q = pts[i]
				local dx, dy, dz = q.X - pos.X, q.Y - pos.Y, q.Z - pos.Z
				local d = dx * dx + dy * dy + dz * dz
				if d < bestD then bestD, best = d, i end
			end
			return best
		end
		local guides = {}
		local function stopGuide(g, why)
			if g.done then return end
			g.done = true
			if g.conn then g.conn:Disconnect() g.conn = nil end
			if g.touch then g.touch:Disconnect() g.touch = nil end
			-- o guia adota a BodyVelocity do proprio chute (o jogo limpa qualquer
			-- filho estranho da bola em ~1 frame); ao terminar, solta a bola
			if g.bv and g.bv.Parent then g.bv:Destroy() end
			g.bv = nil
			if guides[g.ball] == g then guides[g.ball] = nil end
			gdLog("guia fim (" .. tostring(why) .. ")")
		end
		local function stopAllGuides(why)
			for _, g in pairs(guides) do stopGuide(g, why) end
		end
		-- empurra a bola: enquanto a BodyVelocity do chute existir ela e o motor
		-- (o jogo nao reclama dela); se o jogo remover no meio do voo, escreve a
		-- velocidade direto (funciona quando o cliente tem a posse da bola)
		local function push(g, v)
			local bv = g.bv
			if bv and bv.Parent then
				bv.MaxForce = Gd.MAX_FORCE
				bv.Velocity = v
			else
				g.bv = nil
				g.ball.AssemblyLinearVelocity = v
			end
		end
		local function stepGuide(g)
			if g.done then return end
			if not gd.on then stopGuide(g, "desligado") return end
			local ball = g.ball
			if ball.Parent ~= g.balls or ball.Anchored then stopGuide(g, "bola sem controle") return end
			-- Silent hold: a bola fica parada no ponto do chute ate holdUntil (o mover
			-- puxa de volta se algo tirar ela do lugar e zera o giro). Quando solta, o
			-- relogio do voo (g.started) zera junto, entao o timeout conta so o voo.
			if g.holdUntil then
				local now = os.clock()
				if now < g.holdUntil then
					push(g, (g.holdPos - ball.Position) * 15)
					ball.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
					return
				end
				g.holdUntil = nil
				g.started = now
				gdLog("silent: hold acabou, disparando pro gol " .. g.goal.label)
			end
			local pos = ball.Position
			local target = g.target
			local dist = (target - pos).Magnitude
			local elapsed = os.clock() - g.started
			local idx, progress = 1, 0
			if g.trick then
				-- progresso = ponto mais proximo da bola na curva amostrada (corte de
				-- curva nao desincroniza como um relogio de voo)
				idx = closestOnPath(g.pts, pos)
				progress = g.lens[idx] / g.total
			end
			-- passou do plano do alvo (ja dentro/atras da linha) ou chegou colado nele;
			-- nos modos trick o plano so conta depois de 85% da curva
			if dist <= 1.3 or (g.goal.dir * (pos.Z - target.Z) >= 0 and (not g.trick or progress >= 0.85)) then
				stopGuide(g, "chegou no alvo")
				return
			end
			if elapsed > (g.maxFlight or Gd.MAX_FLIGHT) then stopGuide(g, "timeout") return end
			if g.trick then
				-- trick: persegue o ponto da curva ~1 frame a frente (lookahead
				-- proporcional ao deslocamento por frame em 60 Hz)
				local look = math.clamp((g.speed / 60) * 1.15, 2.5, 14)
				local curveAim = pointAt(g.pts, g.lens, math.min(g.lens[idx] + look, g.total))
				local dir = curveAim - pos
				dir = if dir.Magnitude < 1e-3 then g.axis else dir.Unit
				push(g, dir * g.speed)
				return
			end
			-- progresso = projecao horizontal da bola no eixo origem -> alvo
			local along = (pos - g.start):Dot(g.axis)
			local s = math.clamp(along / g.D, 0, 1)
			local lead = math.clamp((g.speed * 0.07) / g.D, 0.02, 0.12)
			local curveAim = pathPoint(g, math.min(s + lead, 1))
			local dir = curveAim - pos
			dir = if dir.Magnitude < 1e-3 then g.axis else dir.Unit
			-- cruzeiro constante ate o alvo: sem freio na reta final, a bola entra na
			-- velocidade cheia; o guia so para ao cruzar o plano do gol, tocar
			-- rede/trave/gol, perder controle ou em 6 s
			push(g, dir * g.speed)
		end
		local function startGuide(ball, bodyVelocity, goal, cornerX, map)
			local old = guides[ball]
			if old then stopGuide(old, "novo chute") end
			local p = ball.Position
			local aimY = math.clamp(tonumber(gd.AimY) or 5, 0.6, math.max(1, goal.height - 1.2))
			local target = Vector3.new(cornerX, goal.yBase + aimY, goal.mouth + goal.dir * Gd.GOAL_INSET)
			local delta = target - p
			local D = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
			if D < 0.75 then return false end
			local axis = Vector3.new(delta.X / D, 0, delta.Z / D)
			local right = Vector3.new(-axis.Z, 0, axis.X)
			local bend = signedBend()
			local arc = gd.Arc or 0
			local cruise = cruiseSpeed(D)
			local traj = gd.Traj
			local trick = traj ~= "Normal"
			local pts, lens, total
			if trick then
				local apexY = map.pitchY + 66
				local roof = roofAt(map, target.X, target.Z, ball)
				if roof then apexY = math.min(apexY, roof - 18) end
				apexY = math.max(apexY, map.pitchY + 20)
				local okPath, fn = pcall(buildTrickPath, traj, p, target, right, axis, D, goal, bend, arc, cruise, map, apexY)
				if okPath and type(fn) == "function" then
					pts, lens = samplePath(fn, 193)
					total = lens[#lens]
				end
				if not total or total < 1 then trick, traj = false, "Normal" end
			end
			-- a BodyVelocity do chute (filha com o nome do jogador) e a UNICA coisa
			-- que sobrevive na bola: o script do jogo destroe em ~1 frame qualquer
			-- BodyVelocity/BodyForce/filho desconhecido da bola, entao o guia a adota
			-- como motor em vez de criar um mover proprio. O BodyForce "BodyForce" do
			-- jogo (curva do chute) fica: com MaxForce 1e6 na BV ele nao muda o voo.
			local bv = bodyVelocity
			bv.MaxForce = Gd.MAX_FORCE
			bv.P = 4000
			local holdTime = if gd.Hold then math.clamp(tonumber(gd.HoldTime) or 0, 0, 12) else 0
			local g = {
				ball = ball, balls = ball.Parent, goal = goal, target = target, cornerX = cornerX,
				start = p, axis = axis, right = right, D = D, bend = bend, arc = arc, speed = cruise,
				bv = bv, kicker = chr, trick = trick, pts = pts, lens = lens, total = total,
				holdPos = if holdTime > 0 then p else nil,
				holdUntil = if holdTime > 0 then os.clock() + holdTime else nil,
				maxFlight = if trick then math.clamp((total / cruise) * 2 + 1.0, 6, 14) else Gd.MAX_FLIGHT,
				started = os.clock(), done = false,
			}
			guides[ball] = g
			if holdTime > 0 then
				-- silent: nasce parada no ponto do chute; o empurrao sai no fim do
				-- hold, dentro do stepGuide
				push(g, Vector3.new(0, 0, 0))
			else
				local curveAim
				if trick then
					curveAim = pointAt(pts, lens, math.min(total, math.max(2, cruise * 0.04)))
				else
					local lead = math.clamp((cruise * 0.05) / D, 0.02, 0.15)
					curveAim = pathPoint(g, lead)
				end
				local dir = curveAim - p
				dir = if dir.Magnitude < 1e-3 then axis else dir.Unit
				push(g, dir * cruise)
			end
			g.conn = rs.Heartbeat:Connect(function()
				local ok, err = pcall(stepGuide, g)
				if not ok then
					gdLog("erro no guia: " .. tostring(err))
					stopGuide(g, "erro")
				end
			end)
			g.touch = ball.Touched:Connect(function(hit)
				local n = hit.Name
				if n == "Post" or n == "Net" or n == "NetGuard" or n == "Wall" or n == "Goal1" or n == "Goal2" or n == "Goal1_Zone" or n == "Goal2_Zone" then
					stopGuide(g, n)
					return
				end
				if g.holdUntil then return end
				local model = hit:FindFirstAncestorOfClass("Model")
				if not (model and model:FindFirstChildOfClass("Humanoid")) then return end
				-- ignora o chutador e o personagem local; nos primeiros 0.12 s ignora
				-- qualquer pessoa (contato residual do chute), depois so outro jogador para
				if model == g.kicker or model == chr then return end
				if os.clock() - g.started < 0.12 then return end
				stopGuide(g, "jogador")
			end)
			gdLog(string.format(
				"chute teleguiado [%s] -> gol %s cantoX=%.1f speed=%.0f curva=%.1f D=%.0f hold=%.1fs alvo=(%.1f, %.1f, %.1f)",
				traj, goal.label, cornerX, cruise, bend, D, holdTime, target.X, target.Y, target.Z
			))
			return true
		end
		local function gdKick(ball, bv)
			if gd.OnlyShoot then
				local tool = chr and chr:FindFirstChildOfClass("Tool")
				if not tool then return end
				local name = tool.Name
				if name == "Pivot" then name = tool:GetAttribute("PowerAs") or name end
				if name ~= "Shoot" then return end
			end
			local p = ball.Position
			local map = findMap(p)
			if not map then gdLog("sem mapa com Goal1/Goal2 no Workspace") return end
			local goal = pickGoal(map, p)
			-- ja passou da linha do gol escolhido: nao puxa a bola pra tras
			if goal.dir == 1 and p.Z > goal.mouth - 1.0 then return end
			if goal.dir == -1 and p.Z < goal.mouth + 1.0 then return end
			local cornerX = pickCornerX(goal, p)
			local ok, res = pcall(startGuide, ball, bv, goal, cornerX, map)
			if not ok then gdLog("erro no chute: " .. tostring(res)) end
		end
		local gdSeen = setmetatable({}, { __mode = "k" })
		local gdWatch
		local function gdStep()
			for b in ballSet do
				if b.Parent and isBall(b) then
					local bv = b:FindFirstChild(lp.Name)
					if bv and bv:IsA("BodyVelocity") and bv.Velocity.Magnitude >= Gd.KICK_SPEED and gdSeen[b] ~= bv then
						gdSeen[b] = bv
						if not guides[b] then gdKick(b, bv) end
					end
				end
			end
		end
		local function gdSync()
			if gd.on and not gdWatch then
				gdWatch = rs.Heartbeat:Connect(function() xpcall(gdStep, reportError) end)
			elseif not gd.on and gdWatch then
				gdWatch:Disconnect()
				gdWatch = nil
				stopAllGuides("desligado")
			end
		end

		-- ======================== SILENT AIM ========================
		local tabAim = win:Tab("Silent Aim", "eye")
		local passCard = tabAim:Card("Silent Aim Pass", "Corrige a direcao do passe (BodyVelocity com nome do player, >= 40 studs/s) para o aliado mais aberto", { side = "left" })
		local passCtrl = track("passAssist", passCard:Checkbox("Silent Aim Pass", {
			default = false,
			callback = function(v)
				cfg.sp.on = v
				if not v then passAssist.clear() end
				sync()
			end,
		}))
		passCard:Keybind("Silent Aim Pass Key", { default = nil, mode = "Toggle", sync = passCtrl })
		local aimCard = tabAim:Card("Silent Aim", "Curva a bola em voo para o alvo salvo; Set Target marca o ponto no centro da camera. O angler (AngleBarValue 27 com R/T, 13 normal) sempre entra junto com o Silent Aim", { side = "left" })
		local aimCtrl = track("curveAim", aimCard:Checkbox("Silent Aim", {
			default = false,
			callback = function(v)
				setAimFlag("curveAim", v)
				if v then curveAim.lockTarget(true) end
				local ac = refs.aimAngler
				if ac and ac:Get() ~= v then
					ac:Set(v, true)
					setAimFlag("perfectangler", v)
				end
			end,
		}))
		aimCard:Keybind("Silent Aim Key", { default = nil, mode = "Toggle", sync = aimCtrl })
		track("aimMode", aimCard:Segment("Mode", {
			items = { "Legit", "Blatant" }, default = (aimCfg.aimmode == "Blatant") and 2 or 1,
			callback = function(_, name) setAimOpt("aimmode", name) end,
		}))
		track("aimPower", aimCard:Slider("Curve Strength", {
			min = 1, max = 5, step = 0.1, default = aimCfg.aimpower, format = "%.1f",
			callback = function(v) setAimOpt("aimpower", v) end,
		}))
		aimCard:Button("Set Target (camera center)", function() curveAim.lockTarget() end)
		track("aimArrows", aimCard:Checkbox("Arrows (move target)", {
			default = false,
			callback = function(v) setAimFlag("arrows", v) end,
		}))
		track("aimAngler", aimCard:Checkbox("Perfect angler bar (auto no Silent Aim)", {
			default = false,
			callback = function(v) setAimFlag("perfectangler", v) end,
		}))
		track("aimCorner", aimCard:Checkbox("Bola no angulo do meu lado (auto, sem bolinha)", {
			default = false,
			callback = function(v) setAimFlag("autocorner", v) end,
		}))

		local guideCard = tabAim:Card("Teleguiado", "Chute guiado: quando voce chuta (BodyVelocity com o seu nome, >= 45 studs/s), a bola voa ate o canto do gol escolhido", { side = "right" })
		local gdCtrl = track("guide", guideCard:Checkbox("Teleguiado", {
			default = false,
			callback = function(v)
				gd.on = v
				gdSync()
			end,
		}))
		guideCard:Keybind("Teleguiado Key", { default = nil, mode = "Toggle", sync = gdCtrl })
		track("guideTraj", guideCard:Dropdown("Trajectory", {
			items = Gd.TRICKS, default = gd.Traj,
			callback = function(_, name) gd.Traj = name end,
		}))
		track("guideGoal", guideCard:Dropdown("Goal", {
			items = { "Auto", "Gol -Z", "Gol +Z" }, default = gd.Goal,
			callback = function(_, name) gd.Goal = name end,
		}))
		track("guideCorner", guideCard:Dropdown("Corner", {
			items = { "Auto", "Poste esquerdo", "Poste direito", "Centro" }, default = gd.Corner,
			callback = function(_, name) gd.Corner = name end,
		}))
		track("guideAimY", guideCard:Slider("Aim Y (acima da base do gol)", {
			min = 1, max = 11, step = 0.5, default = gd.AimY, format = "%.1f st",
			callback = function(v) gd.AimY = v end,
		}))
		track("guidePower", guideCard:Slider("Power", {
			min = 0.5, max = 3, step = 0.05, default = gd.Power, format = "%.2f x",
			callback = function(v) gd.Power = v end,
		}))
		track("guideMaxSpeed", guideCard:Slider("Max Speed", {
			min = 60, max = 600, step = 10, default = gd.MaxSpeed, format = "%.0f st/s",
			callback = function(v) gd.MaxSpeed = v end,
		}))
		track("guideCurve", guideCard:Slider("Curve", {
			min = 0, max = 40, step = 1, default = gd.Curve, format = "%.0f st",
			callback = function(v) gd.Curve = v end,
		}))
		track("guideCurveRight", guideCard:Checkbox("Curve Right", {
			default = false,
			callback = function(v) gd.CurveRight = v end,
		}))
		track("guideArc", guideCard:Slider("Arc", {
			min = 0, max = 40, step = 1, default = gd.Arc, format = "%.0f st",
			callback = function(v) gd.Arc = v end,
		}))
		track("guideHold", guideCard:Checkbox("Hold (silent)", {
			default = false,
			callback = function(v) gd.Hold = v end,
		}))
		track("guideHoldTime", guideCard:Slider("Hold Time", {
			min = 0, max = 12, step = 0.5, default = gd.HoldTime, format = "%.1f s",
			callback = function(v) gd.HoldTime = v end,
		}))
		track("guideOnlyShoot", guideCard:Checkbox("Only Shoot (tool Shoot)", {
			default = false,
			callback = function(v) gd.OnlyShoot = v end,
		}))
		track("guideVerbose", guideCard:Checkbox("Verbose (log no console)", {
			default = false,
			callback = function(v) gd.Verbose = v end,
		}))

		-- ======================== SKIN + LISTA PRS ========================
		-- Char Skin: copia a aparencia de outro jogador no SEU personagem (visual local)
		local Skin = { target = nil, targetName = nil, keep = false, busy = false, pendingName = "" }
		-- Neste cliente, chamar estes metodos do Players com ":" devolve (Players, id, resultado)
		-- e o primeiro valor vira o "desc"/"model". Usa chamada com ponto (self explicito) e
		-- confere a classe do retorno antes de usar.
		local function skinDesc(id)
			local ok, d = pcall(plrs.GetHumanoidDescriptionFromUserId, plrs, id)
			if ok and typeof(d) == "Instance" and d:IsA("HumanoidDescription") then return d end
			return nil
		end
		local function skinRig(desc, rigType)
			local ok, r = pcall(plrs.CreateHumanoidModelFromDescription, plrs, desc, rigType)
			if ok and typeof(r) == "Instance" and r:IsA("Model") then return r end
			return nil
		end
		local function skinApp(id)
			local ok, m = pcall(plrs.GetCharacterAppearanceAsync, plrs, id)
			if ok and typeof(m) == "Instance" and m:IsA("Model") then return m end
			return nil
		end
		function Skin.resolve(text)
			local name = tostring(text or ""):gsub("^%s+", "")
			name = name:gsub("%s+$", "")
			if name == "" then return nil end
			local lower = name:lower()
			for _, plr in ipairs(plrs:GetPlayers()) do
				if plr.Name:lower() == lower or plr.DisplayName:lower() == lower then
					return plr.UserId, plr.Name
				end
			end
			for _, plr in ipairs(plrs:GetPlayers()) do
				if plr.Name:lower():find(lower, 1, true) or plr.DisplayName:lower():find(lower, 1, true) then
					return plr.UserId, plr.Name
				end
			end
			local ok, id = pcall(plrs.GetUserIdFromNameAsync, plrs, name)
			if ok and type(id) == "number" and id > 0 then return id, name end
			if tonumber(name) then return tonumber(name), name end
			return nil
		end
		local SKIN_R15_PARTS = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
		local function meshKey(id)
			return tostring(id or ""):match("%d+") or ""
		end
		-- Troca as partes do corpo que sao diferentes (cabeca headless, pernas Korblox, pacotes)
		function Skin.swapBody(char, hum, rig)
			local swapped, headSwapped = 0, false
			if hum.RigType == Enum.HumanoidRigType.R15 then
				local neckWas = hum.RequiresNeck
				pcall(function() hum.RequiresNeck = false end)
				for _, name in ipairs(SKIN_R15_PARTS) do
					local old, new = char:FindFirstChild(name), rig:FindFirstChild(name)
					if old and new and old:IsA("MeshPart") and new:IsA("MeshPart") then
						if meshKey(old.MeshId) ~= meshKey(new.MeshId) then
							local clone = new:Clone()
							for _, ch in ipairs(clone:GetChildren()) do
								if ch:IsA("Motor6D") then ch:Destroy() end
							end
							for _, m in ipairs(char:GetDescendants()) do
								if m:IsA("Motor6D") then
									if m.Part0 == old then m.Part0 = clone end
									if m.Part1 == old then m.Part1 = clone end
								end
							end
							for _, ch in ipairs(old:GetChildren()) do
								if ch:IsA("Motor6D") then ch.Parent = clone end
							end
							clone.CFrame = old.CFrame
							clone.Anchored = false
							clone.Parent = char
							old:Destroy()
							swapped = swapped + 1
							if name == "Head" then headSwapped = true end
						else
							pcall(function() old.Color = new.Color end)
						end
					end
				end
				task.delay(1, function()
					pcall(function() hum.RequiresNeck = neckWas end)
				end)
			else
				-- R6: cabeca (headless etc.) = SpecialMesh da cabeca; braços/pernas de
				-- pacote vem como CharacterMesh (copiados depois)
				local head, newHead = char:FindFirstChild("Head"), rig:FindFirstChild("Head")
				if head and newHead then
					local oldMesh = head:FindFirstChildOfClass("SpecialMesh")
					local newMesh = newHead:FindFirstChildOfClass("SpecialMesh")
					local differs = (oldMesh == nil) ~= (newMesh == nil)
					if oldMesh and newMesh then
						differs = meshKey(oldMesh.MeshId) ~= meshKey(newMesh.MeshId) or oldMesh.MeshType ~= newMesh.MeshType
							or oldMesh.Scale ~= newMesh.Scale or oldMesh.Offset ~= newMesh.Offset or meshKey(oldMesh.TextureId) ~= meshKey(newMesh.TextureId)
					end
					if differs then
						if oldMesh then oldMesh:Destroy() end
						if newMesh then newMesh:Clone().Parent = head end
						swapped = swapped + 1
					end
					pcall(function() head.Transparency = newHead.Transparency end)
				end
				for _, name in ipairs({ "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
					local old, new = char:FindFirstChild(name), rig:FindFirstChild(name)
					if old and new then pcall(function() old.Color = new.Color end) end
				end
			end
			return swapped, headSwapped
		end
		-- Copia attachments que faltam (HairAttachment, HatAttachment, FaceFrontAttachment...)
		function Skin.ensureAttachments(char, source)
			for _, srcPart in ipairs(source:GetChildren()) do
				if srcPart:IsA("BasePart") then
					local mine = char:FindFirstChild(srcPart.Name)
					if mine then
						for _, at in ipairs(srcPart:GetChildren()) do
							if at:IsA("Attachment") and not mine:FindFirstChild(at.Name) then
								at:Clone().Parent = mine
							end
						end
					end
				end
			end
		end
		-- Solda um acessorio que ja esta dentro do personagem: 1) attachment de mesmo
		-- nome (HairAttachment, HatAttachment...); 2) fallback: topo da cabeca
		function Skin.weldAccessory(char, acc)
			local handle = acc:FindFirstChild("Handle")
			if not handle then return false end
			for _, ch in ipairs(handle:GetChildren()) do
				if ch:IsA("Weld") or ch:IsA("WeldConstraint") then
					local usable = true
					if ch:IsA("Weld") then
						local p0, p1 = ch.Part0, ch.Part1
						usable = p0 ~= nil and p1 ~= nil and p0 ~= p1 and (p0 == handle or p1 == handle)
						if usable then
							local cur, inside = (p0 == handle) and p1 or p0, false
							while cur do
								if cur == char then inside = true break end
								cur = cur.Parent
							end
							usable = inside
						end
					end
					if usable then return true end
					ch:Destroy()
				end
			end
			-- 1) so partes do corpo: nunca soldar em outro acessorio
			for _, at in ipairs(handle:GetChildren()) do
				if at:IsA("Attachment") then
					for _, part in ipairs(char:GetDescendants()) do
						local isBody = part:IsA("BasePart") and part ~= handle
							and not (part.Parent and part.Parent:IsA("Accoutrement"))
						if isBody then
							local target = part:FindFirstChild(at.Name)
							if target and target:IsA("Attachment") then
								local weld = Instance.new("Weld")
								weld.Name = "AccessoryWeld"
								weld.Part0, weld.Part1 = part, handle
								weld.C0, weld.C1 = target.CFrame, at.CFrame
								weld.Parent = handle
								handle.CFrame = part.CFrame * weld.C0 * weld.C1:Inverse()
								return true
							end
						end
					end
				end
			end
			-- 2) fallback: topo da cabeca
			local head = char:FindFirstChild("Head")
			if not head then return false end
			local at = handle:FindFirstChildWhichIsA("Attachment")
			local top = CFrame.new(0, head.Size.Y / 2, 0)
			local weld = Instance.new("Weld")
			weld.Name = "AccessoryWeld"
			weld.Part0, weld.Part1 = head, handle
			weld.C0 = at and (top * at.CFrame:Inverse()) or top
			weld.C1 = CFrame.identity
			weld.Parent = handle
			handle.CFrame = head.CFrame * weld.C0 * weld.C1:Inverse()
			return true
		end
		-- R6: clona o acessorio e solda na mao. Os welds antigos do clone apontam para a
		-- cabeca do rig de origem (fora do workspace) e nao atuam, entao saem junto.
		function Skin.addAccessoryR6(char, item)
			local clone = item:Clone()
			local handle = clone:FindFirstChild("Handle")
			if not handle then clone:Destroy() return false, false end
			local hadLayers = false
			for _, ch in ipairs(handle:GetChildren()) do
				if ch:IsA("WrapLayer") or ch:IsA("WrapTarget") then
					ch:Destroy()
					hadLayers = true
				elseif ch:IsA("Weld") or ch:IsA("WeldConstraint") or ch:IsA("Motor6D") then
					ch:Destroy()
				end
			end
			handle.Anchored, handle.CanCollide, handle.Massless = false, false, true
			handle.LocalTransparencyModifier = 0
			clone.Parent = char
			if not Skin.weldAccessory(char, clone) then
				clone:Destroy()
				return false, hadLayers
			end
			return true, hadLayers
		end
		-- ViewportFrame nao simula fisica: aplica os welds na mao antes de renderizar.
		-- O rig de CreateHumanoidModelFromDescription ja vem com AccessoryWeld, mas o
		-- Handle so encosta no corpo quando a fisica roda; no viewport ele fica parado
		-- na posicao crua do template (longe do personagem) e o cabelo sai da cabeca.
		function Skin.snapAccessoryWelds(model)
			local snapped = 0
			local function applyWeld(handle, weld)
				local p0, p1 = weld.Part0, weld.Part1
				if not p0 or not p1 or p0 == p1 then return false end
				if p0 == handle then
					handle.CFrame = p1.CFrame * weld.C1 * weld.C0:Inverse()
					return true
				elseif p1 == handle then
					handle.CFrame = p0.CFrame * weld.C0 * weld.C1:Inverse()
					return true
				end
				return false
			end
			local function snapHandle(handle)
				local done = false
				for _, ch in ipairs(handle:GetChildren()) do
					if ch:IsA("Weld") and applyWeld(handle, ch) then done = true end
				end
				return done
			end
			for _, acc in ipairs(model:GetChildren()) do
				if acc:IsA("Accessory") then
					local handle = acc:FindFirstChild("Handle")
					if handle then
						local done = snapHandle(handle)
						if not done and Skin.weldAccessory(model, acc) then done = snapHandle(handle) end
						if done then snapped = snapped + 1 end
					end
				end
			end
			return snapped
		end
		function Skin.apply(userId)
			local char = lp.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum then return false, "personagem nao encontrado" end
			local desc = skinDesc(userId)
			-- fonte da aparencia: rig completo montado a partir da descricao (corpo + acessorios + roupas)
			local source, isRig = nil, false
			if desc then
				local rig = skinRig(desc, hum.RigType)
				if rig then source, isRig = rig, true end
			end
			if not source then
				local model = skinApp(userId)
				if model then source = model end
			end
			if not source then
				if desc and pcall(function() hum:ApplyDescription(desc) end) then
					return true, nil, 0, 0
				end
				return false, "nao consegui carregar a aparencia desse jogador"
			end
			pcall(function() hum:RemoveAccessories() end)
			for _, ch in ipairs(char:GetChildren()) do
				if ch:IsA("Accessory") or ch:IsA("Shirt") or ch:IsA("Pants") or ch:IsA("ShirtGraphic") or ch:IsA("BodyColors") or ch:IsA("CharacterMesh") then
					ch:Destroy()
				end
			end
			local swapped, headSwapped = 0, false
			if isRig then
				local okS, n, h = pcall(Skin.swapBody, char, hum, source)
				if okS then swapped, headSwapped = n, h end
			end
			pcall(Skin.ensureAttachments, char, source)
			local accessories, layered = 0, 0
			for _, item in ipairs(source:GetChildren()) do
				if item:IsA("Accessory") then
					if hum.RigType == Enum.HumanoidRigType.R15 then
						if pcall(function() hum:AddAccessory(item) end) then
							accessories = accessories + 1
						else
							local clone = item:Clone()
							clone.Parent = char
							accessories = accessories + 1
						end
					else
						local okAdd, hadLayers = Skin.addAccessoryR6(char, item)
						if okAdd then
							accessories = accessories + 1
							if hadLayers then layered = layered + 1 end
						end
					end
				elseif item:IsA("Shirt") or item:IsA("Pants") or item:IsA("ShirtGraphic") or item:IsA("BodyColors") or item:IsA("CharacterMesh") then
					item.Parent = char
					if item:IsA("CharacterMesh") then swapped = swapped + 1 end
				end
			end
			local myHead = char:FindFirstChild("Head")
			local newHead = source:FindFirstChild("Head")
			if myHead and newHead and not headSwapped then
				local newFace = newHead:FindFirstChildOfClass("Decal")
				local oldFace = myHead:FindFirstChildOfClass("Decal")
				if oldFace then oldFace:Destroy() end
				if newFace then newFace:Clone().Parent = myHead end
			end
			if source ~= char and source.Parent == nil then pcall(function() source:Destroy() end) end
			return true, nil, accessories, swapped, layered
		end
		function Skin.run(userId, label)
			if Skin.busy then
				tcsNotify("Skin: aguarde, ainda aplicando a skin anterior")
				return
			end
			Skin.busy = true
			task.spawn(function()
				local okA, a, err, count, parts, layered = pcall(Skin.apply, userId)
				Skin.busy = false
				local ok = okA and a
				if not okA then err = tostring(a) end
				local msg = ok
					and ("Aplicada: " .. tostring(label) .. " (" .. tostring(count or 0) .. " acessorios, " .. tostring(parts or 0) .. " partes do corpo" .. ((layered or 0) > 0 and (", " .. layered .. " em camada 3D ajustados") or "") .. ")")
					or ("Falhou: " .. tostring(err))
				tcsNotify("Skin: " .. msg)
			end)
		end
		conns[#conns + 1] = lp.CharacterAdded:Connect(function()
			if Skin.keep and Skin.target then
				task.wait(1.5)
				Skin.run(Skin.target, Skin.targetName)
			end
		end)
		-- Preview 3D da skin (viewport) antes de aplicar
		function Skin.previewName(text)
			local vp = Skin.viewport
			if not (vp and vp.viewport and vp.viewport.Parent) then return end
			Skin.previewToken = (Skin.previewToken or 0) + 1
			local token = Skin.previewToken
			task.spawn(function()
				if tostring(text or ""):match("^%s*$") then
					vp:SetModel(nil)
					vp:SetText("Digite um nome e aperte Enter para ver a skin")
					return
				end
				vp:SetText("carregando...")
				local id = Skin.resolve(text)
				if token ~= Skin.previewToken then return end
				if not id then
					vp:SetModel(nil)
					vp:SetText("Jogador nao encontrado")
					return
				end
				local char = lp.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local rigType = hum and hum.RigType or Enum.HumanoidRigType.R15
				local desc = skinDesc(id)
				local rig = desc and skinRig(desc, rigType) or nil
				if token ~= Skin.previewToken then
					if rig then rig:Destroy() end
					return
				end
				if not rig then
					rig = skinApp(id)
					if token ~= Skin.previewToken then
						if rig then rig:Destroy() end
						return
					end
				end
				if not rig then
					vp:SetModel(nil)
					vp:SetText("Nao consegui carregar o preview")
					return
				end
				for _, d in ipairs(rig:GetDescendants()) do
					if d:IsA("BaseScript") or d:IsA("WrapLayer") then d:Destroy() end
				end
				for _, acc in ipairs(rig:GetChildren()) do
					if acc:IsA("Accessory") then pcall(Skin.weldAccessory, rig, acc) end
				end
				Skin.snapAccessoryWelds(rig)
				pcall(function() rig.HumanoidRootPart.Anchored = true end)
				if token ~= Skin.previewToken then rig:Destroy() return end
				if vp.viewport and vp.viewport.Parent then
					vp:SetModel(rig)
					vp:SetText("")
				else
					rig:Destroy()
				end
			end)
		end
		-- Jogadores da season 17 por classe e posicao (dados gerados)
		local PRS_PLAYERS = {
    ["X"] = {
        ["MID"] = {
            {"aerovah","32842961"}, {"defantastico","632590827"}, {"mezmerised","107923435"},
        },
        ["FWD"] = {
            {"ElShaarawyPro","51593994"}, {"veIverde","78420202"},
        },
    },
    ["S+"] = {
        ["MID"] = {
            {"j5mes","39693661"}, {"Vaylon","71319784"},
        },
        ["FWD"] = {
            {"jessnaldo","318826640"},
        },
    },
    ["S"] = {
        ["DEF"] = {
            {"brianbrobs","1713828103"}, {"Jack924833","1156742"}, {"Jaldini","17573238"},
            {"k6irz","1722460591"}, {"yakarll","45731407"},
        },
        ["MID"] = {
            {"AlmondMiIkJR","3899471281"}, {"fantasy111111111111","921112867"}, {"frreeezz","24863186"},
            {"playoffskinq","43134643"}, {"RebeIinq","52639150"}, {"toiIetdoodoo","716027342"},
            {"vnpthu","18925142"}, {"xyxyxxyxyxyxyxyxy","53227906"},
        },
        ["FWD"] = {
            {"killzoneshade","3217330220"}, {"legend1nho","33849840"}, {"rightleftsent","605053496"},
            {"taxmansato","184297807"},
        },
        [""] = {
            {"DinhoXI","19679492"},
        },
    },
    ["S-"] = {
        ["DEF"] = {
            {"airskillz","536682421"}, {"dannyvoetballer","51701280"}, {"omarclampzs","115342437"},
            {"Ozueki","1214557337"},
        },
        ["MID"] = {
            {"bruncatchingfire","48855960"}, {"madapple2","22725896"}, {"neymzrr","1236116064"},
        },
        ["FWD"] = {
            {"bennasson","2119303"}, {"oxIade","77802954"}, {"y3cc","16997192"},
        },
    },
    ["A+"] = {
        ["GK"] = {
            {"danieIfly","494397074"},
        },
        ["DEF"] = {
            {"5pnf","992446378"}, {"Rodrxygoo","1881077728"},
        },
        ["MID"] = {
            {"barbkoumpo","679815091"}, {"CoolBoyFromGod","71430859"}, {"wizente","521142485"},
        },
        ["FWD"] = {
            {"alvarrenz","530399970"}, {"donmiago","16952631"}, {"suzukicIub","284702526"},
        },
        [""] = {
            {"lopezcchi","272710461"},
        },
    },
    ["A"] = {
        ["GK"] = {
            {"aaIper","881715846"}, {"andryypah","863367185"}, {"fazaldo","3087573928"},
            {"josh85940","10143424"}, {"kenstegen","3238005970"}, {"wolokru","138608158"},
        },
        ["DEF"] = {
            {"bogati95","30183975"}, {"cannxn","21939472"}, {"coryesta","47214331"},
            {"diinerooo","39767232"}, {"guzuwan","139852301"}, {"hatakefenomeno","23366350"},
            {"lillax2","100762624"}, {"Maluzur","2048704470"}, {"princessmohid","387057028"},
            {"thixgo","98261647"}, {"thznderr","485150277"}, {"varane88743","49738208"},
            {"zxanos","1211532328"},
        },
        ["MID"] = {
            {"bestplayerinprs","89333907"}, {"brvnofalcon","74085892"}, {"FeliipeeF","191254588"},
            {"geet121","161749386"}, {"holo","20465410"}, {"hyperekez","101867050"},
            {"itsabooktew1","6191224390"}, {"Iuqzz","355407455"}, {"PigeonGod","54436764"},
            {"PLAATINI","762668671"}, {"seyokani","272778962"}, {"spillable","161462222"},
            {"talenttt","3947916"}, {"tsukitosuppon","240914790"}, {"wanvh","373447102"},
            {"youngvampleo","909268693"}, {"yourstrulypay","5790387747"},
        },
        ["FWD"] = {
            {"BaIeonic","185462239"}, {"eva1uated","34209320"}, {"flewxor","32112198"},
            {"kadirfenomeno","1152659627"}, {"Misjudgee","682389939"},
        },
        [""] = {
            {"FeIiipeeF","4421090442"}, {"hannahwells","40896160"}, {"IkerElite","61868734"},
            {"Iopezcchi","11061310008"}, {"rnesmer","1670247"}, {"vanoista","3140954626"},
        },
    },
    ["A-"] = {
        ["GK"] = {
            {"deadbydawnnnnnnnnnnn","7861989052"}, {"neta14251","2347258188"},
        },
        ["DEF"] = {
            {"ait_g","1823727786"}, {"jogaboonito","44814684"}, {"kot66x","60505242"},
            {"mostafa352","35662645"}, {"mvrrzk","263753523"}, {"paintbully","61178069"},
            {"pembeIe","50828594"}, {"snowkidrocket","173193370"}, {"synccia","1081031540"},
            {"wernahh","72604608"},
        },
        ["MID"] = {
            {"holhancruyff","65535707"}, {"puyafon","516195011"}, {"sydneymerzzy","289111778"},
        },
        ["FWD"] = {
            {"84077a2762","350363900"}, {"ipxord","2008067812"}, {"pIaatini","2065499994"},
            {"spiIIable","92961430"}, {"xAsura_99","75098608"},
        },
        [""] = {
            {"Pavleovic","696432304"}, {"soleoxys","1138473230"},
        },
    },
    ["B+"] = {
        ["DEF"] = {
            {"ct3nth","585441220"}, {"exskravagant","37327842"}, {"joash1","47368856"},
            {"markez1222","171868925"}, {"mathct17","845312395"}, {"mvrata","199263167"},
            {"rmurzi","1433314655"}, {"savic571","1113171522"},
        },
        ["MID"] = {
            {"deIIanos","1204609210"}, {"oleksnajp","76801232"}, {"olliefenomeno","547558338"},
            {"SupaaAmazing","43238014"}, {"xslazuri","23015368"}, {"YerysStorm","1043165671"},
        },
        ["FWD"] = {
            {"caltiku","2215264778"}, {"dylz571","4059967015"}, {"kruzaro","124685504"},
            {"sorcererrrrrrrrrrr","156035668"}, {"souIarez","247665870"}, {"turkishkingvon","3067547614"},
        },
        [""] = {
            {"MaanuuMineGirl","365693826"}, {"recrystallize","284982279"},
        },
    },
    ["B"] = {
        ["GK"] = {
            {"Acizyoh","3471285288"}, {"bushik2025","4265874209"}, {"classona","2777495285"},
            {"egginhoo","41840059"}, {"fairtachi","1876783115"}, {"hooyobeater","89771747"},
            {"Iisandroo","3695815957"}, {"ouunas","1150417329"}, {"playoffstroopz","510689632"},
            {"seaIita","123534659"}, {"techniccal","2253393191"}, {"veiIao","1174549599"},
        },
        ["DEF"] = {
            {"abduIito","532476742"}, {"actikek","591375591"}, {"aerorvah","124984116"},
            {"Agronomo8901","340295276"}, {"aIIstarsal","2802600589"}, {"alexxwrId","421881070"},
            {"alyxdxx","527441601"}, {"arauxho","185466329"}, {"baIjeeet","61670153"},
            {"chrzmo","93163230"}, {"d3seried","402480455"}, {"Direzy3K","651635911"},
            {"disaa091","3096361280"}, {"Doctcrr","455327290"}, {"Donpolluzz","1500234495"},
            {"DUCTIAC","1508895940"}, {"ecclusion","47216400"}, {"edvzar","229382886"},
            {"efekkt","525665277"}, {"ellliottf","462094976"}, {"fuujimaru","1906529"},
            {"girattiina","7491239"}, {"graduationbear5","1441666450"}, {"hesjonnytw_n","46195281"},
            {"iIyam0nesy","51948518"}, {"ins2k","605183246"}, {"j5rdi","13140154"},
            {"jaIennb","64036049"}, {"Jaxiferr","324464"}, {"jewnaIdo","192648561"},
            {"jpipua","20048654"}, {"kelmi10x","1506263075"}, {"Khyor","293247588"},
            {"kumali444","1058552373"}, {"Lejzard","16980159"}, {"luzifur","19094330"},
            {"megutrap","1193605445"}, {"mendyfenomeno","1820541405"}, {"MlodyZielu","4193839500"},
            {"MostHatedRef","38457451"}, {"n5ves","1262208074"}, {"ninjisso","97276240"},
            {"njarco","202638421"}, {"poIo_g6","60727270"}, {"pret_oncio","263158499"},
            {"R_Marquez4","63251985"}, {"roblox_user_1054819389","1054819389"}, {"sIayeerrr","325711420"},
            {"sincerelyjays","56833043"}, {"Southparkccartman","921342624"}, {"t0fIan","535547469"},
            {"tevvXI","26225177"}, {"TheMinecrafter2005","59819345"}, {"Tsugihaagu","100546839"},
            {"twistza","84602843"}, {"tylrzo","246985263"}, {"unicorncartiboy67","2736222920"},
            {"wreckz00","75302955"}, {"Xeeted","41563134"}, {"yattorei","3510065312"},
        },
        ["MID"] = {
            {"abdullahtaha","122996756"}, {"aboutr3ka","140113157"}, {"aklivev","1506670"},
            {"b9gss","806664603"}, {"BinVokrium","1213113753"}, {"deishira","1963733388"},
            {"DeluxeBandz","593100983"}, {"dukedennis9205","382106599"}, {"dvnny1","1368803325"},
            {"eepyfelinor","1566586793"}, {"fexzema","121634350"}, {"FinalSeasonEren","36226443"},
            {"frimpvng","1784079664"}, {"haIessi","24130033"}, {"hiruhikoo","333331099"},
            {"i_Sieg","150126399"}, {"k8xza","327272475"}, {"koroshuffle","1610716631"},
            {"Kubenso","38973287"}, {"lIaavish","14113470"}, {"mahamood1","2226202447"},
            {"MaIouda","479617705"}, {"maxnxldo","293734642"}, {"maxproflt","89940126"},
            {"Mazadonha","1403114960"}, {"mazasaku","56055373"}, {"Mellefy","37929006"},
            {"Mizirla","144077643"}, {"nepzos","2746834709"}, {"OssieNomae","13264355"},
            {"pistonracer95","225314503"}, {"reIajao","163040652"}, {"rijkkq","433723900"},
            {"RoIanheimer","324615465"}, {"rube_vn","84333690"}, {"s4nchez","78126395"},
            {"sequ8741","1293970762"}, {"shihouuin","1331159534"}, {"syIvasco","232003366"},
            {"tadveo","413957321"}, {"teozua","164847952"}, {"trulzoNR1","64969865"},
            {"ttheek","51067999"}, {"uzumak6i","343620256"}, {"vaampz00","3969479946"},
            {"vettehawqz","295970191"}, {"vexzema","508865433"}, {"vuressi","424357786"},
            {"xenoirss","1073148459"}, {"your2slowbrev","2274256972"}, {"zentrycal","285437762"},
            {"zswarr","208610488"}, {"zulstyy","227918140"}, {"zzTIKITAKAc","1877748980"},
        },
        ["FWD"] = {
            {"3wqm","310124427"}, {"9m9b9","821613944"}, {"arsenxiks","1119578353"},
            {"awaysera","108921612"}, {"brothermanbill4","330006033"}, {"cliqovic","46540974"},
            {"cornziii","111729984"}, {"Daramyy","139175178"}, {"Dismalbeni","429320160"},
            {"div1lacazette","336738828"}, {"ex_gunx","1228733218"}, {"exvione","329596309"},
            {"ietsunaa","29571711"}, {"jeokeres","1456619123"}, {"kaanesta","1940828292"},
            {"kuwdai","125413287"}, {"lewanvoltski","88422760"}, {"marlosic","43162112"},
            {"OsterwoIde","257645277"}, {"Overr_Rated","25348573"}, {"PortgasDAccen","24506773"},
            {"probatikan35","111130527"}, {"Ronalduurr","29491076"}, {"THEGRUSHER202386","2530542985"},
            {"woxicf","2413464856"}, {"yazive","1258278144"}, {"Ziomowskii","39440702"},
            {"Zorukiri","3490029494"},
        },
        [""] = {
            {"4Maxino","269146688"}, {"aamerison","136695315"}, {"abatezua","310820147"},
            {"AbsalomAbstract","182225982"}, {"aeroware","7732009"}, {"aerzova","394330613"},
            {"arkeltz","506340292"}, {"Aspectiex","333838520"}, {"b5angs","1557956212"},
            {"b6Ilhog","360710463"}, {"BaIaur","238875519"}, {"baIenzi","355865099"},
            {"batmanguy432","41155226"}, {"blockblazer","8079"}, {"box2boxcm","3308414827"},
            {"boywhoplayedtheharp","205214435"}, {"casabIancos","1216759533"}, {"chillthrillzbroxd","2357628292"},
            {"chimoc846","714064102"}, {"clxnzo95","66609671"}, {"cqfwbnkr","91649386"},
            {"CW_8","1099200747"}, {"DarkKnight_2231","1811980220"}, {"dexln","1362265087"},
            {"dh2008","388406"}, {"doomsekkau","62871757"}, {"dreamgirlwaIIahi","1058603701"},
            {"ecIues","412561638"}, {"F4ear1ess","862674362"}, {"fathercovats","541401079"},
            {"FireDarkNinja123","93150295"}, {"foreverandai","27748512"}, {"frubit","301965072"},
            {"fujisukii","3381107955"}, {"Gentusso","604796559"}, {"goatnaldo","309641652"},
            {"guitovsky","133316806"}, {"hozla","23244172"}, {"hundredhazes","97310600"},
            {"HunterGisi","34211010"}, {"I4zua","2594831258"}, {"idonthaveaname001001","1627077605"},
            {"Iexuc","78823976"}, {"ii_richcoolkid","1588283204"}, {"Iockinn","1487862562"},
            {"Iou_is","769297349"}, {"Iowskii","453175021"}, {"ivejikara","2368220213"},
            {"jasowskii","535047567"}, {"juandsthree","1642229018"}, {"kaligoI","519225666"},
            {"kevuyay","53469055"}, {"kwayable","34448274"}, {"Kyuvla","362753577"},
            {"MAXVOLTAGEEEEE","3028475765"}, {"Medorya1000","1200682726"}, {"mrkeeps33","317332958"},
            {"naxe86","158968194"}, {"nordjacky","58330570"}, {"NYANKEB","213479569"},
            {"Omaraxoo","137188157"}, {"osshupureya","558000537"}, {"pachowilian","89860553"},
            {"Phaazd","112674648"}, {"polishprincematisol","365251837"}, {"prodbysavo","2417281821"},
            {"redable7","3394026886"}, {"regIorify","268384411"}, {"repsuro","156833895"},
            {"seirosso","4011508825"}, {"shyne2202","92482487"}, {"skagtrendy","220456332"},
            {"socitay","5199509"}, {"spiritfalI","212589788"}, {"SportCenterMain","1563441066"},
            {"srthuurr","4616215563"}, {"sydueli","98534198"}, {"szller","61108651"},
            {"termatioo","523627308"}, {"thomymonopoly","183384743"}, {"tysovicc","266820256"},
            {"v4quez","3517293155"}, {"vt1e","938459266"}, {"vvw7y","4779713711"},
            {"Vynvi","133334164"}, {"wvyvw","7279154"}, {"xFixLeox","2594033728"},
            {"Xinigiri","19457663"}, {"y8ze","1287333585"}, {"yeezuscIub","182771042"},
            {"Yexinano","381503053"}, {"yousef5767","69648350"}, {"yulesddeuchi","2835445348"},
            {"zangetsuski","3410078"}, {"ze9_ryy","7649589428"}, {"zewrrle","1471690"},
            {"zzhhbba","2205606027"},
        },
    },
    ["B-"] = {
        ["GK"] = {
            {"aimannbv","252313289"}, {"armantinez","2615995724"}, {"cakelover58","50966085"},
            {"CarveIa","2336969411"}, {"shimaidon","33095856"}, {"wowcash123","1318945589"},
            {"Xyeqe","1040012457"}, {"y4chiho","1686574621"},
        },
        ["DEF"] = {
            {"alexis70743","824224448"}, {"anasclamps","290203387"}, {"bananashuffleklae","679607726"},
            {"calvadini","58045669"}, {"ELCHILENO_56789","1785234507"}, {"enturai","488627098"},
            {"esoveIa","465889982"}, {"etzrnaI","246889842"}, {"Gattaccio88","617249032"},
            {"guwap70","1700094250"}, {"impeccibIe","1184698213"}, {"intimidors","914273293"},
            {"inzagqii","1430603413"}, {"jorgedani","89508705"}, {"kewpiemon","127633361"},
            {"Kinxftw","1676591799"}, {"LunaIaaaaaaaaaaaaaaa","3294475455"}, {"mete7104","254746304"},
            {"monki_lol","350978195"}, {"noobzivic","275622646"}, {"obafu","342115790"},
            {"om_ena","109924985"}, {"puardiola","69953599"}, {"Runningjack7","373778346"},
            {"sann8741","4719679007"}, {"smottii","439218621"}, {"sorcererrrrrrrrrr","649517415"},
            {"stanvley","43580169"}, {"thunder65q","866467179"}, {"Thxmore","72816046"},
            {"torezoi","85901387"}, {"tvyukishi","158175347"}, {"wahhthu","157822522"},
            {"wqmh","418257196"}, {"yequz","1794239690"}, {"yezyoh","154861053"},
            {"ypbd","418310680"},
        },
        ["MID"] = {
            {"achvuo","647574866"}, {"ake9205","199968732"}, {"akumaki","47221537"},
            {"C9eebee","3260568"}, {"cIassplayer","4727850550"}, {"flametom2","42026207"},
            {"hawkxv","151310099"}, {"khusxnov","74285996"}, {"lewessi","34203044"},
            {"nozaxio","2912819014"}, {"skjaer","298755103"}, {"trax22x","1362762640"},
            {"uharryy","506695446"},
        },
        ["FWD"] = {
            {"Jawad690","71165145"}, {"jewchenko","2938101088"}, {"KOBE_MODE","38460730"},
            {"LuisSuarezHD","78742377"}, {"moreiras88","1797831551"}, {"vemoyra","25875814"},
        },
        [""] = {
            {"destt_ro","73551924"}, {"huncka","745810765"}, {"melorxz","1443056032"},
            {"SkibidiPookieDooks","36852955"}, {"zythencia","50974915"},
        },
    },
    ["C+"] = {
        ["GK"] = {
            {"nojzibalt","4130250139"}, {"sonic2_k","1112957226"},
        },
        ["DEF"] = {
            {"aci7d","150441004"}, {"augustine22922","1521724002"}, {"BlackMahrez","109744459"},
            {"BlackNapaImHD","47855689"}, {"IIaavish","384030337"}, {"jewkeres","3005819767"},
            {"LaPeaceeeeeeee","281308551"}, {"lyrissen","1921594049"}, {"newjjeansot5","1492752036"},
            {"OurConsuls","122403829"},
        },
        ["MID"] = {
            {"0liseh","2817696577"}, {"aouaar","85093470"}, {"dry2wet2","4793976011"},
            {"lvan65q","165342882"}, {"metalzxs","1776868495"}, {"Remixowskii","106725058"},
            {"screenezzi","1897833955"}, {"Sizohu","56052808"}, {"smartest010101010101","386838374"},
            {"ss6ge","373405045"}, {"unnovic","1530542476"}, {"yazoah","1008745071"},
            {"yxizfb7jfcrkzka3ntqs","148758678"},
        },
        ["FWD"] = {
            {"bonfyz","105240067"}, {"gunmansai","2428132289"}, {"liban0250","134157081"},
            {"playfuI00","403198729"}, {"raxz_y","3469034353"}, {"spidabobo","97850315"},
        },
        [""] = {
            {"47SL_Party","1624022771"}, {"iIusionista","90677849"}, {"jayyfujisaka","1532861014"},
            {"redsterest","546883702"}, {"slimboyfat5","198931041"}, {"zzonaeli","609973051"},
        },
    },
    ["C"] = {
        ["GK"] = {
            {"brx2wet2","572228466"}, {"realaviyan","4030724581"}, {"wodifulbro","290102255"},
        },
        ["DEF"] = {
            {"4_sd","16744283"}, {"6lubs","79426452"}, {"bemzuma","11310643"},
            {"centerblacks","2008602662"}, {"chumbowamba","36320602"}, {"crashingstaars","300305715"},
            {"Cruzelro","75981102"}, {"Djkembe_Mutumbo","307009253"}, {"dranktaIk","176282157"},
            {"dreaamsmoneycanbuy","1211851907"}, {"eluunai","2213006482"}, {"ev4rn","1146608321"},
            {"fearazaki","3957055468"}, {"I5axr","3592225707"}, {"ioxua","96528146"},
            {"irineudosparanaue","543631910"}, {"Ithiliah","3156031704"}, {"jossinatra","146463086"},
            {"karIsbakk","1878419184"}, {"killIIerr","895156141"}, {"kokxskii","92602984"},
            {"lehoud","1174257129"}, {"lIlIllIllllIlII","474472571"}, {"mznnyy","70193945"},
            {"s0I17","78809861"}, {"samxxz","23550277"}, {"sincerelyruds","81614918"},
            {"Snip3rWeb","2563164612"}, {"Verkerz","514217001"}, {"wazhay","97384048"},
        },
        ["MID"] = {
            {"3jsky","17896811"}, {"3xhor","2315115500"}, {"aboodietake6","1641490681"},
            {"akrr18241","1046923048"}, {"angelaaItonen","469644291"}, {"ardatouchdown","3812992451"},
            {"aurechi","198780750"}, {"bernardo1212","71165702"}, {"eternaIjoe","7431953058"},
            {"fudges_s","1458749962"}, {"h5zard","269605147"}, {"immoniit","31026162"},
            {"keirrdes","1741310292"}, {"ketzaki","334150621"}, {"kymenezz","1195893909"},
            {"lsmiAli","432746377"}, {"maxijnders","573308550"}, {"n8e","663725"},
            {"poutsiu","146932952"}, {"TempoController","70006428"}, {"VictoryFairyKarina","712740108"},
            {"VlahoIic","79271677"}, {"vukazii","1509965672"}, {"y6yq","5536506360"},
        },
        ["FWD"] = {
            {"7ornaldo","1903499785"}, {"hazuBSmith","12137884"}, {"KakaViBritannia","155194139"},
            {"keIechii","3052214939"}, {"maguuyuki","4267044864"}, {"neonbIeuu","29575963"},
            {"newworIdking","198436183"}, {"quincyprome","3213686249"}, {"Robbennn","32703739"},
            {"soakje","153593634"}, {"valkjaer","36260853"}, {"xrinhoo","1198101302"},
        },
        [""] = {
            {"03sdw","2846920904"}, {"0Domo1","89569790"}, {"45wakes","1916445776"},
            {"47byx","2594267462"}, {"4Iuca","149837620"}, {"7KOZUI","523412195"},
            {"7rxckk","180053970"}, {"9ab_d","120887100"}, {"a_963","506236503"},
            {"adz6no","2798331827"}, {"agueIo","501238591"}, {"ahttuso","596543819"},
            {"Alanzokas","684167107"}, {"AmoKenechi","1450158409"}, {"apitsinatra","529576092"},
            {"arovuz","111832472"}, {"arthurnaIta","81909299"}, {"aw0ncy","5212097993"},
            {"awakenaldo","739579129"}, {"babaIunde","386785457"}, {"Barrierzs","1192195598"},
            {"BloodyBerin","358943978"}, {"BRQUV","36189923"}, {"bruno2311","167432597"},
            {"bryynzoh","318151538"}, {"CaliOnTheRun","2862509961"}, {"Cam10042003","181980607"},
            {"Camzzfr","2562543478"}, {"canceIoo","762928460"}, {"cartiIIage","1982139535"},
            {"cCcCcRonaldocCcCc","489989899"}, {"ccssd","58356761"}, {"CHRIS1TTYT","1982706243"},
            {"chroones","7143429746"}, {"clement6263","847969002"}, {"Cliqesired","159413423"},
            {"coeiio65","73063274"}, {"costerani","813547808"}, {"CoxaDoidoFiuFiu","635292343"},
            {"cubarsii","65976462"}, {"cyntheses","250398209"}, {"Danyadubh","574010852"},
            {"davzua","4993483585"}, {"dawixvv","503387359"}, {"deuIofeuz","16898061"},
            {"deuusoo","130182593"}, {"Dimessiez","1966633909"}, {"DivineVarious","115494415"},
            {"domukas7","37123470"}, {"drowsyfelinor","83451472"}, {"EasyMoneyyySniperr","306662340"},
            {"edsonsheIby","661536304"}, {"ElSalVador8978","3213752727"}, {"emir7977","125328076"},
            {"empaeus","88977873"}, {"endlzno","992333209"}, {"fadenextdoor","3099463219"},
            {"fferrarez","104144813"}, {"frankrioh","359919651"}, {"freezedseg","216692301"},
            {"frogborninhell","1811803227"}, {"frutius","33298064"}, {"fuIlkrug","122420476"},
            {"GaiaSK","128984854"}, {"Georgzaldo","222422389"}, {"gogopowerrangers447","22657998"},
            {"gustavolarp","2868126826"}, {"hozaniii","412484203"}, {"hugonaIta","928660313"},
            {"hugosxnchezz","348002908"}, {"HxrvingIoxzano","578683563"}, {"hzssan","123015542"},
            {"iacf","325534470"}, {"Iawestt22","2247284315"}, {"Ieafarr","1800834754"},
            {"ifBool","31291308"}, {"Iiltjayfan","3824129967"}, {"iLegendZico","83335404"},
            {"Ioqawa","1066066514"}, {"isaac04br","79227465"}, {"Iuxlai","132221965"},
            {"Iyvmic","1653674056"}, {"J_eff666","177581484"}, {"jamescobblepot","5563728430"},
            {"jeuplier","42872"}, {"Jitslay","168097888"}, {"Jonasmago","77410028"},
            {"Justii_n","955581320"}, {"Kaanyyz","847149648"}, {"kaguya083","139612909"},
            {"kalirai","34004551"}, {"kenzdeunico","565138691"}, {"kinqsoI","678001938"},
            {"klarezo","2326557703"}, {"KotTV2005","205822682"}, {"kriswoman234","953619559"},
            {"kruijo","4163475757"}, {"kurdhaci","917084610"}, {"kyeriha","2898469109"},
            {"lavanderia_yt","1286579348"}, {"LEEEUUHM","85775352"}, {"legalstrain","45017489"},
            {"lerphi","592709607"}, {"lifetimedesire","1286374437"}, {"liokujin","85140554"},
            {"lizaardu","1629600317"}, {"ltfeelsnice","677745361"}, {"lucasdibling","1986877718"},
            {"LuqFiore","77300778"}, {"Mahlish","1478024697"}, {"manguy88","9748533"},
            {"maqui133","134993022"}, {"marlosicX","1746505191"}, {"marqhisio","120112809"},
            {"matderossi","1327856654"}, {"MegXI","153707361"}, {"michiestaa","151314629"},
            {"MiyabiHoshimiFanboy","345420412"}, {"moboy177","50690891"}, {"Monopolyilter","177212133"},
            {"Morjat1951","73963059"}, {"mugicannn","204405058"}, {"MxIongo","1565877545"},
            {"n7shu","452817166"}, {"naijaflair","508025157"}, {"ndjoeka","50440690"},
            {"neobarionz3","1935096837"}, {"Night_T4E","172186501"}, {"nikdinii","495213543"},
            {"noitenalta","480727105"}, {"ogb2","367929587"}, {"onnike123","44915317"},
            {"otoni","56621311"}, {"pareyz","118136575"}, {"peaktsu","2005782709"},
            {"PhantomExplainer","2594128948"}, {"poIoyasi","530368122"}, {"prospectelement","85037965"},
            {"pxdrisk","673493291"}, {"PYROSHADOWGAMER","378999307"}, {"R0S33i","102664570"},
            {"raycajuu","2206071151"}, {"raystracks","4073882864"}, {"Rimaechu","53814266"},
            {"rumbIefish","1641263221"}, {"ryarzi","414581999"}, {"ryaxli","424367359"},
            {"saanqo","537133110"}, {"SAVlNU","2686961791"}, {"seguzi","102645897"},
            {"siIveerr","1136226145"}, {"SourceKey","1609114260"}, {"SteyetNouzen","1110896348"},
            {"swusle","6011737086"}, {"szusaro","506074085"}, {"szzymanski","4325614106"},
            {"ThePurpIeAki","837617"}, {"todosenju","589762933"}, {"TonnStack","1107174388"},
            {"Tr_ssard","322527754"}, {"turhanyuuuu","2064983393"}, {"untuzo","153709022"},
            {"vaatsen","2251756522"}, {"vandebeek_6","584714155"}, {"vekftc","504325311"},
            {"vellisoccerkid","159910682"}, {"VhesLand1","2043600104"}, {"VICTORALMEIDADOSBR","563458459"},
            {"viskhii","2822099630"}, {"VRFINDIA","2966870860"}, {"vtknmelo","325015357"},
            {"vuzerio","653513554"}, {"vytreal","2349144547"}, {"whereustayatoblock","1122618938"},
            {"Wiktorrski","1633405359"}, {"xa_mes","63687941"}, {"xonork","2010829456"},
            {"yarjtxru3ktlelrwkmqp","298372950"}, {"Yedelaieeee","1079107428"}, {"ZenoIogist","3127524694"},
            {"zmitrovicc","1136192880"}, {"Zortexic","14572490"},
        },
    },
    ["C-"] = {
        ["GK"] = {
            {"kyozijn","1495142108"}, {"Xyrrxx","1911540882"},
        },
        ["DEF"] = {
            {"angles721s","4086889157"}, {"cakzello","1808261579"}, {"desailIly","576820923"},
            {"entbuys","2271770952"}, {"giodearrascaeta","38362107"}, {"House77O","84992285"},
            {"lifetimewishh","547746570"}, {"mirac7104","1215518785"}, {"motekzi","855537995"},
            {"Mvnsif","4166174222"}, {"NewPlayer223","82794656"}, {"RayenITAMaster","342202706"},
            {"ryley30010","923575121"}, {"Zakrzok","41910932"},
        },
        ["MID"] = {
            {"BobDaBuilderYessir","3903807412"}, {"Bruno_08","124215016"}, {"farisone","97840529"},
            {"golokonte","394354178"}, {"Ieipzig","942124230"}, {"Impppuuu","473419957"},
            {"khoyogami","1610716033"}, {"Kluisback","1237839128"}, {"krmrsq","1165069635"},
            {"kwaniiy","1115719345"}, {"nnanoqe","2537904424"}, {"pvsane","8200269226"},
            {"tzrrix","462901246"}, {"youngvampmikey","143213640"},
        },
        ["FWD"] = {
            {"7ugby","25407884"}, {"AlpFew","4706449351"}, {"apostoIossss","59300855"},
            {"jriotzzz","742966016"}, {"RolonilsonShow","2760920360"}, {"staacka","1851577802"},
        },
        [""] = {
            {"01001011101010101","503619891"}, {"Aikoji7","404847734"}, {"BlancInMotion","1729111197"},
            {"cleanbaII","5501718073"}, {"ednserb","43610278"}, {"jordezzii","912941313"},
            {"kyrell619","261033930"}, {"mvartinez","1996105554"}, {"naivoooo","62913412"},
            {"Nessuares","2012455792"}, {"phen5m","73059356"}, {"reji6067","1629824192"},
            {"rrvanIoo","4145800467"}, {"soIeeeed","1889796004"}, {"themightyjesse","143599840"},
            {"TimbertoMora","3577392980"}, {"unzbIe","92610216"},
        },
    },
    ["D"] = {
        ["GK"] = {
            {"alpifx","681563710"}, {"spazmaa","1283045410"},
        },
        ["DEF"] = {
            {"17aIf","956639249"}, {"cavocic","467907689"}, {"donzaIez","185355152"},
            {"fvzaro","3418598961"}, {"hitsugaya02","856260974"}, {"jkuz00","1606484119"},
            {"jsIarsen","43795851"}, {"Kyushinada","487835175"}, {"Lxcko","620096531"},
            {"meIoshira","1449259057"}, {"obashiken","3335514128"}, {"Rafo_ux","1521429053"},
            {"srhguirassy","1499064300"}, {"SuperMunich","34131848"}, {"yamayamayamayamaaaaa","2000142932"},
            {"yandiamondee","2783639928"}, {"YARAMAZLAR38","748342097"}, {"zirethiaa","1325115316"},
        },
        ["MID"] = {
            {"11gaago","267569313"}, {"aIezive","567893644"}, {"alexkqnz","1233558151"},
            {"axeetra","770217586"}, {"benja01020304050607","3967902107"}, {"C0MPP","1754200936"},
            {"connvr1","2468330551"}, {"cs6h","516649961"}, {"drxmifyy","1734826392"},
            {"ed1tors","557971819"}, {"enkideu","1691864635"}, {"fyzaaki","1218356226"},
            {"Gedsonabim83","2671438596"}, {"gurrincha","146050755"}, {"joszello","178911095"},
            {"lifetimerest","483405334"}, {"Loop8181","567987650"}, {"marszeIo","828343929"},
            {"Mendikip","840513156"}, {"miiyashiro","4849475424"}, {"MrArdoth","1155105905"},
            {"Nazotiy","822780870"}, {"phvrax","347943317"}, {"plaetini","1396395266"},
            {"r6nard","454754499"}, {"rolafy","1085534540"}, {"sauccerez","1819275802"},
            {"savojrr","1188870149"}, {"schneiderIin","2324393160"}, {"SieIawa","271820643"},
            {"SrPotatoYT200","225292595"}, {"talk2themoney","1083795667"}, {"vlusto","1085097033"},
            {"wezyri","1891971778"}, {"whzndo","4804738691"}, {"zarnessxechi","261751238"},
            {"zedakimi","752621322"}, {"zvzvzvzvzvzvzvzvvvzv","3631206926"},
        },
        ["FWD"] = {
            {"3upariu","85644690"}, {"9lNE5","412627071"}, {"aoxyyr","1928090697"},
            {"guto65","335600768"}, {"inv9z","3102766547"}, {"kaizuuls","1713174078"},
            {"nebozus","656596032"}, {"overscaIed","76462572"}, {"piIenzi","6065540419"},
            {"worrde","466800320"},
        },
        [""] = {
            {"1CrudZ","1133525348"}, {"2_T3","962341015"}, {"44bobz","1018405510"},
            {"48jeffrey","145380364"}, {"8anez","1181436284"}, {"Abdallahnazm8","1142994438"},
            {"Arthur56861712","2463122765"}, {"Asahiicus","3635109226"}, {"asap_yuri","376327768"},
            {"baatshuayi","469428504"}, {"bananashufflesleek","527550683"}, {"bg45","1423683"},
            {"Brupablo23","738427965"}, {"centarez","588130996"}, {"chrrisv","2040094986"},
            {"consynz","142884456"}, {"crodieflow","1282707310"}, {"ddexvus","5501415769"},
            {"deIajao","2666708596"}, {"duckperdue","128690115"}, {"entracting","828087769"},
            {"ethanisloganfriend12","1562681194"}, {"Felipe0575","227931273"}, {"fiazvahh","4718583855"},
            {"flowvezi","7143239445"}, {"foodboy56787","1521771089"}, {"foreverneyjr","860836080"},
            {"fvnedar","5531841173"}, {"gonichiw","1387665563"}, {"gvlaso","4644312658"},
            {"Gvsthavo","3723875574"}, {"HawkSix","9419268"}, {"Ieov7y","3294078764"},
            {"ilIusionhills","13117348"}, {"iniszns","1420095110"}, {"Iop5nn","4929034446"},
            {"ItsJust2Real","1282883188"}, {"jujuondabeatya","510772470"}, {"kefazu","1042012279"},
            {"kevnaIdo","2632356406"}, {"kvy1146","4281336345"}, {"LakeZoone","4091833284"},
            {"leathaldarxness","620152115"}, {"LebronJames24y","197739900"}, {"lentharium","1242625116"},
            {"lndianSuperman","1216943649"}, {"Lsarfo211","980352362"}, {"maacharel","4983548150"},
            {"Mathzxcxz","4298758141"}, {"mendzukic","2929086"}, {"MinskyUnderground","2928749475"},
            {"mvlldini","2823216106"}, {"naruto_uzumaki1al","1564163084"}, {"nemyar","1136107"},
            {"nokzq_xv","774347323"}, {"NovemberrRa1n","1520487926"}, {"nSussuz","1455475786"},
            {"offgingeh","294045601"}, {"oluwatwemba","3319481782"}, {"pahtriq","108214891"},
            {"papelforcesxd","1746312569"}, {"playoffschron","1722055455"}, {"pruj","241565075"},
            {"QXANYY","3573935539"}, {"R3scerns","2792465500"}, {"raviotty","1449125453"},
            {"revicts","7578758401"}, {"rmuIah","2512816955"}, {"Robby2skilled","144262552"},
            {"rushyy0001","1763919427"}, {"s93o","610360437"}, {"ScarySqS","1208591647"},
            {"sclaaper","5454147427"}, {"sper4nzaa","2522107885"}, {"spomiyasu","902603595"},
            {"tottxii","1885846702"}, {"tututucaca1","319200585"}, {"visqey","5342173743"},
            {"Vnaxooo","1122998976"}, {"vyceXIX","5056334711"}, {"xzuryphain","4605656655"},
            {"youngvampfraag","1273389"}, {"zenndoy","1789981715"}, {"zestallas","273546366"},
            {"zjv_e","1559198003"},
        },
    },
    [""] = {
        ["GK"] = {
            {"axhyasudhyxav","1945306926"}, {"forzabuffon","453668650"}, {"tabaaao","1855754675"},
            {"y8i4j","563422725"}, {"Yimazaki","25266462"},
        },
        ["DEF"] = {
            {"AS4V1N","273676731"}, {"iDylPickle","49277762"}, {"inzakaramazov","311979021"},
            {"ledasher","10601335"}, {"lowpingforwhat","291567578"}, {"Optifying","1063571"},
            {"regiuesta","92591303"}, {"Skull44x","76239825"},
        },
        ["MID"] = {
            {"deashui","3268613134"}, {"hexdini","759356460"}, {"kazpaaaa","1830142"},
            {"mankro2xFMVPkl2","737487"}, {"pvgba","64466552"}, {"sebvou","2200358855"},
            {"setaIon","96752133"}, {"witch00007001","498361634"},
        },
        ["FWD"] = {
            {"Lusiimus","1517556111"}, {"XxNeyionXx","1265872772"},
        },
        [""] = {
            {"7gustavoo","2961222040"}, {"Aiskete","2263026401"}, {"alphzai","111393980"},
            {"AmorcitoGab","3659166611"}, {"andebruyne","1179977496"}, {"auziral","5674659534"},
            {"baarcola","1212728820"}, {"Bacaira","1720580134"}, {"beroovic","944869997"},
            {"bo3u","536342083"}, {"bobodadogo","44158894"}, {"boyurvhin","1321219248"},
            {"bsenzema","1288203034"}, {"bvunou","4975470462"}, {"Cagnome","5717675456"},
            {"CalDaDragon","2515459521"}, {"caleestics","453671133"}, {"casawoya","3371351539"},
            {"chaamarcelo","486282143"}, {"chzrkii","106371629"}, {"cinzavyn","1112571059"},
            {"clxdz04","7830402555"}, {"crztical","1667723757"}, {"defjester21","2123839"},
            {"dovlier","2879022165"}, {"Elixyr","9150617"}, {"erazeigh","793350591"},
            {"esasa3434","234562436"}, {"fcII77","2875221673"}, {"Fiberishh","1484860466"},
            {"Fracroatia","43926708"}, {"GarganzoIIi","1741934039"}, {"goatyrell","28415998"},
            {"goldmasteer467","1684608510"}, {"Guncius","140084311"}, {"ironfeast891","84090937"},
            {"Jatvoh","2570796337"}, {"Jemel_W","178899174"}, {"jetsukam","1742930687"},
            {"jordezziii","9988407331"}, {"kapshr","192845947"}, {"Kezzazr","362617752"},
            {"kissIaand","469496306"}, {"kkoundee","556314645"}, {"klyreqq","74782071"},
            {"kvstass","2327835245"}, {"lifetimeseek","524646791"}, {"lockwoven","1935394694"},
            {"loedoug","541775459"}, {"lucaaaszl","3137560372"}, {"M1ro486","3925556494"},
            {"maatthaus","3251873808"}, {"Mario_Snow","53362353"}, {"marzian241","1713516795"},
            {"mbavppe","1508685451"}, {"MiguelCalebeGamer202","1483305422"}, {"mosquitomosquitoo","3053440004"},
            {"neverlikeothers","583081038"}, {"o_Floor","313815619"}, {"ocelowski","352422025"},
            {"parastasis","7676386044"}, {"passsionfruiit","2673130717"}, {"patrqk","430028290"},
            {"Pepxovic","5175946335"}, {"phevant","5373096913"}, {"qasuuna","1297746149"},
            {"qertyasdsa6","4745169510"}, {"Rolanheimer","7018384341"}, {"seaIito","3833932171"},
            {"seeba74","450781572"}, {"Sirmonsee","2575232002"}, {"skyresii","2330448440"},
            {"Tan_un","2428946684"}, {"tchouwameni","4111247156"}, {"tetsukam","3720048947"},
            {"tuxx","522561"}, {"ukuzy","2030388540"}, {"usern9w","3834805367"},
            {"v3Ides","3810866"}, {"wutford","182006497"}, {"XIBenXI","1362479694"},
            {"xq6jr","10150197241"}, {"Yuqqei","4496263272"}, {"z0fun","343040781"},
            {"z3ussjr","1911647021"}, {"zlaynop","1164496328"},
        },
    },
}
		-- Lista PRS: filtro por classe/posicao + seletor (12 por pagina) que carrega o
		-- preview do Char Skin. Escolher um jogador preenche o campo do nome e dispara
		-- Skin.previewName (o username da lista e o mesmo da conta Roblox).
		local PRS_VIEW = {
			cls = "*", pos = "*", query = "", page = 1, pageSize = 12,
			all = {}, labels = {}, suppress = false, dd = nil, pageText = nil,
			classOrder = { "X", "S+", "S", "S-", "A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D", "" },
			posOrder = { "GK", "DEF", "MID", "FWD", "" },
		}
		function PRS_VIEW.refresh()
			local dd = PRS_VIEW.dd
			if not dd then return end
			-- muta a MESMA tabela que o Card:Dropdown guardou como items
			local items = dd.items
			for i = #items, 1, -1 do items[i] = nil end
			PRS_VIEW.labels = {}
			local total = #PRS_VIEW.all
			local pages = math.max(1, math.ceil(total / PRS_VIEW.pageSize))
			PRS_VIEW.page = math.clamp(PRS_VIEW.page, 1, pages)
			if total == 0 then
				items[1] = "(nenhum jogador neste filtro)"
			else
				local first = (PRS_VIEW.page - 1) * PRS_VIEW.pageSize + 1
				for i = first, math.min(first + PRS_VIEW.pageSize - 1, total) do
					local e = PRS_VIEW.all[i]
					local label = e.name .. "  [" .. ((e.cls ~= "" and e.cls) or "SC") .. " " .. ((e.pos ~= "" and e.pos) or "--") .. "]"
					items[#items + 1] = label
					PRS_VIEW.labels[label] = e
				end
			end
			-- ctrl:Set ignora quando o indice ja e 1; zera o indice pra forcar o texto do campo
			PRS_VIEW.suppress = true
			dd.index = 0
			pcall(function() dd:Set(1) end)
			PRS_VIEW.suppress = false
			if PRS_VIEW.pageText then
				PRS_VIEW.pageText.Text = string.format("Pagina %d/%d - %d jogadores", PRS_VIEW.page, pages, total)
			end
		end
		function PRS_VIEW.build()
			local out = {}
			local q = tostring(PRS_VIEW.query or ""):lower():match("^%s*(.-)%s*$")
			local qId = q:match("^%d+$") and q or nil
			for _, c in ipairs(PRS_VIEW.classOrder) do
				if PRS_VIEW.cls == "*" or PRS_VIEW.cls == c then
					local byPos = PRS_PLAYERS[c]
					if byPos then
						for _, p in ipairs(PRS_VIEW.posOrder) do
							if PRS_VIEW.pos == "*" or PRS_VIEW.pos == p then
								for _, row in ipairs(byPos[p] or {}) do
									local name, id = row[1], row[2]
									if q == "" or name:lower():find(q, 1, true) or (qId and id:sub(1, #q) == q) then
										out[#out + 1] = { name = name, id = id, cls = c, pos = p }
									end
								end
							end
						end
					end
				end
			end
			PRS_VIEW.all = out
			PRS_VIEW.page = 1
			PRS_VIEW.refresh()
		end

		local tabSkin = win:Tab("Skin", "copy")
		local skinCard = tabSkin:Card("Char Skin", "Copia a aparencia de outro jogador no SEU personagem (visual local, so voce ve) e reaplica ao renascer", { side = "left" })
		local skinInput = track("skinUser", skinCard:Input("Nome do jogador", {
			default = "", placeholder = "username, display name ou ID",
			callback = function(v)
				Skin.pendingName = v
				Skin.previewName(v)
			end,
		}))
		Skin.viewport = track("skinPreview", skinCard:Viewport({ height = 220, placeholder = "Digite um nome e aperte Enter para ver a skin" }))
		skinCard:Button("Atualizar preview", function() Skin.previewName(skinInput:Get()) end)
		skinCard:Button("Aplicar Skin", function()
			local id, label = Skin.resolve(skinInput:Get())
			if not id then
				tcsNotify("Skin: jogador nao encontrado")
				return
			end
			Skin.target, Skin.targetName = id, label
			Skin.run(id, label)
		end)
		skinCard:Button("Restaurar minha skin", function()
			Skin.target, Skin.targetName = nil, nil
			Skin.run(lp.UserId, "minha skin")
		end)
		track("skinKeep", skinCard:Checkbox("Manter ao renascer", {
			default = false,
			callback = function(v) Skin.keep = v end,
		}))

		local prsCard = tabSkin:Card("Lista PRS", "Jogadores da season 17 por classe e posicao; escolher um preenche o nome e carrega o preview", { side = "right" })
		track("prsClass", prsCard:Dropdown("Lista PRS - classe", {
			items = { "Todas", "X", "S+", "S", "S-", "A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D", "Sem classe" },
			default = "Todas",
			callback = function(_, name)
				PRS_VIEW.cls = (name == "Todas" and "*") or (name == "Sem classe" and "") or name or "*"
				PRS_VIEW.build()
			end,
		}))
		track("prsPos", prsCard:Dropdown("Lista PRS - posicao", {
			items = { "Todas", "GK", "DEF", "MID", "FWD", "Sem pos" },
			default = "Todas",
			callback = function(_, name)
				PRS_VIEW.pos = (name == "Todas" and "*") or (name == "Sem pos" and "") or name or "*"
				PRS_VIEW.build()
			end,
		}))
		track("prsSearch", prsCard:Input("Lista PRS - buscar nome", {
			default = "", placeholder = "parte do nome ou ID", finished = false,
			callback = function(v)
				PRS_VIEW.query = v
				PRS_VIEW.build()
			end,
		}))
		local prsPlayer = track("prsPlayer", prsCard:Dropdown("Lista PRS - jogador", {
			items = { "(carregando)" }, default = 1,
			callback = function(_, name)
				if PRS_VIEW.suppress then return end
				local entry = PRS_VIEW.labels[name]
				if not entry then return end
				skinInput:Set(entry.name, true)
				Skin.pendingName = entry.name
				Skin.previewName(entry.name)
			end,
		}))
		PRS_VIEW.dd = prsPlayer
		-- Card:Dropdown ignora o clique no item que ja esta marcado (Set sai quando
		-- i == index); o refresh deixa o item 1 da pagina como atual, entao o wrapper
		-- libera esse clique.
		local prsPlayerSet = prsPlayer.Set
		prsPlayer.Set = function(self, i, silent)
			if not silent and i == self.index then self.index = 0 end
			return prsPlayerSet(self, i, silent)
		end
		prsCard:Button("Lista PRS - pagina anterior", function()
			PRS_VIEW.page = PRS_VIEW.page - 1
			PRS_VIEW.refresh()
		end)
		prsCard:Button("Lista PRS - proxima pagina", function()
			PRS_VIEW.page = PRS_VIEW.page + 1
			PRS_VIEW.refresh()
		end)
		local prsPageRow = prsCard:Label("Pagina 1/1 - 0 jogadores")
		PRS_VIEW.pageText = prsPageRow:FindFirstChildWhichIsA("TextLabel")
		PRS_VIEW.build()

		-- ======================== MISC ========================
		local tabMisc = win:Tab("Misc", "footprints")

		local platCard = tabMisc:Card("Platform", "Forca lp.Platform via ReplicatedStorage.Client:FireServer(\"Platform\", 1|2|3) e mantem o atributo", { side = "left" })
		track("platform", platCard:Checkbox("Platform Spoofer", {
			default = false,
			callback = function(v) cfg.p.on = v sync() end,
		}))
		track("platformPick", platCard:Dropdown("Platform", {
			items = { "pc", "mobile", "console" }, default = cfg.p.v,
			callback = function(_, name) cfg.p.v = name sync() end,
		}))

		local avaCard = tabMisc:Card("Avatar", "Veste no seu personagem os acessorios/corpo de outro jogador", { side = "left" })
		track("avatar", avaCard:Checkbox("Copiar Avatar", {
			default = false,
			callback = function(v) cfg.a.on = v sync() end,
		}))
		track("avatarName", avaCard:Input("Username", {
			default = "", placeholder = "username roblox",
			callback = function(v)
				cfg.a.n = string.match(tostring(v or ""), "^%s*(.-)%s*$") or ""
				sync()
			end,
		}))

		local panicCard = tabMisc:Card("Panic", "Desliga todas as funcoes (o menu continua aberto) ou fecha o menu e descarrega tudo", { side = "right" })
		panicCard:Button("Desligar tudo (TCS)", function() allOff() end)
		panicCard:Button("Fechar e descarregar", function() stopTCS() end)

		allOff = function()
			for _, k in ipairs({ "r", "b", "g", "l", "p", "s", "f", "a", "v", "t", "d", "sp" }) do
				local m = cfg[k]
				if m then m.on = false end
			end
			cfg.r.inf = false
			cfg.g.dive, cfg.g.catch, cfg.g.legitdive = false, false, false
			hamboloCfg.HamboloEnabled, hamboloCfg.AutoJump, hamboloCfg.AutoDomain = false, false, false
			hamboloUntil = 0
			aimCfg.curveAim, aimCfg.arrows, aimCfg.perfectangler, aimCfg.autocorner = false, false, false, false
			aimRefresh()
			esp.on, trl.on = false, false
			visSync()
			gd.on = false
			gdSync()
			Skin.keep = false
			sync()
			for _, c in pairs(refs) do
				if c.kind == "checkbox" then c:Set(false, true) end
			end
		end

		stopTCS = function()
			allOff()
			stopAllGuides("stop")
			Skin.keep, Skin.target, Skin.targetName = false, nil, nil
			shieldMod.disable()
			passAssist.clear()
			keeperMod.stop()
			if jC then pcall(function() jC:Disconnect() end) jC = nil end
			for _, c in conns do pcall(function() c:Disconnect() end) end
			for _, c in armConns do pcall(function() c:Disconnect() end) end
			table.clear(conns)
			table.clear(armConns)
			for b, h in pairs(esp.items) do pcall(function() h:Destroy() end) esp.items[b] = nil end
			if esp.folder then pcall(function() esp.folder:Destroy() end) esp.folder = nil end
			for b in pairs(trl.items) do trailRemove(b) end
			if trl.folder then pcall(function() trl.folder:Destroy() end) trl.folder = nil end
			if visCon then visCon:Disconnect() visCon = nil end
			pcall(function() win:Unload() end)
			pcall(function()
				if _G.TCS then _G.TCS.active = false end
				local env = getgenv and getgenv() or _G
				if env.TCS then env.TCS.active = false end
			end)
		end

		-- empurra o estado atual dos controles para o motor (usado ao carregar config)
		local function pushAll()
			cfg.r.inf = refs.reachInf:Get()
			if cfg.r.inf and refs.reach:Get() then refs.reach:Set(false, true) end
			cfg.r.on = refs.reach:Get() and not cfg.r.inf
			cfg.r.sz = refs.reachSz:Get()
			cfg.r.vis = refs.reachVis:Get()
			do local c, a = refs.reachCol:Get() cfg.r.c, cfg.r.a = c, 1 - a end
			cfg.b.on = refs.ballReach:Get() and not cfg.r.on and not cfg.r.inf
			if refs.ballReach:Get() and not cfg.b.on then refs.ballReach:Set(false, true) end
			cfg.b.sz = refs.ballReachSz:Get()
			cfg.b.vis = refs.ballReachVis:Get()
			do local c, a = refs.ballReachCol:Get() cfg.b.c, cfg.b.a = c, 1 - a end
			cfg.s.on, cfg.s.r = refs.shield:Get(), refs.shieldRange:Get()
			cfg.v.on, cfg.v.c = refs.predict:Get(), refs.predictCol:Get()
			esp.on = refs.esp:Get()
			do local c, a = refs.espFill:Get() esp.fill, esp.fa = c, a end
			do local c, a = refs.espOutline:Get() esp.outline, esp.oa = c, a end
			trl.on, trl.color, trl.life = refs.trail:Get(), refs.trailCol:Get(), refs.trailLife:Get()
			visSync()
			cfg.t.on, cfg.t.ms, cfg.t.reach, cfg.t.rs = refs.tackle:Get(), refs.tackleMs:Get(), refs.tackleReach:Get(), refs.tackleRs:Get()
			cfg.d.on, cfg.d.dist, cfg.d.cd, cfg.d.reach, cfg.d.rs = refs.domain:Get(), refs.domainDist:Get(), refs.domainCd:Get(), refs.domainReach:Get(), refs.domainRs:Get()
			do local _, mv = refs.domainMove:Get() if mv then cfg.d.mv = mv end end
			cfg.l.on = refs.legSwap:Get()
			cfg.f.on, cfg.f.legit, cfg.f.joy = refs.follow:Get(), refs.followCtl:Get(), refs.followJoy:Get()
			hamboloCfg.HamboloEnabled, hamboloCfg.AlturaHambolo, hamboloCfg.AutoJump, hamboloCfg.AutoDomain = refs.hambolo:Get(), refs.hamboloH:Get(), refs.hamboloJump:Get(), refs.hamboloDom:Get()
			if not hamboloCfg.HamboloEnabled then hamboloUntil = 0 end
			cfg.g.catch, cfg.g.cr, cfg.g.dive, cfg.g.legitdive = refs.gkCatch:Get(), refs.gkRange:Get(), refs.gkDive:Get(), refs.gkLegit:Get()
			aimCfg.curveAim = refs.curveAim:Get()
			cfg.sp.on = refs.passAssist:Get()
			do local _, am = refs.aimMode:Get() if am then aimCfg.aimmode = am end end
			aimCfg.aimpower = refs.aimPower:Get()
			aimCfg.arrows, aimCfg.perfectangler = refs.aimArrows:Get(), refs.aimAngler:Get()
			aimCfg.autocorner = refs.aimCorner:Get() and true or false
			cfg.p.on = refs.platform:Get()
			do local _, pv = refs.platformPick:Get() if pv then cfg.p.v = pv end end
			cfg.a.on, cfg.a.n = refs.avatar:Get(), refs.avatarName:Get()
			gd.on = refs.guide:Get() and true or false
			do local _, v = refs.guideTraj:Get() if v then gd.Traj = v end end
			do local _, v = refs.guideGoal:Get() if v then gd.Goal = v end end
			do local _, v = refs.guideCorner:Get() if v then gd.Corner = v end end
			gd.AimY, gd.Power, gd.MaxSpeed = refs.guideAimY:Get(), refs.guidePower:Get(), refs.guideMaxSpeed:Get()
			gd.Curve, gd.CurveRight, gd.Arc = refs.guideCurve:Get(), refs.guideCurveRight:Get(), refs.guideArc:Get()
			gd.Hold, gd.HoldTime = refs.guideHold:Get(), refs.guideHoldTime:Get()
			gd.OnlyShoot, gd.Verbose = refs.guideOnlyShoot:Get(), refs.guideVerbose:Get()
			gdSync()
			Skin.keep = refs.skinKeep:Get()
			Skin.pendingName = refs.skinUser:Get()
			do local _, v = refs.prsClass:Get() PRS_VIEW.cls = (v == "Todas" and "*") or (v == "Sem classe" and "") or v or "*" end
			do local _, v = refs.prsPos:Get() PRS_VIEW.pos = (v == "Todas" and "*") or (v == "Sem pos" and "") or v or "*" end
			PRS_VIEW.query = refs.prsSearch:Get()
			PRS_VIEW.build()
			sync()
			aimRefresh()
			if aimCfg.curveAim then curveAim.lockTarget(true) end
		end

		local applyCfg = win.ApplyConfig
		function win:ApplyConfig(data)
			applyCfg(self, data)
			pushAll()
		end

		if win.ConfigsTab then win:ConfigsTab() end

		tcsMod = {
			active = true,
			window = win,
			config = cfg,
			curveAim = aimCfg,
			hambolo = hamboloCfg,
			guide = gd,
			guideStopAll = stopAllGuides,
			skin = Skin,
			prs = PRS_VIEW,
			sync = sync,
			aimSync = aimRefresh,
			stop = stopTCS,
		}
		pcall(function()
			_G.TCS = tcsMod
			local env = getgenv and getgenv() or _G
			env.TCS = tcsMod
		end)
	end

	return tcsMod
end)()

return TCSModule
