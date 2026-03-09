local QBCore = exports['qb-core']:GetCoreObject()

-- ============================
--       BASE DE DATOS
-- ============================

MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `casino_history` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `citizenid` VARCHAR(50) NOT NULL,
            `game` VARCHAR(50) NOT NULL,
            `bet` INT NOT NULL,
            `result` VARCHAR(20) NOT NULL,
            `winnings` INT DEFAULT 0,
            `played_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
    ]])
    print("[qb-casino] Base de datos inicializada")
end)

-- Anti-adicción tracker (en memoria)
local betCounts = {} -- { [citizenid] = { count = N, resetTime = timestamp } }

-- Blackjack games activos
local activeGames = {}
local gameIdCounter = 0

-- ============================
--    FUNCIONES AUXILIARES
-- ============================

local function CheckBetLimit(citizenid)
    if not Config.AntiAddiction.enabled then return true end

    if not betCounts[citizenid] then
        betCounts[citizenid] = { count = 0, resetTime = os.time() + 3600 }
    end

    local data = betCounts[citizenid]

    if os.time() > data.resetTime then
        data.count = 0
        data.resetTime = os.time() + 3600
    end

    if data.count >= Config.AntiAddiction.maxBetsPerHour then
        return false, "limit"
    elseif data.count >= Config.AntiAddiction.warningAt then
        return true, "warning"
    end

    return true, "ok"
end

local function IncrementBetCount(citizenid)
    if not betCounts[citizenid] then
        betCounts[citizenid] = { count = 0, resetTime = os.time() + 3600 }
    end
    betCounts[citizenid].count = betCounts[citizenid].count + 1
end

local function LogGame(citizenid, game, bet, result, winnings)
    MySQL.insert('INSERT INTO casino_history (citizenid, game, bet, result, winnings) VALUES (?, ?, ?, ?, ?)',
        { citizenid, game, bet, result, winnings })
end

local function GetPlayerChips(Player)
    local items = Player.PlayerData.items
    if not items then return 0 end
    for _, item in pairs(items) do
        if item and item.name == Config.Chips.itemName then
            return item.amount or 0
        end
    end
    return 0
end

-- ============================
--     CARTAS (BLACKJACK)
-- ============================

local cardSuits = {"♠", "♥", "♦", "♣"}
local cardValues = {"A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"}

local function CreateDeck()
    local deck = {}
    for _, suit in pairs(cardSuits) do
        for _, value in pairs(cardValues) do
            table.insert(deck, { suit = suit, value = value, display = value .. suit })
        end
    end
    -- Mezclar
    for i = #deck, 2, -1 do
        local j = math.random(1, i)
        deck[i], deck[j] = deck[j], deck[i]
    end
    return deck
end

local function CardNumericValue(card)
    if card.value == "A" then return 11
    elseif card.value == "J" or card.value == "Q" or card.value == "K" then return 10
    else return tonumber(card.value) end
end

local function HandTotal(hand)
    local total = 0
    local aces = 0
    for _, card in pairs(hand) do
        local val = CardNumericValue(card)
        total = total + val
        if card.value == "A" then aces = aces + 1 end
    end
    while total > 21 and aces > 0 do
        total = total - 10
        aces = aces - 1
    end
    return total
end

local function HandDisplays(hand)
    local displays = {}
    for _, card in pairs(hand) do
        table.insert(displays, card.display)
    end
    return displays
end

-- ============================
--    COMPRA/VENTA FICHAS
-- ============================

RegisterNetEvent('qb-casino:server:buyChips', function(amount)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local cost = math.floor(amount * Config.Chips.buyRate)
    local cash = Player.PlayerData.money['cash']

    if cash < cost then
        TriggerClientEvent('QBCore:Notify', src, "No tienes suficiente dinero. Necesitas $" .. cost, 'error')
        return
    end

    Player.Functions.RemoveMoney('cash', cost, 'casino-buy-chips')
    Player.Functions.AddItem(Config.Chips.itemName, amount)
    TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[Config.Chips.itemName], 'add')
    TriggerClientEvent('QBCore:Notify', src, "Compraste " .. amount .. " fichas por $" .. cost, 'success')
end)

RegisterNetEvent('qb-casino:server:sellChips', function(amount)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local chips = GetPlayerChips(Player)
    if chips < amount then
        TriggerClientEvent('QBCore:Notify', src, "No tienes suficientes fichas", 'error')
        return
    end

    local payout = math.floor(amount * Config.Chips.sellRate)
    Player.Functions.RemoveItem(Config.Chips.itemName, amount)
    Player.Functions.AddMoney('cash', payout, 'casino-sell-chips')
    TriggerClientEvent('QBCore:Notify', src, "Vendiste " .. amount .. " fichas por $" .. payout, 'success')
end)

-- ============================
--         RULETA
-- ============================

RegisterNetEvent('qb-casino:server:playRoulette', function(betType, bet)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    -- Anti-adicción
    local allowed, status = CheckBetLimit(citizenid)
    if not allowed then
        TriggerClientEvent('QBCore:Notify', src, Config.AntiAddiction.limitMessage, 'error')
        return
    end
    if status == "warning" then
        TriggerClientEvent('QBCore:Notify', src, Config.AntiAddiction.warningMessage, 'primary')
    end

    -- Verificar fichas
    local chips = GetPlayerChips(Player)
    if chips < bet then
        TriggerClientEvent('QBCore:Notify', src, "No tienes suficientes fichas", 'error')
        return
    end

    Player.Functions.RemoveItem(Config.Chips.itemName, bet)
    IncrementBetCount(citizenid)

    -- Girar ruleta (0-36)
    local number = math.random(0, 36)
    local isRed = false
    for _, redNum in pairs(Config.Roulette.redNumbers) do
        if number == redNum then isRed = true break end
    end
    local color = number == 0 and "green" or (isRed and "red" or "black")

    -- Determinar si ganó
    local won = false
    local multiplier = 1

    for _, bt in pairs(Config.Roulette.betTypes) do
        if bt.id == betType then
            multiplier = bt.multiplier
            break
        end
    end

    if betType == "red" and color == "red" then won = true
    elseif betType == "black" and color == "black" then won = true
    elseif betType == "green" and color == "green" then won = true
    elseif betType == "odd" and number > 0 and number % 2 == 1 then won = true
    elseif betType == "even" and number > 0 and number % 2 == 0 then won = true
    elseif betType == "1-12" and number >= 1 and number <= 12 then won = true
    elseif betType == "13-24" and number >= 13 and number <= 24 then won = true
    elseif betType == "25-36" and number >= 25 and number <= 36 then won = true
    end

    local winnings = 0
    if won then
        winnings = bet * multiplier
        Player.Functions.AddItem(Config.Chips.itemName, winnings)
    end

    LogGame(citizenid, 'roulette', bet, won and 'win' or 'lose', winnings)
    TriggerClientEvent('qb-casino:client:rouletteResult', src, number, color, won, winnings)
end)

-- ============================
--       BLACKJACK
-- ============================

RegisterNetEvent('qb-casino:server:startBlackjack', function(bet)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    local allowed, status = CheckBetLimit(citizenid)
    if not allowed then
        TriggerClientEvent('QBCore:Notify', src, Config.AntiAddiction.limitMessage, 'error')
        return
    end
    if status == "warning" then
        TriggerClientEvent('QBCore:Notify', src, Config.AntiAddiction.warningMessage, 'primary')
    end

    local chips = GetPlayerChips(Player)
    if chips < bet then
        TriggerClientEvent('QBCore:Notify', src, "No tienes suficientes fichas", 'error')
        return
    end

    Player.Functions.RemoveItem(Config.Chips.itemName, bet)
    IncrementBetCount(citizenid)

    gameIdCounter = gameIdCounter + 1
    local gameId = gameIdCounter

    local deck = CreateDeck()
    local playerHand = { table.remove(deck), table.remove(deck) }
    local dealerHand = { table.remove(deck), table.remove(deck) }

    activeGames[gameId] = {
        src = src,
        citizenid = citizenid,
        deck = deck,
        playerHand = playerHand,
        dealerHand = dealerHand,
        bet = bet,
        doubled = false,
    }

    local playerTotal = HandTotal(playerHand)

    -- Blackjack natural
    if playerTotal == 21 then
        local dealerTotal = HandTotal(dealerHand)
        local result = dealerTotal == 21 and "push" or "blackjack"
        local winnings = 0

        if result == "blackjack" then
            winnings = math.floor(bet * Config.Blackjack.blackjackPays)
            Player.Functions.AddItem(Config.Chips.itemName, winnings)
        elseif result == "push" then
            Player.Functions.AddItem(Config.Chips.itemName, bet)
        end

        LogGame(citizenid, 'blackjack', bet, result, winnings)
        TriggerClientEvent('qb-casino:client:blackjackResult', src,
            HandDisplays(playerHand), playerTotal,
            HandDisplays(dealerHand), dealerTotal,
            result, winnings)
        activeGames[gameId] = nil
        return
    end

    TriggerClientEvent('qb-casino:client:blackjackDeal', src, gameId,
        HandDisplays(playerHand), playerTotal, dealerHand[1].display)
end)

RegisterNetEvent('qb-casino:server:blackjackAction', function(gameId, action)
    local src = source
    local game = activeGames[gameId]
    if not game or game.src ~= src then return end

    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    if action == "hit" or action == "double" then
        if action == "double" then
            local chips = GetPlayerChips(Player)
            if chips < game.bet then
                TriggerClientEvent('QBCore:Notify', src, "No tienes fichas para doblar", 'error')
                return
            end
            Player.Functions.RemoveItem(Config.Chips.itemName, game.bet)
            game.bet = game.bet * 2
            game.doubled = true
        end

        table.insert(game.playerHand, table.remove(game.deck))
        local playerTotal = HandTotal(game.playerHand)

        if playerTotal > 21 then
            local dealerTotal = HandTotal(game.dealerHand)
            LogGame(game.citizenid, 'blackjack', game.bet, 'bust', 0)
            TriggerClientEvent('qb-casino:client:blackjackResult', src,
                HandDisplays(game.playerHand), playerTotal,
                HandDisplays(game.dealerHand), dealerTotal,
                "bust", 0)
            activeGames[gameId] = nil
            return
        end

        if action == "double" then
            -- Double: solo una carta, luego stand automático
            action = "stand"
        else
            TriggerClientEvent('qb-casino:client:blackjackDeal', src, gameId,
                HandDisplays(game.playerHand), playerTotal, game.dealerHand[1].display)
            return
        end
    end

    if action == "stand" then
        -- Dealer juega
        while HandTotal(game.dealerHand) < 17 do
            table.insert(game.dealerHand, table.remove(game.deck))
        end

        local playerTotal = HandTotal(game.playerHand)
        local dealerTotal = HandTotal(game.dealerHand)

        local result = "lose"
        local winnings = 0

        if dealerTotal > 21 then
            result = "win"
        elseif playerTotal > dealerTotal then
            result = "win"
        elseif playerTotal == dealerTotal then
            result = "push"
        end

        if result == "win" then
            winnings = math.floor(game.bet * Config.Blackjack.winPays)
            Player.Functions.AddItem(Config.Chips.itemName, winnings)
        elseif result == "push" then
            Player.Functions.AddItem(Config.Chips.itemName, game.bet)
        end

        LogGame(game.citizenid, 'blackjack', game.bet, result, winnings)
        TriggerClientEvent('qb-casino:client:blackjackResult', src,
            HandDisplays(game.playerHand), playerTotal,
            HandDisplays(game.dealerHand), dealerTotal,
            result, winnings)
        activeGames[gameId] = nil
    end
end)

-- ============================
--      TRAGAMONEDAS
-- ============================

RegisterNetEvent('qb-casino:server:playSlots', function(bet)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    local allowed, status = CheckBetLimit(citizenid)
    if not allowed then
        TriggerClientEvent('QBCore:Notify', src, Config.AntiAddiction.limitMessage, 'error')
        return
    end
    if status == "warning" then
        TriggerClientEvent('QBCore:Notify', src, Config.AntiAddiction.warningMessage, 'primary')
    end

    local chips = GetPlayerChips(Player)
    if chips < bet then
        TriggerClientEvent('QBCore:Notify', src, "No tienes suficientes fichas", 'error')
        return
    end

    Player.Functions.RemoveItem(Config.Chips.itemName, bet)
    IncrementBetCount(citizenid)

    -- Generar 3 símbolos aleatorios
    local symbols = Config.Slots.symbols
    local result = {
        symbols[math.random(1, #symbols)],
        symbols[math.random(1, #symbols)],
        symbols[math.random(1, #symbols)],
    }

    local won = false
    local winnings = 0

    -- 3 iguales
    if result[1] == result[2] and result[2] == result[3] then
        local payout = Config.Slots.payouts[result[1]] or 2
        winnings = bet * payout
        won = true
    -- 2 iguales
    elseif result[1] == result[2] or result[2] == result[3] or result[1] == result[3] then
        local matchSymbol = result[1] == result[2] and result[1] or (result[2] == result[3] and result[2] or result[1])
        local payout = (Config.Slots.payouts[matchSymbol] or 2) * Config.Slots.twoMatchMultiplier
        winnings = math.floor(bet * payout)
        if winnings > 0 then won = true end
    end

    if won and winnings > 0 then
        Player.Functions.AddItem(Config.Chips.itemName, winnings)
    end

    LogGame(citizenid, 'slots', bet, won and 'win' or 'lose', winnings)
    TriggerClientEvent('qb-casino:client:slotsResult', src, result, won, winnings)
end)

-- ============================
--     COMANDOS ADMIN
-- ============================

QBCore.Commands.Add('casinostats', 'Ver estadísticas del casino (Admin)', {}, false, function(source)
    MySQL.query('SELECT game, COUNT(*) as total, SUM(bet) as totalBets, SUM(winnings) as totalWinnings FROM casino_history GROUP BY game', {}, function(result)
        if not result then return end
        for _, row in pairs(result) do
            TriggerClientEvent('QBCore:Notify', source,
                row.game .. ": " .. row.total .. " partidas | Apostado: $" .. (row.totalBets or 0) .. " | Pagado: $" .. (row.totalWinnings or 0),
                'primary', 10000)
        end
    end)
end, 'admin')
