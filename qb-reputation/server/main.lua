local QBCore = exports['qb-core']:GetCoreObject()

-- ============================
--       BASE DE DATOS
-- ============================

MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `player_reputation` (
            `citizenid` VARCHAR(50) NOT NULL,
            `faction` VARCHAR(50) NOT NULL,
            `reputation` INT DEFAULT 0,
            `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (`citizenid`, `faction`)
        )
    ]])
    print("[qb-reputation] Base de datos inicializada")
end)

-- ============================
--    FUNCIONES AUXILIARES
-- ============================

local function GetPlayerReputation(citizenid, cb)
    MySQL.query('SELECT faction, reputation FROM player_reputation WHERE citizenid = ?', { citizenid }, function(result)
        local rep = {}
        -- Inicializar con valores por defecto
        for factionId, factionData in pairs(Config.Factions) do
            rep[factionId] = factionData.defaultRep
        end
        -- Sobreescribir con valores de DB
        if result then
            for _, row in pairs(result) do
                rep[row.faction] = row.reputation
            end
        end
        cb(rep)
    end)
end

local function SaveReputation(citizenid, faction, reputation)
    MySQL.insert(
        'INSERT INTO player_reputation (citizenid, faction, reputation) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE reputation = ?',
        { citizenid, faction, reputation, reputation }
    )
end

local function ClampRep(faction, value)
    local factionData = Config.Factions[faction]
    if not factionData then return value end
    return math.max(factionData.minRep, math.min(factionData.maxRep, value))
end

-- ============================
--       CALLBACKS
-- ============================

QBCore.Functions.CreateCallback('qb-reputation:server:getReputation', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(nil) return end

    local citizenid = Player.PlayerData.citizenid
    GetPlayerReputation(citizenid, function(rep)
        cb(rep)
    end)
end)

-- ============================
--    MODIFICAR REPUTACIÓN
-- ============================

local function ChangeReputation(source, faction, amount)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    GetPlayerReputation(citizenid, function(rep)
        local currentRep = rep[faction] or 0
        local newRep = ClampRep(faction, currentRep + amount)

        SaveReputation(citizenid, faction, newRep)

        -- Notificar al cliente
        TriggerClientEvent('qb-reputation:client:updateReputation', source, faction, newRep, amount)
    end)
end

-- Registrar eventos de acciones configuradas
for _, action in pairs(Config.Actions) do
    RegisterNetEvent(action.event, function()
        local src = source
        ChangeReputation(src, action.faction, action.amount)
    end)
end

-- ============================
--       EXPORTS SERVIDOR
-- ============================

-- Cambiar reputación de un jugador
exports('AddReputation', function(source, faction, amount)
    ChangeReputation(source, faction, amount)
end)

-- Obtener reputación (async con callback)
exports('GetReputation', function(source, faction, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(0) return end

    local citizenid = Player.PlayerData.citizenid
    GetPlayerReputation(citizenid, function(rep)
        cb(rep[faction] or 0)
    end)
end)

-- Obtener descuento por reputación
exports('GetDiscount', function(source, effectType, cb)
    local effect = Config.Effects[effectType]
    if not effect then cb(0) return end

    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(0) return end

    local citizenid = Player.PlayerData.citizenid
    GetPlayerReputation(citizenid, function(rep)
        local currentRep = rep[effect.faction] or 0
        local discount = 0

        for _, threshold in pairs(effect.thresholds) do
            if currentRep >= threshold.minRep then
                discount = threshold.discount or threshold.reduction or 0
            end
        end

        cb(discount)
    end)
end)

-- ============================
--    DECAIMIENTO NATURAL
-- ============================

if Config.Decay.enabled then
    CreateThread(function()
        while true do
            Wait(Config.Decay.interval * 60 * 1000)

            local players = QBCore.Functions.GetQBPlayers()
            for _, Player in pairs(players) do
                local citizenid = Player.PlayerData.citizenid
                GetPlayerReputation(citizenid, function(rep)
                    for faction, value in pairs(rep) do
                        if value > 0 then
                            local newRep = math.max(0, value - Config.Decay.amount)
                            SaveReputation(citizenid, faction, newRep)
                        elseif value < 0 then
                            local newRep = math.min(0, value + Config.Decay.amount)
                            SaveReputation(citizenid, faction, newRep)
                        end
                    end
                end)
            end
        end
    end)
end

-- ============================
--     COMANDOS ADMIN
-- ============================

QBCore.Commands.Add('setrep', 'Establecer reputación de un jugador (Admin)', {
    { name = 'id', help = 'ID del jugador' },
    { name = 'faction', help = 'Facción (police/mafia/civilians/mechanics/medics)' },
    { name = 'amount', help = 'Cantidad de reputación' },
}, false, function(source, args)
    local targetId = tonumber(args[1])
    local faction = args[2]
    local amount = tonumber(args[3])

    if not targetId or not faction or not amount then
        TriggerClientEvent('QBCore:Notify', source, 'Uso: /setrep [id] [facción] [cantidad]', 'error')
        return
    end

    if not Config.Factions[faction] then
        TriggerClientEvent('QBCore:Notify', source, 'Facción no válida', 'error')
        return
    end

    local Player = QBCore.Functions.GetPlayer(targetId)
    if not Player then
        TriggerClientEvent('QBCore:Notify', source, 'Jugador no encontrado', 'error')
        return
    end

    local citizenid = Player.PlayerData.citizenid
    local newRep = ClampRep(faction, amount)
    SaveReputation(citizenid, faction, newRep)
    TriggerClientEvent('qb-reputation:client:updateReputation', targetId, faction, newRep, amount)
    TriggerClientEvent('QBCore:Notify', source, 'Reputación establecida', 'success')
end, 'admin')
