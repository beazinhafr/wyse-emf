-- loader.luau — Wyse (CBM + EMF Futsal) loader remoto
-- Gerado por build/make_loader.py a partir de build/loader.template.luau.
-- No executor, uma linha so:
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/<owner>/<repo>/main/loader.luau"))()
-- Ordem: raw.githubusercontent (sempre o commit atual) -> jsDelivr (CDN, pode cachear) -> wyse_emf.lua local (Workspace).

local REPO = "beazinhafr/wyse-emf"
local BRANCH = "main"

-- paleta e proporcoes tiradas do tema do Wyse (COL/L em wyse_cbm.lua)
local COL = {
    accent = Color3.fromRGB(0xF6, 0xC0, 0x6A),
    panel = Color3.fromRGB(0x16, 0x18, 0x1C),
    text = Color3.fromRGB(255, 255, 255),
    muted = Color3.fromRGB(0xA9, 0xAC, 0xB2),
    danger = Color3.fromRGB(0xFF, 0x8A, 0x7A),
    white = Color3.new(1, 1, 1),
}

local TONE = {
    load = COL.muted,
    ok = COL.accent,
    err = COL.danger,
}

-- toast unico no canto inferior: wordmark "Wyse" em accent (como o header) +
-- a linha de status no lugar do nome da aba; barra fina de progresso na base.
local function makeToast()
    local gui
    local ok, toast = pcall(function()
        local players = game:GetService("Players")
        local tweenService = game:GetService("TweenService")
        local host = (gethui and gethui()) or game:GetService("CoreGui")
        -- limpa toasts de tentativas anteriores que nao chegaram a fechar
        for _, old in ipairs(host:GetChildren()) do
            if old.Name == "WyseLoader" then
                pcall(function() old:Destroy() end)
            end
        end
        gui = Instance.new("ScreenGui")
        gui.Name = "WyseLoader"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        gui.DisplayOrder = 10000
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        local parentOk = pcall(function()
            gui.Parent = host
        end)
        if not parentOk or not gui.Parent then
            gui.Parent = players.LocalPlayer:WaitForChild("PlayerGui")
        end

        local panel = Instance.new("CanvasGroup")
        panel.Name = "Toast"
        panel.AnchorPoint = Vector2.new(0.5, 1)
        panel.Position = UDim2.new(0.5, 0, 1, -10)
        panel.Size = UDim2.fromOffset(300, 58)
        panel.BackgroundColor3 = COL.panel
        panel.BackgroundTransparency = 0.18
        panel.BorderSizePixel = 0
        panel.GroupTransparency = 1
        panel.ClipsDescendants = true
        panel.Parent = gui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 9)
        corner.Parent = panel

        local edge = Instance.new("UIStroke")
        edge.Color = COL.white
        edge.Transparency = 0.89
        edge.Thickness = 1
        edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        edge.Parent = panel

        local dot = Instance.new("Frame")
        dot.Name = "Dot"
        dot.Position = UDim2.fromOffset(14, 14)
        dot.Size = UDim2.fromOffset(8, 8)
        dot.BackgroundColor3 = COL.accent
        dot.BorderSizePixel = 0
        dot.Parent = panel
        local dotCorner = Instance.new("UICorner")
        dotCorner.CornerRadius = UDim.new(1, 0)
        dotCorner.Parent = dot

        local wordmark = Instance.new("TextLabel")
        wordmark.Name = "Wordmark"
        wordmark.BackgroundTransparency = 1
        wordmark.Position = UDim2.fromOffset(28, 8)
        wordmark.Size = UDim2.fromOffset(258, 22)
        wordmark.Font = Enum.Font.GothamBold
        wordmark.TextSize = 19
        wordmark.TextXAlignment = Enum.TextXAlignment.Left
        wordmark.RichText = true
        wordmark.Text = string.format('<font color="#%s">Wyse</font>', string.upper(COL.accent:ToHex()))
        wordmark.TextColor3 = COL.text
        wordmark.Parent = panel

        local status = Instance.new("TextLabel")
        status.Name = "Status"
        status.BackgroundTransparency = 1
        status.Position = UDim2.fromOffset(28, 31)
        status.Size = UDim2.fromOffset(258, 16)
        status.Font = Enum.Font.Gotham
        status.TextSize = 12
        status.TextXAlignment = Enum.TextXAlignment.Left
        status.TextTruncate = Enum.TextTruncate.AtEnd
        status.TextColor3 = COL.muted
        status.Text = "carregando..."
        status.Parent = panel

        local bar = Instance.new("Frame")
        bar.Name = "Progress"
        bar.AnchorPoint = Vector2.new(0, 1)
        bar.Position = UDim2.new(0, 0, 1, 0)
        bar.Size = UDim2.new(0, 0, 0, 2)
        bar.BackgroundColor3 = COL.accent
        bar.BorderSizePixel = 0
        bar.ZIndex = 3
        bar.Parent = panel

        tweenService:Create(panel, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            GroupTransparency = 0,
            Position = UDim2.new(0.5, 0, 1, -24),
        }):Play()

        local self = {}

        function self.status(text, tone)
            status.Text = text
            local c = TONE[tone or "load"] or COL.muted
            status.TextColor3 = c
            dot.BackgroundColor3 = c
        end

        function self.progress(alpha)
            tweenService:Create(bar, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = UDim2.new(math.clamp(alpha, 0, 1), 0, 0, 2),
            }):Play()
        end

        function self.close(delay)
            task.delay(delay, function()
                tweenService:Create(panel, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {
                    GroupTransparency = 1,
                    Position = UDim2.new(0.5, 0, 1, -10),
                }):Play()
                task.wait(0.35)
                if gui then
                    gui:Destroy()
                end
            end)
        end

        return self
    end)
    if ok then
        return toast
    end
    warn("[Wyse] toast falhou: " .. tostring(toast))
    if gui then
        pcall(function() gui:Destroy() end)
    end
    return {
        status = function() end,
        progress = function() end,
        close = function() end,
    }
end

local toast = makeToast()
toast.status("carregando build...", "load")
toast.progress(0.15)

local stamp = tostring(os.time())
-- Cada jogo tem build standalone (Wyse base + a aba do jogo): o loader escolhe pelo
-- GameId/PlaceId e cai no wyse_cbm.lua para jogo desconhecido.
local BUILD = "wyse_cbm.lua"
do
    local gid, pid = game.GameId, game.PlaceId
    if gid == 4743794878 or pid == 17028263624 then
        BUILD = "wyse_tcs.lua"
    elseif gid == 10774027564 or pid == 121477099199072 then
        BUILD = "wyse_emf.lua"
    elseif gid == 5449948450 then
        BUILD = "wyse_cbm.lua"
    end
end
-- raw primeiro: jsDelivr guarda cache de @branch por ate ~12 h e serviria build velho
-- logo depois de um push. jsDelivr fica de reserva para quando o raw estiver fora.
local candidates = {
    {
        label = "raw.githubusercontent",
        url = "https://raw.githubusercontent.com/" .. REPO .. "/" .. BRANCH .. "/dist/" .. BUILD .. "?t=" .. stamp,
    },
    {
        label = "jsDelivr",
        url = "https://cdn.jsdelivr.net/gh/" .. REPO .. "@" .. BRANCH .. "/dist/" .. BUILD .. "?t=" .. stamp,
    },
}

local function tryGet(url)
    local ok, body = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and type(body) == "string" and #body > 1000 then
        return body
    end
    return nil
end

local function tryCompile(src, name)
    if not src then
        return nil
    end
    local chunk, err = loadstring(src, name)
    if chunk then
        return chunk
    end
    warn("[Wyse] compile (" .. tostring(name) .. "): " .. tostring(err))
    return nil
end

local chunk, usedSource
for i, cand in ipairs(candidates) do
    toast.status("baixando build (" .. cand.label .. ")", "load")
    toast.progress(0.35 + 0.15 * i)
    local body = tryGet(cand.url)
    chunk = tryCompile(body, "=wyse")
    if chunk then
        usedSource = cand.label
        break
    end
end

if not chunk then
    toast.status("remoto falhou, usando " .. BUILD .. " local", "load")
    toast.progress(0.75)
    local ok, body = pcall(readfile, BUILD)
    if ok then
        chunk = tryCompile(body, "=wyse")
        if chunk then
            usedSource = "local (Workspace) " .. BUILD
            warn("[Wyse] remoto falhou; usando " .. BUILD .. " local (Workspace)")
        end
    end
end

if not chunk then
    toast.status("nenhum build encontrado (remoto nem local)", "err")
    toast.close(4)
    warn("[Wyse] loader: nenhum build encontrado (remoto nem local)")
    return
end

toast.status("iniciando Wyse", "load")
toast.progress(0.9)

local ok, e = pcall(chunk)
if ok then
    toast.status("menu carregado", "ok")
    toast.progress(1)
    toast.close(2.4)
    print("[Wyse] carregado (" .. tostring(usedSource) .. ")")
else
    toast.status("erro ao iniciar: " .. tostring(e), "err")
    toast.close(6)
    warn("[Wyse] runtime: " .. tostring(e))
end
