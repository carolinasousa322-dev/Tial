--[[
    ╔══════════════════════════════════════════════╗
    ║  TIAL HUB  |  Blox Fruits  |  V1.0  |  2026  ║
    ╚══════════════════════════════════════════════╝

    - Interface de DEMONSTRAÇÃO (todas as funções são simuladas/visuais).
    - Sem sistema de Key.
    - Sem IDs de assets (nenhum rbxassetid): tudo é desenhado com Frames/Texto,
      então não existe risco de "erro de ID".
    - Nada aqui afeta outros jogadores.
    - Otimizado: 1 conexão Heartbeat (30 Hz) para a borda, loops só rodam
      enquanto o recurso simulado está ativo, tudo é limpo ao fechar.

    Atalho PC: RightControl abre/minimiza o hub.
]]

--==================================================================
-- 1) SERVIÇOS
--==================================================================
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return end

--==================================================================
-- 2) CONFIGURAÇÃO GERAL
--==================================================================
local HUB = {
    Name    = "Tial Hub",
    Game    = "Blox Fruits",
    Version = "V1.0",
    Year    = "2026",
}

-- Recursos bloqueados até 2027. Tabela congelada: não há botão nem
-- função no código que altere isso (somente uma nova versão do script).
local FeatureLocks = {
    VisualAdmin    = true,
    ChristmasEvent = true,
}
FeatureLocks = (table.freeze or function(t) return t end)(FeatureLocks)

local Colors = {
    Bg       = Color3.fromRGB(8, 8, 10),
    Top      = Color3.fromRGB(14, 14, 18),
    Panel    = Color3.fromRGB(16, 16, 20),
    Row      = Color3.fromRGB(24, 24, 30),
    RowHover = Color3.fromRGB(36, 36, 44),
    Off      = Color3.fromRGB(60, 60, 70),
    Text     = Color3.fromRGB(240, 240, 245),
    Sub      = Color3.fromRGB(150, 150, 165),
    Good     = Color3.fromRGB(70, 220, 120),
    Bad      = Color3.fromRGB(255, 70, 70),
    Dark     = Color3.fromRGB(10, 10, 12),
}

-- Gera uma sequência de cor "brilho" a partir de uma cor de destaque
local function accentSequence(a)
    local light = a:Lerp(Color3.new(1, 1, 1), 0.55)
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, a),
        ColorSequenceKeypoint.new(0.5, light),
        ColorSequenceKeypoint.new(1, a),
    })
end

local Themes = {
    {
        name = "Black Rainbow",
        accent = Color3.fromRGB(0, 200, 255),
        sequence = ColorSequence.new({
            ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
            ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
            ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
            ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
            ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 80, 255)),
            ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
            ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
        }),
    },
    { name = "Neon Blue",   accent = Color3.fromRGB(0, 150, 255),  sequence = accentSequence(Color3.fromRGB(0, 150, 255)) },
    { name = "Neon Purple", accent = Color3.fromRGB(170, 90, 255), sequence = accentSequence(Color3.fromRGB(170, 90, 255)) },
    { name = "Neon Green",  accent = Color3.fromRGB(60, 230, 120), sequence = accentSequence(Color3.fromRGB(60, 230, 120)) },
    { name = "Neon Red",    accent = Color3.fromRGB(255, 70, 90),  sequence = accentSequence(Color3.fromRGB(255, 70, 90)) },
}

local State = {
    alive          = true,  -- false depois de fechar (para os loops)
    themeIndex     = 1,
    animSpeed      = 1,     -- 0.25x a 2x
    borderAnimated = true,
}

--==================================================================
-- 3) UTILITÁRIOS
--==================================================================
local connections = {}
local function track(conn)
    connections[#connections + 1] = conn
    return conn
end

-- Cria uma Instance já com propriedades e filhos (Parent é aplicado por último)
local function new(className, props, children)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        if k ~= "Parent" then inst[k] = v end
    end
    for _, child in ipairs(children or {}) do
        child.Parent = inst
    end
    if props and props.Parent then inst.Parent = props.Parent end
    return inst
end

local function corner(r)
    return new("UICorner", { CornerRadius = UDim.new(0, r or 8) })
end

-- Tween respeitando a velocidade de animação escolhida
local function tween(obj, props, time, style, dir)
    local t = (time or 0.2) / math.max(State.animSpeed, 0.25)
    local tw = TweenService:Create(obj, TweenInfo.new(
        t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

-- Ordem automática dos elementos dentro de um container
local function nextOrder(parent)
    local n = (parent:GetAttribute("_order") or 0) + 1
    parent:SetAttribute("_order", n)
    return n
end

-- Sobe na hierarquia até achar o ScrollingFrame (usado pelo slider)
local function getScroller(inst)
    local p = inst.Parent
    while p do
        if p:IsA("ScrollingFrame") then return p end
        p = p.Parent
    end
    return nil
end

--==================================================================
-- 4) SISTEMA DE TEMA E BORDA ARCO-ÍRIS
--==================================================================
local gradients = {}       -- todos os UIGradient animados
local themeListeners = {}  -- funções chamadas quando o tema muda

local function currentTheme() return Themes[State.themeIndex] end

local function onTheme(fn)
    themeListeners[#themeListeners + 1] = fn
    fn(currentTheme())
end

local function applyTheme(index)
    State.themeIndex = index
    local theme = currentTheme()
    for _, g in ipairs(gradients) do g.Color = theme.sequence end
    for _, fn in ipairs(themeListeners) do fn(theme) end
end

-- Borda brilhante (UIStroke + UIGradient) animada
local function addGlowStroke(parent, thickness)
    local stroke = new("UIStroke", {
        Thickness = thickness or 2,
        Color = Color3.new(1, 1, 1),
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = parent,
    })
    local grad = new("UIGradient", { Color = currentTheme().sequence, Parent = stroke })
    gradients[#gradients + 1] = grad
    return stroke
end

-- Uma única conexão, 30 Hz, só gira os gradientes
do
    local rotation, acc = 0, 0
    track(RunService.Heartbeat:Connect(function(dt)
        if not State.borderAnimated then return end
        acc += dt
        if acc < 1 / 30 then return end
        rotation = (rotation + acc * 60 * State.animSpeed) % 360
        acc = 0
        for _, g in ipairs(gradients) do g.Rotation = rotation end
    end))
end

--==================================================================
-- 5) JANELA PRINCIPAL
--==================================================================
local gui = new("ScreenGui", {
    Name = "TialHub",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
    DisplayOrder = 999,
})

local camera = workspace.CurrentCamera
local compact = camera and camera.ViewportSize.X < 560
local SIDEBAR_W = compact and 96 or 120

local main = new("Frame", {
    Name = "Main",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(0.9, 0.82),
    BackgroundColor3 = Colors.Bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Parent = gui,
}, {
    corner(10),
    new("UISizeConstraint", { MinSize = Vector2.new(300, 210), MaxSize = Vector2.new(620, 400) }),
})
addGlowStroke(main, 2)
local mainScale = new("UIScale", { Scale = 0.9, Parent = main })

-- Barra superior (arrastável)
local topBar = new("Frame", {
    Name = "TopBar",
    Size = UDim2.new(1, 0, 0, 34),
    BackgroundColor3 = Colors.Top,
    BorderSizePixel = 0,
    Active = true,
    Parent = main,
})

local titleLabel = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 12, 0, 0),
    Size = UDim2.new(1, -100, 1, 0),
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    RichText = true,
    Text = 'TIAL HUB  <font color="#8a8a99" size="11">Blox Fruits</font>',
    TextXAlignment = Enum.TextXAlignment.Left,
    Parent = topBar,
})
onTheme(function(t) titleLabel.TextColor3 = t.accent end)

-- Botões do cantinho: "-" minimizar e "×" fechar
local function makeTopButton(text, xOffset)
    local b = new("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, xOffset, 0.5, 0),
        Size = UDim2.fromOffset(30, 24),
        BackgroundColor3 = Colors.Row,
        AutoButtonColor = false,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 18,
        Text = text,
        TextColor3 = Colors.Text,
        Parent = topBar,
    }, { corner(6) })
    return b
end

local minBtn   = makeTopButton("-", -42)
local closeBtn = makeTopButton("×", -8)

closeBtn.MouseEnter:Connect(function() tween(closeBtn, { BackgroundColor3 = Colors.Bad }, 0.15) end)
closeBtn.MouseLeave:Connect(function() tween(closeBtn, { BackgroundColor3 = Colors.Row }, 0.15) end)
minBtn.MouseEnter:Connect(function() tween(minBtn, { BackgroundColor3 = Colors.RowHover }, 0.15) end)
minBtn.MouseLeave:Connect(function() tween(minBtn, { BackgroundColor3 = Colors.Row }, 0.15) end)

-- Botão flutuante "Abrir" (aparece quando minimizado)
local bubble = new("TextLabel", {
    Name = "Bubble",
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 50),
    Size = UDim2.fromOffset(132, 30),
    BackgroundColor3 = Colors.Bg,
    BorderSizePixel = 0,
    Active = true,
    Visible = false,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    Text = "Abrir Tial Hub",
    Parent = gui,
}, { corner(15) })
addGlowStroke(bubble, 2)
onTheme(function(t) bubble.TextColor3 = t.accent end)

-- Abrir / minimizar / fechar
local isOpen = true

local function setOpen(open)
    if isOpen == open or not State.alive then return end
    isOpen = open
    if open then
        bubble.Visible = false
        main.Visible = true
        mainScale.Scale = 0.9
        tween(mainScale, { Scale = 1 }, 0.2, Enum.EasingStyle.Back)
    else
        local tw = tween(mainScale, { Scale = 0.9 }, 0.15)
        tw.Completed:Connect(function()
            if not isOpen and State.alive then
                main.Visible = false
                bubble.Visible = true
            end
        end)
    end
end

local function closeHub()
    if not State.alive then return end
    State.alive = false -- encerra todos os loops simulados
    tween(mainScale, { Scale = 0.85 }, 0.15)
    bubble.Visible = false
    task.delay(0.2, function()
        for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
        table.clear(connections)
        table.clear(gradients)
        table.clear(themeListeners)
        gui:Destroy()
    end)
end

minBtn.MouseButton1Click:Connect(function() setOpen(false) end)
closeBtn.MouseButton1Click:Connect(closeHub)

--==================================================================
-- 6) ARRASTAR (janela e bolha) + INPUT GLOBAL (único para tudo)
--==================================================================
local activeDrag   -- { target, startInput, startPos, moved, onTap }
local activeSlider -- { update, release }

local function makeDraggable(handle, target, onTap)
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            activeDrag = {
                target = target, startInput = input.Position,
                startPos = target.Position, moved = false, onTap = onTap,
            }
        end
    end)
end

makeDraggable(topBar, main)
makeDraggable(bubble, bubble, function() setOpen(true) end)

track(UserInputService.InputChanged:Connect(function(input)
    local t = input.UserInputType
    if t ~= Enum.UserInputType.MouseMovement and t ~= Enum.UserInputType.Touch then return end
    if activeSlider then
        activeSlider.update(input.Position.X)
    elseif activeDrag then
        local d = input.Position - activeDrag.startInput
        if d.Magnitude > 6 then activeDrag.moved = true end
        local sp = activeDrag.startPos
        activeDrag.target.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
    end
end))

track(UserInputService.InputEnded:Connect(function(input)
    local t = input.UserInputType
    if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
    if activeSlider then
        activeSlider.release()
        activeSlider = nil
    end
    if activeDrag then
        local d = activeDrag
        activeDrag = nil
        if d.onTap and not d.moved then d.onTap() end
    end
end))

-- Atalho de teclado (PC)
track(UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightControl then setOpen(not isOpen) end
end))

--==================================================================
-- 7) COMPONENTES DE UI
--==================================================================
local function makeRow(parent, height)
    return new("Frame", {
        Size = UDim2.new(1, -6, 0, height),
        BackgroundColor3 = Colors.Row,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(parent),
        Parent = parent,
    }, { corner(8) })
end

local function section(parent, text)
    local l = new("TextLabel", {
        Size = UDim2.new(1, -6, 0, 22),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        Text = text,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = nextOrder(parent),
        Parent = parent,
    }, { new("UIPadding", { PaddingLeft = UDim.new(0, 4) }) })
    onTheme(function(t) l.TextColor3 = t.accent end)
    return l
end

-- Cartão de texto (altura automática). Retorna o TextLabel para atualizar depois.
local function makeInfo(parent, text, color)
    local row = new("Frame", {
        Size = UDim2.new(1, -6, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Colors.Row,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(parent),
        Parent = parent,
    }, { corner(8), new("UIPadding", {
        PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
    }) })
    return new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextWrapped = true,
        Text = text,
        TextColor3 = color or Colors.Sub,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        Parent = row,
    })
end

local function makeKV(parent, key, value)
    local row = makeRow(parent, 34)
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 0),
        Size = UDim2.new(0.4, 0, 1, 0), Font = Enum.Font.GothamMedium, TextSize = 13,
        Text = key, TextColor3 = Colors.Sub, TextXAlignment = Enum.TextXAlignment.Left, Parent = row,
    })
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0.4, 0, 0, 0),
        Size = UDim2.new(0.6, -12, 1, 0), Font = Enum.Font.GothamBold, TextSize = 13,
        Text = value, TextColor3 = Colors.Text, TextXAlignment = Enum.TextXAlignment.Right, Parent = row,
    })
end

local function makeToggle(parent, text, default, callback)
    local row = makeRow(parent, 34)
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 0),
        Size = UDim2.new(1, -74, 1, 0), Font = Enum.Font.GothamMedium, TextSize = 13,
        Text = text, TextColor3 = Colors.Text, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
    })
    local track_ = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.fromOffset(42, 20), BackgroundColor3 = Colors.Off,
        BorderSizePixel = 0, Parent = row,
    }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0),
        Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, Parent = track_,
    }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    local btn = new("TextButton", {
        BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", Parent = row,
    })

    local state = default and true or false
    local function render(animate)
        local pos = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
        local col = state and currentTheme().accent or Colors.Off
        if animate then
            tween(knob, { Position = pos }, 0.15)
            tween(track_, { BackgroundColor3 = col }, 0.15)
        else
            knob.Position = pos
            track_.BackgroundColor3 = col
        end
    end
    local function setState(v, silent)
        state = v and true or false
        render(true)
        if callback and not silent then task.spawn(callback, state) end
    end
    onTheme(function() render(false) end)
    btn.MouseButton1Click:Connect(function() setState(not state) end)
    return { Set = setState, Get = function() return state end }
end

local function makeButton(parent, text, callback)
    local btn = new("TextButton", {
        Size = UDim2.new(1, -6, 0, 34),
        BackgroundColor3 = Colors.Row,
        AutoButtonColor = false,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        Text = text,
        TextColor3 = Colors.Text,
        LayoutOrder = nextOrder(parent),
        Parent = parent,
    }, { corner(8) })
    local stroke = new("UIStroke", { Thickness = 1, Parent = btn })
    onTheme(function(t) stroke.Color = t.accent end)
    btn.MouseEnter:Connect(function() tween(btn, { BackgroundColor3 = Colors.RowHover }, 0.12) end)
    btn.MouseLeave:Connect(function() tween(btn, { BackgroundColor3 = Colors.Row }, 0.12) end)
    btn.MouseButton1Click:Connect(function() if callback then task.spawn(callback) end end)
    return btn
end

-- Seletor por toque: cada clique avança para a próxima opção (ótimo no celular)
local function makeSelector(parent, label, options, default, callback)
    local index = default or 1
    local btn = new("TextButton", {
        Size = UDim2.new(1, -6, 0, 34),
        BackgroundColor3 = Colors.Row,
        AutoButtonColor = false,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = Colors.Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = nextOrder(parent),
        Text = "",
        Parent = parent,
    }, { corner(8), new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }) })
    local arrow = new("TextLabel", {
        BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(16, 20),
        Font = Enum.Font.GothamBold, TextSize = 14, Text = ">", Parent = btn,
    })
    onTheme(function(t) arrow.TextColor3 = t.accent end)

    local function render() btn.Text = label .. ":  " .. options[index] end
    local function setIndex(i, silent)
        index = i
        render()
        if callback and not silent then task.spawn(callback, index, options[index]) end
    end
    btn.MouseButton1Click:Connect(function() setIndex(index % #options + 1) end)
    render()
    return { Set = setIndex, Get = function() return index end }
end

local function makeSlider(parent, label, minV, maxV, default, step, suffix, callback)
    local row = makeRow(parent, 48)
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 2),
        Size = UDim2.new(0.6, 0, 0, 24), Font = Enum.Font.GothamMedium, TextSize = 13,
        Text = label, TextColor3 = Colors.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = row,
    })
    local valueLabel = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0.6, 0, 0, 2),
        Size = UDim2.new(0.4, -12, 0, 24), Font = Enum.Font.GothamBold, TextSize = 13,
        Text = "", TextXAlignment = Enum.TextXAlignment.Right, Parent = row,
    })
    local bar = new("Frame", {
        Position = UDim2.new(0, 12, 0, 34), Size = UDim2.new(1, -24, 0, 6),
        BackgroundColor3 = Colors.Off, BorderSizePixel = 0, Parent = row,
    }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    local fill = new("Frame", {
        Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, Parent = bar,
    }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, Parent = bar,
    }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    local hit = new("TextButton", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 22),
        Size = UDim2.new(1, 0, 0, 26), Text = "", Parent = row,
    })

    local value = default
    local function render()
        local a = (value - minV) / (maxV - minV)
        fill.Size = UDim2.new(a, 0, 1, 0)
        knob.Position = UDim2.new(a, 0, 0.5, 0)
        if step < 1 then
            valueLabel.Text = string.format("%.2f%s", value, suffix)
        else
            valueLabel.Text = string.format("%d%s", math.floor(value + 0.5), suffix)
        end
    end
    local function setValue(v, silent)
        v = math.clamp(v, minV, maxV)
        v = math.floor(v / step + 0.5) * step
        if v == value and not silent then return end
        value = v
        render()
        if callback and not silent then callback(value) end
    end
    local function fromX(x)
        local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        setValue(minV + a * (maxV - minV))
    end

    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            local scroller = getScroller(hit)
            if scroller then scroller.ScrollingEnabled = false end -- evita rolar a página junto
            activeSlider = {
                update = fromX,
                release = function() if scroller then scroller.ScrollingEnabled = true end end,
            }
            fromX(input.Position.X)
        end
    end)

    onTheme(function(t)
        fill.BackgroundColor3 = t.accent
        valueLabel.TextColor3 = t.accent
    end)
    render()
    return { Set = setValue, Get = function() return value end }
end

local function makeProgress(parent, label)
    local row = makeRow(parent, 46)
    local text = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.new(0, 12, 0, 2),
        Size = UDim2.new(1, -24, 0, 24), Font = Enum.Font.GothamMedium, TextSize = 13,
        Text = label, TextColor3 = Colors.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = row,
    })
    local bar = new("Frame", {
        Position = UDim2.new(0, 12, 0, 32), Size = UDim2.new(1, -24, 0, 8),
        BackgroundColor3 = Colors.Off, BorderSizePixel = 0, Parent = row,
    }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    local fill = new("Frame", {
        Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, Parent = bar,
    }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    onTheme(function(t) fill.BackgroundColor3 = t.accent end)
    return function(alpha, newText)
        tween(fill, { Size = UDim2.new(math.clamp(alpha, 0, 1), 0, 1, 0) }, 0.4)
        if newText then text.Text = newText end
    end
end

-- Linha de chips. mode = "single" (abas) ou "multi" (liga/desliga cada um)
local function makeChips(parent, labels, mode, default, callback)
    local n = #labels
    local row = new("Frame", {
        Size = UDim2.new(1, -6, 0, 30), BackgroundTransparency = 1,
        LayoutOrder = nextOrder(parent), Parent = parent,
    }, { new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
    }) })

    local chips, selected = {}, {}
    if mode == "single" then selected[default or 1] = true end

    local function refresh()
        local acc = currentTheme().accent
        for i, chip in ipairs(chips) do
            local on = selected[i]
            chip.BackgroundColor3 = on and acc or Colors.Row
            chip.TextColor3 = on and Colors.Dark or Colors.Text
        end
    end

    for i, text in ipairs(labels) do
        chips[i] = new("TextButton", {
            Size = UDim2.new(1 / n, -((n - 1) * 6) / n, 1, 0),
            BackgroundColor3 = Colors.Row, AutoButtonColor = false, BorderSizePixel = 0,
            Font = Enum.Font.GothamBold, TextScaled = true, Text = text,
            TextColor3 = Colors.Text, LayoutOrder = i, Parent = row,
        }, {
            corner(8),
            new("UITextSizeConstraint", { MaxTextSize = 12, MinTextSize = 8 }),
            new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }),
        })
        chips[i].MouseButton1Click:Connect(function()
            if mode == "single" then
                selected = { [i] = true }
            else
                selected[i] = not selected[i]
            end
            refresh()
            if callback then task.spawn(callback, i, selected[i] and true or false) end
        end)
    end
    onTheme(refresh)
    return row
end

--==================================================================
-- 8) ABAS (sidebar + páginas)
--==================================================================
local body = new("Frame", {
    Position = UDim2.new(0, 0, 0, 34), Size = UDim2.new(1, 0, 1, -34),
    BackgroundTransparency = 1, Parent = main,
})

local sidebar = new("ScrollingFrame", {
    Position = UDim2.new(0, 6, 0, 6), Size = UDim2.new(0, SIDEBAR_W, 1, -12),
    BackgroundColor3 = Colors.Panel, BorderSizePixel = 0,
    ScrollBarThickness = 0, CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = body,
}, {
    corner(8),
    new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
    new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4),
        PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }),
})

local content = new("Frame", {
    Position = UDim2.new(0, SIDEBAR_W + 12, 0, 6),
    Size = UDim2.new(1, -(SIDEBAR_W + 18), 1, -12),
    BackgroundTransparency = 1, ClipsDescendants = true, Parent = body,
})

local tabs, tabOrder, currentTab = {}, {}, nil

local function refreshTabs()
    local acc = currentTheme().accent
    for _, name in ipairs(tabOrder) do
        local t = tabs[name]
        local active = (name == currentTab)
        t.button.BackgroundColor3 = active and Colors.RowHover or Colors.Row
        t.button.TextColor3 = active and acc or Colors.Text
        t.bar.Visible = active
        t.bar.BackgroundColor3 = acc
    end
end
onTheme(refreshTabs)

local function selectTab(name)
    currentTab = name
    for n, t in pairs(tabs) do t.page.Visible = (n == name) end
    refreshTabs()
end

local function createTab(name, locked)
    local button = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = Colors.Row, AutoButtonColor = false,
        BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 12, TextWrapped = true,
        Text = name, TextColor3 = Colors.Text, TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = #tabOrder + 1, Parent = sidebar,
    }, { corner(6), new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 14) }) })

    local bar = new("Frame", {
        Position = UDim2.new(0, -7, 0.5, -9), Size = UDim2.fromOffset(3, 18),
        BorderSizePixel = 0, Visible = false, Parent = button,
    }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })

    if locked then -- pontinho vermelho = bloqueado
        new("Frame", {
            AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 10, 0.5, 0),
            Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Colors.Bad, BorderSizePixel = 0, Parent = button,
        }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    end

    local page = new("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false, Parent = content,
    }, {
        new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
        new("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }),
    })

    tabs[name] = { button = button, bar = bar, page = page }
    tabOrder[#tabOrder + 1] = name
    button.MouseButton1Click:Connect(function() selectTab(name) end)
    return page
end

--------------------------------------------------------------------
-- 8.1) SETTINGS
--------------------------------------------------------------------
local pSettings = createTab("Settings")
section(pSettings, "INTERFACE")

local themeSelector = makeSelector(pSettings, "Theme",
    { Themes[1].name, Themes[2].name, Themes[3].name, Themes[4].name, Themes[5].name },
    1, function(i) applyTheme(i) end)

local speedSlider = makeSlider(pSettings, "Animation Speed", 0.25, 2, 1, 0.25, "x",
    function(v) State.animSpeed = v end)

local borderToggle = makeToggle(pSettings, "Animated Border", true, function(on)
    State.borderAnimated = on
    if not on then for _, g in ipairs(gradients) do g.Rotation = 0 end end
end)

section(pSettings, "WINDOW")
makeButton(pSettings, "Minimize  ( - )", function() setOpen(false) end)
makeButton(pSettings, "Close Hub  ( × )", closeHub)
makeButton(pSettings, "Reset Settings", function()
    themeSelector.Set(1)
    speedSlider.Set(1)
    borderToggle.Set(true)
end)
makeInfo(pSettings, "PC: press RightControl to open/minimize.\nMobile: tap the \"Abrir Tial Hub\" button after minimizing.")

--------------------------------------------------------------------
-- 8.2) AUTO FARM (simulado)
--------------------------------------------------------------------
local pFarm = createTab("Auto Farm")
section(pFarm, "AUTO FARM  (DEMO)")

local statusRow = makeRow(pFarm, 40)
local dot = new("Frame", {
    AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0),
    Size = UDim2.fromOffset(12, 12), BackgroundColor3 = Colors.Bad, BorderSizePixel = 0, Parent = statusRow,
}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
local statusLabel = new("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.new(0, 34, 0, 0), Size = UDim2.new(1, -44, 1, 0),
    Font = Enum.Font.GothamBold, TextSize = 13, Text = "STATUS: IDLE",
    TextColor3 = Colors.Bad, TextXAlignment = Enum.TextXAlignment.Left, Parent = statusRow,
})

local farm = { token = 0, seconds = 0, kills = 0, beli = 0 }
local statsLabel = makeInfo(pFarm, "", Colors.Text)
local pulse -- tween do indicador

local function updateStats()
    statsLabel.Text = string.format("Time: %02d:%02d   Kills: %d   Beli: %d\n(simulated values)",
        farm.seconds // 60, farm.seconds % 60, farm.kills, farm.beli)
end
updateStats()

local function setFarm(on)
    farm.token += 1 -- invalida qualquer loop anterior
    local myToken = farm.token
    if pulse then pulse:Cancel() pulse = nil end
    dot.BackgroundTransparency = 0
    if on then
        dot.BackgroundColor3 = Colors.Good
        statusLabel.Text = "STATUS: RUNNING (SIMULATED)"
        statusLabel.TextColor3 = Colors.Good
        pulse = TweenService:Create(dot,
            TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
            { BackgroundTransparency = 0.75 })
        pulse:Play()
        task.spawn(function()
            while State.alive and farm.token == myToken do
                task.wait(1)
                if not (State.alive and farm.token == myToken) then break end
                farm.seconds += 1
                farm.kills += math.random(1, 3)
                farm.beli += math.random(80, 240)
                updateStats()
            end
        end)
    else
        dot.BackgroundColor3 = Colors.Bad
        statusLabel.Text = "STATUS: IDLE"
        statusLabel.TextColor3 = Colors.Bad
    end
end

local farmToggle = makeToggle(pFarm, "Enable Auto Farm", false, setFarm)
makeSelector(pFarm, "Farm Mode", { "Level", "Mastery", "Bosses", "Materials" }, 1)
makeSelector(pFarm, "Quest", { "Auto Select", "Manual" }, 1)
makeSlider(pFarm, "Farm Distance", 5, 50, 20, 1, " studs")
makeToggle(pFarm, "Auto Quest", true)
makeToggle(pFarm, "Auto Attack", true)
makeToggle(pFarm, "Safe Mode", true)
makeButton(pFarm, "Reset Stats", function()
    farm.seconds, farm.kills, farm.beli = 0, 0, 0
    updateStats()
end)

--------------------------------------------------------------------
-- 8.3) FARM EXTRA
--------------------------------------------------------------------
local pExtra = createTab("Farm Extra")
section(pExtra, "COLLECTION")
makeToggle(pExtra, "Auto Collect Chests", false)
makeToggle(pExtra, "Auto Collect Berries", false)
makeToggle(pExtra, "Auto Collect Drops", false)

section(pExtra, "COMBAT")
makeToggle(pExtra, "Auto Haki", false)
makeToggle(pExtra, "Auto Use Skills", false)
makeChips(pExtra, { "Z", "X", "C", "V" }, "multi")

section(pExtra, "UTILITY")
makeToggle(pExtra, "Anti-AFK (visual)", true)
makeToggle(pExtra, "FPS Booster (visual)", false)
makeToggle(pExtra, "Show Notifications", true)
makeInfo(pExtra, "All options on this page are visual demonstrations only.")

--------------------------------------------------------------------
-- 8.4) DUNGEON AND FRUITS
--------------------------------------------------------------------
local pDF = createTab("Dungeon And Fruits")

local dfContainers = {}
local function makeContainer(order)
    return new("Frame", {
        Size = UDim2.new(1, 6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = order, Visible = false, Parent = pDF,
    }, { new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
end

makeChips(pDF, { "Dungeon", "Fruits" }, "single", 1, function(i)
    for idx, c in ipairs(dfContainers) do c.Visible = (idx == i) end
end)
dfContainers[1] = makeContainer(2)
dfContainers[2] = makeContainer(3)
dfContainers[1].Visible = true

-- Dungeon ---------------------------------------------------------
do
    local c = dfContainers[1]
    local raidNames = { "Flame", "Ice", "Quake", "Light", "Dark", "Spider", "Rumble", "Magma", "Buddha", "Sand", "Phoenix", "Dough" }
    local selectedRaid = 1
    local raid = { token = 0 }

    section(c, "DUNGEON MENU  (DEMO)")
    local infoLabel = makeInfo(c, "", Colors.Sub)
    local function renderInfo()
        infoLabel.Text = string.format("Selected raid: %s\nIslands: 5   |   Demo data only", raidNames[selectedRaid])
    end
    renderInfo()

    makeSelector(c, "Raid", raidNames, 1, function(i) selectedRaid = i renderInfo() end)
    local setProgress = makeProgress(c, "Raid progress: waiting")

    local function raidLoop(myToken)
        while State.alive and raid.token == myToken do
            for i = 1, 5 do
                if not (State.alive and raid.token == myToken) then return end
                setProgress(i / 5, string.format("Raid progress: island %d/5", i))
                task.wait(2)
            end
            if not (State.alive and raid.token == myToken) then return end
            setProgress(1, "Raid complete (demo)")
            task.wait(1.5)
            setProgress(0, "Raid progress: restarting")
            task.wait(1)
        end
    end

    makeToggle(c, "Auto Start Raid", false, function(on)
        raid.token += 1
        local myToken = raid.token
        if on then
            task.spawn(raidLoop, myToken)
        else
            setProgress(0, "Raid progress: waiting")
        end
    end)
    makeToggle(c, "Auto Next Island", true)
    makeToggle(c, "Kill Aura (visual only)", false)
end

-- Fruits ----------------------------------------------------------
do
    local c = dfContainers[2]
    local rarities = {
        { name = "Common",    color = Color3.fromRGB(190, 190, 190),
          fruits = { "Rocket", "Spin", "Blade", "Spring", "Bomb", "Smoke", "Spike" } },
        { name = "Uncommon",  color = Color3.fromRGB(80, 160, 255),
          fruits = { "Flame", "Ice", "Sand", "Dark", "Eagle", "Diamond" } },
        { name = "Rare",      color = Color3.fromRGB(170, 100, 255),
          fruits = { "Light", "Rubber", "Ghost", "Magma" } },
        { name = "Legendary", color = Color3.fromRGB(255, 110, 190),
          fruits = { "Quake", "Buddha", "Love", "Spider", "Sound", "Phoenix", "Portal", "Rumble", "Pain", "Blizzard", "Gravity" } },
        { name = "Mythical",  color = Color3.fromRGB(255, 80, 80),
          fruits = { "Mammoth", "T-Rex", "Dough", "Shadow", "Venom", "Control", "Spirit", "Dragon", "Leopard", "Kitsune" } },
    }

    local list -- label da lista (criado logo abaixo)
    local function showRarity(i)
        local r = rarities[i]
        if not list then return end
        list.Text = string.format("%s (%d):\n%s", r.name, #r.fruits, table.concat(r.fruits, ", "))
        list.TextColor3 = r.color
    end

    section(c, "FRUITS MENU  (DEMO)")
    makeChips(c, { "Common", "Uncommon", "Rare", "Legendary", "Mythical" }, "single", 5, showRarity)
    list = makeInfo(c, "", rarities[5].color)
    showRarity(5)

    makeToggle(c, "Fruit Notifier (visual)", false)
    makeToggle(c, "Auto Store Fruit (visual)", false)
    makeInfo(c, "Reference list for demonstration. No real stock or sniping features.")
end

--------------------------------------------------------------------
-- 8.5) / 8.6) PÁGINAS BLOQUEADAS (Visual Admin e Christmas Event)
--------------------------------------------------------------------
local function buildLockedPage(page, title, bodyColor)
    local holder = new("Frame", {
        Size = UDim2.new(1, -6, 0, 250), BackgroundColor3 = Colors.Row, BorderSizePixel = 0,
        LayoutOrder = nextOrder(page), Parent = page,
    }, {
        corner(8),
        new("UIListLayout", {
            Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment = Enum.VerticalAlignment.Center,
        }),
    })

    -- Cadeado desenhado com Frames (sem assets/IDs)
    local lock = new("Frame", {
        Size = UDim2.fromOffset(56, 66), BackgroundTransparency = 1, LayoutOrder = 1, Parent = holder,
    })
    new("Frame", { -- argola
        AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0),
        Size = UDim2.fromOffset(32, 38), BackgroundTransparency = 1, ZIndex = 1, Parent = lock,
    }, {
        new("UICorner", { CornerRadius = UDim.new(0, 16) }),
        new("UIStroke", { Thickness = 5, Color = Color3.fromRGB(190, 190, 200) }),
    })
    local lockBody = new("Frame", { -- corpo
        AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0),
        Size = UDim2.fromOffset(56, 38), BackgroundColor3 = bodyColor,
        BorderSizePixel = 0, ZIndex = 2, Parent = lock,
    }, { corner(8) })
    new("Frame", { -- buraco da chave
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.42, 0),
        Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Colors.Dark, BorderSizePixel = 0, ZIndex = 3, Parent = lockBody,
    }, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.42, 0),
        Size = UDim2.fromOffset(4, 11), BackgroundColor3 = Colors.Dark, BorderSizePixel = 0, ZIndex = 3, Parent = lockBody,
    })

    local function label(text, size, color, font, order)
        return new("TextLabel", {
            Size = UDim2.new(1, -20, 0, size + 6), BackgroundTransparency = 1, Font = font,
            TextSize = size, Text = text, TextColor3 = color, TextWrapped = true,
            LayoutOrder = order, Parent = holder,
        })
    end
    label(title, 14, Colors.Sub, Enum.Font.GothamMedium, 2)
    label("STATUS: LOCKED", 17, Colors.Bad, Enum.Font.GothamBold, 3)
    label("Coming in 2027", 22, Colors.Text, Enum.Font.GothamBold, 4)
    local note = label("This feature is locked and cannot be unlocked early.", 11, Colors.Sub, Enum.Font.Gotham, 5)

    local lockedBtn = new("TextButton", {
        Size = UDim2.fromOffset(140, 30), BackgroundColor3 = Colors.Off, AutoButtonColor = false,
        BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, Text = "LOCKED",
        TextColor3 = Colors.Sub, LayoutOrder = 6, Parent = holder,
    }, { corner(8) })
    -- Botão apenas decorativo: não existe caminho no código que desbloqueie.
    lockedBtn.MouseButton1Click:Connect(function()
        note.Text = "Nice try! Unlock is scheduled for 2027."
        note.TextColor3 = Colors.Bad
        task.delay(2, function()
            if State.alive then
                note.Text = "This feature is locked and cannot be unlocked early."
                note.TextColor3 = Colors.Sub
            end
        end)
    end)
end

local pAdmin = createTab("Visual Admin", FeatureLocks.VisualAdmin)
buildLockedPage(pAdmin, "VISUAL ADMIN", Color3.fromRGB(240, 190, 60))

local pXmas = createTab("Christmas Event", FeatureLocks.ChristmasEvent)
buildLockedPage(pXmas, "CHRISTMAS EVENT", Color3.fromRGB(220, 50, 60))

--------------------------------------------------------------------
-- 8.7) CREDITS
--------------------------------------------------------------------
local pCredits = createTab("Credits")
local logo = new("TextLabel", {
    Size = UDim2.new(1, -6, 0, 54), BackgroundColor3 = Colors.Row, BorderSizePixel = 0,
    Font = Enum.Font.GothamBlack, TextSize = 28, Text = "TIAL HUB",
    TextColor3 = Color3.new(1, 1, 1), LayoutOrder = nextOrder(pCredits), Parent = pCredits,
}, { corner(8) })
do
    local g = new("UIGradient", { Color = currentTheme().sequence, Parent = logo })
    gradients[#gradients + 1] = g
end
makeKV(pCredits, "Hub", HUB.Name)
makeKV(pCredits, "Game", HUB.Game)
makeKV(pCredits, "Version", HUB.Version)
makeKV(pCredits, "Year", HUB.Year)
makeInfo(pCredits, "No key system. Demo interface only.")

--==================================================================
-- 9) INICIALIZAÇÃO
--==================================================================
-- Monta a GUI no melhor lugar disponível
local function mount()
    local ok = pcall(function()
        gui.Parent = (gethui and gethui()) or CoreGui
    end)
    if not ok or not gui.Parent then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
end

-- Remove instância antiga (evita GUI duplicada ao executar de novo)
for _, container in ipairs({ CoreGui, LocalPlayer:FindFirstChildOfClass("PlayerGui") }) do
    pcall(function()
        local old = container and container:FindFirstChild("TialHub")
        if old then old:Destroy() end
    end)
end
pcall(function()
    if gethui then
        local old = gethui():FindFirstChild("TialHub")
        if old then old:Destroy() end
    end
end)

applyTheme(1)
selectTab("Settings")
mount()
tween(mainScale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
