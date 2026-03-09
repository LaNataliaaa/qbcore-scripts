local QBCore = exports['qb-core']:GetCoreObject()

local activeDisaster = nil
local disasterTimer = nil

-- ============================
--    FUNCIONES AUXILIARES
-- ============================

local function SelectRandomDisaster()
    local totalWeight = 0
    for _, disaster in pairs(Config.Disasters) do
        totalWeight = totalWeight + disaster.weight
    end

    local roll = math.random(1, totalWeight)
    local cumulative = 0

    for id, disaster in pairs(Config.Disasters) do
        cumulative = cumulative + disaster.weight
        if roll <= cumulative then
            return id, disaster
        end
    end

    -- Fallback
    for id, disaster in pairs(Config.Disasters) do
        return id, disaster
    end
end

local function SelectRandomZone()
    if #Config.AffectedZones == 0 then return nil end
    local zone = Config.AffectedZones[math.random(1, #Config.AffectedZones)]
    return {
        x = zone.center.x,
        y = zone.center.y,
        z = zone.center.z,
        radius = zone.radius,
        label = zone.label,
    }
end

-- ============================
--    INICIAR DESASTRE
-- ============================

local function StartDisaster()
    if activeDisaster then return end

    local disasterId, disasterConfig = SelectRandomDisaster()
    local zone = SelectRandomZone()

    activeDisaster = {
        id = disasterId,
        config = disasterConfig,
        zone = zone,
        startTime = os.time(),
        playersInZone = {},
    }

    -- Fase de advertencia
    print("[qb-disasters] ⚠️ Advertencia: " .. disasterConfig.label .. " en " .. (zone and zone.label or "toda la ciudad"))
    TriggerClientEvent('qb-disasters:client:warning', -1, disasterId, zone)

    -- Esperar el tiempo de advertencia, luego iniciar
    SetTimeout(Config.WarningTime * 1000, function()
        if not activeDisaster then return end

        print("[qb-disasters] 🌪️ Desastre activo: " .. disasterConfig.label)
        TriggerClientEvent('qb-disasters:client:start', -1, disasterId, zone)

        -- Registrar jugadores en zona al inicio
        local players = QBCore.Functions.GetQBPlayers()
        for _, Player in pairs(players) do
            if Player then
                activeDisaster.playersInZone[Player.PlayerData.citizenid] = true
            end
        end

        -- Duración del desastre
        local duration = math.random(Config.MinDuration, Config.MaxDuration) * 60 * 1000

        disasterTimer = SetTimeout(duration, function()
            EndDisaster()
        end)
    end)
end

local function EndDisaster()
    if not activeDisaster then return end

    local disasterId = activeDisaster.id
    local disasterConfig = activeDisaster.config

    print("[qb-disasters] ✅ Desastre finalizado: " .. disasterConfig.label)

    -- Dar recompensa de supervivencia a jugadores online
    local players = QBCore.Functions.GetQBPlayers()
    for _, Player in pairs(players) do
        if Player then
            Player.Functions.AddMoney('bank', Config.Rewards.survivalBonus, 'disaster-survival')
            TriggerClientEvent('qb-disasters:client:survivalReward', Player.PlayerData.source, Config.Rewards.survivalBonus)
        end
    end

    TriggerClientEvent('qb-disasters:client:end', -1, disasterId)
    activeDisaster = nil
end

-- ============================
--   LOOP PRINCIPAL DE CHECK
-- ============================

CreateThread(function()
    while true do
        Wait(Config.CheckInterval * 60 * 1000)

        if not activeDisaster then
            local roll = math.random(1, 100)
            if roll <= Config.DisasterChance then
                StartDisaster()
            else
                print("[qb-disasters] Check de desastre: No ocurrió nada (" .. roll .. "/" .. Config.DisasterChance .. ")")
            end
        end
    end
end)

-- ============================
--   BONUS TRABAJOS EMERGENCIA
-- ============================

-- Export para que otros scripts consulten si hay desastre activo
exports('IsDisasterActive', function()
    return activeDisaster ~= nil
end)

exports('GetActiveDisaster', function()
    if not activeDisaster then return nil end
    return {
        id = activeDisaster.id,
        label = activeDisaster.config.label,
        zone = activeDisaster.zone,
    }
end)

exports('GetEmergencyBonusMultiplier', function()
    if activeDisaster then
        return Config.Rewards.emergencyJobBonus
    end
    return 1.0
end)

-- ============================
--     COMANDOS ADMIN
-- ============================

QBCore.Commands.Add('startdisaster', 'Iniciar un desastre manualmente (Admin)', {
    { name = 'type', help = 'Tipo: earthquake/storm/blackout/heatwave/toxicfog (opcional)' },
}, false, function(source, args)
    if activeDisaster then
        TriggerClientEvent('QBCore:Notify', source, 'Ya hay un desastre activo', 'error')
        return
    end

    if args[1] and Config.Disasters[args[1]] then
        -- Desastre específico
        local zone = SelectRandomZone()
        activeDisaster = {
            id = args[1],
            config = Config.Disasters[args[1]],
            zone = zone,
            startTime = os.time(),
            playersInZone = {},
        }
        TriggerClientEvent('qb-disasters:client:warning', -1, args[1], zone)
        SetTimeout(Config.WarningTime * 1000, function()
            if activeDisaster then
                TriggerClientEvent('qb-disasters:client:start', -1, args[1], zone)
                local duration = math.random(Config.MinDuration, Config.MaxDuration) * 60 * 1000
                disasterTimer = SetTimeout(duration, function() EndDisaster() end)
            end
        end)
    else
        StartDisaster()
    end

    TriggerClientEvent('QBCore:Notify', source, 'Desastre iniciado', 'success')
end, 'admin')

QBCore.Commands.Add('stopdisaster', 'Detener el desastre activo (Admin)', {}, false, function(source)
    if not activeDisaster then
        TriggerClientEvent('QBCore:Notify', source, 'No hay desastre activo', 'error')
        return
    end

    if disasterTimer then
        ClearTimeout(disasterTimer)
        disasterTimer = nil
    end

    EndDisaster()
    TriggerClientEvent('QBCore:Notify', source, 'Desastre detenido', 'success')
end, 'admin')

QBCore.Commands.Add('disasterstatus', 'Ver estado del desastre activo (Admin)', {}, false, function(source)
    if activeDisaster then
        local elapsed = os.time() - activeDisaster.startTime
        TriggerClientEvent('QBCore:Notify', source,
            activeDisaster.config.label .. " | Zona: " .. (activeDisaster.zone and activeDisaster.zone.label or "Global") ..
            " | Tiempo: " .. math.floor(elapsed / 60) .. " min",
            'primary', 10000)
    else
        TriggerClientEvent('QBCore:Notify', source, 'No hay desastre activo', 'primary')
    end
end, 'admin')

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        if activeDisaster then
            TriggerClientEvent('qb-disasters:client:end', -1, activeDisaster.id)
            activeDisaster = nil
        end
    end
end)
