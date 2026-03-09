local QBCore = exports['qb-core']:GetCoreObject()

-- ============================
--       BASE DE DATOS
-- ============================

MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `construction_players` (
            `citizenid` VARCHAR(50) PRIMARY KEY,
            `xp` INT DEFAULT 0,
            `total_tasks` INT DEFAULT 0,
            `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        )
    ]])

    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `construction_projects` (
            `id` VARCHAR(50) PRIMARY KEY,
            `completed_tasks` INT DEFAULT 0,
            `is_complete` TINYINT DEFAULT 0,
            `contributors` TEXT DEFAULT '{}',
            `started_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            `completed_at` TIMESTAMP NULL
        )
    ]])

    -- Inicializar proyectos si no existen
    for _, project in pairs(Config.Projects) do
        MySQL.insert('INSERT IGNORE INTO construction_projects (id) VALUES (?)', { project.id })
    end

    print("[qb-construction] Base de datos inicializada")
end)

-- ============================
--    FUNCIONES AUXILIARES
-- ============================

local function GetOrCreatePlayerData(citizenid, cb)
    MySQL.single('SELECT * FROM construction_players WHERE citizenid = ?', { citizenid }, function(result)
        if result then
            cb(result)
        else
            MySQL.insert('INSERT INTO construction_players (citizenid) VALUES (?)', { citizenid })
            cb({ citizenid = citizenid, xp = 0, total_tasks = 0 })
        end
    end)
end

local function GetGradeFromXP(xp)
    local grade = 0
    for _, level in pairs(Config.Levels) do
        if xp >= level.xpRequired then
            grade = level.grade
        end
    end
    return grade
end

local function CheckLevelUp(src, Player, oldXP, newXP)
    local oldGrade = GetGradeFromXP(oldXP)
    local newGrade = GetGradeFromXP(newXP)

    if newGrade > oldGrade then
        -- Subir de nivel en el trabajo
        Player.Functions.SetJob(Config.JobName, newGrade)

        local newLevel = nil
        for _, level in pairs(Config.Levels) do
            if level.grade == newGrade then newLevel = level break end
        end

        if newLevel then
            TriggerClientEvent('qb-construction:client:levelUp', src, newLevel)
        end
    end
end

-- ============================
--       CALLBACKS
-- ============================

QBCore.Functions.CreateCallback('qb-construction:server:getPlayerData', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(nil) return end

    if Player.PlayerData.job.name ~= Config.JobName then
        cb(nil)
        return
    end

    local citizenid = Player.PlayerData.citizenid
    GetOrCreatePlayerData(citizenid, function(data)
        cb({
            xp = data.xp,
            totalTasks = data.total_tasks,
            grade = Player.PlayerData.job.grade and Player.PlayerData.job.grade.level or 0,
        })
    end)
end)

QBCore.Functions.CreateCallback('qb-construction:server:getProjects', function(source, cb)
    MySQL.query('SELECT * FROM construction_projects', {}, function(results)
        local projects = {}
        for _, project in pairs(Config.Projects) do
            local dbData = nil
            if results then
                for _, row in pairs(results) do
                    if row.id == project.id then dbData = row break end
                end
            end

            table.insert(projects, {
                id = project.id,
                label = project.label,
                description = project.description,
                totalTasks = project.totalTasks,
                completed = dbData and dbData.completed_tasks or 0,
                reward = project.reward,
                isComplete = dbData and dbData.is_complete == 1 or false,
            })
        end
        cb(projects)
    end)
end)

-- ============================
--     COMPLETAR TAREA
-- ============================

RegisterNetEvent('qb-construction:server:taskComplete', function(taskId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    if Player.PlayerData.job.name ~= Config.JobName then return end

    local citizenid = Player.PlayerData.citizenid
    local xpGain = Config.XPPerTask[taskId] or 10

    -- Obtener nivel y pago
    local grade = Player.PlayerData.job.grade and Player.PlayerData.job.grade.level or 0
    local payPerTask = 150
    for _, level in pairs(Config.Levels) do
        if level.grade == grade then payPerTask = level.payPerTask break end
    end

    GetOrCreatePlayerData(citizenid, function(data)
        local oldXP = data.xp
        local newXP = oldXP + xpGain

        MySQL.update('UPDATE construction_players SET xp = ?, total_tasks = total_tasks + 1 WHERE citizenid = ?', { newXP, citizenid })

        -- Pagar
        Player.Functions.AddMoney('bank', payPerTask, 'construction-task')
        TriggerClientEvent('QBCore:Notify', src, "💰 +$" .. payPerTask .. " | +" .. xpGain .. " XP", 'success')

        -- Verificar subida de nivel
        CheckLevelUp(src, Player, oldXP, newXP)

        -- Contribuir al proyecto más cercano (seleccionar aleatoriamente)
        local projectIndex = math.random(1, #Config.Projects)
        local project = Config.Projects[projectIndex]

        MySQL.single('SELECT * FROM construction_projects WHERE id = ? AND is_complete = 0', { project.id }, function(projData)
            if not projData then return end

            local newCompleted = projData.completed_tasks + 1

            -- Actualizar contribuyentes
            local contributors = json.decode(projData.contributors or '{}')
            contributors[citizenid] = (contributors[citizenid] or 0) + 1

            MySQL.update('UPDATE construction_projects SET completed_tasks = ?, contributors = ? WHERE id = ?',
                { newCompleted, json.encode(contributors), project.id })

            -- Verificar si el proyecto se completó
            if newCompleted >= project.totalTasks then
                MySQL.update('UPDATE construction_projects SET is_complete = 1, completed_at = NOW() WHERE id = ?', { project.id })

                -- Repartir recompensa entre contribuyentes
                local totalContributions = 0
                for _, count in pairs(contributors) do
                    totalContributions = totalContributions + count
                end

                for cid, count in pairs(contributors) do
                    local share = math.floor(project.reward * (count / totalContributions))
                    local contributor = QBCore.Functions.GetPlayerByCitizenId(cid)
                    if contributor then
                        contributor.Functions.AddMoney('bank', share, 'construction-project-reward')
                        TriggerClientEvent('qb-construction:client:projectComplete', contributor.PlayerData.source, project.label, share)
                    else
                        -- Guardar para cuando se conecte (offline reward)
                        MySQL.insert('INSERT INTO construction_players (citizenid, xp) VALUES (?, ?) ON DUPLICATE KEY UPDATE xp = xp', { cid, 0 })
                    end
                end

                print("[qb-construction] Proyecto completado: " .. project.label)
            end
        end)
    end)
end)

-- ============================
--     BONUS DE TURNO
-- ============================

RegisterNetEvent('qb-construction:server:shiftBonus', function()
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    if Player.PlayerData.job.name ~= Config.JobName then return end

    local grade = Player.PlayerData.job.grade and Player.PlayerData.job.grade.level or 0
    local payPerTask = 150
    for _, level in pairs(Config.Levels) do
        if level.grade == grade then payPerTask = level.payPerTask break end
    end

    local bonus = math.floor(payPerTask * Config.ShiftBonus.bonusMultiplier)
    Player.Functions.AddMoney('bank', bonus, 'construction-shift-bonus')
    TriggerClientEvent('QBCore:Notify', src, "🎉 Bonus de turno: +$" .. bonus, 'success')
end)

-- ============================
--     COMANDOS ADMIN
-- ============================

QBCore.Commands.Add('resetproject', 'Reiniciar un proyecto de construcción (Admin)', {
    { name = 'projectId', help = 'ID del proyecto' },
}, false, function(source, args)
    local projectId = args[1]
    if not projectId then return end

    MySQL.update('UPDATE construction_projects SET completed_tasks = 0, is_complete = 0, contributors = ?, completed_at = NULL WHERE id = ?',
        { '{}', projectId })
    TriggerClientEvent('QBCore:Notify', source, 'Proyecto reiniciado: ' .. projectId, 'success')
end, 'admin')

QBCore.Commands.Add('setconstructionxp', 'Establecer XP de construcción (Admin)', {
    { name = 'id', help = 'ID del jugador' },
    { name = 'xp', help = 'Cantidad de XP' },
}, false, function(source, args)
    local targetId = tonumber(args[1])
    local xp = tonumber(args[2])
    if not targetId or not xp then return end

    local Player = QBCore.Functions.GetPlayer(targetId)
    if not Player then
        TriggerClientEvent('QBCore:Notify', source, 'Jugador no encontrado', 'error')
        return
    end

    local citizenid = Player.PlayerData.citizenid
    MySQL.update('UPDATE construction_players SET xp = ? WHERE citizenid = ?', { xp, citizenid })

    local newGrade = GetGradeFromXP(xp)
    Player.Functions.SetJob(Config.JobName, newGrade)
    TriggerClientEvent('QBCore:Notify', source, 'XP establecida a ' .. xp, 'success')
end, 'admin')
