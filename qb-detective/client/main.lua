local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local labPed = nil
local labBlip = nil
local evidenceMarkers = {} -- { [evidenceId] = blip }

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

local function IsDetective()
    PlayerData = QBCore.Functions.GetPlayerData()
    return PlayerData.job
        and PlayerData.job.name == Config.RequiredJob
        and PlayerData.job.grade
        and PlayerData.job.grade.level >= Config.MinGrade
end

-- ============================
--       SPAWN LAB
-- ============================

local function SpawnLab()
    local hash = LoadModel(Config.Lab.npcModel)
    labPed = CreatePed(4, hash, Config.Lab.coords.x, Config.Lab.coords.y, Config.Lab.coords.z - 1.0, Config.Lab.coords.w, false, true)
    SetEntityAsMissionEntity(labPed, true, true)
    SetBlockingOfNonTemporaryEvents(labPed, true)
    SetPedDiesWhenInjured(labPed, false)
    SetPedCanRagdollFromPlayerImpact(labPed, false)
    FreezeEntityPosition(labPed, true)
    SetEntityInvincible(labPed, true)

    if GetResourceState('qb-target') == 'started' then
        exports['qb-target']:AddTargetEntity(labPed, {
            options = {
                {
                    type = "client",
                    event = "qb-detective:client:openLab",
                    icon = "fas fa-microscope",
                    label = "Laboratorio Forense",
                    job = Config.RequiredJob,
                },
            },
            distance = 2.5,
        })
    end

    if Config.Lab.blip then
        labBlip = AddBlipForCoord(Config.Lab.coords.x, Config.Lab.coords.y, Config.Lab.coords.z)
        SetBlipSprite(labBlip, Config.Lab.blip.sprite)
        SetBlipColour(labBlip, Config.Lab.blip.color)
        SetBlipScale(labBlip, Config.Lab.blip.scale)
        SetBlipAsShortRange(labBlip, true)
        BeginTextCommandSetBlipName("STRING")
        AddTextComponentString(Config.Lab.blip.label)
        EndTextCommandSetBlipName(labBlip)
    end
end

local function Cleanup()
    if labPed and DoesEntityExist(labPed) then DeleteEntity(labPed) labPed = nil end
    if labBlip then RemoveBlip(labBlip) labBlip = nil end
    for _, blip in pairs(evidenceMarkers) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
    evidenceMarkers = {}
end

-- ============================
--     MENÚ LABORATORIO
-- ============================

RegisterNetEvent('qb-detective:client:openLab', function()
    if not IsDetective() then
        Notify("No tienes acceso al laboratorio.", "error")
        return
    end

    local menuItems = {
        {
            header = "🔬 Laboratorio Forense",
            txt = "Análisis de evidencia criminal",
            isMenuHeader = true,
        },
        {
            header = "🔍 Analizar Evidencia",
            txt = "Analizar evidencia recogida en escenas del crimen",
            params = { event = "qb-detective:client:analyzeEvidence" },
        },
        {
            header = "📋 Casos Abiertos",
            txt = "Ver crímenes con evidencia registrada",
            params = { event = "qb-detective:client:openCases" },
        },
        {
            header = "📹 Revisar Cámaras",
            txt = "Revisar grabaciones de cámaras de seguridad",
            params = { event = "qb-detective:client:reviewCameras" },
        },
        {
            header = "🛒 Comprar Suministros",
            txt = "Adquirir kits de investigación",
            params = { event = "qb-detective:client:buySupplies" },
        },
        {
            header = "❌ Cerrar",
            params = { event = "qb-menu:client:closeMenu" },
        },
    }

    exports['qb-menu']:openMenu(menuItems)
end)

-- ============================
--    ANALIZAR EVIDENCIA
-- ============================

RegisterNetEvent('qb-detective:client:analyzeEvidence', function()
    QBCore.Functions.TriggerCallback('qb-detective:server:getCollectedEvidence', function(evidenceList)
        if not evidenceList or #evidenceList == 0 then
            Notify("No tienes evidencia para analizar.", "primary")
            return
        end

        local menuItems = {
            {
                header = "🔬 Evidencia Recopilada",
                txt = "Selecciona una evidencia para analizar",
                isMenuHeader = true,
            },
        }

        for _, evidence in pairs(evidenceList) do
            local evType = Config.EvidenceTypes[evidence.type]
            local statusLabel = evidence.analyzed and "✅ Analizada" or "⏳ Pendiente"
            table.insert(menuItems, {
                header = (evType and evType.label or evidence.type) .. " | " .. statusLabel,
                txt = "Caso #" .. evidence.caseId .. " | " .. evidence.crimeType .. "<br>" .. (evidence.result or "Sin analizar"),
                params = {
                    event = "qb-detective:client:startAnalysis",
                    args = { evidenceId = evidence.id, type = evidence.type, analyzed = evidence.analyzed },
                },
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-detective:client:openLab" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-detective:client:startAnalysis', function(data)
    if data.analyzed then
        Notify("Esta evidencia ya fue analizada.", "primary")
        return
    end

    local evType = Config.EvidenceTypes[data.type]
    if not evType then return end

    Notify("🔬 Analizando " .. evType.label .. "...", "primary")

    local ped = PlayerPedId()
    LoadAnimDict("amb@world_human_clipboard@male@idle_a")
    TaskPlayAnim(ped, "amb@world_human_clipboard@male@idle_a", "idle_a", 8.0, -8.0, -1, 1, 0, false, false, false)

    if GetResourceState('progressbar') == 'started' then
        exports['progressbar']:Progress({
            name = "analyze_evidence",
            duration = evType.analysisTime,
            label = "Analizando " .. evType.label,
            useWhileDead = false,
            canCancel = true,
            controlDisables = { disableMouse = false, disableMovement = true, disableCombat = true },
        }, function(cancelled)
            ClearPedTasks(ped)
            if not cancelled then
                TriggerServerEvent('qb-detective:server:analyzeEvidence', data.evidenceId)
            end
        end)
    else
        Wait(evType.analysisTime)
        ClearPedTasks(ped)
        TriggerServerEvent('qb-detective:server:analyzeEvidence', data.evidenceId)
    end
end)

-- ============================
--     CASOS ABIERTOS
-- ============================

RegisterNetEvent('qb-detective:client:openCases', function()
    QBCore.Functions.TriggerCallback('qb-detective:server:getCases', function(cases)
        if not cases or #cases == 0 then
            Notify("No hay casos abiertos.", "primary")
            return
        end

        local menuItems = {
            {
                header = "📋 Casos Abiertos",
                txt = #cases .. " caso(s) con evidencia",
                isMenuHeader = true,
            },
        }

        for _, caseData in pairs(cases) do
            table.insert(menuItems, {
                header = "Caso #" .. caseData.id .. " | " .. caseData.crimeLabel,
                txt = "📍 " .. string.format("%.0f, %.0f, %.0f", caseData.x, caseData.y, caseData.z) ..
                    "<br>Evidencias: " .. caseData.evidenceCount .. " | Analizadas: " .. caseData.analyzedCount ..
                    "<br>Sospechosos: " .. (caseData.suspects or "Desconocido"),
                params = {
                    event = "qb-detective:client:markCase",
                    args = { x = caseData.x, y = caseData.y, z = caseData.z, id = caseData.id },
                },
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-detective:client:openLab" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-detective:client:markCase', function(data)
    SetNewWaypoint(data.x, data.y)
    Notify("📍 Ubicación del caso #" .. data.id .. " marcada en el GPS", "primary")
end)

-- ============================
--    REVISAR CÁMARAS
-- ============================

RegisterNetEvent('qb-detective:client:reviewCameras', function()
    local menuItems = {
        {
            header = "📹 Cámaras de Seguridad",
            txt = "Revisar grabaciones cercanas a escenas del crimen",
            isMenuHeader = true,
        },
    }

    for i, cam in pairs(Config.SecurityCameras) do
        table.insert(menuItems, {
            header = cam.label,
            txt = "Radio de cobertura: " .. cam.radius .. "m",
            params = {
                event = "qb-detective:client:checkCamera",
                args = { cameraIndex = i },
            },
        })
    end

    table.insert(menuItems, {
        header = "⬅️ Volver",
        params = { event = "qb-detective:client:openLab" },
    })

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-detective:client:checkCamera', function(data)
    QBCore.Functions.TriggerCallback('qb-detective:server:checkCamera', function(recordings)
        if not recordings or #recordings == 0 then
            Notify("📹 No hay grabaciones relevantes en esta cámara.", "primary")
            return
        end

        local menuItems = {
            {
                header = "📹 Grabaciones Encontradas",
                isMenuHeader = true,
            },
        }

        for _, rec in pairs(recordings) do
            table.insert(menuItems, {
                header = rec.crimeLabel .. " | " .. rec.timeAgo,
                txt = "Sospechoso: " .. rec.description,
                isMenuHeader = true,
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-detective:client:reviewCameras" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end, data.cameraIndex)
end)

-- ============================
--    COMPRAR SUMINISTROS
-- ============================

RegisterNetEvent('qb-detective:client:buySupplies', function()
    local menuItems = {
        {
            header = "🛒 Suministros Forenses",
            txt = "Material de investigación",
            isMenuHeader = true,
        },
    }

    for itemName, itemData in pairs(Config.Items) do
        table.insert(menuItems, {
            header = itemData.label .. " - $" .. itemData.price,
            params = {
                event = "qb-detective:client:purchaseSupply",
                args = { item = itemName, price = itemData.price, label = itemData.label },
            },
        })
    end

    table.insert(menuItems, {
        header = "⬅️ Volver",
        params = { event = "qb-detective:client:openLab" },
    })

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-detective:client:purchaseSupply', function(data)
    TriggerServerEvent('qb-detective:server:buySupply', data.item, data.price)
end)

-- ============================
--   RECOGER EVIDENCIA EN ESCENA
-- ============================

RegisterNetEvent('qb-detective:client:collectEvidence', function(data)
    if not IsDetective() then
        Notify("Solo detectives pueden recoger evidencia.", "error")
        return
    end

    local evType = Config.EvidenceTypes[data.type]
    if not evType then return end

    -- Verificar item requerido
    if evType.requiredItem then
        QBCore.Functions.TriggerCallback('qb-detective:server:hasItem', function(hasItem)
            if not hasItem then
                Notify("Necesitas: " .. (Config.Items[evType.requiredItem] and Config.Items[evType.requiredItem].label or evType.requiredItem), "error")
                return
            end
            StartCollecting(data, evType)
        end, evType.requiredItem)
    else
        StartCollecting(data, evType)
    end
end)

function StartCollecting(data, evType)
    local ped = PlayerPedId()
    LoadAnimDict("anim@gangops@facility@servers@bodysearch@")
    TaskPlayAnim(ped, "anim@gangops@facility@servers@bodysearch@", "player_search", 8.0, -8.0, -1, 1, 0, false, false, false)

    Notify("🔍 Recogiendo " .. evType.label .. "...", "primary")

    if GetResourceState('progressbar') == 'started' then
        exports['progressbar']:Progress({
            name = "collect_evidence",
            duration = evType.collectTime,
            label = "Recogiendo " .. evType.label,
            useWhileDead = false,
            canCancel = true,
            controlDisables = { disableMouse = false, disableMovement = true, disableCombat = true },
        }, function(cancelled)
            ClearPedTasks(ped)
            if not cancelled then
                TriggerServerEvent('qb-detective:server:collectEvidence', data.evidenceId)
                Notify("✅ Evidencia recogida: " .. evType.label, "success")
            end
        end)
    else
        Wait(evType.collectTime)
        ClearPedTasks(ped)
        TriggerServerEvent('qb-detective:server:collectEvidence', data.evidenceId)
        Notify("✅ Evidencia recogida: " .. evType.label, "success")
    end
end

-- ============================
--   LIMPIAR EVIDENCIA (CRIMINAL)
-- ============================

RegisterNetEvent('qb-detective:client:cleanEvidence', function()
    QBCore.Functions.TriggerCallback('qb-detective:server:hasItem', function(hasItem)
        if not hasItem then
            Notify("Necesitas lejía para limpiar evidencia.", "error")
            return
        end

        local ped = PlayerPedId()
        Notify("🧹 Limpiando evidencia cercana...", "primary")

        if GetResourceState('progressbar') == 'started' then
            exports['progressbar']:Progress({
                name = "clean_evidence",
                duration = Config.CleanTime,
                label = "Limpiando evidencia",
                useWhileDead = false,
                canCancel = true,
                controlDisables = { disableMouse = false, disableMovement = true, disableCombat = true },
            }, function(cancelled)
                if not cancelled then
                    local coords = GetEntityCoords(ped)
                    TriggerServerEvent('qb-detective:server:cleanEvidence', coords.x, coords.y, coords.z)
                end
            end)
        else
            Wait(Config.CleanTime)
            local coords = GetEntityCoords(ped)
            TriggerServerEvent('qb-detective:server:cleanEvidence', coords.x, coords.y, coords.z)
        end
    end, Config.CleaningItem)
end)

-- Notificación de nueva evidencia encontrada
RegisterNetEvent('qb-detective:client:evidenceNearby', function(count)
    if IsDetective() then
        Notify("🔍 Hay " .. count .. " evidencia(s) cerca de ti sin recoger.", "primary")
    end
end)

-- Resultado de análisis
RegisterNetEvent('qb-detective:client:analysisResult', function(result)
    Notify("🔬 Resultado: " .. result, "success")
end)

-- ============================
--       INICIALIZACIÓN
-- ============================

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
    SpawnLab()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    Cleanup()
end)

RegisterNetEvent('QBCore:Client:OnJobUpdate', function(JobInfo)
    PlayerData.job = JobInfo
end)

-- Comando para limpiar evidencia (criminales)
RegisterCommand('limpiar', function()
    TriggerEvent('qb-detective:client:cleanEvidence')
end, false)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        Cleanup()
    end
end)
