local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local officePed = nil
local officeBlip = nil
local isWorking = false
local currentTask = nil
local tasksCompleted = 0

-- ============================
--       FUNCIONES UTILS
-- ============================

local function LoadModel(model)
    local hash = type(model) == 'string' and GetHashKey(model) or model
    if not HasModelLoaded(hash) then
        RequestModel(hash)
        while not HasModelLoaded(hash) do Wait(10) end
    end
    return hash
end

local function LoadAnimDict(dict)
    if not HasAnimDictLoaded(dict) then
        RequestAnimDict(dict)
        while not HasAnimDictLoaded(dict) do Wait(10) end
    end
end

local function Notify(msg, type)
    QBCore.Functions.Notify(msg, type or 'primary', 5000)
end

local function GetPlayerLevel()
    PlayerData = QBCore.Functions.GetPlayerData()
    if not PlayerData.job or PlayerData.job.name ~= Config.JobName then return nil end
    local grade = PlayerData.job.grade and PlayerData.job.grade.level or 0
    for _, level in pairs(Config.Levels) do
        if level.grade == grade then return level end
    end
    return Config.Levels[1]
end

-- ============================
--       SPAWN NPC/BLIP
-- ============================

local function SpawnOffice()
    local hash = LoadModel(Config.Office.npcModel)
    officePed = CreatePed(4, hash, Config.Office.coords.x, Config.Office.coords.y, Config.Office.coords.z - 1.0, Config.Office.coords.w, false, true)
    SetEntityAsMissionEntity(officePed, true, true)
    SetBlockingOfNonTemporaryEvents(officePed, true)
    SetPedDiesWhenInjured(officePed, false)
    SetPedCanRagdollFromPlayerImpact(officePed, false)
    FreezeEntityPosition(officePed, true)
    SetEntityInvincible(officePed, true)

    if GetResourceState('qb-target') == 'started' then
        exports['qb-target']:AddTargetEntity(officePed, {
            options = {
                {
                    type = "client",
                    event = "qb-construction:client:openMenu",
                    icon = "fas fa-hard-hat",
                    label = "Hablar con el Jefe de Obra",
                },
            },
            distance = 2.5,
        })
    end

    if Config.Blip.enabled then
        officeBlip = AddBlipForCoord(Config.Office.coords.x, Config.Office.coords.y, Config.Office.coords.z)
        SetBlipSprite(officeBlip, Config.Blip.sprite)
        SetBlipColour(officeBlip, Config.Blip.color)
        SetBlipScale(officeBlip, Config.Blip.scale)
        SetBlipAsShortRange(officeBlip, true)
        BeginTextCommandSetBlipName("STRING")
        AddTextComponentString(Config.Blip.label)
        EndTextCommandSetBlipName(officeBlip)
    end
end

local function Cleanup()
    if officePed and DoesEntityExist(officePed) then DeleteEntity(officePed) officePed = nil end
    if officeBlip then RemoveBlip(officeBlip) officeBlip = nil end
end

-- ============================
--       MENÚ PRINCIPAL
-- ============================

RegisterNetEvent('qb-construction:client:openMenu', function()
    QBCore.Functions.TriggerCallback('qb-construction:server:getPlayerData', function(data)
        if not data then
            Notify("Necesitas ser empleado de la constructora.", "error")
            return
        end

        local level = nil
        for _, l in pairs(Config.Levels) do
            if l.grade == data.grade then level = l break end
        end
        if not level then level = Config.Levels[1] end

        -- Calcular siguiente nivel
        local nextLevel = nil
        for _, l in pairs(Config.Levels) do
            if l.grade == data.grade + 1 then nextLevel = l break end
        end

        local progressTxt = "XP: " .. data.xp
        if nextLevel then
            progressTxt = progressTxt .. " / " .. nextLevel.xpRequired .. " para " .. nextLevel.name
        else
            progressTxt = progressTxt .. " (Nivel máximo)"
        end

        local menuItems = {
            {
                header = level.icon .. " Constructora Los Santos",
                txt = "Rango: " .. level.name .. " | " .. progressTxt .. "<br>Pago por tarea: $" .. level.payPerTask,
                isMenuHeader = true,
            },
            {
                header = "🔨 Iniciar Turno",
                txt = "Ir a trabajar a una zona de construcción",
                params = { event = "qb-construction:client:selectZone" },
            },
            {
                header = "📊 Mi Progreso",
                txt = "Ver estadísticas y progresión",
                params = { event = "qb-construction:client:showProgress" },
            },
            {
                header = "📋 Proyectos Activos",
                txt = "Ver proyectos colectivos en curso",
                params = { event = "qb-construction:client:showProjects" },
            },
            {
                header = "❌ Cerrar",
                params = { event = "qb-menu:client:closeMenu" },
            },
        }

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

-- ============================
--     SELECCIONAR ZONA
-- ============================

RegisterNetEvent('qb-construction:client:selectZone', function()
    local level = GetPlayerLevel()
    if not level then
        Notify("No tienes el trabajo de construcción.", "error")
        return
    end

    local menuItems = {
        {
            header = "🏗️ Zonas de Trabajo",
            txt = "Selecciona una zona para trabajar",
            isMenuHeader = true,
        },
    }

    for i, zone in pairs(Config.WorkZones) do
        local dist = #(GetEntityCoords(PlayerPedId()) - zone.center)
        table.insert(menuItems, {
            header = zone.label,
            txt = "Distancia: " .. math.floor(dist) .. "m",
            params = {
                event = "qb-construction:client:goToZone",
                args = { zoneIndex = i },
            },
        })
    end

    table.insert(menuItems, {
        header = "⬅️ Volver",
        params = { event = "qb-construction:client:openMenu" },
    })

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-construction:client:goToZone', function(data)
    local zone = Config.WorkZones[data.zoneIndex]
    if not zone then return end

    SetNewWaypoint(zone.center.x, zone.center.y)
    Notify("📍 Ruta marcada hacia: " .. zone.label .. ". Ve allí para comenzar.", "primary")
    isWorking = true
    tasksCompleted = 0

    -- Thread para detectar cuando llega a la zona
    CreateThread(function()
        while isWorking do
            local playerCoords = GetEntityCoords(PlayerPedId())
            local dist = #(playerCoords - zone.center)

            if dist < zone.radius then
                Notify("✅ Has llegado a la zona de trabajo. Busca tareas disponibles.", "success")
                TriggerEvent('qb-construction:client:showAvailableTasks', data.zoneIndex)
                return
            end
            Wait(2000)
        end
    end)
end)

-- ============================
--     TAREAS DISPONIBLES
-- ============================

RegisterNetEvent('qb-construction:client:showAvailableTasks', function(zoneIndex)
    local level = GetPlayerLevel()
    if not level then return end

    local menuItems = {
        {
            header = "📋 Tareas Disponibles",
            txt = "Tu rango: " .. level.name .. " | Tareas del turno: " .. tasksCompleted,
            isMenuHeader = true,
        },
    }

    for _, taskId in pairs(level.tasks) do
        local task = Config.Tasks[taskId]
        if task then
            local xp = Config.XPPerTask[taskId] or 0
            table.insert(menuItems, {
                header = task.label,
                txt = task.description .. " | +" .. xp .. " XP",
                params = {
                    event = "qb-construction:client:startTask",
                    args = { taskId = taskId, zoneIndex = zoneIndex },
                },
            })
        end
    end

    table.insert(menuItems, {
        header = "🛑 Terminar Turno",
        txt = "Finalizar tu jornada de trabajo",
        params = { event = "qb-construction:client:endShift" },
    })

    exports['qb-menu']:openMenu(menuItems)
end)

-- ============================
--       EJECUTAR TAREA
-- ============================

RegisterNetEvent('qb-construction:client:startTask', function(data)
    if currentTask then
        Notify("Ya estás realizando una tarea.", "error")
        return
    end

    local task = Config.Tasks[data.taskId]
    if not task then return end

    currentTask = data.taskId
    local ped = PlayerPedId()

    -- Cargar animación
    if task.anim then
        LoadAnimDict(task.anim.dict)
        TaskPlayAnim(ped, task.anim.dict, task.anim.clip, 8.0, -8.0, -1, 1, 0, false, false, false)
    end

    Notify(task.label .. " en progreso...", "primary")

    if GetResourceState('progressbar') == 'started' then
        exports['progressbar']:Progress({
            name = "construction_task",
            duration = task.duration,
            label = task.label,
            useWhileDead = false,
            canCancel = true,
            controlDisables = {
                disableMouse = false,
                disableMovement = true,
                disableCarMovement = true,
                disableCombat = true,
            },
        }, function(cancelled)
            ClearPedTasks(ped)
            if not cancelled then
                tasksCompleted = tasksCompleted + 1
                TriggerServerEvent('qb-construction:server:taskComplete', data.taskId)

                -- Verificar bonus de turno
                if tasksCompleted >= Config.ShiftBonus.tasksRequired and tasksCompleted % Config.ShiftBonus.tasksRequired == 0 then
                    Notify("🎉 ¡Bonus de turno! Multiplicador x" .. Config.ShiftBonus.bonusMultiplier, "success")
                    TriggerServerEvent('qb-construction:server:shiftBonus')
                end

                Wait(1000)
                TriggerEvent('qb-construction:client:showAvailableTasks', data.zoneIndex)
            else
                Notify("Tarea cancelada.", "error")
            end
            currentTask = nil
        end)
    else
        Wait(task.duration)
        ClearPedTasks(ped)
        tasksCompleted = tasksCompleted + 1
        TriggerServerEvent('qb-construction:server:taskComplete', data.taskId)
        currentTask = nil
        Wait(1000)
        TriggerEvent('qb-construction:client:showAvailableTasks', data.zoneIndex)
    end
end)

-- ============================
--     FINALIZAR TURNO
-- ============================

RegisterNetEvent('qb-construction:client:endShift', function()
    isWorking = false
    currentTask = nil
    Notify("🏠 Turno finalizado. Completaste " .. tasksCompleted .. " tareas.", "primary")
    tasksCompleted = 0
end)

-- ============================
--       MI PROGRESO
-- ============================

RegisterNetEvent('qb-construction:client:showProgress', function()
    QBCore.Functions.TriggerCallback('qb-construction:server:getPlayerData', function(data)
        if not data then return end

        local menuItems = {
            {
                header = "📊 Tu Progreso",
                isMenuHeader = true,
            },
        }

        for _, level in pairs(Config.Levels) do
            local status = ""
            if data.grade == level.grade then
                status = " ✅ (ACTUAL)"
            elseif data.grade > level.grade then
                status = " ✔️"
            else
                status = " 🔒 (" .. level.xpRequired .. " XP)"
            end

            table.insert(menuItems, {
                header = level.icon .. " " .. level.name .. status,
                txt = "Tareas: " .. table.concat(level.tasks, ", ") .. " | Pago: $" .. level.payPerTask,
                isMenuHeader = true,
            })
        end

        table.insert(menuItems, {
            header = "XP Total: " .. data.xp .. " | Tareas completadas: " .. data.totalTasks,
            isMenuHeader = true,
        })

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-construction:client:openMenu" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

-- ============================
--    PROYECTOS COLECTIVOS
-- ============================

RegisterNetEvent('qb-construction:client:showProjects', function()
    QBCore.Functions.TriggerCallback('qb-construction:server:getProjects', function(projects)
        local menuItems = {
            {
                header = "📋 Proyectos Colectivos",
                txt = "Progreso de los proyectos en curso",
                isMenuHeader = true,
            },
        }

        for _, project in pairs(projects) do
            local percentage = math.floor((project.completed / project.totalTasks) * 100)
            local bar = ""
            local filled = math.floor(percentage / 5)
            for i = 1, 20 do
                bar = bar .. (i <= filled and "█" or "░")
            end

            table.insert(menuItems, {
                header = project.label,
                txt = project.description .. "<br>" .. bar .. " " .. percentage .. "% (" .. project.completed .. "/" .. project.totalTasks .. ")<br>Recompensa: $" .. project.reward,
                isMenuHeader = true,
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-construction:client:openMenu" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

-- Notificación de subida de nivel
RegisterNetEvent('qb-construction:client:levelUp', function(newLevel)
    Notify("🎉 ¡Felicidades! Has subido a " .. newLevel.icon .. " " .. newLevel.name, "success")
end)

-- Notificación de proyecto completado
RegisterNetEvent('qb-construction:client:projectComplete', function(projectLabel, reward)
    Notify("🏗️ ¡Proyecto " .. projectLabel .. " completado! Recompensa: $" .. reward, "success")
end)

-- ============================
--       INICIALIZACIÓN
-- ============================

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
    SpawnOffice()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    Cleanup()
    isWorking = false
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        Cleanup()
    end
end)
