local QBCore = exports['qb-core']:GetCoreObject()

-- Cooldown tracking
local trackCooldowns = {} -- { [citizenid] = lastTrackTime }

-- ============================
--       BASE DE DATOS
-- ============================

MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `bounty_contracts` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `target_citizenid` VARCHAR(50) NOT NULL,
            `target_name` VARCHAR(100) NOT NULL,
            `placer_citizenid` VARCHAR(50) DEFAULT NULL,
            `hunter_citizenid` VARCHAR(50) DEFAULT NULL,
            `amount` INT NOT NULL,
            `reason` VARCHAR(500) DEFAULT 'Buscado',
            `status` VARCHAR(20) DEFAULT 'active',
            `alive_capture` TINYINT DEFAULT 0,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            `expires_at` TIMESTAMP NOT NULL,
            `completed_at` TIMESTAMP NULL
        )
    ]])

    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `bounty_hunters` (
            `citizenid` VARCHAR(50) PRIMARY KEY,
            `captures` INT DEFAULT 0,
            `failed` INT DEFAULT 0,
            `total_earnings` INT DEFAULT 0,
            `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        )
    ]])

    print("[qb-bounty] Base de datos inicializada")
end)

-- ============================
--    FUNCIONES AUXILIARES
-- ============================

local function GetOrCreateHunter(citizenid, cb)
    MySQL.single('SELECT * FROM bounty_hunters WHERE citizenid = ?', { citizenid }, function(result)
        if result then
            cb(result)
        else
            MySQL.insert('INSERT INTO bounty_hunters (citizenid) VALUES (?)', { citizenid })
            cb({ citizenid = citizenid, captures = 0, failed = 0, total_earnings = 0 })
        end
    end)
end

local function GetHunterTitle(captures)
    local title = Config.Ranking.titles[1]
    for _, t in pairs(Config.Ranking.titles) do
        if captures >= t.minCaptures then title = t end
    end
    return title
end

local function TimeUntilExpiry(expiresAt)
    if type(expiresAt) ~= "string" then return "???" end
    local pattern = "(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)"
    local y, m, d, h, min, s = expiresAt:match(pattern)
    if not y then return "???" end
    local expires = os.time({ year = y, month = m, day = d, hour = h, min = min, sec = s })
    local diff = expires - os.time()
    if diff <= 0 then return "Expirado" end
    local hours = math.floor(diff / 3600)
    local mins = math.floor((diff % 3600) / 60)
    return hours .. "h " .. mins .. "m"
end

local function GetPlayerZone(src)
    local ped = GetPlayerPed(src)
    if not ped or not DoesEntityExist(ped) then return nil end

    local coords = GetEntityCoords(ped)
    local closestZone = nil
    local closestDist = 999999

    for _, zone in pairs(Config.TrackingZones) do
        local dist = #(coords - zone.center)
        if dist < closestDist then
            closestDist = dist
            closestZone = zone
        end
    end

    return closestZone
end

-- ============================
--       CALLBACKS
-- ============================

QBCore.Functions.CreateCallback('qb-bounty:server:getHunterInfo', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(nil) return end

    GetOrCreateHunter(Player.PlayerData.citizenid, function(hunter)
        local title = GetHunterTitle(hunter.captures)

        MySQL.scalar('SELECT COUNT(*) FROM bounty_contracts WHERE hunter_citizenid = ? AND status = ?',
            { Player.PlayerData.citizenid, 'accepted' }, function(activeCount)
                cb({
                    captures = hunter.captures,
                    title = title.title,
                    titleIcon = title.icon,
                    activeContracts = activeCount or 0,
                })
            end)
    end)
end)

QBCore.Functions.CreateCallback('qb-bounty:server:getAvailableBounties', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb({}) return end

    MySQL.query([[
        SELECT * FROM bounty_contracts
        WHERE status = 'active' AND expires_at > NOW() AND target_citizenid != ?
        ORDER BY amount DESC
        LIMIT 20
    ]], { Player.PlayerData.citizenid }, function(result)
        local bounties = {}
        if result then
            for _, row in pairs(result) do
                table.insert(bounties, {
                    id = row.id,
                    targetName = row.target_name,
                    amount = row.amount,
                    reason = row.reason,
                    expiresIn = TimeUntilExpiry(row.expires_at),
                })
            end
        end
        cb(bounties)
    end)
end)

QBCore.Functions.CreateCallback('qb-bounty:server:getMyContracts', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb({}) return end

    MySQL.query('SELECT * FROM bounty_contracts WHERE hunter_citizenid = ? AND status = ?',
        { Player.PlayerData.citizenid, 'accepted' }, function(result)
            local contracts = {}
            if result then
                for _, row in pairs(result) do
                    -- Obtener última zona conocida
                    local target = QBCore.Functions.GetPlayerByCitizenId(row.target_citizenid)
                    local lastZone = "Offline"
                    if target then
                        local zone = GetPlayerZone(target.PlayerData.source)
                        lastZone = zone and zone.label or "Desconocida"
                    end

                    table.insert(contracts, {
                        id = row.id,
                        targetName = row.target_name,
                        targetCitizenid = row.target_citizenid,
                        amount = row.amount,
                        status = row.status,
                        lastZone = lastZone,
                    })
                end
            end
            cb(contracts)
        end)
end)

QBCore.Functions.CreateCallback('qb-bounty:server:trackTarget', function(source, cb, targetCitizenid, bountyId)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(nil) return end

    local citizenid = Player.PlayerData.citizenid

    -- Cooldown
    if trackCooldowns[citizenid] and (os.time() - trackCooldowns[citizenid]) < Config.Hunter.trackingCooldown then
        local remaining = Config.Hunter.trackingCooldown - (os.time() - trackCooldowns[citizenid])
        cb({ cooldown = true, remaining = remaining })
        return
    end

    local target = QBCore.Functions.GetPlayerByCitizenId(targetCitizenid)
    if not target then
        cb(nil)
        return
    end

    local zone = GetPlayerZone(target.PlayerData.source)
    if not zone then
        cb(nil)
        return
    end

    trackCooldowns[citizenid] = os.time()

    -- Añadir algo de imprecisión
    local offsetX = math.random(-50, 50)
    local offsetY = math.random(-50, 50)

    cb({
        zone = { x = zone.center.x + offsetX, y = zone.center.y + offsetY, z = zone.center.z },
        zoneName = zone.label,
    })
end)

QBCore.Functions.CreateCallback('qb-bounty:server:getRanking', function(source, cb)
    MySQL.query('SELECT * FROM bounty_hunters ORDER BY captures DESC LIMIT 15', {}, function(results)
        local ranking = {}
        if results then
            for _, row in pairs(results) do
                local Player = QBCore.Functions.GetPlayerByCitizenId(row.citizenid)
                local name = Player and (Player.PlayerData.charinfo.firstname .. " " .. Player.PlayerData.charinfo.lastname) or "Desconocido"
                local title = GetHunterTitle(row.captures)

                table.insert(ranking, {
                    name = name,
                    captures = row.captures,
                    earnings = row.total_earnings,
                    titleIcon = title.icon,
                })
            end
        end
        cb(ranking)
    end)
end)

QBCore.Functions.CreateCallback('qb-bounty:server:checkNearbyTargets', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb({}) return end

    local citizenid = Player.PlayerData.citizenid
    local ped = GetPlayerPed(source)
    if not ped then cb({}) return end
    local playerCoords = GetEntityCoords(ped)

    MySQL.query('SELECT * FROM bounty_contracts WHERE hunter_citizenid = ? AND status = ?',
        { citizenid, 'accepted' }, function(contracts)
            local nearby = {}
            if contracts then
                for _, contract in pairs(contracts) do
                    local target = QBCore.Functions.GetPlayerByCitizenId(contract.target_citizenid)
                    if target then
                        local targetPed = GetPlayerPed(target.PlayerData.source)
                        if targetPed and DoesEntityExist(targetPed) then
                            local targetCoords = GetEntityCoords(targetPed)
                            local dist = #(playerCoords - targetCoords)
                            if dist < 50.0 then
                                table.insert(nearby, {
                                    name = contract.target_name,
                                    bountyId = contract.id,
                                    targetId = target.PlayerData.source,
                                })
                            end
                        end
                    end
                end
            end
            cb(nearby)
        end)
end)

-- ============================
--     ACEPTAR BOUNTY
-- ============================

RegisterNetEvent('qb-bounty:server:acceptBounty', function(bountyId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    -- Verificar límite de contratos activos
    MySQL.scalar('SELECT COUNT(*) FROM bounty_contracts WHERE hunter_citizenid = ? AND status = ?',
        { citizenid, 'accepted' }, function(count)
            if count >= Config.Hunter.maxActiveBounties then
                TriggerClientEvent('QBCore:Notify', src, "Ya tienes el máximo de contratos activos.", "error")
                return
            end

            MySQL.update('UPDATE bounty_contracts SET hunter_citizenid = ?, status = ? WHERE id = ? AND status = ?',
                { citizenid, 'accepted', bountyId, 'active' }, function(rowsChanged)
                    if rowsChanged > 0 then
                        TriggerClientEvent('QBCore:Notify', src, "🎯 Contrato aceptado. ¡Buena caza!", "success")
                    else
                        TriggerClientEvent('QBCore:Notify', src, "Este bounty ya no está disponible.", "error")
                    end
                end)
        end)
end)

-- ============================
--    ABANDONAR CONTRATO
-- ============================

RegisterNetEvent('qb-bounty:server:abandonContract', function(bountyId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    MySQL.update('UPDATE bounty_contracts SET hunter_citizenid = NULL, status = ? WHERE id = ? AND hunter_citizenid = ?',
        { 'active', bountyId, citizenid }, function(rowsChanged)
            if rowsChanged > 0 then
                Player.Functions.RemoveMoney('cash', Config.Rewards.failPenalty, 'bounty-abandon-penalty')
                MySQL.update('UPDATE bounty_hunters SET failed = failed + 1 WHERE citizenid = ?', { citizenid })
                TriggerClientEvent('QBCore:Notify', src, "🚫 Contrato abandonado. Penalización: $" .. Config.Rewards.failPenalty, "error")
            end
        end)
end)

-- ============================
--    CAPTURAR OBJETIVO
-- ============================

RegisterNetEvent('qb-bounty:server:captureTarget', function(bountyId, targetServerId, alive)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    MySQL.single('SELECT * FROM bounty_contracts WHERE id = ? AND hunter_citizenid = ? AND status = ?',
        { bountyId, citizenid, 'accepted' }, function(contract)
            if not contract then return end

            -- Verificar que el objetivo está cerca
            local targetPlayer = QBCore.Functions.GetPlayer(targetServerId)
            if not targetPlayer or targetPlayer.PlayerData.citizenid ~= contract.target_citizenid then
                TriggerClientEvent('QBCore:Notify', src, "Objetivo no válido.", "error")
                return
            end

            local hunterPed = GetPlayerPed(src)
            local targetPed = GetPlayerPed(targetServerId)
            if not hunterPed or not targetPed then return end

            local dist = #(GetEntityCoords(hunterPed) - GetEntityCoords(targetPed))
            if dist > Config.Hunter.captureRadius then
                TriggerClientEvent('QBCore:Notify', src, "Estás demasiado lejos del objetivo.", "error")
                return
            end

            -- Calcular recompensa
            local baseReward = contract.amount
            local reward = alive and math.floor(baseReward * Config.Rewards.bonusAlive) or baseReward
            local hunterCut = math.floor(reward * Config.Rewards.hunterCut)

            -- Completar contrato
            MySQL.update('UPDATE bounty_contracts SET status = ?, alive_capture = ?, completed_at = NOW() WHERE id = ?',
                { 'completed', alive and 1 or 0, bountyId })

            MySQL.update('UPDATE bounty_hunters SET captures = captures + 1, total_earnings = total_earnings + ? WHERE citizenid = ?',
                { hunterCut, citizenid })

            Player.Functions.AddMoney('cash', hunterCut, 'bounty-reward')
            TriggerClientEvent('qb-bounty:client:bountyCompleted', src, hunterCut)

            print("[qb-bounty] Bounty #" .. bountyId .. " completado por " .. citizenid .. " | Recompensa: $" .. hunterCut)
        end)
end)

-- ============================
--    PONER BOUNTY MANUAL
-- ============================

RegisterNetEvent('qb-bounty:server:placeBounty', function(targetId, amount, reason)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local targetPlayer = QBCore.Functions.GetPlayer(targetId)
    if not targetPlayer then
        TriggerClientEvent('QBCore:Notify', src, "Jugador no encontrado.", "error")
        return
    end

    if targetPlayer.PlayerData.citizenid == Player.PlayerData.citizenid then
        TriggerClientEvent('QBCore:Notify', src, "No puedes poner bounty sobre ti mismo.", "error")
        return
    end

    local cash = Player.PlayerData.money['cash']
    if cash < amount then
        TriggerClientEvent('QBCore:Notify', src, "No tienes suficiente dinero.", "error")
        return
    end

    Player.Functions.RemoveMoney('cash', amount, 'bounty-place')

    local targetCharinfo = targetPlayer.PlayerData.charinfo
    local targetName = targetCharinfo.firstname .. " " .. targetCharinfo.lastname
    local expiresAt = os.date("%Y-%m-%d %H:%M:%S", os.time() + (Config.BountyDuration * 3600))

    local placerCid = Config.ManualBounty.anonymous and nil or Player.PlayerData.citizenid

    MySQL.insert([[
        INSERT INTO bounty_contracts (target_citizenid, target_name, placer_citizenid, amount, reason, expires_at)
        VALUES (?, ?, ?, ?, ?, ?)
    ]], { targetPlayer.PlayerData.citizenid, targetName, placerCid, amount, reason, expiresAt })

    TriggerClientEvent('QBCore:Notify', src, "💀 Bounty de $" .. amount .. " publicado.", "success")
    TriggerClientEvent('qb-bounty:client:bountyOnYou', targetId, amount)
end)

-- ============================
--    LIMPIEZA AUTOMÁTICA
-- ============================

CreateThread(function()
    while true do
        Wait(30 * 60 * 1000) -- Cada 30 minutos
        MySQL.update("UPDATE bounty_contracts SET status = 'expired' WHERE status IN ('active', 'accepted') AND expires_at < NOW()")
    end
end)

-- ============================
--     COMANDOS ADMIN
-- ============================

QBCore.Commands.Add('addbounty', 'Crear bounty manualmente (Admin)', {
    { name = 'id', help = 'ID del jugador objetivo' },
    { name = 'amount', help = 'Recompensa' },
    { name = 'reason', help = 'Motivo' },
}, false, function(source, args)
    local targetId = tonumber(args[1])
    local amount = tonumber(args[2])
    local reason = args[3] or "Buscado por las autoridades"

    if not targetId or not amount then return end

    local targetPlayer = QBCore.Functions.GetPlayer(targetId)
    if not targetPlayer then
        TriggerClientEvent('QBCore:Notify', source, 'Jugador no encontrado', 'error')
        return
    end

    local targetCharinfo = targetPlayer.PlayerData.charinfo
    local targetName = targetCharinfo.firstname .. " " .. targetCharinfo.lastname
    local expiresAt = os.date("%Y-%m-%d %H:%M:%S", os.time() + (Config.BountyDuration * 3600))

    MySQL.insert([[
        INSERT INTO bounty_contracts (target_citizenid, target_name, amount, reason, expires_at)
        VALUES (?, ?, ?, ?, ?)
    ]], { targetPlayer.PlayerData.citizenid, targetName, amount, reason, expiresAt })

    TriggerClientEvent('QBCore:Notify', source, "Bounty creado: $" .. amount .. " sobre " .. targetName, "success")
    TriggerClientEvent('qb-bounty:client:bountyOnYou', targetId, amount)
end, 'admin')
