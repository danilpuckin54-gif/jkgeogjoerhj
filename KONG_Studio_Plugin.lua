-- KONG Studio Plugin
-- Install as a local Roblox Studio plugin. Uses a localhost bridge on port 8765.
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local StarterPlayer = game:GetService("StarterPlayer")
local ScriptEditorService = game:GetService("ScriptEditorService")

local BASE = "http://127.0.0.1:8765"
local toolbar = plugin:CreateToolbar("KONG AI")
local toggle = toolbar:CreateButton("KONG Bridge", "Connect KONG AI to this Studio session", "")
toggle.ClickableWhenViewportHidden = true

local widgetInfo = DockWidgetPluginGuiInfo.new(
    Enum.InitialDockState.Right, true, false, 320, 180, 260, 140
)
local widget = plugin:CreateDockWidgetPluginGui("KONGBridgeWidget", widgetInfo)
widget.Title = "KONG AI Bridge"

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, -20, 0, 70)
label.Position = UDim2.fromOffset(10, 10)
label.BackgroundTransparency = 1
label.TextWrapped = true
label.Text = "KONG Bridge: ожидаю локальный сервер..."
label.Parent = widget

local function report(result)
    pcall(function()
        HttpService:PostAsync(
            BASE .. "/api/result",
            HttpService:JSONEncode(result),
            Enum.HttpContentType.ApplicationJson
        )
    end)
    label.Text = tostring(result.message or result.status or "Команда обработана")
end

local function getParent(name)
    if name == "ServerScriptService" then return ServerScriptService end
    if name == "Workspace" then return Workspace end
    if name == "StarterPlayerScripts" then return StarterPlayer:WaitForChild("StarterPlayerScripts") end
    return ServerScriptService
end

local function createPart(command)
    local part = Instance.new("Part")
    part.Name = tostring(command.name or "KONG_Block")
    part.Size = Vector3.new(6, 1, 6)
    part.Position = Workspace:GetPivot().Position + Vector3.new(0, 5, 0)
    part.Anchored = true
    part.Material = Enum.Material.Neon
    part.Color = Color3.fromRGB(132, 88, 255)
    part.Parent = Workspace
    return "Создан блок " .. part.Name
end

local function createModel(command)
    local model = Instance.new("Model")
    model.Name = tostring(command.name or "KONG_Model")
    local basePart = Instance.new("Part")
    basePart.Name = "Base"
    basePart.Size = Vector3.new(8, 1, 8)
    basePart.Position = Workspace:GetPivot().Position + Vector3.new(0, 4, 0)
    basePart.Anchored = true
    basePart.Color = Color3.fromRGB(92, 65, 170)
    basePart.Parent = model

    local topPart = Instance.new("Part")
    topPart.Name = "Top"
    topPart.Size = Vector3.new(4, 4, 4)
    topPart.Position = basePart.Position + Vector3.new(0, 2.5, 0)
    topPart.Anchored = true
    topPart.Color = Color3.fromRGB(165, 130, 255)
    topPart.Parent = model
    model.PrimaryPart = basePart
    model.Parent = Workspace
    return "Создана модель " .. model.Name .. " из двух деталей"
end

local function insertScript(command)
    local scriptObject = Instance.new("Script")
    scriptObject.Name = tostring(command.name or "KONG_Script")
    scriptObject.Parent = getParent(command.parent)
    local source = tostring(command.source or "")
    local ok, err = pcall(function()
        ScriptEditorService:UpdateSourceAsync(scriptObject, function()
            return source
        end)
    end)
    if not ok then
        scriptObject:Destroy()
        error("Не удалось записать исходный код: " .. tostring(err))
    end
    return "Скрипт " .. scriptObject.Name .. " добавлен в " .. scriptObject.Parent:GetFullName()
end

local function process(command)
    if typeof(command) ~= "table" then return end
    local ok, message = pcall(function()
        if command.type == "create_part" then
            return createPart(command)
        elseif command.type == "create_model" then
            return createModel(command)
        elseif command.type == "insert_script" then
            return insertScript(command)
        else
            error("Неизвестная команда")
        end
    end)
    if ok then
        report({status = "success", message = message})
    else
        report({status = "error", message = tostring(message)})
    end
end

toggle.Click:Connect(function()
    widget.Enabled = not widget.Enabled
end)

task.spawn(function()
    while true do
        local ok, response = pcall(function()
            return HttpService:GetAsync(BASE .. "/api/next")
        end)
        if ok then
            local decodedOk, decoded = pcall(function()
                return HttpService:JSONDecode(response)
            end)
            if decodedOk and decoded and decoded.command then
                process(decoded.command)
            else
                label.Text = "Подключено к KONG Bridge. Ожидаю команды..."
            end
        else
            label.Text = "Нет связи с KONG Bridge. Запусти start_kong_bridge.bat и проверь HTTP Requests."
        end
        task.wait(2)
    end
end)
