local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local boardPed = nil
local boardBlip = nil
local trackingBlip = nil
local activeContracts = {}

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

local function Notify(msg, type)
    QBCore.Functions.Notify(msg, type or 'primary', 5000)
end

local function FormatMoney(amount)
    return "$" .. QBCore.Shared.GroupDigits(math.floor(amount))
end

local function RemoveTrackingBlip()
    if trackingBlip then
        RemoveBlip(trackingBlip)
        trackingBlip = nil
    end
end

-- ============================
--       SPAWN NPC/BLIP
-- ============================

local function SpawnBoard()
    local hash = LoadModel(Config.BountyBoard.npcModel)
    boardPed = CreatePed(4, hash, Config.BountyBoard.coords.x, Config.BountyBoard.coords.y, Config.BountyBoard.coords.z - 1.0, Config.BountyBoard.coords.w, false, true)
    SetEntityAsMissionEntity(boardPed, true, true)
    SetBlockingOfNonTemporaryEvents(boardPed, true)
    SetPedDiesWhenInjured(boardPed, false)
    SetPedCanRagdollFromPlayerImpact(boardPed, false)
    FreezeEntityPosition(boardPed, true)
    SetEntityInvincible(boardPed, true)

    if GetResourceState('qb-target') == 'started' then
        exports['qb-target']:AddTargetEntity(boardPed, {
            options = {{
                type = "client",
                event = "qb-bounty:client:openBoard",
                icon = "fas fa-crosshairs",
                label = "Tablero de Recompensas",
            }},
            distance = 2.5,
        })
    end

    if Config.Blip.enabled then
        boardBlip = AddBlipForCoord(Config.BountyBoard.coords.x, Config.BountyBoard.coords.y, Config.BountyBoard.coords.z)
        SetBlipSprite(boardBlip, Config.Blip.sprite)
        SetBlipColour(boardBlip, Config.Blip.color)
        SetBlipScale(boardBlip, Config.Blip.scale)
        SetBlipAsShortRange(boardBlip, true)
        BeginTextCommandSetBlipName("STRING")
        AddTextComponentString(Config.Blip.label)
        EndTextCommandSetBlipName(boardBlip)
    end
end

local function Cleanup()
    if boardPed and DoesEntityExist(boardPed) then DeleteEntity(boardPed) boardPed = nil end
    if boardBlip then RemoveBlip(boardBlip) boardBlip = nil end
    RemoveTrackingBlip()
end

-- ============================
--     MENÚ PRINCIPAL
-- ============================

RegisterNetEvent('qb-bounty:client:openBoard', function()
    QBCore.Functions.TriggerCallback('qb-bounty:server:getHunterInfo', function(info)
        if not info then return end

        local menuItems = {
            {
                header = "🎯 Cazarrecompensas",
                txt = info.titleIcon .. " " .. info.title .. " | Capturas: " .. info.captures ..
                    " | Contratos activos: " .. info.activeContracts .. "/" .. Config.Hunter.maxActiveBounties,
                isMenuHeader = true,
            },
            {
                header = "📋 Bounties Disponibles",
                txt = "Ver contratos de captura disponibles",
                params = { event = "qb-bounty:client:viewBounties" },
            },
            {
                header = "📂 Mis Contratos",
                txt = "Ver contratos que has aceptado",
                params = { event = "qb-bounty:client:myContracts" },
            },
            {
                header = "📊 Ranking",
                txt = "Los mejores cazarrecompensas",
                params = { event = "qb-bounty:client:viewRanking" },
            },
        }

        if Config.ManualBounty.enabled then
            table.insert(menuItems, {
                header = "💀 Poner Bounty",
                txt = "Poner recompensa sobre alguien",
                params = { event = "qb-bounty:client:placeBounty" },
            })
        end

        table.insert(menuItems, {
            header = "❌ Cerrar",
            params = { event = "qb-menu:client:closeMenu" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

-- ============================
--    BOUNTIES DISPONIBLES
-- ============================

RegisterNetEvent('qb-bounty:client:viewBounties', function()
    QBCore.Functions.TriggerCallback('qb-bounty:server:getAvailableBounties', function(bounties)
        local menuItems = {
            {
                header = "📋 Bounties Disponibles",
                txt = #bounties .. " contrato(s) disponible(s)",
                isMenuHeader = true,
            },
        }

        if #bounties == 0 then
            table.insert(menuItems, {
                header = "No hay bounties disponibles",
                txt = "Vuelve más tarde",
                isMenuHeader = true,
            })
        end

        for _, bounty in pairs(bounties) do
            local aliveBonus = math.floor(bounty.amount * Config.Rewards.bonusAlive)
            table.insert(menuItems, {
                header = "🎯 " .. bounty.targetName .. " | " .. FormatMoney(bounty.amount),
                txt = "Motivo: " .. bounty.reason .. "<br>💀 Muerto: " .. FormatMoney(bounty.amount) ..
                    " | 🤝 Vivo: " .. FormatMoney(aliveBonus) .. "<br>⏰ Expira: " .. bounty.expiresIn,
                params = {
                    event = "qb-bounty:client:acceptBounty",
                    args = { bountyId = bounty.id, targetName = bounty.targetName },
                },
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-bounty:client:openBoard" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-bounty:client:acceptBounty', function(data)
    TriggerServerEvent('qb-bounty:server:acceptBounty', data.bountyId)
end)

-- ============================
--     MIS CONTRATOS
-- ============================

RegisterNetEvent('qb-bounty:client:myContracts', function()
    QBCore.Functions.TriggerCallback('qb-bounty:server:getMyContracts', function(contracts)
        local menuItems = {
            {
                header = "📂 Mis Contratos Activos",
                txt = #contracts .. " contrato(s)",
                isMenuHeader = true,
            },
        }

        for _, contract in pairs(contracts) do
            table.insert(menuItems, {
                header = "🎯 " .. contract.targetName .. " | " .. FormatMoney(contract.amount),
                txt = "Estado: " .. contract.status .. " | Última zona: " .. (contract.lastZone or "Desconocida"),
                params = {
                    event = "qb-bounty:client:contractActions",
                    args = { bountyId = contract.id, targetCitizenid = contract.targetCitizenid, targetName = contract.targetName },
                },
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-bounty:client:openBoard" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-bounty:client:contractActions', function(data)
    local menuItems = {
        {
            header = "🎯 Contrato: " .. data.targetName,
            isMenuHeader = true,
        },
        {
            header = "📡 Rastrear Objetivo",
            txt = "Obtener la zona aproximada del objetivo",
            params = {
                event = "qb-bounty:client:trackTarget",
                args = data,
            },
        },
        {
            header = "🚫 Abandonar Contrato",
            txt = "Cancelar este contrato (penalización: $" .. Config.Rewards.failPenalty .. ")",
            params = {
                event = "qb-bounty:client:abandonContract",
                args = data,
            },
        },
        {
            header = "⬅️ Volver",
            params = { event = "qb-bounty:client:myContracts" },
        },
    }

    exports['qb-menu']:openMenu(menuItems)
end)

-- ============================
--    RASTREAR OBJETIVO
-- ============================

RegisterNetEvent('qb-bounty:client:trackTarget', function(data)
    QBCore.Functions.TriggerCallback('qb-bounty:server:trackTarget', function(result)
        if not result then
            Notify("❌ No se pudo rastrear al objetivo. Puede estar offline.", "error")
            return
        end

        if result.cooldown then
            Notify("⏱️ Rastreo en cooldown. Espera " .. result.remaining .. " segundos.", "error")
            return
        end

        RemoveTrackingBlip()

        -- Crear blip de zona aproximada
        trackingBlip = AddBlipForRadius(result.zone.x, result.zone.y, result.zone.z, Config.Hunter.trackingRadius)
        SetBlipColour(trackingBlip, 1)
        SetBlipAlpha(trackingBlip, 100)

        Notify("📡 Objetivo localizado en zona: " .. result.zoneName .. ". Señal activa por 3 minutos.", "success")

        -- Eliminar blip después de 3 minutos
        SetTimeout(180000, function()
            RemoveTrackingBlip()
            Notify("📡 Señal de rastreo expirada.", "primary")
        end)
    end, data.targetCitizenid, data.bountyId)
end)

-- ============================
--    ABANDONAR CONTRATO
-- ============================

RegisterNetEvent('qb-bounty:client:abandonContract', function(data)
    TriggerServerEvent('qb-bounty:server:abandonContract', data.bountyId)
end)

-- ============================
--    PONER BOUNTY MANUAL
-- ============================

RegisterNetEvent('qb-bounty:client:placeBounty', function()
    local dialog = exports['qb-input']:ShowInput({
        header = "💀 Poner Bounty",
        submitText = "Publicar",
        inputs = {
            {
                type = 'number',
                isRequired = true,
                name = 'targetId',
                text = 'ID del jugador objetivo',
            },
            {
                type = 'number',
                isRequired = true,
                name = 'amount',
                text = 'Recompensa (mín: $' .. Config.ManualBounty.minAmount .. ', máx: $' .. Config.ManualBounty.maxAmount .. ')',
            },
            {
                type = 'text',
                isRequired = true,
                name = 'reason',
                text = 'Motivo del bounty',
            },
        },
    })

    if not dialog then return end
    local targetId = tonumber(dialog.targetId)
    local amount = tonumber(dialog.amount)
    local reason = dialog.reason

    if not targetId or not amount or not reason then return end

    if amount < Config.ManualBounty.minAmount or amount > Config.ManualBounty.maxAmount then
        Notify("Cantidad fuera de rango.", "error")
        return
    end

    TriggerServerEvent('qb-bounty:server:placeBounty', targetId, amount, reason)
end)

-- ============================
--       RANKING
-- ============================

RegisterNetEvent('qb-bounty:client:viewRanking', function()
    QBCore.Functions.TriggerCallback('qb-bounty:server:getRanking', function(ranking)
        local menuItems = {
            {
                header = "📊 Ranking de Cazarrecompensas",
                txt = "Los mejores cazadores de Los Santos",
                isMenuHeader = true,
            },
        }

        for i, hunter in pairs(ranking) do
            table.insert(menuItems, {
                header = "#" .. i .. " " .. hunter.titleIcon .. " " .. hunter.name,
                txt = "Capturas: " .. hunter.captures .. " | Ganancias: " .. FormatMoney(hunter.earnings),
                isMenuHeader = true,
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-bounty:client:openBoard" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

-- ============================
--   CAPTURAR OBJETIVO
-- ============================

RegisterNetEvent('qb-bounty:client:captureTarget', function(data)
    Notify("🎯 Capturando objetivo...", "primary")

    if GetResourceState('progressbar') == 'started' then
        exports['progressbar']:Progress({
            name = "capture_bounty",
            duration = Config.Hunter.captureTime,
            label = "Capturando objetivo",
            useWhileDead = false,
            canCancel = true,
            controlDisables = { disableMouse = false, disableMovement = true, disableCombat = true },
        }, function(cancelled)
            if not cancelled then
                TriggerServerEvent('qb-bounty:server:captureTarget', data.bountyId, data.targetId, true)
            end
        end)
    else
        Wait(Config.Hunter.captureTime)
        TriggerServerEvent('qb-bounty:server:captureTarget', data.bountyId, data.targetId, true)
    end
end)

-- Notificaciones
RegisterNetEvent('qb-bounty:client:bountyOnYou', function(amount)
    Notify("⚠️ ¡Alguien ha puesto una recompensa de " .. FormatMoney(amount) .. " sobre tu cabeza!", "error")
    PlaySoundFrontend(-1, "CHECKPOINT_MISSED", "HUD_MINI_GAME_SOUNDSET", false)
end)

RegisterNetEvent('qb-bounty:client:bountyCompleted', function(amount)
    Notify("💰 ¡Bounty completado! Recompensa: " .. FormatMoney(amount), "success")
end)

-- ============================
--    PROXIMITY CHECK
-- ============================

CreateThread(function()
    while true do
        Wait(5000)
        PlayerData = QBCore.Functions.GetPlayerData()
        if not PlayerData or not PlayerData.citizenid then goto continue end

        -- Verificar si estamos cerca de un objetivo de bounty
        QBCore.Functions.TriggerCallback('qb-bounty:server:checkNearbyTargets', function(nearbyTargets)
            if nearbyTargets and #nearbyTargets > 0 then
                for _, target in pairs(nearbyTargets) do
                    Notify("🎯 ¡Tu objetivo " .. target.name .. " está cerca!", "success")
                end
            end
        end)

        ::continue::
        Wait(25000)
    end
end)

-- ============================
--       INICIALIZACIÓN
-- ============================

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
    SpawnBoard()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    Cleanup()
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        Cleanup()
    end
end)
