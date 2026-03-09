local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local playerReputation = {}

-- ============================
--       FUNCIONES UTILS
-- ============================

local function Notify(msg, type)
    QBCore.Functions.Notify(msg, type or 'primary', 5000)
end

local function GetLevelInfo(rep)
    for _, level in pairs(Config.Levels) do
        if rep >= level.min and rep <= level.max then
            return level
        end
    end
    return Config.Levels[4] -- Neutral por defecto
end

local function GetProgressBar(rep, maxRep, minRep)
    local range = maxRep - minRep
    local normalized = (rep - minRep) / range
    local filled = math.floor(normalized * 20)
    local bar = ""
    for i = 1, 20 do
        if i <= filled then
            bar = bar .. "█"
        else
            bar = bar .. "░"
        end
    end
    return bar
end

-- ============================
--       CARGAR REPUTACIÓN
-- ============================

local function LoadReputation()
    QBCore.Functions.TriggerCallback('qb-reputation:server:getReputation', function(rep)
        if rep then
            playerReputation = rep
        end
    end)
end

-- ============================
--          EVENTOS
-- ============================

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
    LoadReputation()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    playerReputation = {}
end)

-- Actualización de reputación desde el servidor
RegisterNetEvent('qb-reputation:client:updateReputation', function(faction, newRep, change)
    playerReputation[faction] = newRep
    local factionData = Config.Factions[faction]
    if not factionData then return end

    local levelInfo = GetLevelInfo(newRep)
    local changeStr = change > 0 and ("+" .. change) or tostring(change)

    Notify(factionData.icon .. " " .. factionData.label .. ": " .. changeStr .. " (" .. levelInfo.name .. ")", change > 0 and "success" or "error")
end)

-- Mostrar menú de reputación
RegisterNetEvent('qb-reputation:client:showReputation', function()
    QBCore.Functions.TriggerCallback('qb-reputation:server:getReputation', function(rep)
        if not rep then return end
        playerReputation = rep

        local menuItems = {
            {
                header = "📊 Tu Reputación",
                txt = "Relación con las facciones de la ciudad",
                isMenuHeader = true,
            },
        }

        for factionId, factionData in pairs(Config.Factions) do
            local currentRep = rep[factionId] or factionData.defaultRep
            local levelInfo = GetLevelInfo(currentRep)
            local bar = GetProgressBar(currentRep, factionData.maxRep, factionData.minRep)

            table.insert(menuItems, {
                header = factionData.icon .. " " .. factionData.label .. " - " .. levelInfo.name,
                txt = bar .. " (" .. currentRep .. ")<br>" .. factionData.description,
                isMenuHeader = true,
            })
        end

        table.insert(menuItems, {
            header = "❌ Cerrar",
            txt = "",
            params = { event = "qb-menu:client:closeMenu" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

-- ============================
--       EXPORTS CLIENTE
-- ============================

-- Obtener reputación de una facción
exports('GetReputation', function(faction)
    return playerReputation[faction] or 0
end)

-- Obtener nivel de una facción
exports('GetReputationLevel', function(faction)
    local rep = playerReputation[faction] or 0
    return GetLevelInfo(rep)
end)

-- Obtener descuento según reputación
exports('GetDiscount', function(effectType)
    local effect = Config.Effects[effectType]
    if not effect then return 0 end

    local rep = playerReputation[effect.faction] or 0
    local discount = 0

    for _, threshold in pairs(effect.thresholds) do
        if rep >= threshold.minRep then
            discount = threshold.discount or threshold.reduction or 0
        end
    end

    return discount
end)

-- ============================
--       COMANDO
-- ============================

RegisterCommand(Config.Command, function()
    TriggerEvent('qb-reputation:client:showReputation')
end, false)
