-- Wyse + UI Sirocco (Luau)
-- TCS: build standalone do jogo novo (GameId 4743794878 / PlaceId 17028263624).
-- Fora dele o script roda exatamente como o Wyse base.
local IS_TCS = game.GameId == 4743794878 or game.PlaceId == 17028263624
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
    Anim.conn = RunService.RenderStepped:Connect(function(dt)
        local list = {}
        for a in pairs(Anim.active) do list[#list + 1] = a end
        for _, a in ipairs(list) do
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
-- Divider, Label, Input e Image (usados pelas groupboxes do Wyse)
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
        if win.open and row.Visible then pcall(ctrl.Step, ctrl, dt) end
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
-- Camada de compatibilidade com a API do Obsidian: o script Wyse chama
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
                if not ok then warn("[Wyse] erro no callback de '" .. tostring(ctrl.flag) .. "': " .. tostring(err)) end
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
                    if not ok then warn("[Wyse] erro no callback de '" .. cidx .. "': " .. tostring(err)) end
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

-- [Wyse] Deobfuscated from MoonVeil 2.0.26
-- [perf] descarrega a execução anterior para não acumular loops e conexões
if _G.Wyse and _G.Wyse.unload then
    pcall(_G.Wyse.unload)
end
local alive = true
local connections = {}
local function track(c)
    table.insert(connections, c)
    return c
end
local getGuiParent, fetchUrl, libSource, Library, ThemeManager, SaveManager, Players, Lighting, RunService, UserInputService, HttpService, TeleportService, VirtualUser, GuiParent, BallNames, Options, Toggles, ColWhite, ColLightGray, ColMidGray
local ColBlack, ColDarkMain, ColDarkHeader, ColPureWhite, ColSubText, applyMonoTheme, Window, findScreenGui, isAccentColor, recolorGuiElements, getBalls, boosterState, applyFrameUnlock, setFrameUnlock, ballTrailEnabled, ballTrailColor, ballTrails, attachBallTrail, removeBallTrail, updateBallTrails
local playerEspEnabled, playerEspColor, playerEspTransparency, playerEspHighlights, updatePlayerEsp, Tabs, LocalPlayer, ReachPart, VisualizerPart, reachConfig, visConfig, moveConfig, autoguardConfig, smoothState, findClosestBall, stepAutoguard, stopAutoguard, setAutoguard, ReachGroup, VisualizerGroup
local BallESPGroup, BallTrailGroup, ballEspHighlights, ballEspEnabled, ballEspFillColor, ballEspOutlineColor, removeBallEsp, updateBallEsp, BallESPToggle, HumanoidGroup, MovementGroup, AutoguardGroup, AutoguardToggle, BoostersGroup, savedFogEnd, savedFogStart, enableNoFog, disableNoFog, EnvGroup, CharConfigGroup
local UtilityGroup, MenuGroup, v90, v92, v94, v95
local BallPredictGroup, ballPredictConfig, stopBallPredict, syncBallPredict
local BallCurveGroup, ballCurveConfig, stopBallCurve, syncBallCurve
getGuiParent = (getgenv().wyse) and (getgenv().wyse.loaded)
if getGuiParent then
    getgenv().wyse.loaded = false
end
getGuiParent = function()
        local p62_v1, p62_v2, p62_v3
        if typeof(gethui) == "function" then
            p62_v1, p62_v2 = pcall(gethui)
            p62_v3 = p62_v1 and p62_v2
            if p62_v3 then
                do return p62_v2 end
            end
        end
        p62_v1 = game:GetService("Players").LocalPlayer
        p62_v2 = p62_v1 and (p62_v1:FindFirstChild("PlayerGui"))
        if p62_v2 then
            do return p62_v1.PlayerGui end
        end
        do return game:GetService("CoreGui") end
    end
fetchUrl = function(p40_v1)
        local p40_v2, p40_v3, p40_v4
        p40_v2, p40_v3 = pcall(function()
            do return game:HttpGet(p40_v1) end
        end)
        p40_v4 = (p40_v2 and p40_v3) and ((#p40_v3) > 100)
        if p40_v4 then
            do return p40_v3 end
        end
        do return nil end
    end
Library = __loadSirocco().Obsidian()
ThemeManager = {}
SaveManager = {}
Players = game:GetService("Players")
Lighting = game:GetService("Lighting")
RunService = game:GetService("RunService")
UserInputService = game:GetService("UserInputService")
HttpService = game:GetService("HttpService")
TeleportService = game:GetService("TeleportService")
VirtualUser = game:GetService("VirtualUser")
GuiParent = getGuiParent()
BallNames = { "fakeBaIlExpIoiter", "fakeBall", "MPS", "TPS", "CSF", "ballPart", "Ball56301", "Ball90348", "VEF", "ROFI", "SAML", "VFA", "VRF" }
Options = Library.Options
Toggles = Library.Toggles
Library.ForceCheckbox = false
Library.ShowToggleFrameInKeybinds = true
ColWhite = Color3.fromRGB(255, 255, 255)
ColLightGray = Color3.fromRGB(220, 220, 220)
ColMidGray = Color3.fromRGB(200, 200, 200)
ColBlack = Color3.fromRGB(0, 0, 0)
ColDarkMain = Color3.fromRGB(14, 14, 14)
ColDarkHeader = Color3.fromRGB(24, 24, 24)
ColPureWhite = Color3.new(1, 1, 1)
ColSubText = Color3.fromRGB(180, 180, 180)
applyMonoTheme = function()
        local p69_v1, p69_v2
        p69_v1 = Library.Theme or ({})
        p69_v1.Accent = ColWhite
        p69_v1.Outline = ColMidGray
        p69_v1.Text = ColPureWhite
        p69_v1.SubText = ColSubText
        p69_v1.Title = ColPureWhite
        p69_v1.Background = ColBlack
        p69_v1.Main = ColDarkMain
        p69_v1.Header = ColDarkHeader
        p69_v2 = ColDarkMain
        p69_v1.Section = p69_v2
        p69_v1.Groupbox = p69_v2
        p69_v1.Divider = ColMidGray
        p69_v1.Button = ColDarkMain
        p69_v1.ButtonHover = ColDarkHeader
        p69_v1.ButtonPress = ColWhite
        p69_v1.ButtonText = ColPureWhite
        p69_v1.ToggleColor = ColWhite
        p69_v1.ToggleDisabled = Color3.fromRGB(70, 70, 70)
        p69_v1.SliderColor = ColWhite
        p69_v1.SliderRail = Color3.fromRGB(50, 50, 50)
        p69_v2 = ColMidGray
        p69_v1.Keybind = p69_v2
        p69_v1.KeybindColor = p69_v2
        p69_v1.Highlight = p69_v2
        p69_v1.SearchBar = ColDarkMain
        p69_v1.SearchBarPlaceholder = Color3.fromRGB(150, 150, 150)
        p69_v2 = ColMidGray
        p69_v1.SearchBarBorder = p69_v2
        p69_v1.SearchBarIcon = p69_v2
        p69_v1.Tooltip = ColDarkMain
        p69_v1.TooltipBorder = ColMidGray
        p69_v2 = ColDarkMain
        p69_v1.Dropdown = p69_v2
        p69_v1.DropdownOption = p69_v2
        p69_v1.DropdownOptionHover = ColDarkHeader
        p69_v1.DropdownOptionSelected = ColWhite
        p69_v1.NotificationBackground = ColBlack
        p69_v2 = ColPureWhite
        p69_v1.NotificationTitle = p69_v2
        p69_v1.NotificationContent = p69_v2
        p69_v2 = ColMidGray
        p69_v1.NotificationBorder = p69_v2
        p69_v1.NotificationIcon = p69_v2
        p69_v2 = ColWhite
        p69_v1.NotificationAccent = p69_v2
        p69_v1.ScrollBar = p69_v2
        p69_v1.ScrollBarHover = ColLightGray
        p69_v1.Tab = ColDarkMain
        p69_v1.TabActive = ColWhite
        p69_v1.Line = ColMidGray
        Library.Theme = p69_v1
        do return end
    end
applyMonoTheme()
pcall(function()
        if ThemeManager.SetLibrary then
            ThemeManager:SetLibrary(Library)
        end
        if ThemeManager.RegisterTheme then
            ThemeManager:RegisterTheme("Mono", Library.Theme)
        end
        if ThemeManager.SetTheme then
            ThemeManager:SetTheme("Mono")
        end
        do return end
    end)
Window = Library:CreateWindow({ Title = "Wyse", Footer = "By: cometzf", Icon = 101944297121165, NotifySide = "Right", ShowCustomCursor = true })
applyMonoTheme()
pcall(function()
        Window:Toggle()
        do return end
    end)
task.spawn(function()
        local p43_v1, p43_v2, p43_v3, p43_v4, p43_v9, p43_v12
        task.wait(0.5)
        p43_v1 = Library.ScreenGui or Library.Gui
        if not p43_v1 then
            for p43_v5, p43_v6 in pairs(GuiParent:GetChildren()) do
                if p43_v6:IsA("ScreenGui") then
                    for p43_v10, p43_v11 in pairs(p43_v6:GetDescendants()) do
                        p43_v12 = (p43_v11:IsA("TextLabel")) and (p43_v11.Text == "Wyse")
                        if p43_v12 then
                            p43_v1 = p43_v6
                            do break end
                        end
                    end
                end
                if p43_v1 then
                    break
                end
            end
        end
        if not p43_v1 then
            do return end
        end
        p43_v2 = nil
        for p43_v6, p43_v7 in pairs(p43_v1:GetDescendants()) do
            if p43_v7:IsA("ImageLabel") then
                p43_v8 = string.lower(p43_v7.Name)
                p43_v9 = ((p43_v8 == "icon") or (p43_v8 == "windowicon")) or (p43_v8 == "logo")
                if p43_v9 then
                    p43_v2 = p43_v7
                    do break end
                end
            end
        end
        if not p43_v2 then
            for p43_v6, p43_v7 in pairs(p43_v1:GetDescendants()) do
                p43_v8 = (p43_v7:IsA("ImageLabel")) and p43_v7.Parent
                if p43_v8 then
                    p43_v8 = string.lower(p43_v7.Parent.Name)
                    p43_v9 = ((p43_v8 == "topbar") or (p43_v8 == "header")) or (p43_v8 == "titlebar")
                    if p43_v9 then
                        p43_v2 = p43_v7
                        do break end
                    end
                end
            end
        end
        if not p43_v2 then
            do return end
        end
        p43_v4 = {}
        p43_v8 = 101944297121165
        p43_v6 = "rbxassetid://" .. p43_v8
        p43_v4[1] = "rbxthumb://type=Asset&id=" .. (p43_v8 .. "&w=150&h=150")
        p43_v4[2] = p43_v6
        p43_v4[3] = "rbxthumb://type=Asset&id=" .. (101944297121165 .. "&w=420&h=420")
        p43_v3 = p43_v4
        for p43_v7, p43_v8 in ipairs(p43_v3) do
            p43_v2.Image = p43_v8
            p43_v2.Visible = true
            task.wait(0.25)
            p43_v9 = p43_v2.IsLoaded or ((p43_v2.ContentImageSize.X > 4) and (p43_v2.ContentImageSize.Y > 4))
            if p43_v9 then
                do return end
            end
        end
        do return end
    end)
findScreenGui = function()
        local p19_v1, p19_v2, p19_v6, p19_v7, p19_v11
        if Library.ScreenGui then
            do return Library.ScreenGui end
        end
        if Library.Gui then
            do return Library.Gui end
        end
        for p19_v4, p19_v5 in pairs(GuiParent:GetChildren()) do
            if p19_v5:IsA("ScreenGui") then
                for p19_v9, p19_v10 in pairs(p19_v5:GetDescendants()) do
                    p19_v11 = (p19_v10:IsA("TextLabel")) and (p19_v10.Text == "Bigfoot")
                    if p19_v11 then
                        do return p19_v5 end
                    end
                end
            end
        end
        do return end
    end
isAccentColor = function(p32_v1)
        local p32_v2, p32_v3, p32_v4, p32_v5
        p32_v2, p32_v3, p32_v4 = Color3.toHSV(p32_v1)
        p32_v5 = (((((p32_v2 >= 0.55) and (p32_v2 <= 0.88)) and (p32_v3 > 0.35)) and (p32_v4 > 0.4)) or ((((p32_v2 < 0.05) or (p32_v2 > 0.95)) and (p32_v3 > 0.4)) and (p32_v4 > 0.4))) or ((((p32_v2 > 0.08) and (p32_v2 < 0.2)) and (p32_v3 > 0.4)) and (p32_v4 > 0.5))
        do return p32_v5 end
    end
-- [perf] recolore só o que muda, em vez de varrer a GUI inteira várias vezes por segundo
local watched = setmetatable({}, { __mode = "k" })
local function recolorOne(obj)
        if obj:IsA("Frame") or obj:IsA("TextButton") or obj:IsA("ImageButton") then
            local color = obj.BackgroundColor3
            local small = obj.Size.X.Offset <= 26 and obj.Size.Y.Offset <= 26
            if isAccentColor(color) then
                obj.BackgroundColor3 = (small and ColMidGray) or ColWhite
            end
            if obj.Parent and obj.Parent:IsA("Frame") then
                local p = obj.Parent.BackgroundColor3
                if small and p.R > 0.85 and p.G > 0.85 and p.B > 0.85 and color.R > 0.9 and color.G > 0.9 and color.B > 0.9 then
                    obj.BackgroundColor3 = ColBlack
                end
            end
        end
        if obj:IsA("ImageLabel") and isAccentColor(obj.ImageColor3) then
            obj.ImageColor3 = ColMidGray
        end
        if obj:IsA("UIStroke") and isAccentColor(obj.Color) then
            obj.Color = ColMidGray
        end
        if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and isAccentColor(obj.TextColor3) then
            obj.TextColor3 = ColWhite
        end
    end
local function watch(obj)
        if watched[obj] then return end
        watched[obj] = true
        local function hook(prop)
            track(obj:GetPropertyChangedSignal(prop):Connect(function()
                pcall(recolorOne, obj)
                if prop == "BackgroundColor3" then
                    for _, child in ipairs(obj:GetChildren()) do
                        pcall(recolorOne, child)
                    end
                end
            end))
        end
        if obj:IsA("GuiObject") then hook("BackgroundColor3") end
        if obj:IsA("ImageLabel") then hook("ImageColor3") end
        if obj:IsA("UIStroke") then hook("Color") end
        if obj:IsA("TextLabel") or obj:IsA("TextButton") then hook("TextColor3") end
        pcall(recolorOne, obj)
    end
recolorGuiElements = function()
        local gui = findScreenGui()
        if not gui then return end
        for _, obj in ipairs(gui:GetDescendants()) do
            watch(obj)
            pcall(recolorOne, obj)
        end
        if not watched[gui] then
            watched[gui] = true
            track(gui.DescendantAdded:Connect(watch))
        end
    end
-- [perf] lista de bolas mantida por eventos, sem GetDescendants a cada chamada
local ballNameSet = {}
for _, name in ipairs(BallNames) do ballNameSet[name] = true end
local namedBalls = {}
local ballsFolder = workspace:FindFirstChild("Balls", true)
local function addBall(obj)
        if ballNameSet[obj.Name] and obj:IsA("BasePart") then
            namedBalls[obj] = true
        end
        if obj.Name == "Balls" and not ballsFolder then
            ballsFolder = obj
        end
    end
track(workspace.DescendantAdded:Connect(addBall))
track(workspace.DescendantRemoving:Connect(function(obj)
        namedBalls[obj] = nil
        if obj == ballsFolder then
            ballsFolder = nil
        end
    end))
for _, obj in ipairs(workspace:GetDescendants()) do addBall(obj) end
getBalls = function()
        local result = {}
        if ballsFolder then
            for _, obj in ipairs(ballsFolder:GetChildren()) do
                if obj:IsA("BasePart") then table.insert(result, obj) end
            end
        else
            for obj in pairs(namedBalls) do table.insert(result, obj) end
        end
        return result
    end
boosterState = { frameUnlockEnabled = false }
applyFrameUnlock = function()
        local p26_v1
        p26_v1 = pcall
        p26_v1(function()
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
            do return end
        end)
        p26_v1(function()
            local p26_2_v1, p26_2_v2
            for p26_2_v4, p26_2_v5 in pairs(Lighting:GetChildren()) do
                if p26_2_v5:IsA("PostEffect") then
                    p26_2_v5.Enabled = false
                end
            end
            do return end
        end)
        p26_v1(function()
            RunService:Set3dRenderingEnabled(true)
            do return end
        end)
        do return end
    end
setFrameUnlock = function(p59_v1)
        boosterState.frameUnlockEnabled = p59_v1
        if p59_v1 then
            applyFrameUnlock()
        end
        do return end
    end
ballTrailEnabled = false
ballTrailColor = ColPureWhite
ballTrails = {}
attachBallTrail = function(p38_v1)
        local p38_v2, p38_v3, p38_v4, p38_v5, p38_v6, p38_v7, p38_v8
        if ballTrails[p38_v1] then
            do return end
        end
        p38_v2 = Instance.new("Attachment")
        p38_v2.Name = "Wyse_Trail0"
        p38_v2.Parent = p38_v1
        p38_v3 = Instance.new("Attachment")
        p38_v3.Name = "Wyse_Trail1"
        p38_v3.Position = Vector3.new(0, 0.5, 0)
        p38_v3.Parent = p38_v1
        p38_v4 = Instance.new("Trail")
        p38_v4.Name = "Wyse_Trail"
        p38_v4.Attachment0 = p38_v2
        p38_v4.Attachment1 = p38_v3
        p38_v4.Lifetime = 0.5
        p38_v4.MinLength = 0
        p38_v4.FaceCamera = true
        p38_v4.LightEmission = 1
        p38_v4.LightInfluence = 0
        p38_v4.Color = ColorSequence.new(ballTrailColor)
        p38_v5 = NumberSequence.new
        p38_v6 = {}
        p38_v7 = NumberSequenceKeypoint.new(0, 0.2)
        p38_v8 = NumberSequenceKeypoint.new(1, 1)
        p38_v6[1] = p38_v7
        p38_v6[2] = p38_v8
        p38_v4.Transparency = p38_v5(p38_v6)
        p38_v5 = NumberSequence.new
        p38_v6 = {}
        p38_v7 = NumberSequenceKeypoint.new(0, 1)
        p38_v8 = NumberSequenceKeypoint.new(1, 0)
        p38_v6[1] = p38_v7
        p38_v6[2] = p38_v8
        p38_v4.WidthScale = p38_v5(p38_v6)
        p38_v4.Parent = p38_v1
        ballTrails[p38_v1] = { a0 = p38_v2, a1 = p38_v3, trail = p38_v4 }
        do return end
    end
removeBallTrail = function(p60_v1)
        local p60_v2, p60_v3
        p60_v2 = ballTrails[p60_v1]
        if not p60_v2 then
            do return end
        end
        p60_v3 = pcall
        p60_v3(function()
            p60_v2.trail:Destroy()
            do return end
        end)
        p60_v3(function()
            p60_v2.a0:Destroy()
            do return end
        end)
        p60_v3(function()
            p60_v2.a1:Destroy()
            do return end
        end)
        ballTrails[p60_v1] = nil
        do return end
    end
updateBallTrails = function()
        local p54_v1, p54_v2, p54_v3, p54_v7
        if not ballTrailEnabled then
            for p54_v4 in pairs(ballTrails) do
                removeBallTrail(p54_v4)
            end
            do return end
        end
        p54_v1 = {}
        for p54_v5, p54_v6 in ipairs(getBalls()) do
            p54_v1[p54_v6] = true
            attachBallTrail(p54_v6)
        end
        for p54_v5 in pairs(ballTrails) do
            p54_v7 = (not p54_v1[p54_v5]) or (not p54_v5.Parent)
            if p54_v7 then
                removeBallTrail(p54_v5)
            end
        end
        do return end
    end
playerEspEnabled = false
playerEspColor = ColPureWhite
playerEspTransparency = 0.5
playerEspHighlights = {}
updatePlayerEsp = function()
        local p51_v1, p51_v2, p51_v5, p51_v6, p51_v7
        if not playerEspEnabled then
            for p51_v4, p51_v5 in pairs(playerEspHighlights) do
                pcall(function()
            p51_v5:Destroy()
            do return end
        end)
            end
            playerEspHighlights = {}
            do return end
        end
        for p51_v4, p51_v5 in ipairs(Players:GetPlayers()) do
            p51_v6 = (p51_v5 ~= Players.LocalPlayer) and p51_v5.Character
            if p51_v6 then
                p51_v6 = playerEspHighlights[p51_v5]
                p51_v7 = (not p51_v6) or (not p51_v6.Parent)
                if p51_v7 then
                    p51_v6 = Instance.new("Highlight")
                    p51_v6.Name = "Wyse_PlayerESP"
                    p51_v6.Adornee = p51_v5.Character
                    p51_v6.FillColor = playerEspColor
                    p51_v6.FillTransparency = playerEspTransparency
                    p51_v6.OutlineColor = ColMidGray
                    p51_v6.OutlineTransparency = 0
                    p51_v6.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    p51_v6.Parent = p51_v5.Character
                    playerEspHighlights[p51_v5] = p51_v6
                end
            end
        end
        for p51_v4, p51_v5 in pairs(playerEspHighlights) do
            p51_v6 = (not p51_v4.Parent) or (not p51_v4.Character)
            if p51_v6 then
                pcall(function()
            p51_v5:Destroy()
            do return end
        end)
                playerEspHighlights[p51_v4] = nil
            end
        end
        do return end
    end
Tabs = {}
LocalPlayer = Players.LocalPlayer
ReachPart = Instance.new("Part")
ReachPart.Name = "WyseReach"
ReachPart.Size = Vector3.new(0, 0, 0)
ReachPart.CFrame = CFrame.new(math.huge, math.huge, math.huge)
ReachPart.Anchored = true
ReachPart.CanCollide = false
ReachPart.CanTouch = true
ReachPart.CanQuery = false
ReachPart.Massless = true
ReachPart.Transparency = 1
ReachPart.Parent = workspace
VisualizerPart = Instance.new("Part")
VisualizerPart.Name = "WyseVisualizer"
VisualizerPart.Size = Vector3.new(0, 0, 0)
VisualizerPart.CFrame = CFrame.new(math.huge, math.huge, math.huge)
VisualizerPart.Anchored = true
reachConfig = false
VisualizerPart.CanCollide = reachConfig
VisualizerPart.CanTouch = reachConfig
VisualizerPart.CanQuery = reachConfig
VisualizerPart.Massless = true
VisualizerPart.Material = Enum.Material.SmoothPlastic
VisualizerPart.Color = ColMidGray
VisualizerPart.Transparency = 0.6
VisualizerPart.Parent = workspace
-- contorno fino em volta da hitbox (deixa o visualizer bem mais legível)
local VisualizerOutline = Instance.new("SelectionBox")
VisualizerOutline.Name = "WyseVisualizerOutline"
VisualizerOutline.LineThickness = 0.025
VisualizerOutline.SurfaceTransparency = 1
VisualizerOutline.Color3 = ColMidGray
VisualizerOutline.Transparency = 0.15
VisualizerOutline.Adornee = nil
VisualizerOutline.Parent = workspace
visConfig = { MasterToggle = true }
moveConfig = false
visConfig.Infinite = moveConfig
visConfig.CompReach = moveConfig
visConfig.Size = 6
visConfig.CustomSize = false
visConfig.SizeX = 6
visConfig.SizeY = 7
visConfig.SizeZ = 6
moveConfig = 0
visConfig.OffsetX = moveConfig
visConfig.OffsetY = moveConfig
visConfig.OffsetZ = moveConfig
reachConfig = visConfig
visConfig = { Enabled = false, Color = ColMidGray, Transparency = 0.6, Style = "Contorno + Vidro", Pulse = true }
-- Reach Ball: hitbox independente, fica em cima da bola (não depende do Reach do corpo)
local ballReachConfig = { MasterToggle = false, Size = 6, OffsetX = 0, OffsetY = 0, OffsetZ = 0, MaxDist = 0, CustomSize = false, SizeX = 6, SizeY = 7, SizeZ = 6 }
local ballVisConfig = { Enabled = false, Color = ColMidGray, Transparency = 0.6, Style = "Contorno + Vidro", Pulse = true }
autoguardConfig = {}
smoothState = false
autoguardConfig.infJump = smoothState
autoguardConfig.flyEnabled = smoothState
autoguardConfig.flySpeed = 60
autoguardConfig.jumpPower = 50
smoothState = false
autoguardConfig.antiAFK = smoothState
autoguardConfig.noFog = smoothState
moveConfig = autoguardConfig
autoguardConfig = { followDistance = 1.8, predictionTime = 0.22, deadZone = 0.4, positionSmoothing = 0.72, retargetRange = 60 }
smoothState = { guarding = false, lockedTarget = nil, smoothedTarget = nil, connection = nil }
findClosestBall = function(p46_v1)
        local p46_v2, p46_v3, p46_v4, p46_v5, p46_v9
        p46_v2 = nil
        p46_v3 = math.huge
        for p46_v7, p46_v8 in ipairs(getBalls()) do
            p46_v9 = (p46_v1 - p46_v8.Position).Magnitude
            if p46_v9 < p46_v3 then
                p46_v3 = p46_v9
                p46_v2 = p46_v8
            end
        end
        do return p46_v2 end
    end
stepAutoguard = function()
        local p7_v1
        if smoothState.connection then
            smoothState.connection:Disconnect()
        end
        p7_v1 = smoothState
        p7_v1.smoothedTarget = nil
        p7_v1.connection = RunService.Heartbeat:Connect(function(p7_1_v1)
            local p7_1_v2, p7_1_v3, p7_1_v4, p7_1_v5, p7_1_v8, p7_1_v9, p7_1_v11, p7_1_v12, p7_1_v13, p7_1_v14
            if not smoothState.guarding then
                do return end
            end
            p7_1_v2 = LocalPlayer.Character
            p7_1_v3 = p7_1_v2 and (p7_1_v2:FindFirstChild("HumanoidRootPart"))
            p7_1_v4 = p7_1_v2 and (p7_1_v2:FindFirstChildOfClass("Humanoid"))
            p7_1_v5 = (not p7_1_v3) or (not p7_1_v4)
            if p7_1_v5 then
                do return end
            end
            p7_1_v5 = ((not smoothState.lockedTarget) or (not smoothState.lockedTarget.Parent)) or ((smoothState.lockedTarget.Position - p7_1_v3.Position).Magnitude > autoguardConfig.retargetRange)
            if p7_1_v5 then
                p7_1_v5 = smoothState
                p7_1_v5.lockedTarget = findClosestBall(p7_1_v3.Position)
                p7_1_v5.smoothedTarget = nil
            end
            if not smoothState.lockedTarget then
                p7_1_v4:Move(Vector3.zero)
                do return end
            end
            p7_1_v5 = smoothState.lockedTarget
            p7_1_v8 = p7_1_v5.Position + (p7_1_v5.AssemblyLinearVelocity * autoguardConfig.predictionTime)
            p7_1_v8 = Vector3.new(p7_1_v8.X, p7_1_v3.Position.Y, p7_1_v8.Z)
            p7_1_v9 = p7_1_v8 - p7_1_v3.Position
            p7_1_v9 = Vector3.new(p7_1_v9.X, 0, p7_1_v9.Z)
            if p7_1_v9.Magnitude < 0.05 then
                do return end
            end
            p7_1_v14 = autoguardConfig
            p7_1_v11 = p7_1_v8 - (p7_1_v9.Unit * p7_1_v14.followDistance)
            p7_1_v12 = 1 - (p7_1_v14.positionSmoothing ^ (p7_1_v1 * 60))
            if not smoothState.smoothedTarget then
                smoothState.smoothedTarget = p7_1_v11
            else
                smoothState.smoothedTarget = smoothState.smoothedTarget:Lerp(p7_1_v11, p7_1_v12)
            end
            p7_1_v13 = smoothState.smoothedTarget - p7_1_v3.Position
            p7_1_v13 = Vector3.new(p7_1_v13.X, 0, p7_1_v13.Z)
            if p7_1_v13.Magnitude > autoguardConfig.deadZone then
                p7_1_v4:MoveTo(p7_1_v3.Position + p7_1_v13)
            else
                p7_1_v4:Move(Vector3.zero)
            end
            do return end
        end)
        do return end
    end
stopAutoguard = function()
        local p3_v1
        if smoothState.connection then
            smoothState.connection:Disconnect()
            smoothState.connection = nil
        end
        smoothState.smoothedTarget = nil
        p3_v1 = LocalPlayer.Character and (LocalPlayer.Character:FindFirstChildOfClass("Humanoid"))
        if p3_v1 then
            p3_v1:Move(Vector3.zero)
        end
        do return end
    end
setAutoguard = function(p4_v1)
        local p4_v2, p4_v3, p4_v4, p4_v5
        smoothState.guarding = p4_v1
        if p4_v1 then
            p4_v2 = LocalPlayer.Character
            p4_v3 = p4_v2 and (p4_v2:FindFirstChild("HumanoidRootPart"))
            p4_v4 = smoothState
            p4_v5 = (p4_v3 and (findClosestBall(p4_v3.Position))) or nil
            p4_v4.lockedTarget = p4_v5
            stepAutoguard()
        else
            stopAutoguard()
            smoothState.lockedTarget = nil
        end
        do return end
    end
Tabs.Reach = Window:AddTab("Bigfoot", "footprints")
Tabs.ReachBall = Window:AddTab("Reach Ball", "target")
Tabs.Ball = Window:AddTab("Ball", "volleyball")
Tabs.Character = Window:AddTab("Player", "user")
Tabs.Visuals = Window:AddTab("Visuals", "eye")
if IS_TCS then Tabs.TCS = Window:AddTab("TCS", "target") end
Tabs.Config = Window:AddTab("Settings", "settings")
-- === [TCS] ==================================================================
-- Aba do jogo novo (GameId 4743794878 / PlaceId 17028263624). Motor do vea hub tcs
-- (tcs_engine.txt = linhas 3..2306 do "vea hub tcs.txt", sem WindUI, sem o painel
-- de keybinds e sem o icone) ligado aos toggles do Wyse/Sirocco. So existe em IS_TCS.
local TCSModule = (function()
    if not IS_TCS then return { active = false, stop = function() end } end
local plrs, rs = cloneref(game:GetService("Players")), cloneref(game:GetService("RunService"))
local ws, rep = cloneref(game:GetService("Workspace")), cloneref(game:GetService("ReplicatedStorage"))
local hs, lp = cloneref(game:GetService("HttpService")), plrs.LocalPlayer
local uis = cloneref(game:GetService("UserInputService"))
local tw = cloneref(game:GetService("TweenService"))
local hui = (gethui and gethui()) or lp:WaitForChild("PlayerGui")
local up, flat = Vector3.yAxis, Vector3.new(1, 0, 1)
local md = {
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
	sk = { on = false, mode = "lateral", delay = 320,
		k1 = "none", k2 = "none", k3 = "none", k4 = "none", k5 = "none",
		k6 = "none", k7 = "none", k8 = "none", k9 = "none", k10 = "none" },
}
local cons, arm, lmb, bls = {}, {}, {}, {}
local chr, hrp, hum, head, ico
local near, isb, sync
local bag, tm, held, owner
local press, start, keeper, jumping
local function oops(e) warn("vea error: " .. (string.gsub(tostring(e), "^.-:%d+: ", ""))) end
local function rnd() return string.lower(string.sub((string.gsub(hs:GenerateGUID(false), "-", "")), 1, math.random(6, 12))) end
do
	local tsz, traps = Vector3.new(2.5, 2.5, 2.5), {}
	local gid = "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$"
	local function fake(o)
		for k in traps do
			if o:GetAttribute(k) ~= nil then return true end
		end
		return false
	end
	isb = function(o) return o.Parent ~= nil and o.Size == tsz and not o.Anchored and o:FindFirstChild("Owner") ~= nil and not fake(o) end
	local function addb(o)
		if o.Name ~= "TPS" or not o:IsA("BasePart") then return end
		for k, v in o:GetAttributes() do
			if type(v) == "string" and string.match(k, gid) and string.match(v, gid) then traps[k] = true end
		end
		bls[o] = true
	end
	local function watch(o)
		addb(o)
		if not (o:IsA("Folder") or o:IsA("Model")) or o:FindFirstChildOfClass("Humanoid") then return end
		for _, c in o:GetChildren() do addb(c) end
		cons[#cons + 1] = o.ChildAdded:Connect(addb)
	end
	for _, o in ws:GetChildren() do watch(o) end
	cons[#cons + 1] = ws.ChildAdded:Connect(watch)
	local nat, nb = 0
	near = function()
		local now = os.clock()
		if nb and now - nat < 0.1 and nb.Parent and not nb.Anchored then return nb end
		nb, nat = nil, now
		if not hrp then return end
		local pos, best = hrp.Position, math.huge
		for b in bls do
			if not b.Parent then
				bls[b] = nil
			elseif isb(b) then
				local d = (b.Position - pos).Magnitude
				if d < best then nb, best = b, d end
			end
		end
		return nb
	end
end
do
	local tmm, tml
	bag = function() return lp:FindFirstChildOfClass("Backpack") end
	tm = function()
		local bp = bag()
		local m = bp and bp:FindFirstChild("ToolManagement")
		if m ~= tmm then tmm, tml = m, m and require(m) end
		return tml
	end
	held = function()
		local ra = chr and chr:FindFirstChild("Right Arm")
		return ra ~= nil and ra:FindFirstChild("handsOn") ~= nil
	end
	owner = function(b)
		local o = b:FindFirstChild("Owner")
		return o and o.Value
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
local rch = {}
do
	local run, co, sp, sv = coroutine.running, rep:FindFirstChild("ChangeOwner"), {}, {}
	local real, wr = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
	local oi, onc, orb, cb
	local tg, lb, pown
	local last, kick, snd, clm = 0, 0, 0, 0
	local lost, lt, lr = 0, 0, 0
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
		for _, l in lmb do
			local d = (p - l.Position).Magnitude
			if d < best then best = d end
		end
		return best
	end
	local function pick(now, b)
		b = lb or b
		if not b or held() then return end
		if md.r.inf then return b end
		local g, far = gap(b), true
		if md.r.on and md.r.sz then far = (b.Position - hrp.Position).Magnitude > md.r.sz end
		if md.b.on and md.b.sz then far = g > md.b.sz end
		if lb and g <= lr then far = false end
		if far then pown = nil end
		if far or g <= 2 then return end
		local own = owner(b)
		if own and own ~= lp and pown == lp then lost = now end
		pown = own
		if own and own ~= lp and (now - lost < 0.4 or b:FindFirstChild("ReactDecline")) then return end
		return b
	end
	local function draw(b)
		local m, at = md.r, hrp
		if md.b.on then m, at = md.b, b or hrp end
		if not (at and m.vis and m.sz) or m.a >= 1 then
			if orb.Parent then orb.Parent = nil end
			return
		end
		local s = m.sz * 2
		if orb.Size.X ~= s then orb.Size = Vector3.one * s end
		if orb.Transparency ~= m.a then orb.Transparency = m.a end
		if orb.Color ~= m.c then orb.Color = m.c end
		orb.CFrame = CFrame.new(at.Position)
		if not orb.Parent then orb.Parent = ws.CurrentCamera end
	end
	function rch.lend(b, till, r)
		if lb ~= b then lt = 0 end
		lb, lt, lr = b, math.max(lt, till), r
	end
	function rch.step(now, b)
		if orb then draw(b) end
		if lb and (now > lt or not lb.Parent or held()) then lb = nil end
		tg = (md.r.on or md.r.inf or md.b.on or lb) and pick(now, b)
		if not tg then return hk(false) end
		if co and owner(tg) == nil and now - clm > 0.1 then
			clm = now
			co:FireServer(tg, "Tackle")
		end
		local t = tm()
		if not (t and t.GetUsing()) then return hk(false) end
		if bag() ~= cb then crv(true) end
		hk(true)
		local bv = tg:FindFirstChild(lp.Name)
		if bv and bv:IsA("BodyVelocity") and bv.Velocity.Magnitude >= 45 then kick = now end
		if now - last < 0.03 or now - kick < 0.6 then return end
		last = now
		for _, p in lmb do
			firetouchinterest(p, tg, 0)
			firetouchinterest(p, tg, 1)
		end
	end
	function rch.stop()
		tg, lb = nil, nil
		hk(false)
		crv(false)
	end
	function rch.sync()
		local on = md.r.on or md.r.inf or md.b.on
		if on and not orb then
			orb = Instance.new("Part")
			orb.Name, orb.Shape, orb.Material = rnd(), Enum.PartType.Ball, Enum.Material.ForceField
			orb.Anchored, orb.CanCollide, orb.CanTouch, orb.CanQuery, orb.CastShadow, orb.Massless = true, false, false, false, false, true
		elseif not on and orb then
			orb:Destroy()
			orb = nil
			rch.stop()
		end
	end
	function rch.bind()
		tg, cb = nil, nil
		table.clear(sp)
		if hrp then sp[hrp] = true end
		for _, p in lmb do sp[p] = true end
	end
end
local gl = {}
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
	function gl.own(pos)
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
local gk = {}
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
		local b = near()
		if not (b and b.Parent and hrp) then return end
		if (b.Position - hrp.Position).Magnitude > reach then return end
		for _, p in lmb do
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
			if not (r and hum and md.g.dive) or held() then return end
			local seen = {}
			for _, o in r:GetChildren() do
				if o:IsA("BodyVelocity") then seen[o] = true end
			end
			local t = tm()
			if md.g.catch and t then
				t.CatchTheBall()
				touchSweep(md.g.cr or 7)
				task.delay(0.15, function()
					if md.g.catch and t then t.CatchTheBall() end
					touchSweep(md.g.cr or 7)
				end)
				task.delay(0.35, function()
					if md.g.catch and t then t.CatchTheBall() end
					touchSweep(md.g.cr or 7)
				end)
			end
			task.delay(1.9, camon, camoff())
			press(btn)
			if not axis then return end
			for _ = 1, 4 do
				touchSweep(md.g.cr or 7)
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
			if ch.Name == "hxPress" and ch:IsA("UIScale") then ch:Destroy() end
		end
		local flash = btn:FindFirstChild("hxFlash")
		if not flash then
			flash = Instance.new("Frame")
			flash.Name = "hxFlash"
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
			if not (r and hum and md.g.legitdive) or held() then
				diving = false
				return
			end
			local t = tm()
			if md.g.catch and t then
				t.CatchTheBall()
				touchSweep(md.g.cr or 7)
				task.delay(0.15, function()
					if md.g.catch and t then t.CatchTheBall() end
					touchSweep(md.g.cr or 7)
				end)
				task.delay(0.35, function()
					if md.g.catch and t then t.CatchTheBall() end
					touchSweep(md.g.cr or 7)
				end)
			end
			legitTap(btn, true)
			local tEnd = os.clock() + 2.4
			while os.clock() < tEnd do
				if md.g.catch then touchSweep(md.g.cr or 7) end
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
		for o in bls do
			local v = o.AssemblyLinearVelocity
			if not o.Parent or v.Magnitude < 1 then continue end
			track(o, now)
			local into = v:Dot(m.n)
			if into < 6 then continue end
			local d = -(o.Position - m.c):Dot(m.n)
			if d < -1 or d > 110 then continue end
			local eta = d / into
			if eta > 1.7 or (be and eta >= be) or not isb(o) or owner(o) == lp then continue end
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
		local m = gl.own(hrp.Position)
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
	function gk.dive(now)
		runDive(now, false)
	end
	function gk.legitdive(now)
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
			if (b.Position - hrp.Position).Magnitude <= md.g.cr then
				for _, p in lmb do
					firetouchinterest(p, b, 0)
					firetouchinterest(p, b, 1)
				end
			end
			rs.Heartbeat:Wait()
		end
		cbusy = false
	end
	function gk.catch(now, b)
		if cbusy or not (b and md.g.cr) or now < free or now < busy or held() then return end
		local off, v = b.Position - hrp.Position, b.AssemblyLinearVelocity
		local d = off.Magnitude
		if d > md.g.cr or v:Dot(off) > 4 * d or owner(b) == lp and v.Magnitude > 2 or not keeper() then return end
		local t = tm()
		if not t or t.GetUsing() or lp:FindFirstChild("handsOnCooldown") then return end
		cbusy = true
		rch.lend(b, now + 0.6, md.g.cr)
		press(off.Y >= 0 and "High Catch" or "Low Catch")
		task.spawn(grab, b, now)
	end
	function gk.settle()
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
	function gk.free() free = os.clock() + 1.2 end
	function gk.path(b, now, floor, m, n)
		sim(b, track(b, now), now, floor, m, n)
		return sm.n, sm.on, pt, px, py, pz
	end
	gk.stop = camon
end
local leg = {}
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
	function leg.step(b)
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
local spass = {}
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
	function spass.reset()
		done, ball, target, dir0 = true, nil, nil, nil
	end
	function spass.step(b)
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
local skl = {}
do
	local keys, custom, keyq, nextat, flip = {}, {}, nil, 0, false
	local sets = {
		lateral = { "r", "t" },
		["drag back"] = { "z", "x" },
		lambreta = { "n", "m" },
		["fake shot"] = { "c" },
	}
	local function mbtn(n)
		local _, il = start()
		return il and il:FindFirstChild(n)
	end
	local function feint(fs, wind, up)
		local was = fs.Value
		fs.Value = true
		task.spawn(wind)
		task.wait(0.25)
		task.spawn(up)
		task.wait()
		fs.Value = was
	end
	local function loadfeint()
		local btn, fs = mbtn("Stop Ball"), rep:FindFirstChild("FakeShot")
		if not (btn and fs) then return end
		local up, wind
		for _, c in getconnections(btn.MouseButton1Up) do
			local f = c.Function
			if type(f) == "function" and debug.info(f, "n") == "KeyUp" then up = f end
		end
		if not up then return end
		local src = debug.info(up, "s")
		for _, c in getconnections(btn.MouseButton1Down) do
			local f = c.Function
			if type(f) == "function" and debug.info(f, "s") == src then wind = f end
		end
		if wind then keys.c = function() feint(fs, wind, up) end end
	end
	local function fetch()
		local btn = mbtn("Precision Dribble")
		if not btn then return false end
		local q
		for _, c in getconnections(btn.MouseButton1Down) do
			local f = c.Function
			if type(f) == "function" and debug.info(f, "n") == "KeyQ" then q = f break end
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
		loadfeint()
		keyq = keys.q and q
		return keyq ~= nil
	end
	local trig, close = 12, 5
	local function side(p)
		local n = p.Team and p.Team.Name or ""
		return string.find(n, "Home", 1, true) and 1 or string.find(n, "Away", 1, true) and 2, string.sub(n, 1, 1) == "-"
	end
	local function foe()
		local mine = side(lp)
		local me, mv = hrp.Position, hrp.AssemblyLinearVelocity * flat
		local face = mv.Magnitude > 3 and mv.Unit or hrp.CFrame.LookVector * flat
		local best, bd = nil, trig
		for _, p in plrs:GetPlayers() do
			if p == lp then continue end
			local s, gk = side(p)
			if gk or s and s == mine then continue end
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart")
			local h = c and c:FindFirstChildOfClass("Humanoid")
			if not (r and h and h.Health > 0) then continue end
			local off = (r.Position - me) * flat
			local d = off.Magnitude
			if d < bd and d > 0.1 then
				local dir = off / d
				local closing = -dir:Dot(r.AssemblyLinearVelocity * flat - mv)
				if d <= close or dir:Dot(face) > 0.2 and closing > 2 then best, bd = r, d end
			end
		end
		return best
	end
	function skl.step(now, b)
		if now < nextat or not b or held() then return end
		local own, tool = owner(b), chr and chr:FindFirstChildOfClass("Tool")
		if own and own ~= lp or tool and tool.Name ~= "Dribble" then return end
		local range = (md.r.on or md.r.inf) and (md.r.inf and math.huge or (md.r.sz or 5) + 2) or 6
		if (b.Position - hrp.Position).Magnitude > math.min(range, 8) then return end
		local t = tm()
		if not t or t.GetUsing() then return end
		if not foe() then return end
		if not fetch() then
			nextat = now + 1
			return
		end
		if string.lower(md.sk.mode) == "custom" then
			local seq = {}
			for i = 1, 10 do
				local k = string.lower(md.sk["k" .. i] or "none")
				if k ~= "none" and keys[k] then seq[#seq + 1] = keys[k] end
			end
			if #seq == 0 then
				nextat = now + 0.5
				return
			end
			nextat = now + md.sk.delay / 1000 + (math.random() - 0.5) * 0.06
			task.spawn(function()
				for _, f in seq do
					f()
					task.wait(0.06)
				end
			end)
			return
		end
		local set = sets[string.lower(md.sk.mode)]
		if not set then nextat = now + 0.5; return end
		local f = keys[set[flip and 2 or 1]] or keys[set[flip and 1 or 2]]
		flip = not flip
		if not f then
			nextat = now + 0.5
			return
		end
		nextat = now + md.sk.delay / 1000 + (math.random() - 0.5) * 0.06
		task.spawn(f)
	end
	function skl.fire(k)
		if not fetch() or not keys[k] then return false end
		task.spawn(keys[k])
		return true
	end
end
local dom = {}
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
		if not far and rel.Magnitude > md.d.dist then return false end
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
		if not b or now - last < math.max(lastwin, md.d.cd) or held() then return false end
		local t = tm()
		return t ~= nil and not t.GetUsing()
	end
	function dom.step(now, b)
		if not ready(now, b) or owner(b) == lp then return end
		try(now, b, md.d.mv, md.d.reach, md.d.rs)
	end
	function dom.tackle(now, b)
		if not (b and rival(owner(b))) or b:FindFirstChild("ReactDecline") or not ready(now, b) then return end
		if now - lastt < md.t.ms / 1000 then return end
		if try(now, b, "tackle", md.t.reach, md.t.rs) then lastt = now end
	end
end
local plat = {}
do
	local cl, ids = rep:FindFirstChild("Client"), { pc = 1, mobile = 2, console = 3 }
	local real = uis.GamepadEnabled and 3 or uis.TouchEnabled and 2 or 1
	local con
	local function apply()
		local cur, want = lp:GetAttribute("Platform"), md.p.on and ids[md.p.v] or real
		if cl and cur ~= nil and cur ~= want then cl:FireServer("Platform", want) end
	end
	function plat.sync()
		if md.p.on and not con then
			con = lp:GetAttributeChangedSignal("Platform"):Connect(apply)
		elseif not md.p.on and con then
			con:Disconnect()
			con = nil
		end
		apply()
	end
end
local shd = {}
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
	function shd.step(dt)
		if not md.s.on then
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
		local rad = md.s.r or 7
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
	function shd.stop()
		run = false
		stopWatch()
	end
end
local fol = {}
do
	local tag, bound, ctl = rnd(), false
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
		if md.f.legit and ctl and ctl.Move then
			local ok = pcall(function() ctl:Move(d, false) end)
			if ok then return end
		end
		hum:Move(d, false)
	end
	local function release()
		if driving then
			pcall(function()
				if md.f.legit and ctl and ctl.Move then ctl:Move(Vector3.zero, false) end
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
		jg.Name, jg.ResetOnSpawn, jg.IgnoreGuiInset, jg.DisplayOrder = rnd(), false, true, 987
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
			if not (md.f.legit and driving and lastDir.Magnitude > 0 and mv.Unit:Dot(lastDir) > 0.9) then
				mt = os.clock()
			end
		end
		if mv.Magnitude > 0.05 and os.clock() - mt < 0.25 then
			release()
			joySet(nil)
			return
		end
		local b = near()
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
	function fol.sync()
		if md.f.on and not bound then
			bound = true
			rs:BindToRenderStep(tag, Enum.RenderPriority.Input.Value + 1, walk)
		elseif not md.f.on and bound then
			bound = false
			release()
			rs:UnbindFromRenderStep(tag)
		end
		if md.f.on and md.f.joy ~= false then joyBuild() else joyHide() end
	end
end
local ava = {}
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
		return plrs:GetUserIdFromNameAsync(n)
	end
	local function hat(x, c)
		local h = x:FindFirstChild("Handle")
		if not h then return end
		h.CanCollide, h.CanTouch, h.CanQuery, h.Massless = false, false, false, true
		local a = h:FindFirstChildOfClass("Attachment")
		local to = a and c:FindFirstChild(a.Name, true)
		local w = Instance.new("Weld")
		w.Name, w.Part0, w.Part1 = rnd(), h, to and to.Parent or c.Head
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
		looks[id] = looks[id] or plrs:GetCharacterAppearanceAsync(id)
		if my == tok and chr and hum then dress(chr, looks[id]) end
	end
	function ava.sync()
		local want = md.a.on and md.a.n ~= "" and md.a.n or nil
		if want == cur then return end
		cur, tok = want, tok + 1
		undo()
		if want then task.spawn(xpcall, wear, oops, want, tok) end
	end
	function ava.bind()
		undo()
		cur = nil
		ava.sync()
	end
end
local prd = {}
do
	local rp, tris, hex, pts = RaycastParams.new(), {}, {}, {}
	local bulkp, bulkc, sig, rim = {}, {}, { n = -1 }, {}
	local at, last = 0, 1
	local fold, con
	local lv, spot, shown
	rp.FilterType, rp.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	for q = 1, 6 do rim[q] = Vector3.new(math.cos(q * math.pi / 3), 0, math.sin(q * math.pi / 3)) end
	local function piece(pool, i)
		local p = pool[i]
		if p then return p end
		p = Instance.new("Part")
		p.Name, p.Material, p.Transparency = rnd(), Enum.Material.Neon, 1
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
		rp.FilterDescendantsInstances = { fold, b, ws:FindFirstChild("WorkspaceCharacters"), chr }
		local hit = ws:Raycast(b.Position, Vector3.new(0, -60, 0), rp)
		local floor = (hit and hit.Position.Y or b.Position.Y - 1.25) + 1.25
		local n, _, _, px, py, pz = gk.path(b, now, floor, nil, 150)
		local c = 1
		pts[1] = b.Position
		for i = 2, n, 2 do
			local p = Vector3.new(px[i], py[i], pz[i])
			local w = ws:Raycast(pts[c], p - pts[c], rp)
			c += 1
			pts[c] = w and w.Normal.Y < 0.6 and w.Position or p
			if pts[c] ~= p or py[i] <= floor + 0.05 and py[i - 1] > floor + 0.05 then break end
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
		local eye, col = ws.CurrentCamera.CFrame.Position, md.v.c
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
	local function frame()
		local b, now = near(), os.clock()
		local v = b and b.AssemblyLinearVelocity
		if not v or v.Magnitude < 3 or held() then return hide() end
		if now - at >= 0.1 or (v - lv).Magnitude > 8 then at, lv, last = now, v, trace(b, now) end
		local first = math.max(1, math.min(1 + math.floor((now - at) * 30), last - 1))
		pts[first] = b.Position
		draw(first, last)
	end
	function prd.sync()
		if md.v.on and not con then
			fold = Instance.new("Folder")
			fold.Name, fold.Parent = rnd(), ws.CurrentCamera
			con = rs.PreRender:Connect(function() xpcall(frame, oops) end)
		elseif not md.v.on and con then
			con:Disconnect()
			fold:Destroy()
			con, fold, shown = nil, nil, false
			table.clear(tris)
			table.clear(hex)
		end
	end
end
local xcfg, xflg, xync, xstep = { aim = false, aimpower = 2.5, aimmode = "Legit", arrows = false, perfectangler = false }, {}, nil, nil
local xcfg_name, xsq = "wolfztcscfg.json", false
-- load limpo: nao le o wolfztcscfg.json do vea hub (Silent Aim nasce desligado)
xcfg.aimpower = math.clamp(xcfg.aimpower, 1, 5)
if xcfg.aimmode ~= "Legit" and xcfg.aimmode ~= "Blatant" then xcfg.aimmode = "Legit" end
local function xscfg(k, v)
	xcfg[k] = v
	if writefile and not xsq then
		xsq = true
		task.delay(1, function()
			xsq = nil
			pcall(writefile, xcfg_name, hs:JSONEncode(xcfg))
		end)
	end
end
local hcfg = { HamboloEnabled = false, AlturaHambolo = 3, DistanciaMinima = 7, AutoJump = false, AlturaAutoJump = 8, AutoDomain = false }
local alth = { 2, 3.2, 4.2, 5, 5.8 }
local hU, hV, lAJ, lJ, jC = 0, 0, 0, 0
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
	local lim = md.d.reach and md.d.rs or math.max(md.d.dist or 15, 7)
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
		if not (hcfg.HamboloEnabled and hcfg.AutoDomain) then return end
		if not b or now - last < math.max(lastw, md.d.cd or 0) or not xfallH(b) then return end
		local m = mvs[md.d.mv] or mvs.chest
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
	if not (hcfg.HamboloEnabled and hrp) then return end
	local b = near()
	if not b or xonG(b) or b.Position.Y <= (hrp.Position.Y + 0.5) or (b.Position - hrp.Position).Magnitude > hcfg.DistanciaMinima then return end
	local n = math.clamp(math.floor(hcfg.AlturaHambolo + 0.5), 1, 5)
	hV, hU = math.sqrt(math.max(0, 2 * ws.Gravity * (alth[n] or 4.2))), os.clock() + 0.22
end
local function xtrJ()
	if hcfg.HamboloEnabled and os.clock() - lJ >= 0.15 then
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
cons[#cons + 1] = uis.JumpRequest:Connect(xtrJ)
if lp.Character then task.spawn(xbndC, lp.Character) end
cons[#cons + 1] = lp.CharacterAdded:Connect(xbndC)
local aim = {}
do
	local tgt, mk, bl, lbv, kat
	local rays = RaycastParams.new()
	rays.FilterType, rays.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
	local function put(pos)
		tgt = pos
		local cam = ws.CurrentCamera
		if not mk or not mk.Parent then
			mk = Instance.new("Part")
			mk.Shape, mk.Size, mk.Material = Enum.PartType.Ball, Vector3.one * 2, Enum.Material.Neon
			mk.Color, mk.Transparency = Color3.fromRGB(160, 160, 160), 0.3
			mk.Anchored, mk.CanCollide, mk.CanTouch, mk.CanQuery, mk.CastShadow = true, false, false, false, false
			mk.Parent = cam
		end
		mk.Position = tgt + Vector3.new(0, 1, 0)
	end
	function aim.save(sl)
		local cam = ws.CurrentCamera
		local ray = cam:ViewportPointToRay(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
		rays.FilterDescendantsInstances = { cam, chr }
		local hit = ws:Raycast(ray.Origin, ray.Direction * 500, rays)
		put(hit and hit.Position or ray.Origin + ray.Direction * 50)
		if not sl and wui and wui.Notify then wui:Notify({ Title = "VEA", Content = "Target saved", Duration = 3, Icon = "crosshair" }) end
	end
	function aim.nudge(d)
		if not tgt then aim.save(true) end
		local f = ws.CurrentCamera.CFrame.LookVector * flat
		f = f.Magnitude < 0.01 and Vector3.new(0, 0, -1) or f.Unit
		local r = Vector3.new(-f.Z, 0, f.X)
		put(tgt + (d == "up" and Vector3.new(0, 1, 0) or d == "down" and Vector3.new(0, -1, 0) or d == "right" and r or -r))
	end
	function aim.clear()
		tgt, bl = nil, nil
		if mk then mk:Destroy(); mk = nil end
	end
	function aim.step(now, b, dt)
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
		local st = xcfg.aimmode == "Blatant" and math.min(xcfg.aimpower * 1.45 * math.max(0.25, 1 - el / 1.35) * dt * 10, 0.45) or math.min(xcfg.aimpower * 0.37 * math.max(0, 1 - el / 1.35) * dt, 0.039)
		tb.AssemblyLinearVelocity = hv.Unit:Lerp(to.Unit, st).Unit * sp + Vector3.new(0, v.Y, 0)
	end
end
local aui = {}
do
	local g, fr, cn
	local gr, gd = Color3.fromRGB(165, 165, 172), Color3.fromRGB(115, 115, 122)
	function aui.set(on)
		if on == (g ~= nil) then return end
		if not on then
			for _, c in cn or {} do c:Disconnect() end
			if g then g:Destroy() end
			g, fr, cn = nil, nil, nil
			return
		end
		cn = {}
		g = Instance.new("ScreenGui", hui)
		g.Name, g.ResetOnSpawn, g.IgnoreGuiInset, g.DisplayOrder = "wolfzarrows", false, true, 988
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
				aim.nudge(d)
			end)
		end
		mk("Ã¢â€ â€˜", "up", 54, 30)
		mk("Ã¢â€ Â", "left", 10, 74)
		mk("Ã¢â€ â€œ", "down", 54, 74)
		mk("Ã¢â€ â€™", "right", 98, 74)
		xdrag(cn, fr, hd)
	end
end
local ang = {}
do
	local en, tote, act = false, { [Enum.KeyCode.R] = true, [Enum.KeyCode.T] = true }, {}
	local aV, aB, vC, bV, nv, nb, cn = nil, nil, nil, nil, 0, 0
	local function tgt() for k in tote do if act[k] then return 27 end end; return 13 end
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
	function ang.set(on)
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
xync = function()
	if xcfg.aim and not xstep then
		xstep = rs.Heartbeat:Connect(function(dt) if hrp and hum and hrp.Parent then aim.step(os.clock(), near(), dt) end end)
	elseif not xcfg.aim and xstep then
		xstep:Disconnect()
		xstep = nil
	end
	if not xcfg.aim then aim.clear() end
	aui.set(xcfg.arrows)
	ang.set(xcfg.perfectangler)
end
local function xsflg(k, v)
	if xcfg[k] == v then return end
	xscfg(k, v)
	xync()
	for _, f in xflg[k] or {} do f(v) end
end
do
	local hb
	local function step(dt)
		if not (hrp and hum and hrp.Parent) then return end
		local now, b = os.clock(), near()
		if md.g.dive then gk.dive(now) end
		if md.g.legitdive then gk.legitdive(now) end
		if md.g.catch then gk.catch(now, b) end
		if md.l.on then leg.step(b) end
		if md.s.on then shd.step(dt) end
		if md.d.on then dom.step(now, b) end
		if md.t.on then dom.tackle(now, b) end
		if md.sp.on then spass.step(b) end
		if md.sk.on then skl.step(now, b) end
		if hcfg.HamboloEnabled and b and now < hU then
			if xonG(b) or b.Position.Y <= (hrp.Position.Y + 0.5) then
				hU = 0
			else
				pcall(function() if sethiddenproperty then sethiddenproperty(b, "NetworkIsSleeping", false) end end)
				b.AssemblyLinearVelocity = Vector3.new(b.AssemblyLinearVelocity.X, hV, b.AssemblyLinearVelocity.Z)
			end
		end
		if hcfg.AutoJump and b then
			local dh, ab = ((b.Position - hrp.Position) * flat).Magnitude, b.Position.Y - hrp.Position.Y
			if dh <= hcfg.AlturaAutoJump and ab >= -2 and ab <= hcfg.AlturaAutoJump and now - lAJ >= 0.35 and hum.FloorMaterial ~= Enum.Material.Air then
				lAJ = now
				xfcJ()
			end
		end
		xhamboloDom(now, b)
		rch.step(now, b)
	end
	sync = function()
		local on = md.r.on or md.r.inf or md.b.on or md.g.dive or md.g.legitdive or md.g.catch
			or md.l.on or md.s.on or md.d.on or md.t.on or md.sk.on or md.sp.on
			or hcfg.HamboloEnabled or hcfg.AutoJump
		rch.sync()
		prd.sync()
		plat.sync()
		fol.sync()
		ava.sync()
		if not md.s.on then shd.stop() end
		if on and not hb then
			hb = rs.Heartbeat:Connect(function(dt) xpcall(step, oops, dt) end)
		elseif not on and hb then
			hb:Disconnect()
			hb = nil
			rch.stop()
		end
	end
end
do
	local lnm = { "Head", "Torso", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
	local function bind(c)
		c = c or lp.Character
		if not c then return end
		chr, hrp, hum, head = c, nil, nil, nil
		table.clear(lmb)
		for _, x in arm do x:Disconnect() end
		table.clear(arm)
		rch.bind()
		local h, r = c:WaitForChild("Humanoid"), c:WaitForChild("HumanoidRootPart")
		for _, n in lnm do
			local p = c:WaitForChild(n, 5)
			if p then lmb[#lmb + 1] = p end
		end
		if chr ~= c then return end
		hum, hrp, head = h, r, c:FindFirstChild("Head")
		rch.bind()
		ava.bind()
		local ra = c:FindFirstChild("Right Arm")
		if not ra then return end
		arm[1] = ra.ChildAdded:Connect(function(o) if o.Name == "handsOn" and (md.g.dive or md.g.legitdive or md.g.catch) then gk.settle() end end)
		arm[2] = ra.ChildRemoved:Connect(function(o) if o.Name == "handsOn" then gk.free() end end)
	end
	if lp.Character then task.spawn(bind, lp.Character) end
	cons[#cons + 1] = lp.CharacterAdded:Connect(bind)
end

    -- === UI Wyse/Sirocco ======================================================
    -- No vea hub isso era um painel WindUI + painel flutuante de keybinds. Aqui os
    -- mesmos campos viram toggles/sliders/dropdowns do Wyse; keybinds ficam nos
    -- keypickers dos toggles principais (SyncToggleState, igual a aba EMF).
    md.r.sz = md.r.sz or 10
    md.b.sz = md.b.sz or 10
    md.g.cr = md.g.cr or 7

    local tcsOffFns = {}
    local function tcsTrack(obj)
        tcsOffFns[#tcsOffFns + 1] = function()
            pcall(function() obj:SetValue(false) end)
        end
        return obj
    end
    local function tcsKey(obj, idx, text)
        obj:AddKeyPicker(idx .. "Keybind", {
            Default = "None",
            Text = text or "Toggle Key",
            SyncToggleState = true,
            Mode = "Toggle",
        })
        return tcsTrack(obj)
    end

    -- ---------------- Reach ----------------
    local grpReach = Tabs.TCS:AddLeftGroupbox("TCS Reach")
    local reachTog, reachInfTog, ballReachTog
    reachTog = grpReach:AddToggle("TCSReachToggle", {
        Text = "Reach",
        Default = false,
        Tooltip = "Alcanca a bola: hook em Position + GetPartBoundsInBox e firetouchinterest nos membros a cada 0.03 s; claim por ChangeOwner quando a bola esta livre. Desligue o Reach do Wyse base (os dois hookam __index/__namecall).",
        Callback = function(on)
            md.r.on = on
            if on and md.b.on then
                md.b.on = false
                if ballReachTog then pcall(function() ballReachTog:SetValue(false) end) end
            end
            sync()
        end,
    })
    reachTog = tcsKey(reachTog, "TCSReach", "Reach Toggle")
    reachInfTog = grpReach:AddToggle("TCSReachInfToggle", {
        Text = "Infinite Reach",
        Default = false,
        Tooltip = "Sem limite de distancia: pick devolve a bola sempre",
        Callback = function(on)
            md.r.inf = on
            if on and md.r.on then
                md.r.on = false
                if reachTog then pcall(function() reachTog:SetValue(false) end) end
            end
            sync()
        end,
    })
    grpReach:AddSlider("TCSReachSizeSlider", {
        Text = "Reach Size (studs)",
        Default = md.r.sz,
        Min = 0.5,
        Max = 100,
        Rounding = 1,
        Tooltip = "Distancia maxima bola-corpo para o Reach atuar; tambem e o raio do visualizador (x2)",
        Callback = function(v)
            md.r.sz = v
            sync()
        end,
    })
    grpReach:AddToggle("TCSReachVisToggle", {
        Text = "Visualizer",
        Default = false,
        Tooltip = "Esfera no alvo do Reach",
        Callback = function(on)
            md.r.vis = on
            sync()
        end,
    }):AddColorPicker("TCSReachVisColor", {
        Default = md.r.c,
        Title = "Visualizer Color",
        Transparency = 1 - md.r.a,
        Callback = function(c)
            md.r.c = c
        end,
    })
    grpReach:AddSlider("TCSReachVisTransSlider", {
        Text = "Visualizer Transparency",
        Default = md.r.a,
        Min = 0,
        Max = 1,
        Rounding = 2,
        Callback = function(v)
            md.r.a = v
        end,
    })

    -- ---------------- Ball Reach ----------------
    local grpBallReach = Tabs.TCS:AddLeftGroupbox("TCS Reach Ball")
    ballReachTog = grpBallReach:AddToggle("TCSBallReachToggle", {
        Text = "Ball Reach",
        Default = false,
        Tooltip = "Reach com o alcance/visualizador na bola (tamanho = distancia maxima membro-bola)",
        Callback = function(on)
            md.b.on = on
            if on then
                if md.r.on then
                    md.r.on = false
                    if reachTog then pcall(function() reachTog:SetValue(false) end) end
                end
                if md.r.inf then
                    md.r.inf = false
                    if reachInfTog then pcall(function() reachInfTog:SetValue(false) end) end
                end
            end
            sync()
        end,
    })
    ballReachTog = tcsKey(ballReachTog, "TCSBallReach", "Ball Reach Toggle")
    grpBallReach:AddSlider("TCSBallReachSizeSlider", {
        Text = "Ball Reach Size (studs)",
        Default = md.b.sz,
        Min = 0.5,
        Max = 100,
        Rounding = 1,
        Tooltip = "Distancia maxima dos membros ate a bola",
        Callback = function(v)
            md.b.sz = v
            sync()
        end,
    })
    grpBallReach:AddToggle("TCSBallReachVisToggle", {
        Text = "Visualizer",
        Default = false,
        Tooltip = "Esfera na bola",
        Callback = function(on)
            md.b.vis = on
            sync()
        end,
    }):AddColorPicker("TCSBallReachVisColor", {
        Default = md.b.c,
        Title = "Visualizer Color",
        Transparency = 1 - md.b.a,
        Callback = function(c)
            md.b.c = c
        end,
    })
    grpBallReach:AddSlider("TCSBallReachVisTransSlider", {
        Text = "Visualizer Transparency",
        Default = md.b.a,
        Min = 0,
        Max = 1,
        Rounding = 2,
        Callback = function(v)
            md.b.a = v
        end,
    })

    -- ---------------- Shield ----------------
    local grpShield = Tabs.TCS:AddLeftGroupbox("TCS Shield")
    local shieldTog = grpShield:AddToggle("TCSShieldToggle", {
        Text = "Shield",
        Default = false,
        Tooltip = "Trava a posse: 7x ChangeOwner + ChangeValue por TPS a <= Shield Range, a cada 0.02 s",
        Callback = function(on)
            md.s.on = on
            sync()
        end,
    })
    tcsKey(shieldTog, "TCSShield", "Shield Toggle")
    grpShield:AddSlider("TCSShieldRangeSlider", {
        Text = "Shield Range (studs)",
        Default = md.s.r,
        Min = 2,
        Max = 12,
        Rounding = 0,
        Tooltip = "So trava bolas (TPS) dentro desse raio do HRP",
        Callback = function(v)
            md.s.r = v
        end,
    })

    -- ---------------- Silent Aim Pass ----------------
    local grpSpass = Tabs.TCS:AddLeftGroupbox("TCS Silent Aim Pass")
    local spassTog = grpSpass:AddToggle("TCSSpassToggle", {
        Text = "Silent Aim Pass",
        Default = false,
        Tooltip = "Corrige a direcao da bola no piersching (BodyVelocity com nome do player, >= 40 studs/s) para o aliado mais aberto",
        Callback = function(on)
            md.sp.on = on
            spass.reset()
            sync()
        end,
    })
    tcsKey(spassTog, "TCSSpass", "Silent Aim Pass Toggle")

    -- ---------------- Silent Aim ----------------
    local grpAim = Tabs.TCS:AddLeftGroupbox("TCS Silent Aim")
    grpAim:AddDropdown("TCSAimModeDropdown", {
        Values = { "Legit", "Blatant" },
        Default = xcfg.aimmode,
        Text = "Aim Mode",
        Callback = function(v)
            local m = type(v) == "table" and v[1] or v
            if m == "Legit" or m == "Blatant" then xscfg("aimmode", m) end
        end,
    })
    local aimTog = grpAim:AddToggle("TCSAimToggle", {
        Text = "Silent Aim",
        Default = false,
        Tooltip = "Curva a bola em voo (velocidade horizontal >= 8 studs/s) para o alvo salvo; clique em Set Target para marcar o ponto",
        Callback = function(on)
            xsflg("aim", on)
            if on then aim.save(true) end
        end,
    })
    tcsKey(aimTog, "TCSAim", "Silent Aim Toggle")
    grpAim:AddSlider("TCSAimPowerSlider", {
        Text = "Curve Strength",
        Default = xcfg.aimpower,
        Min = 1,
        Max = 5,
        Rounding = 1,
        Callback = function(v)
            xscfg("aimpower", v)
        end,
    })
    grpAim:AddButton("TCSAimTargetBtn", {
        Text = "Set Target (mira no centro da camera)",
        Func = function()
            aim.save()
        end,
    })
    grpAim:AddToggle("TCSAimArrowsToggle", {
        Text = "Arrows (mover alvo)",
        Default = false,
        Tooltip = "Mostra o painel nas setas para ajustar o alvo salvo (up/down/left/right)",
        Callback = function(on)
            xsflg("arrows", on)
        end,
    })
    grpAim:AddToggle("TCSAimAnglerToggle", {
        Text = "Perfect angler bar",
        Default = false,
        Tooltip = "Trava AngleBarValue em 27 (R) / 13 (normal) enquanto segura R ou T",
        Callback = function(on)
            xsflg("perfectangler", on)
        end,
    })

    -- ---------------- GK ----------------
    local grpGK = Tabs.TCS:AddLeftGroupbox("TCS GK")
    local gkCatchTog = grpGK:AddToggle("TCSGKCatchToggle", {
        Text = "Auto Catch",
        Default = false,
        Tooltip = "Goleiro: chama ToolManagement.CatchTheBall() + firetouchinterest quando a bola vem pro gol",
        Callback = function(on)
            md.g.catch = on
            sync()
        end,
    })
    tcsKey(gkCatchTog, "TCSGKCatch", "Auto Catch Toggle")
    grpGK:AddSlider("TCSGKCatchRangeSlider", {
        Text = "Catch Range (studs)",
        Default = md.g.cr,
        Min = 3,
        Max = 45,
        Rounding = 0,
        Tooltip = "Distancia maxima bola-HRP para o Auto Catch",
        Callback = function(v)
            md.g.cr = v
        end,
    })
    local gkDiveTog = grpGK:AddToggle("TCSGKDiveToggle", {
        Text = "Auto Dive",
        Default = false,
        Tooltip = "Goleiro: calcula a bola e dispara o mergulho (firesignal nos botoes GK do Start.ImageLabel)",
        Callback = function(on)
            md.g.dive = on
            sync()
        end,
    })
    tcsKey(gkDiveTog, "TCSGKDive", "Auto Dive Toggle")
    local gkLegitTog = grpGK:AddToggle("TCSGKLegitDiveToggle", {
        Text = "Auto dive legitclick",
        Default = false,
        Tooltip = "Mesmo mergulho, porem clicando os botoes da GKFrame (golpe legitimo de input)",
        Callback = function(on)
            md.g.legitdive = on
            sync()
        end,
    })
    tcsKey(gkLegitTog, "TCSGKLegitDive", "Auto dive legitclick Toggle")

    -- ---------------- Auto Tackle ----------------
    local grpTackle = Tabs.TCS:AddRightGroupbox("TCS Auto Tackle")
    local tackleTog = grpTackle:AddToggle("TCSTackleToggle", {
        Text = "Auto Tackle",
        Default = false,
        Tooltip = "ChangeOwner(b, \"Tackle\") quando a bola passa perto de um rival",
        Callback = function(on)
            md.t.on = on
            sync()
        end,
    })
    tcsKey(tackleTog, "TCSTackle", "Auto Tackle Toggle")
    grpTackle:AddSlider("TCSTackleMsSlider", {
        Text = "Tackle Ms",
        Default = md.t.ms,
        Min = 1,
        Max = 1000,
        Rounding = 0,
        Tooltip = "Intervalo minimo entre tackles (ms)",
        Callback = function(v)
            md.t.ms = v
        end,
    })
    grpTackle:AddToggle("TCSTackleReachToggle", {
        Text = "Custom Reach",
        Default = false,
        Tooltip = "Usa Reach Size em vez da distancia padrao do tackle",
        Callback = function(on)
            md.t.reach = on
        end,
    })
    grpTackle:AddSlider("TCSTackleReachSizeSlider", {
        Text = "Reach Size (studs)",
        Default = md.t.rs,
        Min = 1,
        Max = 45,
        Rounding = 1,
        Callback = function(v)
            md.t.rs = v
        end,
    })

    -- ---------------- Auto Domain ----------------
    local grpDom = Tabs.TCS:AddRightGroupbox("TCS Auto Domain")
    local domTog = grpDom:AddToggle("TCSDomainToggle", {
        Text = "Auto Domain",
        Default = false,
        Tooltip = "Domina a bola que chega: Chest / Stop Ball / Precision Dribble (firesignal ou KeyF/KeyQ)",
        Callback = function(on)
            md.d.on = on
            sync()
        end,
    })
    tcsKey(domTog, "TCSDomain", "Auto Domain Toggle")
    grpDom:AddDropdown("TCSDomainMoveDropdown", {
        Values = { "chest", "stop ball", "precision dribble" },
        Default = md.d.mv,
        Text = "Move",
        Callback = function(v)
            md.d.mv = v
        end,
    })
    grpDom:AddSlider("TCSDomainDistSlider", {
        Text = "Distance (studs)",
        Default = md.d.dist,
        Min = 1,
        Max = 30,
        Rounding = 0,
        Callback = function(v)
            md.d.dist = v
        end,
    })
    grpDom:AddSlider("TCSDomainCdSlider", {
        Text = "Cooldown (s)",
        Default = md.d.cd,
        Min = 0,
        Max = 0.5,
        Rounding = 2,
        Callback = function(v)
            md.d.cd = v
        end,
    })
    grpDom:AddToggle("TCSDomainReachToggle", {
        Text = "Custom Reach",
        Default = false,
        Tooltip = "Usa Reach Size em vez de Distance",
        Callback = function(on)
            md.d.reach = on
        end,
    })
    grpDom:AddSlider("TCSDomainReachSizeSlider", {
        Text = "Reach Size (studs)",
        Default = md.d.rs,
        Min = 1,
        Max = 45,
        Rounding = 1,
        Callback = function(v)
            md.d.rs = v
        end,
    })

    -- ---------------- Auto Leg ----------------
    local grpLeg = Tabs.TCS:AddRightGroupbox("TCS Auto Leg")
    local legTog = grpLeg:AddToggle("TCSLegToggle", {
        Text = "Auto Leg",
        Default = false,
        Tooltip = "Troca o pe (ToolManagement.Set R/L + check) conforme o lado de onde a bola chega e atualiza o botao Foot",
        Callback = function(on)
            md.l.on = on
            sync()
        end,
    })
    tcsKey(legTog, "TCSLeg", "Auto Leg Toggle")

    -- ---------------- Auto Skill ----------------
    local grpSkill = Tabs.TCS:AddRightGroupbox("TCS Auto Skill")
    local skillTog = grpSkill:AddToggle("TCSSkillToggle", {
        Text = "Auto Skill",
        Default = false,
        Tooltip = "Com a bola e um rival perto: executa a skill (inputs das GuiButton via firesignal; os KeyX achados por filtergc)",
        Callback = function(on)
            md.sk.on = on
            sync()
        end,
    })
    tcsKey(skillTog, "TCSSkill", "Auto Skill Toggle")
    grpSkill:AddDropdown("TCSSkillModeDropdown", {
        Values = { "lateral", "drag back", "lambreta", "fake shot", "custom" },
        Default = md.sk.mode,
        Text = "Mode",
        Callback = function(v)
            md.sk.mode = v
        end,
    })
    grpSkill:AddSlider("TCSSkillDelaySlider", {
        Text = "Delay Ms",
        Default = md.sk.delay,
        Min = 100,
        Max = 800,
        Rounding = 0,
        Tooltip = "Espera entre skills (ms)",
        Callback = function(v)
            md.sk.delay = v
        end,
    })
    grpSkill:AddDivider()
    for i = 1, 10 do
        local key = "k" .. i
        local cur = md.sk[key]
        grpSkill:AddInput("TCSSkillKeyInput" .. i, {
            Text = "Skill " .. i .. " (custom)",
            Default = (cur == nil or cur == "none") and "" or cur,
            Placeholder = "q / e / r / t / y / f / g / h / z / x / c / v / b / n / m",
            Callback = function(v)
                local s = string.lower(string.match(tostring(v or ""), "^%s*(.-)%s*$") or "")
                if s == "" then s = "none" end
                md.sk[key] = s
            end,
        })
    end

    -- ---------------- Auto Follow ----------------
    local grpFollow = Tabs.TCS:AddRightGroupbox("TCS Auto Follow")
    local followTog = grpFollow:AddToggle("TCSFollowToggle", {
        Text = "Follow ball",
        Default = false,
        Tooltip = "Humanoid:Move() na direcao da bola com previsao (para quando voce move o controle)",
        Callback = function(on)
            md.f.on = on
            sync()
        end,
    })
    tcsKey(followTog, "TCSFollow", "Follow ball Toggle")
    grpFollow:AddToggle("TCSFollowJoyToggle", {
        Text = "Joystick (thumbstick legit)",
        Default = md.f.joy == true,
        Tooltip = "Usa o controle do PlayerModule (ctl:Move) em vez de Humanoid:Move; mostra o joystick na tela",
        Callback = function(on)
            md.f.joy = on
            sync()
        end,
    })

    -- ---------------- Hambolo ----------------
    local grpHambolo = Tabs.TCS:AddRightGroupbox("TCS Hambolo")
    local hamboloTog = grpHambolo:AddToggle("TCSHamboloToggle", {
        Text = "Hambolo",
        Default = false,
        Tooltip = "No pulo: levanta a bola (AssemblyLinearVelocity.Y) por ~0.22 s para passar por cima do rival",
        Callback = function(on)
            hcfg.HamboloEnabled = on
            if not on then hU = 0 end
            sync()
        end,
    })
    tcsKey(hamboloTog, "TCSHambolo", "Hambolo Toggle")
    grpHambolo:AddSlider("TCSHamboloHeightSlider", {
        Text = "Hambolo Height (1..5)",
        Default = hcfg.AlturaHambolo,
        Min = 1,
        Max = 5,
        Rounding = 0,
        Callback = function(v)
            hcfg.AlturaHambolo = v
        end,
    })
    grpHambolo:AddToggle("TCSHamboloJumpToggle", {
        Text = "Auto Jump",
        Default = false,
        Tooltip = "Pula sozinho quando a bola chega perto no ar/na frente",
        Callback = function(on)
            hcfg.AutoJump = on
            sync()
        end,
    })
    grpHambolo:AddToggle("TCSHamboloDomToggle", {
        Text = "Auto Domain (bola caindo)",
        Default = false,
        Tooltip = "Quando o Hambolo levanta a bola, domina ao cair (mesmo Move/Cd do Auto Domain)",
        Callback = function(on)
            hcfg.AutoDomain = on
            sync()
        end,
    })

    -- ---------------- Ball Predict ----------------
    local grpPredict = Tabs.TCS:AddRightGroupbox("TCS Ball Predict")
    grpPredict:AddToggle("TCSPredictToggle", {
        Text = "Ball Predict (trajetoria)",
        Default = false,
        Tooltip = "Trajetoria prevista da bola em triangulos + circulo de pouso",
        Callback = function(on)
            md.v.on = on
            sync()
        end,
    }):AddColorPicker("TCSPredictColor", {
        Default = md.v.c,
        Title = "Predict Color",
        Callback = function(c)
            md.v.c = c
        end,
    })

    -- ---------------- Misc ----------------
    local grpMisc = Tabs.TCS:AddRightGroupbox("TCS Misc")
    grpMisc:AddToggle("TCSPlatformToggle", {
        Text = "Platform Spoofer",
        Default = false,
        Tooltip = "Forca lp.Platform via ReplicatedStorage.Client:FireServer(\"Platform\", 1|2|3) e mantem o atributo",
        Callback = function(on)
            md.p.on = on
            sync()
        end,
    })
    grpMisc:AddDropdown("TCSPlatformDropdown", {
        Values = { "pc", "mobile", "console" },
        Default = md.p.v,
        Text = "Platform",
        Callback = function(v)
            md.p.v = v
            sync()
        end,
    })
    grpMisc:AddDivider()
    grpMisc:AddToggle("TCSAvaToggle", {
        Text = "Avatar Stealer",
        Default = false,
        Tooltip = "Veste no seu personagem os acessorios/corpo de outro jogador (mesmo esquema do vea hub)",
        Callback = function(on)
            md.a.on = on
            sync()
        end,
    })
    grpMisc:AddInput("TCSAvaNameInput", {
        Text = "Username (avatar)",
        Default = md.a.n or "",
        Placeholder = "username robux",
        Callback = function(v)
            md.a.n = tostring(v or "")
            sync()
        end,
    })
    grpMisc:AddDivider()
    grpMisc:AddButton("TCSStopAllBtn", {
        Text = "Desligar tudo (TCS)",
        DoubleClick = false,
        Func = function()
            for _, m in md do if m.on then m.on = false end end
            md.g.dive, md.g.catch, md.g.legitdive = false, false, false
            md.r.inf = false
            hcfg.HamboloEnabled, hcfg.AutoJump, hcfg.AutoDomain = false, false, false
            hU = 0
            for _, f in tcsOffFns do f() end
            sync()
        end,
    })

    -- === teardown (chamado por _G.Wyse.unload) ================================
    local function stopTCS()
        for _, m in md do if m.on then m.on = false end end
        md.g.dive, md.g.catch, md.g.legitdive = false, false, false
        md.r.inf = false
        hcfg.HamboloEnabled, hcfg.AutoJump, hcfg.AutoDomain = false, false, false
        md.p.on, md.a.on = false, false
        hU = 0
        for _, f in tcsOffFns do f() end
        sync()
        shd.stop()
        gk.stop()
        if xstep then pcall(function() xstep:Disconnect() end); xstep = nil end
        if jC then pcall(function() jC:Disconnect() end); jC = nil end
        ang.set(false)
        aim.clear()
        aui.set(false)
        for _, c in cons do pcall(function() c:Disconnect() end) end
        for _, c in arm do pcall(function() c:Disconnect() end) end
        table.clear(cons)
        table.clear(arm)
    end

    xync()

    return {
        active = true,
        config = md,
        aim = xcfg,
        hambolo = hcfg,
        sync = sync,
        aimSync = xync,
        stop = stopTCS,
    }
end)()
ReachGroup = Tabs.Reach:AddLeftGroupbox("Bigfoot")
ReachGroup:AddToggle("ReachMasterToggle", { Text = "Master Toggle", Default = true, Callback = function(p10_v1)
        reachConfig.MasterToggle = p10_v1
        do return end
    end }):AddKeyPicker("ReachMasterKeybind", { Default = "None", Text = "Reach Toggle", SyncToggleState = true, Mode = "Toggle" })
ReachGroup:AddToggle("ReachInfiniteToggle", { Text = "Infinite Reach", Default = false, Callback = function(p45_v1)
        reachConfig.Infinite = p45_v1
        do return end
    end })
ReachGroup:AddToggle("ReachCompReachToggle", { Text = "Comp Reach", Default = false, Callback = function(p52_v1)
        reachConfig.CompReach = p52_v1
        do return end
    end })
ReachGroup:AddSlider("ReachSize", { Text = "Size", Default = 6, Min = 0, Max = 200, Rounding = 1, Callback = function(p48_v1)
        reachConfig.Size = p48_v1
        do return end
    end })
ReachGroup:AddToggle("ReachCustomSize", { Text = "Tamanho personalizado", Default = false, Tooltip = "Usa Largura / Altura / Comprimento no lugar do Size (não vale com Infinite ou Comp Reach)", Callback = function(p_on)
        reachConfig.CustomSize = p_on
    end })
ReachGroup:AddSlider("ReachWidth", { Text = "Largura (X)", Default = 6, Min = 0.5, Max = 200, Rounding = 1, Callback = function(p_v)
        reachConfig.SizeX = p_v
    end })
ReachGroup:AddSlider("ReachHeight", { Text = "Altura (Y)", Default = 7, Min = 0.5, Max = 200, Rounding = 1, Callback = function(p_v)
        reachConfig.SizeY = p_v
    end })
ReachGroup:AddSlider("ReachLength", { Text = "Comprimento (Z)", Default = 6, Min = 0.5, Max = 200, Rounding = 1, Callback = function(p_v)
        reachConfig.SizeZ = p_v
    end })
ReachGroup:AddSlider("ReachOffsetX", { Text = "Offset X", Default = 0, Min = -10, Max = 10, Rounding = 1, Callback = function(p9_v1)
        reachConfig.OffsetX = p9_v1
        do return end
    end })
ReachGroup:AddSlider("ReachOffsetY", { Text = "Offset Y", Default = 0, Min = -10, Max = 10, Rounding = 1, Callback = function(p37_v1)
        reachConfig.OffsetY = p37_v1
        do return end
    end })
ReachGroup:AddSlider("ReachOffsetZ", { Text = "Offset Z", Default = 0, Min = -10, Max = 10, Rounding = 1, Callback = function(p36_v1)
        reachConfig.OffsetZ = p36_v1
        do return end
    end })
VisualizerGroup = Tabs.Reach:AddLeftGroupbox("Visualizer")
VisualizerGroup:AddToggle("VisualizerToggle", { Text = "Enabled", Default = false, Callback = function(p25_v1)
        visConfig.Enabled = p25_v1
        do return end
    end }):AddColorPicker("VisualizerColor", { Default = ColMidGray, Title = "Visualizer Color", Transparency = 0.6, Callback = function(p23_v1)
        visConfig.Color = p23_v1
        do return end
    end })
VisualizerGroup:AddSlider("VisualizerTransparency", { Text = "Transparency", Default = 0.6, Min = 0, Max = 1, Rounding = 2, Callback = function(p61_v1)
        visConfig.Transparency = p61_v1
        do return end
    end })
VisualizerGroup:AddDropdown("VisualizerStyle", { Values = { "Contorno + Vidro", "Vidro (ForceField)", "Contorno" }, Default = "Contorno + Vidro", Text = "Estilo", Callback = function(p_name)
        visConfig.Style = p_name
    end })
VisualizerGroup:AddToggle("VisualizerPulse", { Text = "Pulso suave", Default = true, Tooltip = "A transparência respira devagar, fica mais fácil de enxergar", Callback = function(p_on)
        visConfig.Pulse = p_on
    end })
local BallReachGroup = Tabs.ReachBall:AddLeftGroupbox("Reach Ball")
BallReachGroup:AddToggle("BallReachToggle", { Text = "Master Toggle", Default = false, Tooltip = "Hitbox em cima da bola mais próxima (independente do Reach do corpo)", Callback = function(p_on)
        ballReachConfig.MasterToggle = p_on
    end }):AddKeyPicker("BallReachKeybind", { Default = "None", Text = "Reach Ball Toggle", SyncToggleState = true, Mode = "Hold" })
BallReachGroup:AddSlider("BallReachMaxDist", { Text = "Distância máx. da bola", Default = 0, Min = 0, Max = 300, Rounding = 0, Tooltip = "Só ativa se a bola estiver até essa distância de você (0 = sem limite)", Callback = function(p_v)
        ballReachConfig.MaxDist = p_v
    end })
BallReachGroup:AddSlider("BallReachSize", { Text = "Size", Default = 6, Min = 0, Max = 200, Rounding = 1, Callback = function(p_v)
        ballReachConfig.Size = p_v
    end })
BallReachGroup:AddToggle("BallReachCustomSize", { Text = "Tamanho personalizado", Default = false, Tooltip = "Usa Largura / Altura / Comprimento no lugar do Size", Callback = function(p_on)
        ballReachConfig.CustomSize = p_on
    end })
BallReachGroup:AddSlider("BallReachWidth", { Text = "Largura (X)", Default = 6, Min = 0.5, Max = 200, Rounding = 1, Callback = function(p_v)
        ballReachConfig.SizeX = p_v
    end })
BallReachGroup:AddSlider("BallReachHeight", { Text = "Altura (Y)", Default = 7, Min = 0.5, Max = 200, Rounding = 1, Callback = function(p_v)
        ballReachConfig.SizeY = p_v
    end })
BallReachGroup:AddSlider("BallReachLength", { Text = "Comprimento (Z)", Default = 6, Min = 0.5, Max = 200, Rounding = 1, Callback = function(p_v)
        ballReachConfig.SizeZ = p_v
    end })
BallReachGroup:AddSlider("BallReachOffsetX", { Text = "Offset X", Default = 0, Min = -10, Max = 10, Rounding = 1, Callback = function(p_v)
        ballReachConfig.OffsetX = p_v
    end })
BallReachGroup:AddSlider("BallReachOffsetY", { Text = "Offset Y", Default = 0, Min = -10, Max = 10, Rounding = 1, Callback = function(p_v)
        ballReachConfig.OffsetY = p_v
    end })
BallReachGroup:AddSlider("BallReachOffsetZ", { Text = "Offset Z", Default = 0, Min = -10, Max = 10, Rounding = 1, Callback = function(p_v)
        ballReachConfig.OffsetZ = p_v
    end })
local BallVisGroup = Tabs.ReachBall:AddRightGroupbox("Visualizer")
BallVisGroup:AddToggle("BallVisualizerToggle", { Text = "Enabled", Default = false, Callback = function(p_on)
        ballVisConfig.Enabled = p_on
    end }):AddColorPicker("BallVisualizerColor", { Default = ColMidGray, Title = "Visualizer Color", Transparency = 0.6, Callback = function(p_c)
        ballVisConfig.Color = p_c
    end })
BallVisGroup:AddSlider("BallVisualizerTransparency", { Text = "Transparency", Default = 0.6, Min = 0, Max = 1, Rounding = 2, Callback = function(p_v)
        ballVisConfig.Transparency = p_v
    end })
BallVisGroup:AddDropdown("BallVisualizerStyle", { Values = { "Contorno + Vidro", "Vidro (ForceField)", "Contorno" }, Default = "Contorno + Vidro", Text = "Estilo", Callback = function(p_name)
        ballVisConfig.Style = p_name
    end })
BallVisGroup:AddToggle("BallVisualizerPulse", { Text = "Pulso suave", Default = true, Callback = function(p_on)
        ballVisConfig.Pulse = p_on
    end })
BallESPGroup = Tabs.Ball:AddLeftGroupbox("Ball ESP")
BallTrailGroup = Tabs.Ball
BallTrailGroup = BallTrailGroup:AddRightGroupbox("Ball Trail")
ballEspHighlights = {}
ballEspEnabled = false
ballEspFillColor = ColPureWhite
ballEspOutlineColor = ColMidGray
removeBallEsp = function(p33_v1)
        local p33_v2
        if ballEspHighlights[p33_v1] then
            do return end
        end
        p33_v2 = Instance.new("Highlight")
        p33_v2.Adornee = p33_v1
        p33_v2.FillColor = ballEspFillColor
        p33_v2.FillTransparency = 0.5
        p33_v2.OutlineColor = ballEspOutlineColor
        p33_v2.OutlineTransparency = 0
        p33_v2.Parent = p33_v1
        ballEspHighlights[p33_v1] = p33_v2
        do return end
    end
updateBallEsp = function()
        local p67_v1, p67_v2, p67_v3, p67_v7
        if not ballEspEnabled then
            do return end
        end
        p67_v1 = {}
        for p67_v5, p67_v6 in ipairs(getBalls()) do
            p67_v1[p67_v6] = true
            removeBallEsp(p67_v6)
        end
        for p67_v5, p67_v6 in pairs(ballEspHighlights) do
            p67_v7 = (not p67_v1[p67_v5]) or (not p67_v5.Parent)
            if p67_v7 then
                if p67_v6 then
                    p67_v6:Destroy()
                end
                ballEspHighlights[p67_v5] = nil
            end
        end
        do return end
    end
BallESPToggle = BallESPGroup:AddToggle("BallESP", { Text = "Ball ESP", Default = false, Callback = function(p12_v1)
        local p12_v2, p12_v3
        ballEspEnabled = p12_v1
        if p12_v1 then
            updateBallEsp()
        else
            for p12_v5, p12_v6 in pairs(ballEspHighlights) do
                p12_v6:Destroy()
            end
            ballEspHighlights = {}
        end
        do return end
    end })
BallESPToggle:AddColorPicker("ESPFillColor", { Default = ColPureWhite, Title = "Fill Color", Transparency = 0.5, Callback = function(p30_v1)
        local p30_v2, p30_v3
        ballEspFillColor = p30_v1
        for p30_v5, p30_v6 in pairs(ballEspHighlights) do
            p30_v6.FillColor = p30_v1
        end
        do return end
    end })
BallESPToggle:AddColorPicker("ESPOutlineColor", { Default = ColMidGray, Title = "Outline Color", Transparency = 0, Callback = function(p58_v1)
        local p58_v2, p58_v3
        ballEspOutlineColor = p58_v1
        for p58_v5, p58_v6 in pairs(ballEspHighlights) do
            p58_v6.OutlineColor = p58_v1
        end
        do return end
    end })
BallTrailGroup:AddToggle("BallTrailToggle", { Text = "Ball Trail", Default = false, Callback = function(p15_v1)
        ballTrailEnabled = p15_v1
        updateBallTrails()
        do return end
    end }):AddColorPicker("BallTrailColor", { Default = ColPureWhite, Title = "Trail Color", Transparency = 0, Callback = function(p47_v1)
        local p47_v2, p47_v3, p47_v6
        ballTrailColor = p47_v1
        for p47_v5, p47_v6 in pairs(ballTrails) do
            pcall(function()
            p47_v6.trail.Color = ColorSequence.new(p47_v1)
            do return end
        end)
        end
        do return end
    end })
task.spawn(function()
        while alive do
            if not (task.wait(0.5)) then
                do return end
            end
            if ballEspEnabled then
                updateBallEsp()
            end
            if not ballTrailEnabled then
                continue
            end
            updateBallTrails()
        end
    end)
-- [Ball Predict] porta do Vea Hub (track/lsq/flight/sim + renderer neon) adaptada as bolas do Wyse
-- fisica: 60 Hz (tracker amostrado todo frame), gravidade efetiva (BodyForce), drag, hold de 0.31 s
-- (BodyVelocity/impulso), curva lateral medida + estimativa por sidespin limitada, atrito e quique 0.61
ballPredictConfig = { Enabled = false, Color = ColPureWhite, Time = 2.5, Size = 1 }
do
    local PRED_UP, PRED_FLAT = Vector3.yAxis, Vector3.new(1, 0, 1)
    local PRED_DT, PRED_DRAG = 1 / 60, math.exp(-0.115 / 60)
    local PRED_MAX_STEPS = 240 -- 4 s a 60 Hz (teto do slider)
    local PRED_MIN_SPEED = 1.5 -- u/s: abaixo disso a bola esta parada
    local PRED_GAP = 0.1 -- intervalo maximo entre retracos
    local PRED_BUMP = 5 -- u/s fora do previsto (descontada a gravidade) que forca retrace
    local PRED_ERR = 2 -- studs de erro entre a bola real e o ponto previsto que forca retrace
    local PRED_HOLD = 0.31 -- janela do hold pos-chute (BodyVelocity/impulso de lift)
    local PRED_SPIN_MIN = 20 -- rad/s de sidespin minimo para prever curva pelo giro
    local PRED_LAT_MAX = 60 -- teto (u/s2) da curva medida
    local PRED_SPIN_LAT = 8 -- teto (u/s2) da curva prevista pelo sidespin (nao deixa a curva "voltar")
    local predPx = table.create(PRED_MAX_STEPS + 4, 0)
    local predPy = table.create(PRED_MAX_STEPS + 4, 0)
    local predPz = table.create(PRED_MAX_STEPS + 4, 0)
    local predSimN, predLandI, predLandX, predLandZ = 0, 0, 0, 0
    local predFl = { hold = 0, ay = 0, cap = 0, lat = 0, fade = 0, unsure = false, guess = false, bv = nil }
    local predTrk = setmetatable({}, { __mode = "k" })
    local predBorn = setmetatable({}, { __mode = "k" })
    local predSeen = setmetatable({}, { __mode = "k" }) -- por bola: ultima posicao + velocidade visivel
    local predSpinSign = 1 -- +1 = convencao do Vea (sidespin>0 curva p/ direita); aprendido da curva medida
    local predErrAt = 0

    local function predWarn(err)
        local now = os.clock()
        if now - predErrAt > 1 then
            predErrAt = now
            warn("[Wyse] Ball Predict: " .. tostring(err))
        end
    end

    -- gravidade efetiva: BodyForce (menos "Curve") altera a aceleracao da bola
    local function predGrav(b)
        for _, c in ipairs(b:GetChildren()) do
            if c:IsA("BodyForce") and c.Name ~= "Curve" then
                return workspace.Gravity - c.Force.Y / b:GetMass()
            end
        end
        return workspace.Gravity
    end

    -- regressao por minimos quadrados das amostras recentes de velocidade
    local function predLsq(s, now, span, from, least)
        local n, sumt, sumv = 0, 0, Vector3.zero
        for j = 1, s.n do
            local i = (s.i - j) % 12 + 1
            local t = s.t[i]
            if t < from or now - t > span then break end
            n += 1
            sumt += t
            sumv += s.v[i]
        end
        if n < least then return nil end
        local mt, mv = sumt / n, sumv / n
        local num, den = Vector3.zero, 0
        for j = 1, n do
            local i = (s.i - j) % 12 + 1
            local d = s.t[i] - mt
            num += (s.v[i] - mv) * d
            den += d * d
        end
        if den < 1e-4 then return nil end
        return num / den
    end

    -- ring buffer de 12 amostras (chamado TODO frame) + deteccao de chute/quique/mudanca brusca
    local function predTrack(b, now, v)
        local s = predTrk[b]
        if not s then
            s = {
                t = table.create(12, 0), v = table.create(12, Vector3.zero), n = 0, i = 0,
                lt = 0, lv = v, acc = nil, lift = nil, seg = now,
                kick = v.Magnitude > 15 and now - PRED_DT or -9, spin = 0,
                g = predGrav(b), gat = now,
            }
            predTrk[b] = s
        end
        local dt = now - s.lt
        if s.lt == 0 then
            -- primeira amostra
            s.seg, s.n, s.acc, s.lift = now, 0, nil, nil
        elseif dt > 0.12 then
            -- buraco grande (troca de bola/pausa): recomeca a janela
            s.kick, s.spin = v.Magnitude > 15 and (now - PRED_DT) or -9, 0
            s.seg, s.n, s.acc, s.lift = now, 0, nil, nil
        elseif dt >= 0.004 then
            local guess = s.acc and (s.lv + s.acc * dt) or s.lv
            if (v - guess).Magnitude > 12 + 60 * dt then
                local pv = s.lv
                -- quique no chao nao conta como chute: preserva a janela de hold
                local bounce = pv.Y < -4 and v.Y > 0 and (v * PRED_FLAT).Magnitude <= (pv * PRED_FLAT).Magnitude + 2
                if not bounce then
                    s.kick, s.spin = v.Magnitude > 15 and now or -9, 0
                end
                s.seg, s.n, s.acc, s.lift = now, 0, nil, nil
            elseif s.seg < s.kick + PRED_HOLD and now - s.kick >= PRED_HOLD then
                s.seg = s.kick + PRED_HOLD
            end
        else
            return s
        end
        s.i = s.i % 12 + 1
        s.t[s.i], s.v[s.i] = now, v
        s.n = math.min(s.n + 1, 12)
        s.lt, s.lv, s.vel = now, v, v
        if now - s.kick < 0.45 then
            local w = b.AssemblyAngularVelocity.Y
            if math.abs(w) > math.abs(s.spin) then s.spin = w end
        end
        if now - s.gat > 0.5 then s.g, s.gat = predGrav(b), now end
        s.acc = predLsq(s, now, 0.15, s.seg, 3)
        s.lift = predLsq(s, now, 0.07, math.max(s.seg, s.kick + 0.008), 2)
        return s
    end

    -- fase de "hold" pos-chute: BodyVelocity ativo ou impulso de levantamento nos primeiros 0.31 s
    local function predFlight(b, s, now, v)
        local sp, age = (v * PRED_FLAT).Magnitude, now - s.kick
        predFl.hold, predFl.ay, predFl.cap, predFl.lat, predFl.fade, predFl.unsure, predFl.guess, predFl.bv = 0, 0, v.Y, 0, 0, false, false, nil
        local bv = b:FindFirstChildOfClass("BodyVelocity")
        if bv then
            local maxf, hv = bv.MaxForce, bv.Velocity
            local hvMag, vMag = hv.Magnitude, v.Magnitude
            -- so confia no BodyVelocity se ele empurra a bola no mesmo sentido em que ela realmente anda
            -- (BodyVelocity velho/desligado apontando para tras fazia o tracado prever "pra tras")
            local aligned = hvMag < 0.25 or vMag < 1 or hv:Dot(v) > 0
            if maxf.Magnitude > 1e-3 and aligned and not (hvMag < 0.25 and vMag > 3) then
                predBorn[bv] = predBorn[bv] or now
                local hold = math.max(PRED_HOLD - (now - predBorn[bv]), 0)
                if hold > 0 then predFl.hold, predFl.bv = hold, bv end
            end
        elseif age >= 0 and age < PRED_HOLD then
            local a = s.lift
            if a then
                if a.Y >= -40 then
                    -- impulso de lift (acima da gravidade normal): segura a horizontal e aplica ay
                    predFl.hold = PRED_HOLD - age
                    predFl.ay, predFl.cap = a.Y, a.Y > 1 and math.max(v.Y, sp * 0.38) or v.Y
                end
            else
                -- ainda sem amostra de lift: nao segura a bola (fisica normal com gravidade desde ja)
                predFl.unsure = true
            end
        end
        if sp < 5 then return end
        local side = v:Cross(PRED_UP)
        local sideMag = side.Magnitude
        local a = s.acc
        local aLat = (a and sideMag > 1e-3) and a:Dot(side / sideMag) or 0
        if predFl.hold <= 0 and a and sideMag > 1e-3 and now - s.seg > 0.05 then
            local lat = math.clamp(aLat, -PRED_LAT_MAX, PRED_LAT_MAX)
            if math.abs(lat) > 4 then predFl.lat, predFl.fade = lat, 40 end
            -- aprende o sinal do sidespin do jogo comparando com a curva medida logo apos o chute
            if age >= 0 and age < 1.5 and math.abs(s.spin) >= PRED_SPIN_MIN and math.abs(aLat) > 6 then
                local bySpin = s.spin > 0 and 1 or -1
                local byCurve = aLat > 0 and 1 or -1
                predSpinSign = bySpin == byCurve and 1 or -1
            end
        elseif math.abs(s.spin) > PRED_SPIN_MIN and age < 1.5 then
            -- durante o hold: estimativa pelo sidespin, com teto e fade curto para nunca "dar a volta"
            local f, m = s.spin > 0 and 2.5 or -3, math.max(b:GetMass(), 0.05)
            local raw = predSpinSign * f * math.max(sp / 0.94 - 35 * math.max(age, PRED_HOLD), 0) / m
            local guess = math.clamp(raw, -PRED_SPIN_LAT, PRED_SPIN_LAT)
            predFl.lat = guess
            predFl.fade = math.abs(guess) / 0.45
            predFl.guess = true
        end
    end

    -- simulacao a 60 Hz: hold, gravidade/drag, curva lateral, atrito no chao e quique
    local function predSim(b, s, now, floor, maxn)
        local pos, vel = b.Position, s.vel or b.AssemblyLinearVelocity
        predFlight(b, s, now, vel)
        local dt, gv = PRED_DT, Vector3.new(0, s.g, 0)
        local hold, lat, fade, bv = predFl.hold, predFl.lat, predFl.fade, predFl.bv
        local capy = predFl.cap
        local cap, hv
        if bv then
            local f, mass = bv.MaxForce, b:GetMass()
            cap, hv = Vector3.new(math.abs(f.X), math.abs(f.Y), math.abs(f.Z)) / mass, bv.Velocity
        end
        local t = 0
        predSimN, predLandI = 0, 0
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
                    if predFl.ay > 0 and vy < capy then
                        vy = math.min(vy + predFl.ay * dt, capy)
                    elseif predFl.ay < 0 then
                        vy += predFl.ay * dt
                    end
                    nv = Vector3.new(vel.X, vy, vel.Z)
                end
            else
                local acc = -gv
                if lat ~= 0 then
                    local side = vel:Cross(PRED_UP)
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
                    nv = Vector3.new(nv.X * PRED_DRAG, nv.Y, nv.Z * PRED_DRAG)
                end
            end
            pos += (vel + nv) * (dt / 2)
            vel = nv
            if pos.Y < floor and vel.Y < 0 then
                local vy, f = -vel.Y * 0.61, math.max(1 + 0.009 * vel.Y, 0)
                pos = Vector3.new(pos.X, floor, pos.Z)
                vel = vy < 2 and Vector3.new(vel.X, 0, vel.Z) or Vector3.new(vel.X * f, vy, vel.Z * f)
                -- primeiro toque no chao: o tracado termina exatamente aqui (independe da paridade do passo)
                if predLandI == 0 then predLandI, predLandX, predLandZ = i, pos.X, pos.Z end
            end
            predSimN = i
            predPx[i], predPy[i], predPz[i] = pos.X, pos.Y, pos.Z
        end
    end

    local predFx = {
        folder = nil, conn = nil,
        tris = {}, hex = {}, pts = {},
        bulkp = {}, bulkc = {},
        sig = { n = -1, size = nil, col = nil, dirty = false },
        rim = {}, rp = RaycastParams.new(),
        at = 0, last = 1, lv = Vector3.zero, radius = 1.25, ball = nil, bpos = nil,
        shown = false, spot = nil,
    }
    predFx.rp.FilterType = Enum.RaycastFilterType.Exclude
    predFx.rp.RespectCanCollide = true
    for q = 1, 6 do predFx.rim[q] = Vector3.new(math.cos(q * math.pi / 3), 0, math.sin(q * math.pi / 3)) end

    local function predEnsureFolder()
        local fx = predFx
        local cam = workspace.CurrentCamera
        if not cam then return false end
        if fx.folder and fx.folder.Parent == cam then return true end
        -- camera trocada ou pasta destruida: recria e forca o redesenho das pecas
        for _, p in ipairs(fx.tris) do pcall(function() p:Destroy() end) end
        for _, p in ipairs(fx.hex) do pcall(function() p:Destroy() end) end
        table.clear(fx.tris)
        table.clear(fx.hex)
        table.clear(fx.pts)
        table.clear(fx.bulkp)
        table.clear(fx.bulkc)
        fx.sig.n, fx.sig.size, fx.sig.col, fx.sig.dirty = -1, nil, nil, false
        fx.shown, fx.spot, fx.at, fx.last, fx.lv, fx.ball, fx.bpos = false, nil, 0, 1, Vector3.zero, nil, nil
        if fx.folder then pcall(function() fx.folder:Destroy() end) end
        local f = Instance.new("Folder")
        f.Name = "Wyse_BallPredict"
        f.Parent = cam
        fx.folder = f
        return true
    end

    local function predPiece(pool, i)
        local fx = predFx
        local p = pool[i]
        if p and p.Parent then return p end
        p = Instance.new("Part")
        p.Name, p.Material, p.Transparency = "Wyse_Predict", Enum.Material.Neon, 1
        p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
        p.Parent = fx.folder
        pool[i], fx.sig.dirty = p, true
        return p
    end

    local function predPut(p, a, b)
        local fx = predFx
        fx.bulkp[#fx.bulkp + 1], fx.bulkc[#fx.bulkc + 1] = p, CFrame.lookAt((a + b) / 2, b)
    end

    local function predHide()
        local fx = predFx
        if not fx.shown then return end
        fx.shown, fx.spot, fx.sig.n = false, nil, -1
        for _, p in ipairs(fx.tris) do p.Transparency = 1 end
        for _, p in ipairs(fx.hex) do p.Transparency = 1 end
    end

    -- simula o caminho e converte em pontos (1 a cada 2 passos = 1/30 s), cortando em paredes/chao
    local function predTrace(b, s, now, maxSteps)
        local fx = predFx
        local ws = workspace
        local chr = LocalPlayer.Character
        -- ignora no raycast: a pasta do desenho, a propria bola, todos os personagens e as outras bolas
        local filter = { fx.folder, b }
        local wc = ws:FindFirstChild("WorkspaceCharacters")
        if wc then filter[#filter + 1] = wc end
        if chr then filter[#filter + 1] = chr end
        if Players and Players.GetPlayers then
            local okp, plrs = pcall(function() return Players:GetPlayers() end)
            if okp and plrs then
                for _, plr in ipairs(plrs) do
                    local c = plr.Character
                    if c then filter[#filter + 1] = c end
                end
            end
        end
        for ball in pairs(predSeen) do
            if ball ~= b and ball.Parent then filter[#filter + 1] = ball end
        end
        fx.rp.FilterDescendantsInstances = filter
        local radius = math.clamp(b.Size.Y * 0.5, 0.25, 5)
        local hit = ws:Raycast(b.Position, Vector3.new(0, -250, 0), fx.rp)
        local floor = hit and (hit.Position.Y + radius) or -math.huge
        predSim(b, s, now, floor, maxSteps)
        local n = predSimN
        local pts = fx.pts
        local c = 1
        pts[1] = b.Position
        for i = 2, n, 2 do
            if predLandI > 0 and i >= predLandI then
                -- ponto exato do primeiro toque no chao (o passo do quique pode ser impar)
                local land = Vector3.new(predLandX, floor, predLandZ)
                local w = ws:Raycast(pts[c], land - pts[c], fx.rp)
                c += 1
                if w ~= nil and w.Normal.Y < 0.6 then
                    pts[c] = w.Position
                else
                    pts[c] = land
                end
                break
            end
            local p = Vector3.new(predPx[i], predPy[i], predPz[i])
            local w = ws:Raycast(pts[c], p - pts[c], fx.rp)
            local wall = w ~= nil and w.Normal.Y < 0.6
            -- obstaculo colado na origem (efeito/hitbox do jogo em volta da bola) e ignorado no 1o ponto
            local near = wall and c == 1
                and (w.Distance or (w.Position - pts[c]).Magnitude) < radius + 2
            if wall and not near then
                c += 1
                pts[c] = w.Position
                break
            end
            c += 1
            pts[c] = p
            if predLandI == 0 and predPy[i] <= floor + 0.05 and predPy[i - 1] > floor + 0.05 then break end
        end
        for i = c + 1, #pts do pts[i] = nil end
        return c, radius
    end

    -- cada "chevron" e um triangulo neon de 3 partes finas; mira sempre na camera
    local function predTri(n, p, dir, side, r, sz, col, tr, set)
        local fx = predFx
        local a, b, c = p + dir * r, p + (side * 0.866 - dir * 0.5) * r, p - (side * 0.866 + dir * 0.5) * r
        local e1, e2, e3 = predPiece(fx.tris, n * 3 - 2), predPiece(fx.tris, n * 3 - 1), predPiece(fx.tris, n * 3)
        if set then
            e1.Size, e2.Size, e3.Size = sz, sz, sz
            e1.Color, e2.Color, e3.Color = col, col, col
            e1.Transparency, e2.Transparency, e3.Transparency = tr, tr, tr
        end
        predPut(e1, a, b)
        predPut(e2, b, c)
        predPut(e3, c, a)
    end

    local function predGround(spin, r, col, set)
        local fx = predFx
        local sz = Vector3.new(0.12, 0.06, r)
        for q = 1, 6 do
            local p = predPiece(fx.hex, q)
            p.Size = sz
            if set then p.Color, p.Transparency = col, 0.1 end
            predPut(p, spin * (fx.rim[q] * r), spin * (fx.rim[q % 6 + 1] * r))
        end
    end

    local function predDraw(first, land, radius)
        local fx = predFx
        local pts = fx.pts
        fx.shown = true
        local eye, col = workspace.CurrentCamera.CFrame.Position, ballPredictConfig.Color
        local size = ballPredictConfig.Size
        local total = 0
        for i = first + 1, land do total += (pts[i] - pts[i - 1]).Magnitude end
        local gap = math.max(2.6, total / 24)
        local tsize = math.floor(math.min(gap / 2.6, 2.5) * 20 + 0.5) / 20 * size
        local w = 0.13 * math.min(tsize, 1.8)
        local sig = fx.sig
        local fresh = sig.dirty or sig.n < 0 or sig.size ~= tsize or sig.col ~= col
        table.clear(fx.bulkp)
        table.clear(fx.bulkc)
        -- chevrons correm da bola para o ponto de queda (sentido da previsao)
        local n, acc, want = 0, 0, (os.clock() * 7 * tsize) % gap
        for i = first + 1, land do
            local seg = pts[i] - pts[i - 1]
            local len = seg.Magnitude
            while len > 0 and acc + len >= want and n < 24 do
                n += 1
                local p, dir = pts[i - 1] + seg * ((want - acc) / len), seg.Unit
                local side, k = dir:Cross(eye - p), n / 24
                local r = 0.43 * tsize * (1 - 0.45 * k)
                side = side.Magnitude > 1e-3 and side.Unit or PRED_UP
                predTri(n, p, dir, side, r, Vector3.new(w, w, r * 1.732), col, 0.05 + 0.65 * k, fresh or n > sig.n)
                want += gap
            end
            acc += len
        end
        if fresh or n < sig.n then
            for i = n * 3 + 1, #fx.tris do fx.tris[i].Transparency = 1 end
        end
        local g = pts[land] - Vector3.new(0, math.max(radius - 0.05, 0), 0)
        fx.spot = fx.spot and fx.spot:Lerp(g, 0.35) or g
        predGround(CFrame.new(fx.spot) * CFrame.Angles(0, os.clock() * 0.6, 0), (1.86 + math.sin(os.clock() * 5) * 0.14) * size, col, fresh)
        workspace:BulkMoveTo(fx.bulkp, fx.bulkc, Enum.BulkMoveMode.FireCFrameChanged)
        sig.size, sig.col, sig.n, sig.dirty = tsize, col, n, false
    end

    -- movimento real de cada bola: AssemblyLinearVelocity + fallback por deslocamento de posicao
    -- (bola ancorada/movida por CFrame tem velocidade 0; o deslocamento ainda da a direcao real)
    local function predScan(now)
        local list = {}
        local balls = getBalls()
        if type(balls) ~= "table" then return list end
        for _, b in ipairs(balls) do
            if b.Parent then
                local p = b.Position
                local raw = b.AssemblyLinearVelocity
                local rawMag = raw.Magnitude
                local st = predSeen[b]
                if not st then
                    st = { p = p, t = now, mv = Vector3.zero, dv = nil, vel = raw, spd = rawMag, n = 1 }
                    predSeen[b] = st
                else
                    local dt = now - st.t
                    if dt >= 0.004 then
                        local delta = p - st.p
                        local dv = delta / dt
                        if delta.Magnitude <= 80 * dt + 8 then
                            -- deslocamento real (sem suavizar) + media suave para bolas sem velocidade reportada
                            st.dv = dv
                            st.mv = st.mv:Lerp(dv, 0.6)
                            st.n += 1
                        else
                            -- teleporte/respawn: descarta o delta
                            st.dv, st.mv = nil, Vector3.zero
                        end
                        st.p, st.t = p, now
                    end
                    local mv, dv = st.mv, st.dv
                    if rawMag < 0.5 then
                        -- AssemblyLinearVelocity zerada: bola ancorada/movida por CFrame -> usa o deslocamento
                        st.vel = mv.Magnitude > 0.5 and mv or raw
                    elseif dv and dv.Magnitude >= 1 and raw:Dot(dv) < 0 then
                        -- velocidade reportada contra o movimento visivel da bola -> vale o deslocamento
                        st.vel = dv
                    else
                        st.vel = raw
                    end
                    st.spd = st.vel.Magnitude
                end
                list[#list + 1] = b
            end
        end
        return list
    end

    -- bola presa pelo jogador: nao prever (descendente do personagem, ou marcador handsOn com a bola na mao)
    local function predHeld(b, chr)
        if not chr then return false end
        if b:IsDescendantOf(chr) then return true end
        local ra = chr:FindFirstChild("Right Arm")
        if ra and ra:FindFirstChild("handsOn") then
            local rp = ra.Position
            if rp and (b.Position - rp).Magnitude < 6.5 then return true end
        end
        return false
    end

    -- bola mais proxima do HRP (ou da camera, sem HRP) entre as que estao realmente em movimento
    local function predPick(now)
        local chr = LocalPlayer.Character
        local hrp = chr and chr:FindFirstChild("HumanoidRootPart")
        local cam = workspace.CurrentCamera
        local pos = (hrp and hrp.Position) or (cam and cam.CFrame.Position)
        if not pos then return nil end
        local bestD, bestBall = math.huge, nil
        for _, b in ipairs(predScan(now)) do
            local st = predSeen[b]
            if st and st.spd >= PRED_MIN_SPEED then
                local d = (b.Position - pos).Magnitude
                if d < bestD then bestD, bestBall = d, b end
            end
        end
        return bestBall
    end

    local function predFrame()
        local fx = predFx
        local st = ballPredictConfig
        if not st.Enabled or not alive then return end
        if not predEnsureFolder() then return end
        local now = os.clock()
        local b = predPick(now)
        if not b then return predHide() end
        local seen = predSeen[b]
        local chr = LocalPlayer.Character
        if seen.spd < PRED_MIN_SPEED or predHeld(b, chr) then return predHide() end
        -- espera 1 frame de movimento observado antes de comecar a prever (evita tracar com velocidade
        -- velha/zerada no instante exato do chute)
        if fx.ball ~= b and seen.n < 2 then return predHide() end
        local v = seen.vel
        -- confere a direcao com o deslocamento real desde o ultimo traco: se a velocidade reportada
        -- aponta contra o movimento visivel da bola, usa o deslocamento (evita prever "pra tras")
        local dtLast = now - fx.at
        if fx.ball == b and fx.bpos and dtLast > 0.02 and dtLast < 0.5 then
            local d = b.Position - fx.bpos
            if d.Magnitude > 0.05 and v:Dot(d) < 0 then
                local vd = d / dtLast
                if vd.Magnitude >= 1.5 then v = vd end
            end
        end
        local s = predTrack(b, now, v)
        -- retraca quando: passou o intervalo, trocou de bola, a velocidade saiu do previsto
        -- (descontada a gravidade) ou inverteu o sentido, ou a bola saiu de cima do ponto previsto
        local expV = fx.lv + Vector3.new(0, -s.g * math.max(dtLast, 0), 0)
        local need = now - fx.at >= PRED_GAP or fx.ball ~= b
            or (v - expV).Magnitude > PRED_BUMP
            or (fx.lv.Magnitude > 3 and v:Dot(fx.lv) < 0)
        local first = 1
        if not need and fx.last > 1 then
            first = math.max(1, math.min(1 + math.floor((now - fx.at) * 30), fx.last - 1))
            local p0 = fx.pts[first]
            if not p0 or (p0 - b.Position).Magnitude > PRED_ERR then need = true end
        end
        if need then
            local maxSteps = math.clamp(math.floor(st.Time * 60 + 0.5), 30, PRED_MAX_STEPS)
            local steps, radius = predTrace(b, s, now, maxSteps)
            fx.at, fx.lv, fx.last, fx.radius, fx.ball, fx.bpos = now, v, steps, radius, b, b.Position
            first = 1
        end
        -- o inicio do tracado acompanha a bola ao vivo entre um traco e outro
        fx.pts[first] = b.Position
        predDraw(first, fx.last, fx.radius)
    end

    local function predStep()
        local ok, err = pcall(predFrame)
        if not ok then
            predWarn(err)
            pcall(predHide)
        end
    end

    local function predClearFx()
        local fx = predFx
        for _, p in ipairs(fx.tris) do pcall(function() p:Destroy() end) end
        for _, p in ipairs(fx.hex) do pcall(function() p:Destroy() end) end
        table.clear(fx.tris)
        table.clear(fx.hex)
        table.clear(fx.pts)
        table.clear(fx.bulkp)
        table.clear(fx.bulkc)
        fx.sig.n, fx.sig.size, fx.sig.col, fx.sig.dirty = -1, nil, nil, false
        fx.shown, fx.spot, fx.at, fx.last, fx.lv, fx.radius, fx.ball, fx.bpos = false, nil, 0, 1, Vector3.zero, 1.25, nil, nil
        table.clear(predTrk)
        table.clear(predBorn)
        table.clear(predSeen)
        predSpinSign, predSimN = 1, 0
    end

    stopBallPredict = function()
        local fx = predFx
        if fx.conn then
            fx.conn:Disconnect()
            fx.conn = nil
        end
        if fx.folder then
            pcall(function() fx.folder:Destroy() end)
            fx.folder = nil
        end
        predClearFx()
    end

    syncBallPredict = function()
        local fx = predFx
        if ballPredictConfig.Enabled and alive then
            if not fx.conn then
                fx.conn = RunService.PreRender:Connect(predStep)
            end
        elseif not ballPredictConfig.Enabled and (fx.conn or fx.folder) then
            stopBallPredict()
        end
    end
end
BallPredictGroup = Tabs.Ball:AddRightGroupbox("Ball Predict")
BallPredictGroup:AddToggle("BallPredictToggle", { Text = "Ball Predict", Default = false, Callback = function(p_on)
        ballPredictConfig.Enabled = p_on
        syncBallPredict()
        do return end
    end }):AddColorPicker("BallPredictColor", { Default = ColPureWhite, Title = "Predict Color", Transparency = 0, Callback = function(p_col)
        ballPredictConfig.Color = p_col
        do return end
    end })
BallPredictGroup:AddSlider("BallPredictTime", { Text = "Predict Time", Default = 2.5, Min = 0.5, Max = 4, Rounding = 1, Callback = function(p_v)
        ballPredictConfig.Time = p_v
        do return end
    end })
BallPredictGroup:AddSlider("BallPredictSize", { Text = "Predict Size", Default = 1, Min = 0.5, Max = 2, Rounding = 1, Callback = function(p_v)
        ballPredictConfig.Size = p_v
        do return end
    end })
-- [Curve Detector] le o spin real da bola (AssemblyAngularVelocity) e a aceleracao lateral medida
-- Giro: projeta o spin no eixo "direita" da direcao horizontal de viagem (right = h x up).
--   omega.right < 0 -> topspin (o topo da bola anda junto com o deslocamento; tende a cair)
--   omega.right > 0 -> backspin (topo anda contra o deslocamento; tende a flutuar)
-- Curva: medida pela aceleracao lateral (acc.right, >0 = direita) depois do hold pos-chute;
--   durante o hold (BodyVelocity ou 0.31 s apos chute) usa a estimativa do Vea pelo sidespin (omega.Y)
BallCurveGroup = Tabs.Ball:AddRightGroupbox("Curve Detector")
ballCurveConfig = { Enabled = false, Badge = true }
local curveRowSpin, curveRowSide, curveRowCurve
do
    local UP, FLAT = Vector3.yAxis, Vector3.new(1, 0, 1)
    local MIN_SPEED, MIN_HSPEED = 3, 2.5 -- velocidade total p/ escolher a bola / horizontal p/ classificar
    local SPIN_MIN, SIDE_MIN, LAT_MIN = 4, 20, 4 -- rad/s (giro), rad/s (sidespin p/ previsao), u/s2 (curva medida)
    local HOLD_TIME, SPIN_WINDOW = 0.31, 0.45
    local SAMPLE_SPAN, SAMPLE_LEAST = 0.15, 3
    local COL_TOP = Color3.fromRGB(255, 180, 90)
    local COL_BACK = Color3.fromRGB(140, 230, 140)
    local COL_SIDE = Color3.fromRGB(190, 170, 255)
    local COL_RIGHT = Color3.fromRGB(110, 210, 255)
    local COL_LEFT = Color3.fromRGB(255, 130, 190)
    local COL_NEU = Color3.fromRGB(205, 205, 205)

    local curveState = {
        conn = nil, badge = nil, ball = nil, nearBall = nil, nearAt = 0,
        t = table.create(12, 0), v = table.create(12, Vector3.zero), n = 0, i = 0,
        lt = 0, lv = Vector3.zero, acc = nil, segStart = 0, kickAt = -9, spin = 0,
        uiAt = 0, errAt = 0,
        info = {
            spinText = "Giro: --", spinCol = COL_NEU,
            sideText = "Sidespin: --", sideCol = COL_NEU,
            curveText = "Curva: --", curveCol = COL_NEU,
            lines = { "", "", "" }, cols = { COL_NEU, COL_NEU, COL_NEU },
        },
    }
    local curveBorn = setmetatable({}, { __mode = "k" })

    -- regressao minima-quadratica das amostras recentes de velocidade (mesma do predLsq)
    local function curveLsq(now, span, from, least)
        local st = curveState
        local n, sumt, sumv = 0, 0, Vector3.zero
        for j = 1, st.n do
            local i = (st.i - j) % 12 + 1
            local t = st.t[i]
            if t < from or now - t > span then break end
            n += 1
            sumt += t
            sumv += st.v[i]
        end
        if n < least then return nil end
        local mt, mv = sumt / n, sumv / n
        local num, den = Vector3.zero, 0
        for j = 1, n do
            local i = (st.i - j) % 12 + 1
            local d = st.t[i] - mt
            num += (st.v[i] - mv) * d
            den += d * d
        end
        if den < 1e-4 then return nil end
        return num / den
    end

    -- bola mais proxima do HRP (prefere a mais proxima em movimento >= MIN_SPEED); cache de 0.1 s
    local function curvePick()
        local st = curveState
        local now = os.clock()
        local b = st.nearBall
        if b and now - st.nearAt < 0.1 and b.Parent and not b.Anchored then return b end
        st.nearBall, st.nearAt = nil, now
        local chr = LocalPlayer.Character
        local hrp = chr and chr:FindFirstChild("HumanoidRootPart")
        if not hrp then return nil end
        local pos = hrp.Position
        local bestD, bestBall, anyD, anyBall = math.huge, nil, math.huge, nil
        for _, ball in ipairs(getBalls()) do
            if ball.Parent and not ball.Anchored then
                local d = (ball.Position - pos).Magnitude
                if d < anyD then anyD, anyBall = d, ball end
                if d < bestD and ball.AssemblyLinearVelocity.Magnitude >= MIN_SPEED then bestD, bestBall = d, ball end
            end
        end
        st.nearBall = bestBall or anyBall
        return st.nearBall
    end

    local function curveGuiParent()
        if typeof(gethui) == "function" then
            local ok, g = pcall(gethui)
            if ok and g then return g end
        end
        local lp = LocalPlayer
        local pg = lp and lp:FindFirstChild("PlayerGui")
        if pg then return pg end
        local ok, cg = pcall(function() return game:GetService("CoreGui") end)
        return ok and cg or nil
    end

    -- legenda 2D presa acima da bola (BillboardGui no PlayerGui/CoreGui, nunca na bola)
    local function curveBadgeNew()
        local parent = curveGuiParent()
        if not parent then return nil end
        local gui = Instance.new("BillboardGui")
        gui.Name = "Wyse_CurveBadge"
        gui.AlwaysOnTop = true
        gui.StudsOffset = Vector3.new(0, 2.4, 0)
        gui.Size = UDim2.fromOffset(190, 58)
        gui.MaxDistance = 400
        gui.Enabled = false
        gui.Adornee = nil
        local labels = {}
        for i = 1, 3 do
            local tl = Instance.new("TextLabel")
            tl.Name = "Line" .. i
            tl.BackgroundTransparency = 1
            tl.BorderSizePixel = 0
            tl.Size = UDim2.new(1, 0, 0, 18)
            tl.Position = UDim2.fromOffset(0, (i - 1) * 19)
            tl.Font = Enum.Font.GothamBold
            tl.TextSize = 13
            tl.TextColor3 = COL_NEU
            tl.TextStrokeColor3 = Color3.new(0, 0, 0)
            tl.TextStrokeTransparency = 0.35
            tl.TextXAlignment = Enum.TextXAlignment.Center
            tl.TextYAlignment = Enum.TextYAlignment.Center
            tl.Text = ""
            tl.Parent = gui
            labels[i] = tl
        end
        gui.Parent = parent
        return { gui = gui, labels = labels, texts = {}, cols = {} }
    end

    local function curveBadgeDestroy()
        local st = curveState
        local bd = st.badge
        if not bd then return end
        st.badge = nil
        if bd.gui then pcall(function() bd.gui:Destroy() end) end
    end

    local function curveBadgeApply(b, lines, cols, visible)
        local st = curveState
        local bd = st.badge
        if not bd then return end
        if not bd.gui or not bd.gui.Parent then
            curveBadgeDestroy()
            st.badge = curveBadgeNew()
            bd = st.badge
            if not bd then return end
        end
        local gui = bd.gui
        if gui.Adornee ~= b then gui.Adornee = b end
        if gui.Enabled ~= visible then gui.Enabled = visible end
        if not visible then return end
        for i = 1, 3 do
            local tl = bd.labels[i]
            local txt, col = lines[i] or "", cols[i] or COL_NEU
            if bd.texts[i] ~= txt then
                bd.texts[i] = txt
                tl.Text = txt
            end
            if bd.cols[i] ~= col then
                bd.cols[i] = col
                tl.TextColor3 = col
            end
        end
    end

    local curveRowCache = { spin = {}, side = {}, curve = {} }
    -- cache em tabela (nao da para gravar campo custom em Instance no Roblox)
    local function curveRowPut(key, lbl, txt, col)
        if not lbl then return end
        local c = curveRowCache[key]
        if c.text ~= txt then c.text = txt; lbl.Text = txt end
        if c.col ~= col then c.col = col; lbl.TextColor3 = col end
    end

    local function curveApplyUi(now, b, visible)
        local st = curveState
        if now - st.uiAt < 0.09 then return end
        st.uiAt = now
        local info = st.info
        curveRowPut("spin", curveRowSpin, info.spinText, info.spinCol)
        curveRowPut("side", curveRowSide, info.sideText, info.sideCol)
        curveRowPut("curve", curveRowCurve, info.curveText, info.curveCol)
        curveBadgeApply(visible and b or nil, info.lines, info.cols, visible and b ~= nil)
    end

    local function curveUiReset()
        curveRowPut("spin", curveRowSpin, "Giro: --", COL_NEU)
        curveRowPut("side", curveRowSide, "Sidespin: --", COL_NEU)
        curveRowPut("curve", curveRowCurve, "Curva: --", COL_NEU)
    end

    local function curveFrame()
        local st = curveState
        local cfg = ballCurveConfig
        if not cfg.Enabled or not alive then return end
        local now = os.clock()
        local b = curvePick()
        if b ~= st.ball then
            st.ball = b
            st.n, st.i, st.lt, st.lv, st.acc = 0, 0, 0, Vector3.zero, nil
            st.kickAt, st.spin, st.segStart = -9, 0, now
            table.clear(curveBorn)
        end
        local info = st.info
        local lines, cols = info.lines, info.cols
        if not b then
            info.spinText, info.spinCol = "Giro: --", COL_NEU
            info.sideText, info.sideCol = "Sidespin: --", COL_NEU
            info.curveText, info.curveCol = "Curva: --", COL_NEU
            lines[1], lines[2], lines[3] = "", "", ""
            cols[1], cols[2], cols[3] = COL_NEU, COL_NEU, COL_NEU
            curveApplyUi(now, nil, false)
            return
        end
        local v = b.AssemblyLinearVelocity
        local w = b.AssemblyAngularVelocity
        local dt = now - st.lt
        local guess = st.lv + (st.acc or Vector3.zero) * dt
        local jump = st.lt == 0 or dt > 0.1 or (v - guess).Magnitude > 12 + 60 * math.max(dt, 0)
        if jump then
            local pv = st.lv
            -- quique no chao nao conta como chute: nao reabre o hold
            local bounce = st.lt ~= 0 and pv.Y < -4 and v.Y > 0
                and (v * FLAT).Magnitude <= (pv * FLAT).Magnitude + 2
            if not bounce then
                st.kickAt, st.spin = v.Magnitude > 15 and now or -9, 0
            end
            st.segStart = now
            st.n = 0
            st.acc = nil
            st.i = st.i % 12 + 1
            st.t[st.i], st.v[st.i] = now, v
            st.n = 1
            st.lt, st.lv = now, v
        elseif dt >= 0.004 then
            st.i = st.i % 12 + 1
            st.t[st.i], st.v[st.i] = now, v
            st.n = math.min(st.n + 1, 12)
            st.lt, st.lv = now, v
            st.acc = curveLsq(now, SAMPLE_SPAN, st.segStart, SAMPLE_LEAST)
        end
        -- sidespin maximo nos primeiros 0.45 s apos o chute (como o Vea)
        if now - st.kickAt < SPIN_WINDOW and math.abs(w.Y) > math.abs(st.spin) then
            st.spin = w.Y
        end

        info.spinText, info.spinCol = "Giro: neutro", COL_NEU
        info.sideText, info.sideCol = "Sidespin: neutro", COL_NEU
        info.curveText, info.curveCol = "Curva: --", COL_NEU
        lines[1], cols[1] = "Giro neutro", COL_NEU
        lines[2], cols[2] = "Sidespin neutro", COL_NEU
        lines[3], cols[3] = "Curva: --", COL_NEU
        local vf = v * FLAT
        local hspd = vf.Magnitude
        if hspd < MIN_HSPEED then
            lines[1], lines[2], lines[3] = "Sem direcao", "", ""
            info.spinText = "Giro: --"
            info.sideText = "Sidespin: --"
            info.curveText = "Curva: --"
        else
            local h = vf / hspd
            local right = h:Cross(UP) -- direita em relacao ao deslocamento horizontal
            local wTop = w:Dot(right)
            if wTop <= -SPIN_MIN then
                info.spinText = string.format("Giro: Topspin %.0f rad/s", -wTop)
                info.spinCol = COL_TOP
                lines[1] = string.format("Topspin %.0f rad/s", -wTop)
                cols[1] = COL_TOP
            elseif wTop >= SPIN_MIN then
                info.spinText = string.format("Giro: Backspin %.0f rad/s", wTop)
                info.spinCol = COL_BACK
                lines[1] = string.format("Backspin %.0f rad/s", wTop)
                cols[1] = COL_BACK
            end
            local sideAbs = math.abs(w.Y)
            if sideAbs >= SPIN_MIN then
                info.sideText = string.format("Sidespin: %.0f rad/s", sideAbs)
                info.sideCol = COL_SIDE
                lines[2] = string.format("Sidespin %.0f rad/s", sideAbs)
                cols[2] = COL_SIDE
            end
            -- hold pos-chute: BodyVelocity recente ou 0.31 s depois do chute
            local bv = b:FindFirstChildOfClass("BodyVelocity")
            local hold = 0
            if bv then
                curveBorn[bv] = curveBorn[bv] or now
                hold = math.max(HOLD_TIME - (now - curveBorn[bv]), 0)
            elseif now - st.kickAt < HOLD_TIME then
                hold = HOLD_TIME - (now - st.kickAt)
            end
            -- curva medida: aceleracao lateral (gravidade/drag/freio sao verticais ou paralelos a v)
            -- durante o hold (BodyVelocity/servo) usa a previsao pelo sidespin, como o Vea
            local measured, aLat = false, 0
            if hold <= 0 and st.acc and now - st.segStart > 0.05 then
                measured = true
                aLat = st.acc:Dot(right)
            end
            local sideEff = math.abs(st.spin) >= math.abs(w.Y) and st.spin or w.Y
            local dir, mode = 0, "none"
            if measured and aLat >= LAT_MIN then
                dir, mode = 1, "measured"
            elseif measured and aLat <= -LAT_MIN then
                dir, mode = -1, "measured"
            elseif hold > 0 then
                mode = "predicted"
                if sideEff >= SIDE_MIN then dir = 1 elseif sideEff <= -SIDE_MIN then dir = -1 end
            elseif measured then
                mode = "straight"
            end
            if mode == "measured" then
                local mag = math.abs(aLat)
                if dir > 0 then
                    info.curveText = string.format("Curva: direita %.1f u/s2", mag)
                    info.curveCol = COL_RIGHT
                    lines[3] = string.format("Curva: direita %.1f", mag)
                    cols[3] = COL_RIGHT
                else
                    info.curveText = string.format("Curva: esquerda %.1f u/s2", mag)
                    info.curveCol = COL_LEFT
                    lines[3] = string.format("Curva: esquerda %.1f", mag)
                    cols[3] = COL_LEFT
                end
            elseif mode == "predicted" then
                if dir > 0 then
                    info.curveText, info.curveCol = "Curva prevista: direita", COL_RIGHT
                    lines[3], cols[3] = "Prev.: DIREITA", COL_RIGHT
                elseif dir < 0 then
                    info.curveText, info.curveCol = "Curva prevista: esquerda", COL_LEFT
                    lines[3], cols[3] = "Prev.: ESQUERDA", COL_LEFT
                else
                    info.curveText, info.curveCol = "Curva prevista: reta", COL_NEU
                    lines[3], cols[3] = "Prev.: reta", COL_NEU
                end
            elseif mode == "straight" then
                info.curveText, info.curveCol = "Curva: reta", COL_NEU
                lines[3], cols[3] = "Curva: reta", COL_NEU
            end
        end
        curveApplyUi(now, b, true)
    end

    local function curveStep()
        local ok, err = pcall(curveFrame)
        if not ok then
            local st = curveState
            local now = os.clock()
            if now - st.errAt > 1 then
                st.errAt = now
                warn("[Wyse] Curve Detector: " .. tostring(err))
            end
        end
    end

    stopBallCurve = function()
        local st = curveState
        if st.conn then
            st.conn:Disconnect()
            st.conn = nil
        end
        curveBadgeDestroy()
        st.ball, st.nearBall, st.nearAt = nil, nil, 0
        st.n, st.i, st.lt, st.lv, st.acc = 0, 0, 0, Vector3.zero, nil
        st.kickAt, st.spin, st.segStart, st.uiAt = -9, 0, 0, 0
        table.clear(curveBorn)
        curveUiReset()
    end

    syncBallCurve = function()
        local st = curveState
        if ballCurveConfig.Enabled and alive then
            if not st.conn then
                st.conn = RunService.PreRender:Connect(curveStep)
            end
            if ballCurveConfig.Badge then
                if not st.badge then st.badge = curveBadgeNew() end
            elseif st.badge then
                curveBadgeDestroy()
            end
        elseif st.conn or st.badge then
            stopBallCurve()
        end
    end
end
BallCurveGroup:AddToggle("BallCurveToggle", { Text = "Curve Detector", Default = false, Callback = function(p_on)
        ballCurveConfig.Enabled = p_on
        syncBallCurve()
        do return end
    end })
BallCurveGroup:AddToggle("BallCurveBadge", { Text = "Legenda na bola", Default = true, Callback = function(p_on)
        ballCurveConfig.Badge = p_on
        syncBallCurve()
        do return end
    end })
local function curveStatusRow(text)
    local ok, row = pcall(function()
        if BallCurveGroup.card and BallCurveGroup.card.Label then
            return BallCurveGroup.card:Label(text)
        end
        return nil
    end)
    local lbl = ok and row and row:FindFirstChild("Text")
    if not lbl then
        -- fallback: linha estatica (nao atualiza) para nunca quebrar o carregamento
        pcall(function() BallCurveGroup:AddLabel(text) end)
    end
    return lbl
end
curveRowSpin = curveStatusRow("Giro: --")
curveRowSide = curveStatusRow("Sidespin: --")
curveRowCurve = curveStatusRow("Curva: --")
HumanoidGroup = Tabs.Character:AddLeftGroupbox("Humanoid")
HumanoidGroup:AddToggle("CharSpeedToggle", { Text = "Speed Boost", Default = false })
BoostersGroup = { Text = "Boost Value" }
savedFogEnd = 0
BoostersGroup.Default = savedFogEnd
BoostersGroup.Min = savedFogEnd
BoostersGroup.Max = 10
BoostersGroup.Rounding = 1
HumanoidGroup:AddSlider("CharSpeed", BoostersGroup)
MovementGroup = Tabs.Character:AddRightGroupbox("Movement")
MovementGroup:AddToggle("InfJumpToggle", { Text = "Infinite Jump", Default = false, Callback = function(p68_v1)
        moveConfig.infJump = p68_v1
        do return end
    end })
MovementGroup:AddSlider("JumpPowerSlider", { Text = "JumpPower", Default = 50, Min = 20, Max = 200, Rounding = 1, Callback = function(p50_v1)
        moveConfig.jumpPower = p50_v1
        do return end
    end })
MovementGroup:AddToggle("FlyToggle", { Text = "Simple Fly", Default = false, Callback = function(p34_v1)
        moveConfig.flyEnabled = p34_v1
        do return end
    end })
MovementGroup:AddSlider("FlySpeedSlider", { Text = "Fly Speed", Default = 60, Min = 10, Max = 300, Rounding = 5, Callback = function(p17_v1)
        moveConfig.flySpeed = p17_v1
        do return end
    end })
AutoguardGroup = Tabs.Character:AddLeftGroupbox("Autoguard")
AutoguardToggle = AutoguardGroup:AddToggle("AutoguardToggle", { Text = "Enabled", Default = false, Callback = function(p53_v1)
        setAutoguard(p53_v1)
        do return end
    end })
AutoguardToggle:AddKeyPicker("AutoguardKeybind", { Default = "LeftAlt", Text = "Toggle Key", SyncToggleState = true, Mode = "Toggle" })
AutoguardGroup:AddDivider()
AutoguardGroup:AddSlider("AGFollowDist", { Text = "Follow Distance", Default = 1.8, Min = 0.5, Max = 2, Rounding = 1, Callback = function(p18_v1)
        autoguardConfig.followDistance = p18_v1
        do return end
    end })
AutoguardGroup:AddSlider("AGPrediction", { Text = "Prediction Time", Default = 0.22, Min = 0, Max = 0.6, Rounding = 2, Callback = function(p64_v1)
        autoguardConfig.predictionTime = p64_v1
        do return end
    end })
BoostersGroup = Tabs.Character
BoostersGroup = BoostersGroup:AddRightGroupbox("Boosters")
BoostersGroup:AddToggle("FrameUnlockToggle", { Text = "FPS Unlocker", Default = false, Tooltip = "Disables post-processing + forces high FPS", Callback = function(p20_v1)
        setFrameUnlock(p20_v1)
        do return end
    end })
savedFogEnd = nil
savedFogStart = nil
enableNoFog = function()
        local p6_v1, p6_v2, p6_v3
        p6_v1 = LocalPlayer.Character
        if not p6_v1 then
            do return nil end
        end
        p6_v2 = p6_v1:FindFirstChild("HumanoidRootPart")
        if not p6_v2 then
            do return nil end
        end
        p6_v3 = (not savedFogEnd) or (not savedFogEnd.Parent)
        if p6_v3 then
            savedFogEnd = Instance.new("BodyVelocity")
            p6_v3 = savedFogEnd
            p6_v3.MaxForce = Vector3.new(1000000000, 1000000000, 1000000000)
            p6_v3.Velocity = Vector3.zero
            p6_v3.Parent = p6_v2
        end
        p6_v3 = (not savedFogStart) or (not savedFogStart.Parent)
        if p6_v3 then
            savedFogStart = Instance.new("BodyGyro")
            p6_v3 = savedFogStart
            p6_v3.MaxTorque = Vector3.new(1000000000, 1000000000, 1000000000)
            p6_v3.P = 1000
            p6_v3.D = 50
            p6_v3.CFrame = p6_v2.CFrame
            p6_v3.Parent = p6_v2
        end
        do return p6_v2 end
    end
disableNoFog = function()
        if savedFogEnd then
            savedFogEnd:Destroy()
            savedFogEnd = nil
        end
        if savedFogStart then
            savedFogStart:Destroy()
            savedFogStart = nil
        end
        do return end
    end
EnvGroup = Tabs.Visuals:AddLeftGroupbox("Environment")
EnvGroup:AddToggle("NoFogToggle", { Text = "No Fog", Default = false, Callback = function(p21_v1)
        moveConfig.noFog = p21_v1
        do return end
    end })
EnvGroup:AddDivider()
EnvGroup:AddToggle("PlayerESPToggle", { Text = "Player ESP", Default = false, Callback = function(p14_v1)
        playerEspEnabled = p14_v1
        updatePlayerEsp()
        do return end
    end }):AddColorPicker("PlayerESPColor", { Default = ColPureWhite, Title = "Player Color", Transparency = 0.5, Callback = function(p71_v1)
        local p71_v2, p71_v3
        playerEspColor = p71_v1
        for p71_v5, p71_v6 in pairs(playerEspHighlights) do
            p71_v6.FillColor = p71_v1
        end
        do return end
    end })
EnvGroup:AddSlider("PlayerESPTransparency", { Text = "ESP Fill", Default = 0.5, Min = 0, Max = 1, Rounding = 2, Callback = function(p22_v1)
        local p22_v2, p22_v3
        playerEspTransparency = p22_v1
        for p22_v5, p22_v6 in pairs(playerEspHighlights) do
            p22_v6.FillTransparency = p22_v1
        end
        do return end
    end })
-- Skybox: seletor + prévia. Para adicionar outra, copie uma entrada de Skybox.list e inclua o nome em Skybox.order.
-- Cada entrada tem as 6 faces (Bk, Dn, Ft, Lf, Rt, Up) e, opcionalmente, o ID usado na prévia.
local Skybox = {
        enabled = false,
        selected = "Padrão Roblox",
        sky = nil,
        ours = false,
        original = nil,
        previewObj = nil,
        props = { Bk = "SkyboxBk", Dn = "SkyboxDn", Ft = "SkyboxFt", Lf = "SkyboxLf", Rt = "SkyboxRt", Up = "SkyboxUp" },
        order = { "Padrão Roblox", "Set 1 (devforum)", "Custom ID" },
        list = {
            ["Padrão Roblox"] = { faces = {
                Bk = "rbxasset://textures/sky/sky512_bk.tex", Dn = "rbxasset://textures/sky/sky512_dn.tex",
                Ft = "rbxasset://textures/sky/sky512_ft.tex", Lf = "rbxasset://textures/sky/sky512_lf.tex",
                Rt = "rbxasset://textures/sky/sky512_rt.tex", Up = "rbxasset://textures/sky/sky512_up.tex" } },
            ["Set 1 (devforum)"] = { faces = {
                Bk = 144933338, Dn = 144931530, Ft = 144933262, Lf = 144933244, Rt = 144933299, Up = 144931564 },
                preview = 144933262 },
            ["Custom ID"] = {},
        },
    }
function Skybox.toAsset(id)
        if type(id) == "string" and id:find("://", 1, true) then
            return id
        end
        return "rbxassetid://" .. tostring(id)
    end
function Skybox.ensure()
        local sky = Skybox.sky
        if sky and sky.Parent == Lighting then
            return sky
        end
        sky = Lighting:FindFirstChildOfClass("Sky")
        if sky then
            Skybox.ours = false
            Skybox.original = { Celestial = sky.CelestialBodiesShown }
            for key, prop in pairs(Skybox.props) do
                Skybox.original[key] = sky[prop]
            end
            Skybox.sky = sky
        else
            sky = Instance.new("Sky")
            sky.Name = "WyseSky"
            Skybox.ours = true
            Skybox.original = nil
            Skybox.sky = sky
            sky.Parent = Lighting
        end
        return sky
    end
function Skybox.apply()
        if not Skybox.enabled then
            return
        end
        local entry = Skybox.list[Skybox.selected]
        if not (entry and entry.faces) then
            return
        end
        local sky = Skybox.ensure()
        for key, prop in pairs(Skybox.props) do
            sky[prop] = Skybox.toAsset(entry.faces[key])
        end
        sky.CelestialBodiesShown = false
    end
function Skybox.restore()
        local sky = Skybox.sky
        Skybox.sky = nil
        if not sky then
            return
        end
        if Skybox.ours then
            pcall(function()
                sky:Destroy()
            end)
        elseif Skybox.original and sky.Parent then
            for key, prop in pairs(Skybox.props) do
                sky[prop] = Skybox.original[key]
            end
            sky.CelestialBodiesShown = Skybox.original.Celestial
        end
        Skybox.original = nil
    end
function Skybox.preview()
        if not Skybox.previewObj then
            return
        end
        local entry = Skybox.list[Skybox.selected]
        local img = (entry and entry.preview and Skybox.toAsset(entry.preview)) or ""
        pcall(function()
            if Skybox.previewObj.SetImage then
                Skybox.previewObj:SetImage(img)
            else
                Skybox.previewObj.Image = img
            end
        end)
    end
-- Char Skin: copia a aparência de outro jogador no SEU personagem (visual local, só você vê)
local Skin = { target = nil, targetName = nil, keep = false, busy = false }
function Skin.resolve(text)
        local name = tostring(text or ""):gsub("^%s+", "")
        name = name:gsub("%s+$", "")
        if name == "" then
            return nil
        end
        local lower = name:lower()
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Name:lower() == lower or plr.DisplayName:lower() == lower then
                return plr.UserId, plr.Name
            end
        end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Name:lower():find(lower, 1, true) or plr.DisplayName:lower():find(lower, 1, true) then
                return plr.UserId, plr.Name
            end
        end
        local ok, id = pcall(function()
            return Players:GetUserIdFromNameAsync(name)
        end)
        if ok and id then
            return id, name
        end
        if tonumber(name) then
            return tonumber(name), name
        end
        return nil
    end
local SKIN_R15_PARTS = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
local function meshKey(id)
        return tostring(id or ""):match("%d+") or ""
    end
-- Troca as partes do corpo que são diferentes (cabeça headless, pernas Korblox, pacotes de corpo)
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
                            if ch:IsA("Motor6D") then
                                ch:Destroy()
                            end
                        end
                        for _, m in ipairs(char:GetDescendants()) do
                            if m:IsA("Motor6D") then
                                if m.Part0 == old then m.Part0 = clone end
                                if m.Part1 == old then m.Part1 = clone end
                            end
                        end
                        for _, ch in ipairs(old:GetChildren()) do
                            if ch:IsA("Motor6D") then
                                ch.Parent = clone
                            end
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
            -- R6: cabeça (headless etc.) = SpecialMesh da cabeça; braços/pernas de pacote vêm como CharacterMesh (copiados depois)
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
                pcall(function()
                    head.Transparency = newHead.Transparency
                end)
            end
            for _, name in ipairs({ "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
                local old, new = char:FindFirstChild(name), rig:FindFirstChild(name)
                if old and new then
                    pcall(function() old.Color = new.Color end)
                end
            end
        end
        return swapped, headSwapped
    end
-- Copia attachments que faltam (HairAttachment, HatAttachment, FaceFrontAttachment...) para os acessórios terem onde encaixar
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
-- Solda um acessório que já está dentro do personagem.
-- 1) attachment de mesmo nome (HairAttachment, HatAttachment, ...)
-- 2) fallback: topo da cabeça, compensando o attachment do Handle
function Skin.weldAccessory(char, acc)
        local handle = acc:FindFirstChild("Handle")
        if not handle then
            return false
        end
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
                if usable then
                    return true
                end
                ch:Destroy()
            end
        end
        -- 1) só partes do corpo: nunca soldar em outro acessório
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
                            weld.Part0 = part
                            weld.Part1 = handle
                            weld.C0 = target.CFrame
                            weld.C1 = at.CFrame
                            weld.Parent = handle
                            handle.CFrame = part.CFrame * weld.C0 * weld.C1:Inverse()
                            return true
                        end
                    end
                end
            end
        end
        -- 2) fallback: topo da cabeça
        local head = char:FindFirstChild("Head")
        if not head then
            return false
        end
        local at = handle:FindFirstChildWhichIsA("Attachment")
        local top = CFrame.new(0, head.Size.Y / 2, 0)
        local weld = Instance.new("Weld")
        weld.Name = "AccessoryWeld"
        weld.Part0 = head
        weld.Part1 = handle
        weld.C0 = at and (top * at.CFrame:Inverse()) or top
        weld.C1 = CFrame.identity
        weld.Parent = handle
        handle.CFrame = head.CFrame * weld.C0 * weld.C1:Inverse()
        return true
    end
-- mantém o nome antigo para outros chamadores
function Skin.weldFallback(char, acc)
        return Skin.weldAccessory(char, acc)
    end
-- Remove camadas 3D (WrapLayer/WrapTarget). Em R6 elas não deformam e
-- deixam o cabelo/roupa fora de posição.
function Skin.fixLayered(acc)
        local handle = acc:FindFirstChild("Handle")
        if not handle then
            return 0
        end
        local removed = 0
        for _, ch in ipairs(handle:GetChildren()) do
            if ch:IsA("WrapLayer") or ch:IsA("WrapTarget") then
                ch:Destroy()
                removed = removed + 1
            end
        end
        handle.Anchored = false
        handle.CanCollide = false
        handle.Massless = true
        handle.LocalTransparencyModifier = 0
        return removed > 0 and 1 or 0
    end
-- R6: clona o acessório e solda na mão. Os welds antigos do clone apontam para
-- a cabeça do rig de origem (fora do workspace) e não atuam, então são removidos.
function Skin.addAccessoryR6(char, item)
        local clone = item:Clone()
        local handle = clone:FindFirstChild("Handle")
        if not handle then
            clone:Destroy()
            return false, false
        end
        local hadLayers = false
        for _, ch in ipairs(handle:GetChildren()) do
            if ch:IsA("WrapLayer") or ch:IsA("WrapTarget") then
                ch:Destroy()
                hadLayers = true
            elseif ch:IsA("Weld") or ch:IsA("WeldConstraint") or ch:IsA("Motor6D") then
                ch:Destroy()
            end
        end
        handle.Anchored = false
        handle.CanCollide = false
        handle.Massless = true
        handle.LocalTransparencyModifier = 0
        clone.Parent = char
        if not Skin.weldAccessory(char, clone) then
            clone:Destroy()
            return false, hadLayers
        end
        return true, hadLayers
    end
-- ViewportFrame não simula física: aplica os welds na mão antes de renderizar.
-- O rig de CreateHumanoidModelFromDescription já vem com AccessoryWeld (Handle -> parte do corpo),
-- mas o Handle só encosta no corpo quando a física roda; no viewport ele fica parado na posição
-- crua do template (longe do personagem) e o cabelo aparece fora da cabeça.
function Skin.snapAccessoryWelds(model)
        local snapped = 0
        local function applyWeld(handle, weld)
                local p0, p1 = weld.Part0, weld.Part1
                if not p0 or not p1 or p0 == p1 then
                        return false
                end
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
                        if ch:IsA("Weld") and applyWeld(handle, ch) then
                                done = true
                        end
                end
                return done
        end
        for _, acc in ipairs(model:GetChildren()) do
                if acc:IsA("Accessory") then
                        local handle = acc:FindFirstChild("Handle")
                        if handle then
                                local done = snapHandle(handle)
                                if not done and Skin.weldAccessory(model, acc) then
                                        done = snapHandle(handle)
                                end
                                if done then
                                        snapped = snapped + 1
                                end
                        end
                end
        end
        return snapped
    end
function Skin.apply(userId)
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then
            return false, "personagem não encontrado"
        end
        local ok, desc = pcall(function()
            return Players:GetHumanoidDescriptionFromUserId(userId)
        end)
        -- fonte da aparência: rig completo montado a partir da descrição (tem corpo + acessórios + roupas)
        local source, isRig = nil, false
        if ok and desc then
            local okR, rig = pcall(function()
                return Players:CreateHumanoidModelFromDescription(desc, hum.RigType)
            end)
            if okR and rig then
                source, isRig = rig, true
            end
        end
        if not source then
            local okM, model = pcall(function()
                return Players:GetCharacterAppearanceAsync(userId)
            end)
            if okM and model then
                source = model
            end
        end
        if not source then
            if ok and desc and pcall(function() hum:ApplyDescription(desc) end) then
                return true, nil, 0, 0
            end
            return false, "não consegui carregar a aparência desse jogador"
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
                        if hadLayers then
                            layered = layered + 1
                        end
                    end
                end
            elseif item:IsA("Shirt") or item:IsA("Pants") or item:IsA("ShirtGraphic") or item:IsA("BodyColors") or item:IsA("CharacterMesh") then
                item.Parent = char
                if item:IsA("CharacterMesh") then
                    swapped = swapped + 1
                end
            end
        end
        local myHead = char:FindFirstChild("Head")
        local newHead = source:FindFirstChild("Head")
        if myHead and newHead and not headSwapped then
            local newFace = newHead:FindFirstChildOfClass("Decal")
            local oldFace = myHead:FindFirstChildOfClass("Decal")
            if oldFace then
                oldFace:Destroy()
            end
            if newFace then
                newFace:Clone().Parent = myHead
            end
        end
        return true, nil, accessories, swapped, layered
    end
function Skin.run(userId, label)
        if Skin.busy then
            pcall(function()
                Library:Notify({ Title = "Skin", Description = "Aguarde, ainda aplicando a skin anterior", Time = 3 })
            end)
            return
        end
        Skin.busy = true
        task.spawn(function()
            local ok, err, count, parts, layered = Skin.apply(userId)
            Skin.busy = false
            pcall(function()
                local msg = ok and ("Aplicada: " .. tostring(label) .. " (" .. tostring(count or 0) .. " acessórios, " .. tostring(parts or 0) .. " partes do corpo" .. ((layered or 0) > 0 and (", " .. layered .. " em camada 3D ajustados") or "") .. ")") or ("Falhou: " .. tostring(err))
                Library:Notify({ Title = "Skin", Description = msg, Time = 4 })
            end)
        end)
    end
track(LocalPlayer.CharacterAdded:Connect(function()
        if Skin.keep and Skin.target then
            task.wait(1.5)
            Skin.run(Skin.target, Skin.targetName)
        end
    end))
-- Preview 3D da skin (viewport) antes de aplicar
function Skin.previewName(text)
        local vp = Skin.viewport
        if not vp then
            return
        end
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
            if token ~= Skin.previewToken then
                return
            end
            if not id then
                vp:SetModel(nil)
                vp:SetText("Jogador não encontrado")
                return
            end
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local rigType = hum and hum.RigType or Enum.HumanoidRigType.R15
            local ok, desc = pcall(function()
                return Players:GetHumanoidDescriptionFromUserId(id)
            end)
            local rig
            if ok and desc then
                local okR, r = pcall(function()
                    return Players:CreateHumanoidModelFromDescription(desc, rigType)
                end)
                rig = okR and r or nil
            end
            if token ~= Skin.previewToken then
                if rig then rig:Destroy() end
                return
            end
            if not rig then
                vp:SetModel(nil)
                vp:SetText("Não consegui carregar o preview")
                return
            end
            for _, d in ipairs(rig:GetDescendants()) do
                if d:IsA("BaseScript") then
                    d:Destroy()
                elseif d:IsA("WrapLayer") then
                    d:Destroy() -- R6 não usa camada 3D; sem isso o cabelo sai do lugar
                end
            end
            for _, acc in ipairs(rig:GetChildren()) do
                if acc:IsA("Accessory") then
                    pcall(Skin.weldAccessory, rig, acc)
                end
            end
            Skin.snapAccessoryWelds(rig)
            pcall(function() rig.HumanoidRootPart.Anchored = true end)
            vp:SetModel(rig)
            vp:SetText("")
        end)
    end
local SkinGroup = Tabs.Visuals:AddLeftGroupbox("Char Skin")
SkinGroup:AddInput("SkinUsername", { Text = "Nome do jogador", Default = "", Finished = true, Placeholder = "username, display name ou ID", Callback = function(p_text)
        Skin.pendingName = p_text
        Skin.previewName(p_text)
    end })
Skin.viewport = SkinGroup:AddViewport("SkinPreview", { Height = 220, Placeholder = "Digite um nome e aperte Enter para ver a skin" })
SkinGroup:AddButton("SkinPreviewButton", { Text = "Atualizar preview", Func = function()
        Skin.previewName(Options.SkinUsername.Value)
    end })
SkinGroup:AddButton("SkinApplyButton", { Text = "Aplicar Skin", Func = function()
        local id, label = Skin.resolve(Options.SkinUsername.Value)
        if not id then
            pcall(function()
                Library:Notify({ Title = "Skin", Description = "Jogador não encontrado", Time = 4 })
            end)
            return
        end
        Skin.target, Skin.targetName = id, label
        Skin.run(id, label)
    end })
SkinGroup:AddButton("SkinRestoreButton", { Text = "Restaurar minha skin", Func = function()
        Skin.target, Skin.targetName = nil, nil
        Skin.run(LocalPlayer.UserId, "minha skin")
    end })
SkinGroup:AddToggle("SkinKeepToggle", { Text = "Manter ao renascer", Default = false, Tooltip = "Reaplica a skin escolhida sempre que seu personagem respawnar", Callback = function(p_on)
        Skin.keep = p_on
    end })
-- >>> PRS_PLAYERS_DATA (gerado por build/gen_prs_list.py; nao editar a mao)
-- Jogadores do prstracker.gg (season 17), separados por classe e posicao.
-- classe: X, S+, S, S-, A+, A, A-, B+, B, B-, C+, C, C-, D; "" = sem classe.
-- posicao: GK, DEF, MID, FWD; "" = o site nao tem posicao registrada.
-- cada linha e { username, roblox_id }. Total: 1060 jogadores.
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
-- <<< PRS_PLAYERS_DATA
-- Lista PRS (prstracker.gg): filtro por classe/posicao + seletor que carrega o preview do Char Skin.
-- O dropdown "SkinPRSPlayer" mostra 12 jogadores por pagina; escolher um preenche o campo
-- "Nome do jogador" e dispara Skin.previewName (Skin.resolve aceita o username do PRS porque
-- e o mesmo da conta Roblox, entao GetUserIdFromNameAsync acha o id).
local PRS_VIEW = {
    cls = "*",
    pos = "*",
    query = "",
    page = 1,
    pageSize = 12,
    all = {},
    labels = {},
    suppress = false,
    classOrder = { "X", "S+", "S", "S-", "A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D", "" },
    posOrder = { "GK", "DEF", "MID", "FWD", "" },
}
function PRS_VIEW.refresh()
    local dd = Options.SkinPRSPlayer
    if not dd or not dd.ctrl then
        return
    end
    -- muta a MESMA tabela que o Card:Dropdown guardou como items (default e lista aberta usam essa ref)
    local items = dd.Values
    for i = #items, 1, -1 do
        items[i] = nil
    end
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
    -- ctrl:Set ignora quando o indice ja e 1; zera o indice pra forcar o texto do campo a atualizar
    PRS_VIEW.suppress = true
    dd.ctrl.index = 0
    pcall(function() dd.ctrl:Set(1) end)
    PRS_VIEW.suppress = false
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
SkinGroup:AddDropdown("SkinPRSClass", { Text = "Lista PRS - classe", Values = { "Todas", "X", "S+", "S", "S-", "A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D", "Sem classe" }, Default = "Todas", Callback = function(p_name)
    PRS_VIEW.cls = (p_name == "Todas" and "*") or (p_name == "Sem classe" and "") or p_name
    PRS_VIEW.build()
end })
SkinGroup:AddDropdown("SkinPRSPos", { Text = "Lista PRS - posicao", Values = { "Todas", "GK", "DEF", "MID", "FWD", "Sem pos" }, Default = "Todas", Callback = function(p_name)
    PRS_VIEW.pos = (p_name == "Todas" and "*") or (p_name == "Sem pos" and "") or p_name
    PRS_VIEW.build()
end })
SkinGroup:AddInput("SkinPRSSearch", { Text = "Lista PRS - buscar nome", Default = "", Placeholder = "parte do nome ou ID", Finished = false, Callback = function(p_text)
    PRS_VIEW.query = p_text
    PRS_VIEW.build()
end })
SkinGroup:AddDropdown("SkinPRSPlayer", { Text = "Lista PRS - jogador", Values = { "(carregando)" }, Default = "(carregando)", Callback = function(p_name)
    if PRS_VIEW.suppress then
        return
    end
    local entry = PRS_VIEW.labels[p_name]
    if not entry then
        return
    end
    local input = Options.SkinUsername
    if input then
        pcall(function() input:SetValue(entry.name) end)
    end
    Skin.pendingName = entry.name
    Skin.previewName(entry.name)
end })
-- Card:Dropdown ignora o clique no item que ja esta marcado (ctrl:Set sai quando i == index);
-- o refresh deixa o item 1 da pagina como atual, entao o wrapper libera esse clique.
local prsPlayerCtrl = Options.SkinPRSPlayer.ctrl
local prsPlayerSet = prsPlayerCtrl.Set
prsPlayerCtrl.Set = function(self, i, silent)
    if not silent and i == self.index then
        self.index = 0
    end
    return prsPlayerSet(self, i, silent)
end
SkinGroup:AddButton("SkinPRSPrevPage", { Text = "Lista PRS - pagina anterior", Func = function()
    PRS_VIEW.page = PRS_VIEW.page - 1
    PRS_VIEW.refresh()
end })
SkinGroup:AddButton("SkinPRSNextPage", { Text = "Lista PRS - proxima pagina", Func = function()
    PRS_VIEW.page = PRS_VIEW.page + 1
    PRS_VIEW.refresh()
end })
PRS_VIEW.build()
local SkyboxGroup = Tabs.Visuals:AddRightGroupbox("Skybox")
SkyboxGroup:AddToggle("SkyboxToggle", { Text = "Custom Skybox", Default = false, Callback = function(p_on)
        Skybox.enabled = p_on
        if p_on then
            Skybox.apply()
        else
            Skybox.restore()
        end
    end })
SkyboxGroup:AddDropdown("SkyboxDropdown", { Values = Skybox.order, Default = Skybox.selected, Text = "Skybox", Callback = function(p_name)
        Skybox.selected = p_name
        Skybox.preview()
        Skybox.apply()
    end })
pcall(function()
        Skybox.previewObj = SkyboxGroup:AddImage("SkyboxPreview", { Image = "", Height = 140, ScaleType = Enum.ScaleType.Fit })
    end)
SkyboxGroup:AddInput("SkyboxCustomId", { Text = "Custom ID", Default = "", Numeric = true, Finished = true, Placeholder = "ID da imagem (nas 6 faces)", Callback = function(p_text)
        local id = tonumber(p_text)
        if not id then
            return
        end
        Skybox.list["Custom ID"] = { faces = { Bk = id, Dn = id, Ft = id, Lf = id, Rt = id, Up = id }, preview = id }
        Skybox.selected = "Custom ID"
        pcall(function()
            Options.SkyboxDropdown:SetValue("Custom ID")
        end)
        Skybox.preview()
        Skybox.apply()
    end })
-- Auto Leg (importado do script antigo): troca o pé R/L conforme o lado da bola.
-- Depende do módulo ToolManagement na Backpack e da GUI "Start" do jogo antigo; só a identificação da bola mudou.
local AutoLeg = { enabled = false, debug = true, conn = nil, modInst = nil, mod = nil, nextAt = 0, lastSwitch = -math.huge, lastMsg = nil, lastAt = -math.huge }
function AutoLeg.module()
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        local inst = bp and (bp:FindFirstChild("ToolManagement") or bp:FindFirstChild("ToolManagment"))
        if inst ~= AutoLeg.modInst then
            AutoLeg.modInst = inst
            AutoLeg.mod = nil
            if inst then
                local ok, m = pcall(require, inst)
                AutoLeg.mod = ok and m or nil
            end
        end
        return AutoLeg.mod
    end
function AutoLeg.report(msg)
        if not AutoLeg.debug or msg == AutoLeg.lastMsg then
            return
        end
        local now = os.clock()
        if now - AutoLeg.lastAt < 1 then
            return
        end
        AutoLeg.lastMsg, AutoLeg.lastAt = msg, now
        print("[Wyse][AutoLeg] " .. msg)
        pcall(function()
            Library:Notify({ Title = "Auto Leg", Description = msg, Time = 4 })
        end)
    end
function AutoLeg.keys(t)
        local keys = {}
        if type(t) == "table" then
            pcall(function()
                for k, v in pairs(t) do
                    if #keys < 30 then
                        keys[#keys + 1] = tostring(k) .. ":" .. type(v)
                    end
                end
            end)
        end
        return table.concat(keys, ", ")
    end
-- API do jogo novo: GetLegStatus() devolve "R" ou "L"; Switch() ALTERNA o pé (não define).
-- devolve um texto dizendo o que aconteceu (usado no diagnóstico)
function AutoLeg.step(ball, root)
        local t = AutoLeg.module()
        if not t then
            return "ToolManagement/ToolManagment não encontrado na Backpack"
        end
        if type(t) ~= "table" or type(t.GetLegStatus) ~= "function" or type(t.Switch) ~= "function" then
            return "módulo sem GetLegStatus/Switch (API diferente). Tipo: " .. type(t) .. ". Chaves: " .. AutoLeg.keys(t)
        end
        if not ball then
            return "nenhuma bola encontrada (getBalls vazio)"
        end
        if type(t.GetUsing) == "function" and t.GetUsing() then
            return "ferramenta em uso, não troco agora"
        end
        local d = (ball.Position - root.Position):Dot(root.CFrame.RightVector)
        if math.abs(d) < 0.1 then
            return "bola alinhada, sem troca"
        end
        local foot = (d > 0 and "R") or "L"
        local current = t.GetLegStatus()
        if current ~= "R" and current ~= "L" then
            return "GetLegStatus devolveu " .. tostring(current) .. " (esperava R ou L), não troco"
        end
        if current == foot then
            return "pé já está em " .. foot
        end
        local now = os.clock()
        if now - AutoLeg.lastSwitch < 0.25 then
            return "aguardando o pé atualizar"
        end
        AutoLeg.lastSwitch = now
        t.Switch()
        -- atualiza o texto do botão Foot da interface, como o SwitchFoot do jogo faz
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local mainUI = pg and pg:FindFirstChild("MainUI")
        local buttons = mainUI and mainUI:FindFirstChild("Buttons")
        local menu = buttons and buttons:FindFirstChild("Menu")
        local footBtn = menu and menu:FindFirstChild("Foot")
        local label = footBtn and footBtn:FindFirstChild("t")
        if label then
            label.Text = foot
        end
        return "troquei para " .. foot
    end
local AutoLegGroup = Tabs.Character:AddRightGroupbox("Auto Leg")
AutoLegGroup:AddToggle("AutoLegToggle", { Text = "Auto Switch Leg", Default = false, Tooltip = "Troca o pé R/L conforme o lado da bola", Callback = function(p_on)
        AutoLeg.enabled = p_on
        AutoLeg.lastMsg, AutoLeg.lastAt = nil, -math.huge
        if AutoLeg.conn then
            AutoLeg.conn:Disconnect()
            AutoLeg.conn = nil
        end
        if not p_on then
            return
        end
        AutoLeg.conn = RunService.Heartbeat:Connect(function()
            local now = os.clock()
            if now < AutoLeg.nextAt then
                return
            end
            AutoLeg.nextAt = now + 0.1
            local char = LocalPlayer.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if not root then
                AutoLeg.report("personagem sem HumanoidRootPart")
                return
            end
            local ok, res = pcall(function()
                return AutoLeg.step(findClosestBall(root.Position), root)
            end)
            AutoLeg.report(ok and res or ("erro: " .. tostring(res)))
        end)
    end })
AutoLegGroup:AddToggle("AutoLegDebug", { Text = "Avisos de diagnóstico", Default = true, Tooltip = "Mostra na tela o motivo de o Auto Leg trocar ou não", Callback = function(p_on)
        AutoLeg.debug = p_on
    end })
CharConfigGroup = Tabs.Config:AddLeftGroupbox("Character")
CharConfigGroup:AddButton("ResetButton", { Text = "Reset Character", Func = function()
        local p39_v1, p39_v2
        p39_v1 = LocalPlayer.Character
        if p39_v1 then
            p39_v2 = p39_v1:FindFirstChildOfClass("Humanoid")
            if p39_v2 then
                p39_v2.Health = 0
            end
        end
        do return end
    end, DoubleClick = false })
CharConfigGroup:AddButton("RejoinButton", { Text = "Rejoin Server", Func = function()
        pcall(function()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
            do return end
        end)
        do return end
    end, DoubleClick = true })
CharConfigGroup:AddButton("ServerHopButton", { Text = "Server Hop", Func = function()
        task.spawn(function()
            local p2_1_v1, p2_1_v2, p2_1_v3, p2_1_v4, p2_1_v7, p2_1_v8
            p2_1_v1, p2_1_v2 = pcall(function()
                do return HttpService:JSONDecode(game:HttpGet(string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId))) end
            end)
            p2_1_v3 = ((not p2_1_v1) or (not p2_1_v2)) or (not p2_1_v2.data)
            if p2_1_v3 then
                pcall(function()
                Library:Notify({ Title = "Server Hop Failed", Description = "Could not fetch server list", Time = 5 })
                do return end
            end)
                do return end
            end
            for p2_1_v6, p2_1_v7 in ipairs(p2_1_v2.data) do
                p2_1_v8 = (p2_1_v7.id ~= game.JobId) and (p2_1_v7.playing < p2_1_v7.maxPlayers)
                if p2_1_v8 then
                    pcall(function()
                TeleportService:TeleportToPlaceInstance(game.PlaceId, p2_1_v7.id, LocalPlayer)
                do return end
            end)
                    do return end
                end
            end
            pcall(function()
                Library:Notify({ Title = "Server Hop", Description = "No available servers found", Time = 5 })
                do return end
            end)
            do return end
        end)
        do return end
    end, DoubleClick = true })
UtilityGroup = Tabs.Config:AddRightGroupbox("Utility")
UtilityGroup:AddToggle("AntiAFKToggle", { Text = "Anti-AFK", Default = false, Callback = function(p11_v1)
        moveConfig.antiAFK = p11_v1
        do return end
    end })
UtilityGroup:AddDivider()
UtilityGroup:AddButton("UnloadButton", { Text = "Unload Script", Func = function()
        -- descarrega tudo: loops, conexões, hitboxes, ESPs e fecha o menu
        task.defer(function()
            if _G.Wyse and _G.Wyse.unload then
                pcall(_G.Wyse.unload)
            end
        end)
    end, DoubleClick = true })
UtilityGroup:AddButton("ClearVisualsButton", { Text = "Clear All Visuals", Func = function()
        local p55_v1, p55_v2, p55_v5
        for p55_v4, p55_v5 in pairs(ballEspHighlights) do
            pcall(function()
            p55_v5:Destroy()
            do return end
        end)
        end
        ballEspHighlights = {}
        for p55_v4 in pairs(ballTrails) do
            removeBallTrail(p55_v4)
        end
        for p55_v4, p55_v5 in pairs(playerEspHighlights) do
            pcall(function()
            p55_v5:Destroy()
            do return end
        end)
        end
        playerEspHighlights = {}
        pcall(function()
            Library:Notify({ Title = "Cleared", Description = "All visuals removed", Time = 3 })
            do return end
        end)
        do return end
    end, DoubleClick = false })
MenuGroup = Tabs.Config:AddLeftGroupbox("Menu")
MenuGroup:AddToggle("KeybindMenuOpen", { Default = Library.KeybindFrame.Visible, Text = "Open Keybind Menu", Callback = function(p29_v1)
        Library.KeybindFrame.Visible = p29_v1
        do return end
    end })
MenuGroup:AddToggle("ShowCustomCursor", { Text = "Custom Cursor", Default = true, Callback = function(p1_v1)
        Library.ShowCustomCursor = p1_v1
        do return end
    end })
v90 = {}
v92 = {}
v94 = "Right"
v92[1] = "Left"
v92[2] = v94
v90.Values = v92
v90.Default = v94
v90.Text = "Notification Side"
v90.Callback = function(p56_v1)
        Library:SetNotifySide(p56_v1)
        do return end
    end
MenuGroup:AddDropdown("NotificationSide", v90)
v90 = {}
v92 = {}
v95 = "100%"
v92[1] = "50%"
v92[2] = "75%"
v92[3] = v95
v92[4] = "125%"
v92[5] = "150%"
v92[6] = "175%"
v92[7] = "200%"
v90.Values = v92
v90.Default = v95
v90.Text = "DPI Scale"
v90.Callback = function(p5_v1)
        Library:SetDPIScale(tonumber((p5_v1:gsub("%%", ""))))
        do return end
    end
MenuGroup:AddDropdown("DPIDropdown", v90)
MenuGroup:AddDivider()
MenuGroup:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
Library.ToggleKeybind = Options.MenuKeybind
pcall(function()
        if SaveManager.SetLibrary then
            SaveManager:SetLibrary(Library)
        end
        if SaveManager.IgnoreThemeSettings then
            SaveManager:IgnoreThemeSettings()
        end
        if SaveManager.SetIgnoreIndexes then
            SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
        end
        if SaveManager.SetFolder then
            SaveManager:SetFolder("Wyse-mps")
        end
        if SaveManager.BuildConfigSection then
            SaveManager:BuildConfigSection(Tabs.Config)
        end
        if SaveManager.LoadAutoloadConfig then
            SaveManager:LoadAutoloadConfig()
        end
        do return end
    end)
applyMonoTheme()
recolorGuiElements()
task.delay(0.1, recolorGuiElements)
task.delay(0.5, recolorGuiElements)
task.delay(1, recolorGuiElements)
task.delay(2, recolorGuiElements)
task.delay(3, recolorGuiElements)
track(LocalPlayer.Idled:Connect(function()
        if not moveConfig.antiAFK then
            do return end
        end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
            do return end
        end)
        do return end
    end))
track(UserInputService.JumpRequest:Connect(function()
        local p31_v1, p31_v2
        p31_v2 = moveConfig.infJump
        if not p31_v2 then
            do return end
        end
        p31_v1 = LocalPlayer.Character
        p31_v2 = not p31_v1
        if p31_v2 then
            do return end
        end
        p31_v2 = p31_v1:FindFirstChildOfClass("Humanoid")
        if p31_v2 then
            pcall(function()
            p31_v2:ChangeState(Enum.HumanoidStateType.Jumping)
            do return end
        end)
        end
        do return end
    end))
track(LocalPlayer.CharacterAdded:Connect(function()
        task.wait(0.5)
        if savedFogEnd then
            savedFogEnd:Destroy()
            savedFogEnd = nil
        end
        if savedFogStart then
            savedFogStart:Destroy()
            savedFogStart = nil
        end
        do return end
    end))
-- Comp Reach: reach fixo entre 1 e 4, depende da distância da bola mais próxima
local compReachConfig = { minReach = 1, maxReach = 4, nearDistance = 10, farDistance = 30 }
local getReachSize = function(rootPos)
        if not reachConfig.CompReach then
            return (reachConfig.Infinite and 20000) or reachConfig.Size
        end
        local ball = findClosestBall(rootPos)
        if not ball then
            return compReachConfig.minReach
        end
        local dist = (ball.Position - rootPos).Magnitude
        local t = math.clamp((dist - compReachConfig.nearDistance) / (compReachConfig.farDistance - compReachConfig.nearDistance), 0, 1)
        return compReachConfig.maxReach - ((compReachConfig.maxReach - compReachConfig.minReach) * t)
    end
-- Tamanho da hitbox: uniforme (Size) ou personalizado (largura/altura/comprimento)
local getReachBox = function(rootPos)
        local s = getReachSize(rootPos)
        if reachConfig.CustomSize and not reachConfig.Infinite and not reachConfig.CompReach then
            return Vector3.new(reachConfig.SizeX, reachConfig.SizeY, reachConfig.SizeZ)
        end
        return Vector3.new(s, s + 1, s)
    end
-- Centro da hitbox do Reach normal: sempre no corpo
local getReachCenter = function(root)
        return root.CFrame * CFrame.new(reachConfig.OffsetX, reachConfig.OffsetY, reachConfig.OffsetZ)
    end
-- Reach Ball: centro na bola mais próxima (nil se não houver bola ou estiver além da distância máxima)
local getBallReach = function(root)
        local ball = findClosestBall(root.Position)
        if not ball then
            return nil
        end
        local c = ballReachConfig
        if c.MaxDist > 0 and (ball.Position - root.Position).Magnitude > c.MaxDist then
            return nil
        end
        local box = c.CustomSize and Vector3.new(c.SizeX, c.SizeY, c.SizeZ) or Vector3.new(c.Size, c.Size + 1, c.Size)
        return CFrame.new(ball.Position) * CFrame.new(c.OffsetX, c.OffsetY, c.OffsetZ), box
    end
local HIDDEN_CF = CFrame.new(0, 1e7, 0)
local function makeHitPart(name)
        local part = Instance.new("Part")
        part.Name = name
        part.Size = Vector3.new(0, 0, 0)
        part.CFrame = HIDDEN_CF
        part.Anchored = true
        part.CanCollide = false
        part.CanTouch = true
        part.CanQuery = false
        part.Massless = true
        part.Transparency = 1
        part.Parent = workspace
        return part
    end
local function makeVisual(name)
        local part = Instance.new("Part")
        part.Name = name
        part.Size = Vector3.new(0, 0, 0)
        part.CFrame = HIDDEN_CF
        part.Anchored = true
        part.CanCollide = false
        part.CanTouch = false
        part.CanQuery = false
        part.Massless = true
        part.Material = Enum.Material.SmoothPlastic
        part.Color = ColMidGray
        part.Transparency = 1
        part.Parent = workspace
        local outline = Instance.new("SelectionBox")
        outline.Name = name .. "Outline"
        outline.LineThickness = 0.025
        outline.SurfaceTransparency = 1
        outline.Color3 = ColMidGray
        outline.Transparency = 0.15
        outline.Parent = workspace
        return part, outline
    end
local BallReachPart = makeHitPart("WyseBallReach")
local BallVisualizerPart, BallVisualizerOutline = makeVisual("WyseBallVisualizer")
-- Toca a bola com o corpo todo quando ela está dentro da hitbox (um loop por hitbox)
local function updateReachPart(part, busyKey, center, box, char, root)
        if not center then
            part.Size = Vector3.new(0, 0, 0)
            part.CFrame = HIDDEN_CF
            _G[busyKey] = false
            return
        end
        part.Size = box
        part.CFrame = center
        if _G[busyKey] then
            return
        end
        _G[busyKey] = true
        task.spawn(function()
            pcall(function()
                local params = OverlapParams.new()
                params.FilterType = Enum.RaycastFilterType.Include
                params.FilterDescendantsInstances = getBalls()
                local hits = workspace:GetPartsInPart(part, params)
                if #hits > 0 then
                    table.sort(hits, function(x, y)
                        return (x.Position - root.Position).Magnitude < (y.Position - root.Position).Magnitude
                    end)
                    for _, bodyPart in pairs(char:GetChildren()) do
                        if bodyPart:IsA("BasePart") then
                            pcall(firetouchinterest, bodyPart, hits[1], 0)
                            pcall(firetouchinterest, bodyPart, hits[1], 1)
                        end
                    end
                end
            end)
            task.wait(0.05)
            _G[busyKey] = false
        end)
    end
local function updateVisual(part, outline, cfg, center, box)
        if not (cfg.Enabled and center) then
            part.Size = Vector3.new(0, 0, 0)
            part.CFrame = HIDDEN_CF
            part.Transparency = 1
            outline.Adornee = nil
            return
        end
        part.Size = box
        part.CFrame = center
        part.Color = cfg.Color
        local baseT = cfg.Transparency
        if cfg.Pulse then
            baseT = math.clamp(baseT + math.sin(os.clock() * 3) * 0.06, 0, 1)
        end
        local style = cfg.Style
        if style == "Contorno" then
            part.Material = Enum.Material.SmoothPlastic
            part.Transparency = 1
        elseif style == "Vidro (ForceField)" then
            part.Material = Enum.Material.ForceField
            part.Transparency = baseT
        else
            part.Material = Enum.Material.Neon
            part.Transparency = math.max(baseT, 0.45)
        end
        outline.Color3 = cfg.Color
        outline.Adornee = (style ~= "Vidro (ForceField)") and part or nil
    end
track(RunService.RenderStepped:Connect(function(p41_v1)
        local p41_v2, p41_v3, p41_v4, p41_v5, p41_v6, p41_v7, p41_v8, p41_v13, effReach, reachBox, reachCenter, ballCenter, ballBox
        p41_v2 = LocalPlayer.Character
        p41_v3 = p41_v2
        if p41_v3 then
            p41_v4 = p41_v2
            p41_v3 = p41_v2.FindFirstChildOfClass(p41_v4, "Humanoid")
        end
        p41_v4 = p41_v2 and (p41_v2:FindFirstChild("HumanoidRootPart"))
        p41_v6 = p41_v4 and p41_v3
        if not p41_v6 then
            do return end
        end
        p41_v5 = false
        for p41_v9, p41_v10 in ipairs({ "Shoot", "Kick", "Pass", "Long", "Tackle", "Dribble", "Save", "Clear", "GK" }) do
            if p41_v2:FindFirstChild(p41_v10) then
                p41_v5 = true
                do break end
            end
        end
        p41_v6 = reachConfig.Infinite or reachConfig.MasterToggle
        -- Reach normal (no corpo)
        reachCenter, reachBox = nil, nil
        if p41_v6 and p41_v5 then
            reachCenter = getReachCenter(p41_v4)
            reachBox = getReachBox(p41_v4.Position)
        end
        updateReachPart(ReachPart, "__Wyse_REACH_BUSY", reachCenter, reachBox, p41_v2, p41_v4)
        updateVisual(VisualizerPart, VisualizerOutline, visConfig, reachCenter, reachBox)
        -- Reach Ball (na bola), independente do Reach normal
        ballCenter, ballBox = nil, nil
        if ballReachConfig.MasterToggle and p41_v5 then
            ballCenter, ballBox = getBallReach(p41_v4)
        end
        updateReachPart(BallReachPart, "__Wyse_BALLREACH_BUSY", ballCenter, ballBox, p41_v2, p41_v4)
        updateVisual(BallVisualizerPart, BallVisualizerOutline, ballVisConfig, ballCenter, ballBox)
        p41_v3.JumpPower = moveConfig.jumpPower
        if p41_v3.UseJumpPower == false then
            p41_v3.UseJumpPower = true
        end
        p41_v7 = Toggles.CharSpeedToggle.Value and (Options.CharSpeed.Value > 0)
        if p41_v7 then
            p41_v7 = p41_v3.MoveDirection
            if p41_v7.Magnitude > 0 then
                p41_v8 = p41_v4.CFrame + ((p41_v7 * p41_v1) * Options.CharSpeed.Value)
                p41_v4.CFrame = CFrame.new(p41_v8.Position, p41_v8.Position + p41_v4.CFrame.LookVector)
            end
        end
        if moveConfig.flyEnabled then
            p41_v8 = ((enableNoFog()) and savedFogEnd) and savedFogStart
            if p41_v8 then
                p41_v8 = workspace.CurrentCamera
                if p41_v8 then
                    p41_v9 = Vector3.zero
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                        p41_v9 = p41_v9 + p41_v8.CFrame.LookVector
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                        p41_v9 = p41_v9 - p41_v8.CFrame.LookVector
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                        p41_v9 = p41_v9 - p41_v8.CFrame.RightVector
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                        p41_v9 = p41_v9 + p41_v8.CFrame.RightVector
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                        p41_v9 = p41_v9 + Vector3.new(0, 1, 0)
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                        p41_v9 = p41_v9 - Vector3.new(0, 1, 0)
                    end
                    if p41_v9.Magnitude > 0 then
                        p41_v9 = p41_v9.Unit * moveConfig.flySpeed
                    end
                    savedFogEnd.Velocity = p41_v9
                    savedFogStart.CFrame = p41_v8.CFrame
                end
            end
        else
            p41_v7 = savedFogEnd or savedFogStart
            if p41_v7 then
                disableNoFog()
            end
        end
        if moveConfig.noFog then
            pcall(function()
            Lighting.FogEnd = 1000000
            do return end
        end)
        end
        if playerEspEnabled then
            p41_v7 = false
            for p41_v11, p41_v12 in ipairs(Players:GetPlayers()) do
                p41_v13 = ((p41_v12 ~= LocalPlayer) and p41_v12.Character) and (not playerEspHighlights[p41_v12])
                if p41_v13 then
                    p41_v7 = true
                    do break end
                end
            end
            p41_v8 = p41_v7 or ((tick() % 1) < p41_v1)
            if p41_v8 then
                updatePlayerEsp()
            end
        end
        do return end
    end))
track(Players.PlayerAdded:Connect(function()
        if playerEspEnabled then
            task.wait(0.5)
            updatePlayerEsp()
        end
        do return end
    end))
track(Players.PlayerRemoving:Connect(function(p57_v1)
        local p57_v2
        p57_v2 = playerEspHighlights[p57_v1]
        if p57_v2 then
            pcall(function()
            p57_v2:Destroy()
            do return end
        end)
            playerEspHighlights[p57_v1] = nil
        end
        do return end
    end))
pcall(function()
        Library:Notify({ Title = "Wyse loaded", Description = "Version Number: 1.0.0 Freemium", Time = 10 })
        do return end
    end)
getgenv().wyse = { loaded = true }
_G.Wyse = { isTCS = IS_TCS, tcs = TCSModule, config = moveConfig, smooth = autoguardConfig, boosters = boosterState, setFrameUnlock = setFrameUnlock, unload = function()
        local p16_v1, p16_v2, p16_v5
        for p16_v4, p16_v5 in pairs(ballEspHighlights) do
            pcall(function()
            p16_v5:Destroy()
            do return end
        end)
        end
        for p16_v4 in pairs(ballTrails) do
            removeBallTrail(p16_v4)
        end
        for p16_v4, p16_v5 in pairs(playerEspHighlights) do
            pcall(function()
            p16_v5:Destroy()
            do return end
        end)
        end
        p16_v1 = pcall
        alive = false
        p16_v1(function()
            stopBallPredict()
            do return end
        end)
        p16_v1(function()
            stopBallCurve()
            do return end
        end)
        p16_v1(function()
            TCSModule.stop()
            do return end
        end)
        pcall(Skybox.restore)
        AutoLeg.enabled = false
        if AutoLeg.conn then
            pcall(function()
                AutoLeg.conn:Disconnect()
            end)
            AutoLeg.conn = nil
        end
        for _, c in ipairs(connections) do
            c:Disconnect()
        end
        table.clear(connections)
        pcall(function()
            Library:Unload()
        end)
        p16_v1(function()
            stopAutoguard()
            do return end
        end)
        p16_v1(function()
            ReachPart:Destroy()
            do return end
        end)
        p16_v1(function()
            VisualizerPart:Destroy()
            do return end
        end)
        p16_v1(function()
            VisualizerOutline:Destroy()
            BallReachPart:Destroy()
            BallVisualizerPart:Destroy()
            BallVisualizerOutline:Destroy()
            do return end
        end)
        p16_v1(function()
            disableNoFog()
            do return end
        end)
        getgenv().wyse = { loaded = false }
        print("[Wyse] Unloaded")
        do return end
    end }
do return end