local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local casinoPeds = {}
local casinoBlip = nil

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
--       SPAWN NPCs
-- ============================

local function SpawnCasinoNPCs()
    for _, npcData in pairs(Config.NPCs) do
        local hash = LoadModel(npcData.model)
        local ped = CreatePed(4, hash, npcData.coords.x, npcData.coords.y, npcData.coords.z - 1.0, npcData.coords.w, false, true)
        SetEntityAsMissionEntity(ped, true, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetPedDiesWhenInjured(ped, false)
        SetPedCanRagdollFromPlayerImpact(ped, false)
        FreezeEntityPosition(ped, true)
        SetEntityInvincible(ped, true)
        table.insert(casinoPeds, ped)
    end

    -- Target para Ruleta
    if GetResourceState('qb-target') == 'started' then
        exports['qb-target']:AddTargetEntity(casinoPeds[1], {
            options = {{
                type = "client",
                event = "qb-casino:client:openRoulette",
                icon = "fas fa-circle-notch",
                label = "Jugar Ruleta",
            }},
            distance = 2.5,
        })

        exports['qb-target']:AddTargetEntity(casinoPeds[2], {
            options = {{
                type = "client",
                event = "qb-casino:client:openBlackjack",
                icon = "fas fa-cards",
                label = "Jugar Blackjack",
            }},
            distance = 2.5,
        })

        exports['qb-target']:AddTargetEntity(casinoPeds[3], {
            options = {{
                type = "client",
                event = "qb-casino:client:openSlots",
                icon = "fas fa-slot-machine",
                label = "Jugar Tragamonedas",
            }},
            distance = 2.5,
        })

        exports['qb-target']:AddTargetEntity(casinoPeds[4], {
            options = {
                {
                    type = "client",
                    event = "qb-casino:client:buyChips",
                    icon = "fas fa-coins",
                    label = "Comprar Fichas",
                },
                {
                    type = "client",
                    event = "qb-casino:client:sellChips",
                    icon = "fas fa-money-bill",
                    label = "Vender Fichas",
                },
            },
            distance = 2.5,
        })
    end
end

local function DeleteCasinoNPCs()
    for _, ped in pairs(casinoPeds) do
        if DoesEntityExist(ped) then DeleteEntity(ped) end
    end
    casinoPeds = {}
end

local function CreateCasinoBlip()
    if not Config.Blip.enabled then return end
    casinoBlip = AddBlipForCoord(Config.CasinoLocation.x, Config.CasinoLocation.y, Config.CasinoLocation.z)
    SetBlipSprite(casinoBlip, Config.Blip.sprite)
    SetBlipColour(casinoBlip, Config.Blip.color)
    SetBlipScale(casinoBlip, Config.Blip.scale)
    SetBlipAsShortRange(casinoBlip, true)
    BeginTextCommandSetBlipName("STRING")
    AddTextComponentString(Config.Blip.label)
    EndTextCommandSetBlipName(casinoBlip)
end

-- ============================
--      COMPRA/VENTA FICHAS
-- ============================

RegisterNetEvent('qb-casino:client:buyChips', function()
    local dialog = exports['qb-input']:ShowInput({
        header = "💰 Comprar Fichas de Casino",
        submitText = "Comprar",
        inputs = {
            {
                type = 'number',
                isRequired = true,
                name = 'amount',
                text = 'Cantidad de fichas ($' .. Config.Chips.buyRate .. ' por ficha)',
            },
        },
    })

    if not dialog then return end
    local amount = tonumber(dialog.amount)
    if not amount or amount <= 0 then
        Notify("Cantidad inválida", "error")
        return
    end

    TriggerServerEvent('qb-casino:server:buyChips', amount)
end)

RegisterNetEvent('qb-casino:client:sellChips', function()
    local dialog = exports['qb-input']:ShowInput({
        header = "💵 Vender Fichas de Casino",
        submitText = "Vender",
        inputs = {
            {
                type = 'number',
                isRequired = true,
                name = 'amount',
                text = 'Cantidad de fichas (recibes $' .. Config.Chips.sellRate .. ' por ficha)',
            },
        },
    })

    if not dialog then return end
    local amount = tonumber(dialog.amount)
    if not amount or amount <= 0 then
        Notify("Cantidad inválida", "error")
        return
    end

    TriggerServerEvent('qb-casino:server:sellChips', amount)
end)

-- ============================
--         RULETA
-- ============================

RegisterNetEvent('qb-casino:client:openRoulette', function()
    local betTypes = Config.Roulette.betTypes
    local menuItems = {
        {
            header = "🎡 Ruleta",
            txt = "Apuesta mín: $" .. Config.Roulette.minBet .. " | máx: $" .. Config.Roulette.maxBet,
            isMenuHeader = true,
        },
    }

    for _, bet in pairs(betTypes) do
        table.insert(menuItems, {
            header = bet.label .. " (x" .. bet.multiplier .. ")",
            txt = "Seleccionar tipo de apuesta",
            params = {
                event = "qb-casino:client:placeBetRoulette",
                args = { betType = bet.id, multiplier = bet.multiplier, label = bet.label },
            },
        })
    end

    table.insert(menuItems, {
        header = "❌ Salir",
        params = { event = "qb-menu:client:closeMenu" },
    })

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-casino:client:placeBetRoulette', function(data)
    local dialog = exports['qb-input']:ShowInput({
        header = "🎡 Apostar en: " .. data.label,
        submitText = "Apostar",
        inputs = {
            {
                type = 'number',
                isRequired = true,
                name = 'bet',
                text = 'Cantidad de fichas a apostar',
            },
        },
    })

    if not dialog then return end
    local bet = tonumber(dialog.bet)
    if not bet or bet < Config.Roulette.minBet or bet > Config.Roulette.maxBet then
        Notify("Apuesta fuera de rango ($" .. Config.Roulette.minBet .. "-$" .. Config.Roulette.maxBet .. ")", "error")
        return
    end

    TriggerServerEvent('qb-casino:server:playRoulette', data.betType, bet)
end)

RegisterNetEvent('qb-casino:client:rouletteResult', function(number, color, won, winnings)
    local colorEmoji = color == "red" and "🔴" or (color == "green" and "🟢" or "⚫")
    Notify(colorEmoji .. " La ruleta cayó en " .. number .. " (" .. color .. ")", "primary")
    Wait(1500)
    if won then
        Notify("🎉 ¡Ganaste " .. winnings .. " fichas!", "success")
    else
        Notify("😔 Perdiste tu apuesta", "error")
    end
end)

-- ============================
--       BLACKJACK
-- ============================

RegisterNetEvent('qb-casino:client:openBlackjack', function()
    local dialog = exports['qb-input']:ShowInput({
        header = "🃏 Blackjack - Apuesta",
        submitText = "Jugar",
        inputs = {
            {
                type = 'number',
                isRequired = true,
                name = 'bet',
                text = 'Fichas a apostar (mín: ' .. Config.Blackjack.minBet .. ', máx: ' .. Config.Blackjack.maxBet .. ')',
            },
        },
    })

    if not dialog then return end
    local bet = tonumber(dialog.bet)
    if not bet or bet < Config.Blackjack.minBet or bet > Config.Blackjack.maxBet then
        Notify("Apuesta fuera de rango", "error")
        return
    end

    TriggerServerEvent('qb-casino:server:startBlackjack', bet)
end)

RegisterNetEvent('qb-casino:client:blackjackDeal', function(gameId, playerCards, playerTotal, dealerVisible)
    local playerStr = table.concat(playerCards, " ")

    local menuItems = {
        {
            header = "🃏 Blackjack",
            txt = "Tus cartas: " .. playerStr .. " (" .. playerTotal .. ")<br>Dealer muestra: " .. dealerVisible,
            isMenuHeader = true,
        },
        {
            header = "✋ Pedir carta (Hit)",
            txt = "Recibir una carta más",
            params = {
                event = "qb-casino:client:blackjackAction",
                args = { gameId = gameId, action = "hit" },
            },
        },
        {
            header = "🛑 Plantarse (Stand)",
            txt = "Quedarte con tus cartas",
            params = {
                event = "qb-casino:client:blackjackAction",
                args = { gameId = gameId, action = "stand" },
            },
        },
    }

    -- Opción de doblar solo con 2 cartas
    if #playerCards == 2 then
        table.insert(menuItems, {
            header = "⬆️ Doblar (Double Down)",
            txt = "Doblar apuesta y recibir una carta",
            params = {
                event = "qb-casino:client:blackjackAction",
                args = { gameId = gameId, action = "double" },
            },
        })
    end

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-casino:client:blackjackAction', function(data)
    TriggerServerEvent('qb-casino:server:blackjackAction', data.gameId, data.action)
end)

RegisterNetEvent('qb-casino:client:blackjackResult', function(playerCards, playerTotal, dealerCards, dealerTotal, result, winnings)
    local playerStr = table.concat(playerCards, " ")
    local dealerStr = table.concat(dealerCards, " ")

    local resultMsg = ""
    if result == "blackjack" then
        resultMsg = "🎉 ¡BLACKJACK! Ganaste " .. winnings .. " fichas!"
    elseif result == "win" then
        resultMsg = "✅ ¡Ganaste " .. winnings .. " fichas!"
    elseif result == "lose" then
        resultMsg = "❌ Perdiste tu apuesta"
    elseif result == "push" then
        resultMsg = "🤝 Empate - Apuesta devuelta"
    elseif result == "bust" then
        resultMsg = "💥 Te pasaste de 21 - Perdiste"
    end

    Notify("Tú: " .. playerStr .. " (" .. playerTotal .. ") | Dealer: " .. dealerStr .. " (" .. dealerTotal .. ")", "primary")
    Wait(1000)
    Notify(resultMsg, result == "win" or result == "blackjack" and "success" or "error")
end)

-- ============================
--      TRAGAMONEDAS
-- ============================

RegisterNetEvent('qb-casino:client:openSlots', function()
    local dialog = exports['qb-input']:ShowInput({
        header = "🎰 Tragamonedas",
        submitText = "Tirar",
        inputs = {
            {
                type = 'number',
                isRequired = true,
                name = 'bet',
                text = 'Fichas a apostar (mín: ' .. Config.Slots.minBet .. ', máx: ' .. Config.Slots.maxBet .. ')',
            },
        },
    })

    if not dialog then return end
    local bet = tonumber(dialog.bet)
    if not bet or bet < Config.Slots.minBet or bet > Config.Slots.maxBet then
        Notify("Apuesta fuera de rango", "error")
        return
    end

    TriggerServerEvent('qb-casino:server:playSlots', bet)
end)

RegisterNetEvent('qb-casino:client:slotsResult', function(symbols, won, winnings)
    local symbolStr = table.concat(symbols, " | ")
    Notify("🎰 " .. symbolStr, "primary")
    Wait(1500)
    if won then
        Notify("🎉 ¡Ganaste " .. winnings .. " fichas!", "success")
    else
        Notify("😔 Mejor suerte la próxima", "error")
    end
end)

-- ============================
--       INICIALIZACIÓN
-- ============================

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
    SpawnCasinoNPCs()
    CreateCasinoBlip()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    DeleteCasinoNPCs()
    if casinoBlip then RemoveBlip(casinoBlip) casinoBlip = nil end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        DeleteCasinoNPCs()
        if casinoBlip then RemoveBlip(casinoBlip) casinoBlip = nil end
    end
end)
