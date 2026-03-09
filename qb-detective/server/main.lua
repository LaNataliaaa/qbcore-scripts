local QBCore = exports['qb-core']:GetCoreObject()

-- ============================
--       BASE DE DATOS
-- ============================

MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `detective_cases` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `crime_type` VARCHAR(50) NOT NULL,
            `suspect_citizenid` VARCHAR(50) DEFAULT NULL,
            `suspect_name` VARCHAR(100) DEFAULT NULL,
            `location_x` FLOAT NOT NULL,
            `location_y` FLOAT NOT NULL,
            `location_z` FLOAT NOT NULL,
            `status` ENUM('open', 'investigating', 'solved', 'cold') DEFAULT 'open',
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
    ]])

    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `detective_evidence` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `case_id` INT NOT NULL,
            `type` VARCHAR(50) NOT NULL,
            `location_x` FLOAT NOT NULL,
            `location_y` FLOAT NOT NULL,
            `location_z` FLOAT NOT NULL,
            `linked_citizenid` VARCHAR(50) DEFAULT NULL,
            `collected` TINYINT DEFAULT 0,
            `collected_by` VARCHAR(50) DEFAULT NULL,
            `analyzed` TINYINT DEFAULT 0,
            `result` TEXT DEFAULT NULL,
            `clean` TINYINT DEFAULT 0,
            `expires_at` TIMESTAMP NOT NULL,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (`case_id`) REFERENCES `detective_cases`(`id`) ON DELETE CASCADE
        )
    ]])

    print("[qb-detective] Base de datos inicializada")
end)

-- ============================
--    FUNCIONES AUXILIARES
-- ============================

local function TimeAgo(timestamp)
    if type(timestamp) ~= "string" then return "hace un momento" end
    local pattern = "(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)"
    local y, m, d, h, min, s = timestamp:match(pattern)
    if not y then return "hace un momento" end
    local created = os.time({ year = y, month = m, day = d, hour = h, min = min, sec = s })
    local diff = os.time() - created
    if diff < 60 then return "hace un momento"
    elseif diff < 3600 then return "hace " .. math.floor(diff / 60) .. " min"
    elseif diff < 86400 then return "hace " .. math.floor(diff / 3600) .. " h"
    else return "hace " .. math.floor(diff / 86400) .. " días" end
end

-- ============================
--    GENERAR EVIDENCIA
-- ============================

local function GenerateEvidence(crimeType, suspectCitizenid, suspectName, coords)
    local crimeConfig = Config.CrimeEvents[crimeType]
    if not crimeConfig then return end

    -- Crear caso
    MySQL.insert('INSERT INTO detective_cases (crime_type, suspect_citizenid, suspect_name, location_x, location_y, location_z) VALUES (?, ?, ?, ?, ?, ?)',
        { crimeType, suspectCitizenid, suspectName, coords.x, coords.y, coords.z },
        function(caseId)
            if not caseId then return end

            -- Generar evidencia aleatoria
            local numEvidence = math.random(1, crimeConfig.maxEvidence)
            for i = 1, numEvidence do
                local evidenceType = crimeConfig.evidence[math.random(1, #crimeConfig.evidence)]
                local evConfig = Config.EvidenceTypes[evidenceType]
                if evConfig then
                    -- Ubicación aleatoria cerca del crimen
                    local evCoords = {
                        x = coords.x + math.random(-10, 10) / 10.0,
                        y = coords.y + math.random(-10, 10) / 10.0,
                        z = coords.z,
                    }

                    local expiresAt = os.date("%Y-%m-%d %H:%M:%S", os.time() + (evConfig.decayTime * 60))

                    -- Probabilidad de evidencia limpia (no identificable)
                    local isClean = math.random(1, 100) <= Config.CleanEvidenceChance
                    local linkedCitizenid = isClean and nil or suspectCitizenid

                    MySQL.insert([[
                        INSERT INTO detective_evidence (case_id, type, location_x, location_y, location_z, linked_citizenid, clean, expires_at)
                        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                    ]], { caseId, evidenceType, evCoords.x, evCoords.y, evCoords.z, linkedCitizenid, isClean and 1 or 0, expiresAt })
                end
            end

            print("[qb-detective] Caso #" .. caseId .. " creado: " .. crimeConfig.label .. " - " .. numEvidence .. " evidencia(s)")

            -- Notificar a policías online
            local players = QBCore.Functions.GetQBPlayers()
            for _, Player in pairs(players) do
                if Player and Player.PlayerData.job.name == Config.RequiredJob then
                    TriggerClientEvent('QBCore:Notify', Player.PlayerData.source,
                        "📡 Nuevo caso: " .. crimeConfig.label .. " reportado. Caso #" .. caseId, 'primary', 10000)
                end
            end
        end)
end

-- ============================
--    EVENTOS DE CRÍMENES
-- ============================

-- Evento genérico para registrar crímenes desde otros scripts
RegisterNetEvent('qb-detective:server:reportCrime', function(crimeType, coords)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid
    local charinfo = Player.PlayerData.charinfo
    local name = charinfo.firstname .. " " .. charinfo.lastname

    GenerateEvidence(crimeType, citizenid, name, coords or GetEntityCoords(GetPlayerPed(src)))
end)

-- ============================
--       CALLBACKS
-- ============================

QBCore.Functions.CreateCallback('qb-detective:server:getCollectedEvidence', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb({}) return end

    MySQL.query([[
        SELECT e.*, c.crime_type as crime_label
        FROM detective_evidence e
        JOIN detective_cases c ON e.case_id = c.id
        WHERE e.collected_by = ? AND e.expires_at > NOW()
        ORDER BY e.created_at DESC
    ]], { Player.PlayerData.citizenid }, function(result)
        local evidence = {}
        if result then
            for _, row in pairs(result) do
                local crimeConfig = Config.CrimeEvents[row.crime_label]
                table.insert(evidence, {
                    id = row.id,
                    caseId = row.case_id,
                    type = row.type,
                    crimeType = crimeConfig and crimeConfig.label or row.crime_label,
                    analyzed = row.analyzed == 1,
                    result = row.result,
                })
            end
        end
        cb(evidence)
    end)
end)

QBCore.Functions.CreateCallback('qb-detective:server:getCases', function(source, cb)
    MySQL.query([[
        SELECT c.*,
               COUNT(e.id) as evidence_count,
               SUM(CASE WHEN e.analyzed = 1 THEN 1 ELSE 0 END) as analyzed_count
        FROM detective_cases c
        LEFT JOIN detective_evidence e ON c.id = e.case_id AND e.expires_at > NOW()
        WHERE c.status IN ('open', 'investigating')
        GROUP BY c.id
        ORDER BY c.created_at DESC
        LIMIT 30
    ]], {}, function(result)
        local cases = {}
        if result then
            for _, row in pairs(result) do
                local crimeConfig = Config.CrimeEvents[row.crime_type]
                table.insert(cases, {
                    id = row.id,
                    crimeLabel = crimeConfig and crimeConfig.label or row.crime_type,
                    x = row.location_x,
                    y = row.location_y,
                    z = row.location_z,
                    evidenceCount = row.evidence_count,
                    analyzedCount = row.analyzed_count,
                    suspects = row.suspect_name or "Desconocido",
                    status = row.status,
                })
            end
        end
        cb(cases)
    end)
end)

QBCore.Functions.CreateCallback('qb-detective:server:checkCamera', function(source, cb, cameraIndex)
    local camera = Config.SecurityCameras[cameraIndex]
    if not camera then cb({}) return end

    MySQL.query([[
        SELECT c.*, c.crime_type
        FROM detective_cases c
        WHERE SQRT(POW(c.location_x - ?, 2) + POW(c.location_y - ?, 2)) <= ?
        AND c.created_at > DATE_SUB(NOW(), INTERVAL 24 HOUR)
        ORDER BY c.created_at DESC
        LIMIT 10
    ]], { camera.coords.x, camera.coords.y, camera.radius }, function(result)
        local recordings = {}
        if result then
            for _, row in pairs(result) do
                local crimeConfig = Config.CrimeEvents[row.crime_type]
                table.insert(recordings, {
                    crimeLabel = crimeConfig and crimeConfig.label or row.crime_type,
                    timeAgo = TimeAgo(row.created_at),
                    description = row.suspect_name or "Individuo no identificado",
                })
            end
        end
        cb(recordings)
    end)
end)

QBCore.Functions.CreateCallback('qb-detective:server:hasItem', function(source, cb, itemName)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(false) return end

    local items = Player.PlayerData.items
    if items then
        for _, item in pairs(items) do
            if item and item.name == itemName and item.amount > 0 then
                cb(true)
                return
            end
        end
    end
    cb(false)
end)

-- ============================
--    ACCIONES DEL DETECTIVE
-- ============================

RegisterNetEvent('qb-detective:server:collectEvidence', function(evidenceId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    MySQL.update('UPDATE detective_evidence SET collected = 1, collected_by = ? WHERE id = ? AND collected = 0',
        { Player.PlayerData.citizenid, evidenceId })

    -- Actualizar estado del caso
    MySQL.single('SELECT case_id FROM detective_evidence WHERE id = ?', { evidenceId }, function(ev)
        if ev then
            MySQL.update('UPDATE detective_cases SET status = ? WHERE id = ? AND status = ?',
                { 'investigating', ev.case_id, 'open' })
        end
    end)
end)

RegisterNetEvent('qb-detective:server:analyzeEvidence', function(evidenceId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    MySQL.single('SELECT * FROM detective_evidence WHERE id = ? AND collected_by = ? AND analyzed = 0',
        { evidenceId, Player.PlayerData.citizenid }, function(evidence)
            if not evidence then
                TriggerClientEvent('QBCore:Notify', src, "Evidencia no encontrada.", "error")
                return
            end

            local result = ""
            if evidence.clean == 1 or not evidence.linked_citizenid then
                result = "Evidencia degradada/limpia. No se pudo identificar al sospechoso."
            else
                -- Buscar datos del sospechoso
                local suspect = QBCore.Functions.GetPlayerByCitizenId(evidence.linked_citizenid)
                if suspect then
                    local charinfo = suspect.PlayerData.charinfo
                    result = "Coincidencia encontrada: " .. charinfo.firstname .. " " .. charinfo.lastname .. " (CID: " .. evidence.linked_citizenid .. ")"
                else
                    result = "CID encontrado: " .. evidence.linked_citizenid .. " (buscar en base de datos)"
                end
            end

            MySQL.update('UPDATE detective_evidence SET analyzed = 1, result = ? WHERE id = ?', { result, evidenceId })
            TriggerClientEvent('qb-detective:client:analysisResult', src, result)
        end)
end)

-- ============================
--    LIMPIAR EVIDENCIA
-- ============================

RegisterNetEvent('qb-detective:server:cleanEvidence', function(x, y, z)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    -- Verificar y usar item
    local hasItem = false
    local items = Player.PlayerData.items
    if items then
        for _, item in pairs(items) do
            if item and item.name == Config.CleaningItem and item.amount > 0 then
                hasItem = true
                break
            end
        end
    end

    if not hasItem then
        TriggerClientEvent('QBCore:Notify', src, "No tienes el material necesario.", "error")
        return
    end

    Player.Functions.RemoveItem(Config.CleaningItem, 1)

    local radius = Config.CleanRadius
    MySQL.update([[
        UPDATE detective_evidence SET clean = 1, linked_citizenid = NULL
        WHERE SQRT(POW(location_x - ?, 2) + POW(location_y - ?, 2)) <= ?
        AND collected = 0 AND expires_at > NOW()
    ]], { x, y, radius }, function(rowsChanged)
        TriggerClientEvent('QBCore:Notify', src, "🧹 Limpiaste " .. (rowsChanged or 0) .. " evidencia(s) en la zona.", "success")
    end)
end)

-- ============================
--    COMPRAR SUMINISTROS
-- ============================

RegisterNetEvent('qb-detective:server:buySupply', function(itemName, price)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    if Player.PlayerData.job.name ~= Config.RequiredJob then return end

    local cash = Player.PlayerData.money['cash']
    if cash < price then
        TriggerClientEvent('QBCore:Notify', src, "No tienes suficiente dinero.", "error")
        return
    end

    Player.Functions.RemoveMoney('cash', price, 'detective-supply')
    Player.Functions.AddItem(itemName, 1)
    TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[itemName], 'add')
    TriggerClientEvent('QBCore:Notify', src, "Suministro comprado.", "success")
end)

-- ============================
--    LIMPIEZA AUTOMÁTICA
-- ============================

CreateThread(function()
    while true do
        Wait(15 * 60 * 1000) -- Cada 15 minutos
        MySQL.update('DELETE FROM detective_evidence WHERE expires_at < NOW() AND collected = 0')
        -- Cerrar casos viejos sin evidencia
        MySQL.update([[
            UPDATE detective_cases SET status = 'cold'
            WHERE status IN ('open', 'investigating')
            AND created_at < DATE_SUB(NOW(), INTERVAL 48 HOUR)
        ]])
    end
end)

-- ============================
--    EXPORTS
-- ============================

exports('ReportCrime', function(crimeType, suspectSource, coords)
    local Player = QBCore.Functions.GetPlayer(suspectSource)
    if not Player then return end
    local citizenid = Player.PlayerData.citizenid
    local charinfo = Player.PlayerData.charinfo
    GenerateEvidence(crimeType, citizenid, charinfo.firstname .. " " .. charinfo.lastname, coords)
end)
