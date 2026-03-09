local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local organizerPed = nil
local fightBlip = nil
local currentLocation = nil
local inFight = false
local opponentId = nil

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

-- ============================
--       SPAWN NPC
-- ============================

local function SpawnOrganizer(location)
    if organizerPed and DoesEntityExist(organizerPed) then
        DeleteEntity(organizerPed)
    end

    local hash = LoadModel(Config.OrganizerModel)
    local npc = location.npcCoords
    organizerPed = CreatePed(4, hash, npc.x, npc.y, npc.z - 1.0, npc.w, false, true)
    SetEntityAsMissionEntity(organizerPed, true, true)
    SetBlockingOfNonTemporaryEvents(organizerPed, true)
    SetPedDiesWhenInjured(organizerPed, false)
    SetPedCanRagdollFromPlayerImpact(organizerPed, false)
    FreezeEntityPosition(organizerPed, true)
    SetEntityInvincible(organizerPed, true)

    if GetResourceState('qb-target') == 'started' then
        exports['qb-target']:AddTargetEntity(organizerPed, {
            options = {{
                type = "client",
                event = "qb-underground:client:openMenu",
                icon = "fas fa-fist-raised",
                label = "Peleas Clandestinas",
            }},
            distance = 2.5,
        })
    end
end

local function CreateFightBlip(coords)
    if fightBlip then RemoveBlip(fightBlip) end
    fightBlip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(fightBlip, Config.Blip.sprite)
    SetBlipColour(fightBlip, Config.Blip.color)
    SetBlipScale(fightBlip, Config.Blip.scale)
    SetBlipAsShortRange(fightBlip, true)
    BeginTextCommandSetBlipName("STRING")
    AddTextComponentString(Config.Blip.label)
    EndTextCommandSetBlipName(fightBlip)
end

local function Cleanup()
    if organizerPed and DoesEntityExist(organizerPed) then DeleteEntity(organizerPed) organizerPed = nil end
    if fightBlip then RemoveBlip(fightBlip) fightBlip = nil end
    inFight = false
end

-- ============================
--     MENÚ PRINCIPAL
-- ============================

RegisterNetEvent('qb-underground:client:openMenu', function()
    QBCore.Functions.TriggerCallback('qb-underground:server:getInfo', function(info)
        if not info then return end

        local menuItems = {
            {
                header = "🥊 Peleas Clandestinas",
                txt = "👤 Tu ranking: " .. info.title .. " | Victorias: " .. info.wins .. " | Derrotas: " .. info.losses,
                isMenuHeader = true,
            },
            {
                header = "⚔️ Inscribirse para Pelear",
                txt = "Inscripción: $" .. Config.Fight.entryFee .. " | Solo puños",
                params = { event = "qb-underground:client:joinFight" },
            },
            {
                header = "📊 Ranking",
                txt = "Ver el ranking de peleadores",
                params = { event = "qb-underground:client:viewRanking" },
            },
        }

        if Config.Betting.enabled then
            table.insert(menuItems, {
                header = "💰 Apostar",
                txt = "Apostar en la próxima pelea",
                params = { event = "qb-underground:client:placeBet" },
            })
        end

        if info.activeFight then
            table.insert(menuItems, {
                header = "👀 Ver Pelea Actual",
                txt = info.activeFight.fighter1 .. " vs " .. info.activeFight.fighter2,
                isMenuHeader = true,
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
--     INSCRIBIRSE
-- ============================

RegisterNetEvent('qb-underground:client:joinFight', function()
    TriggerServerEvent('qb-underground:server:joinQueue')
end)

-- ============================
--     RANKING
-- ============================

RegisterNetEvent('qb-underground:client:viewRanking', function()
    QBCore.Functions.TriggerCallback('qb-underground:server:getRanking', function(ranking)
        local menuItems = {
            {
                header = "📊 Ranking de Peleadores",
                txt = "Los mejores luchadores clandestinos",
                isMenuHeader = true,
            },
        }

        for i, fighter in pairs(ranking) do
            table.insert(menuItems, {
                header = "#" .. i .. " " .. fighter.title .. " " .. fighter.name,
                txt = "Victorias: " .. fighter.wins .. " | Derrotas: " .. fighter.losses ..
                    " | Ratio: " .. fighter.ratio,
                isMenuHeader = true,
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-underground:client:openMenu" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

-- ============================
--     APUESTAS
-- ============================

RegisterNetEvent('qb-underground:client:placeBet', function()
    QBCore.Functions.TriggerCallback('qb-underground:server:getActiveFighters', function(fighters)
        if not fighters or #fighters < 2 then
            Notify("No hay pelea activa para apostar.", "error")
            return
        end

        local menuItems = {
            {
                header = "💰 Apostar",
                txt = "Min: $" .. Config.Betting.minBet .. " | Max: $" .. Config.Betting.maxBet,
                isMenuHeader = true,
            },
        }

        for _, fighter in pairs(fighters) do
            table.insert(menuItems, {
                header = "Apostar por: " .. fighter.name .. " (" .. fighter.title .. ")",
                params = {
                    event = "qb-underground:client:confirmBet",
                    args = { fighterId = fighter.id, name = fighter.name },
                },
            })
        end

        table.insert(menuItems, {
            header = "❌ Cancelar",
            params = { event = "qb-menu:client:closeMenu" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-underground:client:confirmBet', function(data)
    local dialog = exports['qb-input']:ShowInput({
        header = "💰 Apostar por " .. data.name,
        submitText = "Apostar",
        inputs = {{
            type = 'number',
            isRequired = true,
            name = 'amount',
            text = 'Cantidad a apostar',
        }},
    })

    if not dialog then return end
    local amount = tonumber(dialog.amount)
    if not amount or amount < Config.Betting.minBet or amount > Config.Betting.maxBet then
        Notify("Apuesta fuera de rango.", "error")
        return
    end

    TriggerServerEvent('qb-underground:server:placeBet', data.fighterId, amount)
end)

-- ============================
--    CONTROL DE PELEA
-- ============================

RegisterNetEvent('qb-underground:client:fightStart', function(opponentServerId, countdown)
    inFight = true
    opponentId = opponentServerId

    -- Desarmar al jugador si no se permiten armas
    if not Config.Fight.weaponsAllowed then
        local ped = PlayerPedId()
        RemoveAllPedWeapons(ped, true)
    end

    -- Cuenta regresiva
    for i = countdown, 1, -1 do
        Notify("⏱️ La pelea comienza en " .. i .. "...", "primary")
        Wait(1000)
    end

    Notify("🥊 ¡PELEA!", "success")
    PlaySoundFrontend(-1, "ROUND_ENDING_STINGER_CUSTOM", "CELEBRATION_SOUNDSET", false)

    -- Thread para verificar límites del ring
    CreateThread(function()
        while inFight do
            if currentLocation then
                local playerCoords = GetEntityCoords(PlayerPedId())
                local dist = #(playerCoords - currentLocation.ringCenter)
                if dist > currentLocation.ringRadius then
                    Notify("⚠️ ¡Vuelve al ring!", "error")
                    -- Empujar al jugador de vuelta
                    local dir = currentLocation.ringCenter - playerCoords
                    local norm = dir / #dir
                    SetEntityVelocity(PlayerPedId(), norm.x * 5.0, norm.y * 5.0, 1.0)
                end
            end
            Wait(1000)
        end
    end)
end)

RegisterNetEvent('qb-underground:client:fightEnd', function(winnerId, result)
    inFight = false
    opponentId = nil

    if result == "win" then
        Notify("🏆 ¡VICTORIA! Has ganado la pelea.", "success")
    elseif result == "lose" then
        Notify("💀 Has perdido la pelea.", "error")
    elseif result == "draw" then
        Notify("🤝 La pelea terminó en empate.", "primary")
    end

    -- Curar después de la pelea
    if Config.Fight.healAfterFight then
        Wait(3000)
        SetEntityHealth(PlayerPedId(), 200)
        Notify("💊 Has sido curado después de la pelea.", "success")
    end
end)

-- ============================
--    REDADA POLICIAL
-- ============================

RegisterNetEvent('qb-underground:client:raidWarning', function()
    Notify("🚨 ¡REDADA POLICIAL! ¡La policía está en camino! ¡Corre!", "error")
    PlaySoundFrontend(-1, "CHECKPOINT_MISSED", "HUD_MINI_GAME_SOUNDSET", false)

    -- Detener pelea
    inFight = false
    opponentId = nil

    -- Dar tiempo para escapar
    CreateThread(function()
        local escapeTime = Config.PoliceRaid.warningTime
        for i = escapeTime, 1, -1 do
            Notify("🚨 Policía llega en " .. i .. " segundos", "error")
            Wait(1000)
        end

        -- Verificar si el jugador escapó
        if currentLocation then
            local dist = #(GetEntityCoords(PlayerPedId()) - currentLocation.center)
            if dist < Config.PoliceRaid.escapeRadius then
                TriggerServerEvent('qb-underground:server:caughtInRaid')
            else
                Notify("✅ ¡Escapaste de la redada!", "success")
            end
        end
    end)
end)

-- Notificación para policías
RegisterNetEvent('qb-underground:client:policeAlert', function(coords)
    if PlayerData.job and PlayerData.job.name == "police" then
        Notify(Config.PoliceRaid.policeAlertMessage, "primary")
        SetNewWaypoint(coords.x, coords.y)
    end
end)

-- Resultado de apuesta
RegisterNetEvent('qb-underground:client:betResult', function(won, amount)
    if won then
        Notify("💰 ¡Ganaste tu apuesta! +" .. amount .. " fichas", "success")
    else
        Notify("😔 Perdiste tu apuesta.", "error")
    end
end)

-- ============================
--    ACTUALIZAR UBICACIÓN
-- ============================

RegisterNetEvent('qb-underground:client:updateLocation', function(locationIndex)
    local location = Config.FightLocations[locationIndex]
    if not location then return end

    currentLocation = location
    Cleanup()
    SpawnOrganizer(location)
    CreateFightBlip(location.center)
end)

-- ============================
--       INICIALIZACIÓN
-- ============================

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
    QBCore.Functions.TriggerCallback('qb-underground:server:getCurrentLocation', function(locationIndex)
        if locationIndex then
            currentLocation = Config.FightLocations[locationIndex]
            if currentLocation then
                SpawnOrganizer(currentLocation)
                CreateFightBlip(currentLocation.center)
            end
        end
    end)
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    Cleanup()
end)

RegisterNetEvent('QBCore:Client:OnJobUpdate', function(JobInfo)
    PlayerData.job = JobInfo
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        Cleanup()
    end
end)
