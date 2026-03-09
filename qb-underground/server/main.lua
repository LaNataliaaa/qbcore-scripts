local QBCore = exports['qb-core']:GetCoreObject()

local currentLocationIndex = nil
local fightQueue = {}       -- { citizenid = src }
local activeFight = nil     -- { fighter1 = {}, fighter2 = {}, bets = {} }
local bets = {}             -- { [betterCitizenid] = { on = fighterCitizenid, amount = N } }

-- ============================
--       BASE DE DATOS
-- ============================

MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `underground_fighters` (
            `citizenid` VARCHAR(50) PRIMARY KEY,
            `wins` INT DEFAULT 0,
            `losses` INT DEFAULT 0,
            `draws` INT DEFAULT 0,
            `total_earnings` INT DEFAULT 0,
            `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        )
    ]])
    print("[qb-underground] Base de datos inicializada")
end)

-- ============================
--    FUNCIONES AUXILIARES
-- ============================

local function GetOrCreateFighter(citizenid, cb)
    MySQL.single('SELECT * FROM underground_fighters WHERE citizenid = ?', { citizenid }, function(result)
        if result then
            cb(result)
        else
            MySQL.insert('INSERT INTO underground_fighters (citizenid) VALUES (?)', { citizenid })
            cb({ citizenid = citizenid, wins = 0, losses = 0, draws = 0, total_earnings = 0 })
        end
    end)
end

local function GetFighterTitle(wins)
    local title = Config.Ranking.titles[1]
    for _, t in pairs(Config.Ranking.titles) do
        if wins >= t.minWins then title = t end
    end
    return title
end

local function GetPoliceCount()
    local count = 0
    local players = QBCore.Functions.GetQBPlayers()
    for _, Player in pairs(players) do
        if Player and Player.PlayerData.job and Player.PlayerData.job.name == "police" then
            count = count + 1
        end
    end
    return count
end

-- ============================
--    ROTACIÓN DE UBICACIÓN
-- ============================

local function RotateLocation()
    local newIndex = math.random(1, #Config.FightLocations)
    while newIndex == currentLocationIndex and #Config.FightLocations > 1 do
        newIndex = math.random(1, #Config.FightLocations)
    end
    currentLocationIndex = newIndex
    TriggerClientEvent('qb-underground:client:updateLocation', -1, currentLocationIndex)
    print("[qb-underground] Ubicación rotada a: " .. Config.FightLocations[currentLocationIndex].label)
end

-- ============================
--       CALLBACKS
-- ============================

QBCore.Functions.CreateCallback('qb-underground:server:getCurrentLocation', function(source, cb)
    cb(currentLocationIndex)
end)

QBCore.Functions.CreateCallback('qb-underground:server:getInfo', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(nil) return end

    GetOrCreateFighter(Player.PlayerData.citizenid, function(fighter)
        local title = GetFighterTitle(fighter.wins)
        local activeFightInfo = nil

        if activeFight then
            activeFightInfo = {
                fighter1 = activeFight.fighter1.name,
                fighter2 = activeFight.fighter2.name,
            }
        end

        cb({
            wins = fighter.wins,
            losses = fighter.losses,
            title = title.icon .. " " .. title.title,
            activeFight = activeFightInfo,
        })
    end)
end)

QBCore.Functions.CreateCallback('qb-underground:server:getRanking', function(source, cb)
    MySQL.query('SELECT * FROM underground_fighters ORDER BY wins DESC LIMIT 15', {}, function(results)
        local ranking = {}
        if results then
            for _, row in pairs(results) do
                local Player = QBCore.Functions.GetPlayerByCitizenId(row.citizenid)
                local name = Player and (Player.PlayerData.charinfo.firstname .. " " .. Player.PlayerData.charinfo.lastname) or "Desconocido"
                local title = GetFighterTitle(row.wins)
                local total = row.wins + row.losses
                local ratio = total > 0 and string.format("%.1f%%", (row.wins / total) * 100) or "0%"

                table.insert(ranking, {
                    name = name,
                    wins = row.wins,
                    losses = row.losses,
                    title = title.icon .. " " .. title.title,
                    ratio = ratio,
                })
            end
        end
        cb(ranking)
    end)
end)

QBCore.Functions.CreateCallback('qb-underground:server:getActiveFighters', function(source, cb)
    if not activeFight then cb(nil) return end

    cb({
        { id = activeFight.fighter1.citizenid, name = activeFight.fighter1.name, title = activeFight.fighter1.title },
        { id = activeFight.fighter2.citizenid, name = activeFight.fighter2.name, title = activeFight.fighter2.title },
    })
end)

-- ============================
--    COLA DE PELEAS
-- ============================

RegisterNetEvent('qb-underground:server:joinQueue', function()
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid
    local cash = Player.PlayerData.money['cash']

    if cash < Config.Fight.entryFee then
        TriggerClientEvent('QBCore:Notify', src, "Necesitas $" .. Config.Fight.entryFee .. " para inscribirte.", "error")
        return
    end

    -- Verificar si ya está en cola
    if fightQueue[citizenid] then
        TriggerClientEvent('QBCore:Notify', src, "Ya estás en la cola.", "error")
        return
    end

    if activeFight and (activeFight.fighter1.citizenid == citizenid or activeFight.fighter2.citizenid == citizenid) then
        TriggerClientEvent('QBCore:Notify', src, "Ya estás peleando.", "error")
        return
    end

    Player.Functions.RemoveMoney('cash', Config.Fight.entryFee, 'underground-entry')
    local charinfo = Player.PlayerData.charinfo

    GetOrCreateFighter(citizenid, function(fighter)
        local title = GetFighterTitle(fighter.wins)
        fightQueue[citizenid] = {
            src = src,
            citizenid = citizenid,
            name = charinfo.firstname .. " " .. charinfo.lastname,
            title = title.icon .. " " .. title.title,
            wins = fighter.wins,
        }

        TriggerClientEvent('QBCore:Notify', src, "🥊 Te has inscrito. Esperando oponente...", "success")

        -- Verificar si hay 2 en cola para iniciar pelea
        local count = 0
        local fighters = {}
        for _, f in pairs(fightQueue) do
            count = count + 1
            table.insert(fighters, f)
        end

        if count >= 2 and not activeFight then
            StartFight(fighters[1], fighters[2])
        end
    end)
end)

-- ============================
--    INICIAR PELEA
-- ============================

function StartFight(fighter1, fighter2)
    -- Remover de la cola
    fightQueue[fighter1.citizenid] = nil
    fightQueue[fighter2.citizenid] = nil

    activeFight = {
        fighter1 = fighter1,
        fighter2 = fighter2,
        startTime = os.time(),
    }
    bets = {}

    -- Notificar a los luchadores
    TriggerClientEvent('qb-underground:client:fightStart', fighter1.src, fighter2.src, Config.Fight.countdownTime)
    TriggerClientEvent('qb-underground:client:fightStart', fighter2.src, fighter1.src, Config.Fight.countdownTime)

    -- Anunciar la pelea a todos en la zona
    TriggerClientEvent('QBCore:Notify', -1,
        "🥊 PELEA: " .. fighter1.name .. " vs " .. fighter2.name .. " | ¡Apuesten ahora!", "primary", 10000)

    -- Timer del round
    SetTimeout((Config.Fight.roundTime + Config.Fight.countdownTime) * 1000, function()
        if activeFight then
            EndFight(nil) -- Empate por tiempo
        end
    end)

    -- Verificar redada policial
    if Config.PoliceRaid.enabled then
        local raidRoll = math.random(1, 100)
        if raidRoll <= Config.PoliceRaid.raidChance and GetPoliceCount() >= Config.PoliceRaid.minPoliceOnline then
            SetTimeout(math.random(20, 60) * 1000, function()
                TriggerRaid()
            end)
        end
    end
end

-- ============================
--    FINALIZAR PELEA
-- ============================

function EndFight(winnerId)
    if not activeFight then return end

    local f1 = activeFight.fighter1
    local f2 = activeFight.fighter2

    local winner = nil
    local loser = nil

    if winnerId == f1.citizenid then
        winner = f1
        loser = f2
    elseif winnerId == f2.citizenid then
        winner = f2
        loser = f1
    end

    if winner then
        -- Victoria
        MySQL.update('UPDATE underground_fighters SET wins = wins + 1, total_earnings = total_earnings + ? WHERE citizenid = ?',
            { Config.Ranking.winReward, winner.citizenid })
        MySQL.update('UPDATE underground_fighters SET losses = losses + 1 WHERE citizenid = ?', { loser.citizenid })

        local winnerPlayer = QBCore.Functions.GetPlayer(winner.src)
        local loserPlayer = QBCore.Functions.GetPlayer(loser.src)

        if winnerPlayer then
            local reward = Config.Ranking.winReward
            if winner.wins >= 25 then reward = reward + Config.Ranking.championBonus end
            winnerPlayer.Functions.AddMoney('cash', reward, 'underground-fight-win')
            TriggerClientEvent('qb-underground:client:fightEnd', winner.src, winner.citizenid, "win")
        end

        if loserPlayer then
            loserPlayer.Functions.AddMoney('cash', Config.Ranking.loseReward, 'underground-fight-lose')
            TriggerClientEvent('qb-underground:client:fightEnd', loser.src, winner.citizenid, "lose")
        end

        -- Resolver apuestas
        ResolveBets(winner.citizenid)
    else
        -- Empate
        MySQL.update('UPDATE underground_fighters SET draws = draws + 1 WHERE citizenid = ?', { f1.citizenid })
        MySQL.update('UPDATE underground_fighters SET draws = draws + 1 WHERE citizenid = ?', { f2.citizenid })

        TriggerClientEvent('qb-underground:client:fightEnd', f1.src, nil, "draw")
        TriggerClientEvent('qb-underground:client:fightEnd', f2.src, nil, "draw")

        -- Devolver apuestas en empate
        for betterCid, bet in pairs(bets) do
            local better = QBCore.Functions.GetPlayerByCitizenId(betterCid)
            if better then
                better.Functions.AddMoney('cash', bet.amount, 'underground-bet-refund')
                TriggerClientEvent('QBCore:Notify', better.PlayerData.source, "🤝 Empate. Apuesta devuelta.", "primary")
            end
        end
    end

    activeFight = nil
    bets = {}
end

-- ============================
--       APUESTAS
-- ============================

RegisterNetEvent('qb-underground:server:placeBet', function(fighterCitizenid, amount)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    if not activeFight then
        TriggerClientEvent('QBCore:Notify', src, "No hay pelea activa.", "error")
        return
    end

    local citizenid = Player.PlayerData.citizenid
    if bets[citizenid] then
        TriggerClientEvent('QBCore:Notify', src, "Ya has apostado en esta pelea.", "error")
        return
    end

    local cash = Player.PlayerData.money['cash']
    if cash < amount then
        TriggerClientEvent('QBCore:Notify', src, "No tienes suficiente dinero.", "error")
        return
    end

    Player.Functions.RemoveMoney('cash', amount, 'underground-bet')
    bets[citizenid] = { on = fighterCitizenid, amount = amount }
    TriggerClientEvent('QBCore:Notify', src, "💰 Apuesta de $" .. amount .. " registrada.", "success")
end)

function ResolveBets(winnerCitizenid)
    local totalPool = 0
    local winnerPool = 0

    for _, bet in pairs(bets) do
        totalPool = totalPool + bet.amount
        if bet.on == winnerCitizenid then
            winnerPool = winnerPool + bet.amount
        end
    end

    if winnerPool == 0 or totalPool == 0 then return end

    local houseCut = math.floor(totalPool * Config.Betting.houseCut)
    local payout = totalPool - houseCut

    for betterCid, bet in pairs(bets) do
        local better = QBCore.Functions.GetPlayerByCitizenId(betterCid)
        if better then
            if bet.on == winnerCitizenid then
                local share = math.floor(payout * (bet.amount / winnerPool))
                better.Functions.AddMoney('cash', share, 'underground-bet-win')
                TriggerClientEvent('qb-underground:client:betResult', better.PlayerData.source, true, share)
            else
                TriggerClientEvent('qb-underground:client:betResult', better.PlayerData.source, false, 0)
            end
        end
    end
end

-- ============================
--    DETECCIÓN DE KO
-- ============================

-- Escuchar cuando un jugador muere/queda incapacitado durante pelea
RegisterNetEvent('qb-underground:server:fighterDown', function()
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player or not activeFight then return end

    local citizenid = Player.PlayerData.citizenid

    if citizenid == activeFight.fighter1.citizenid then
        EndFight(activeFight.fighter2.citizenid)
    elseif citizenid == activeFight.fighter2.citizenid then
        EndFight(activeFight.fighter1.citizenid)
    end
end)

-- ============================
--    REDADA POLICIAL
-- ============================

function TriggerRaid()
    if not activeFight or not currentLocationIndex then return end

    local location = Config.FightLocations[currentLocationIndex]

    -- Avisar a peleadores y espectadores
    TriggerClientEvent('qb-underground:client:raidWarning', -1)

    -- Alertar a la policía
    TriggerClientEvent('qb-underground:client:policeAlert', -1, { x = location.center.x, y = location.center.y })

    -- Cancelar pelea
    activeFight = nil
    bets = {}
    fightQueue = {}

    -- Rotar ubicación después de la redada
    SetTimeout(60000, function()
        RotateLocation()
    end)
end

RegisterNetEvent('qb-underground:server:caughtInRaid', function()
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    Player.Functions.RemoveMoney('cash', Config.PoliceRaid.fineAmount, 'underground-raid-fine')
    TriggerClientEvent('QBCore:Notify', src, "🚨 Atrapado en la redada. Multa: $" .. Config.PoliceRaid.fineAmount, "error")
end)

-- ============================
--    INICIALIZACIÓN
-- ============================

CreateThread(function()
    RotateLocation()

    -- Rotar ubicación cada 2 horas
    while true do
        Wait(2 * 60 * 60 * 1000)
        RotateLocation()
    end
end)

-- ============================
--     COMANDOS ADMIN
-- ============================

QBCore.Commands.Add('fightrotate', 'Rotar ubicación de peleas (Admin)', {}, false, function(source)
    RotateLocation()
    TriggerClientEvent('QBCore:Notify', source, "Ubicación rotada.", "success")
end, 'admin')

QBCore.Commands.Add('fightraid', 'Forzar redada policial (Admin)', {}, false, function(source)
    TriggerRaid()
    TriggerClientEvent('QBCore:Notify', source, "Redada activada.", "success")
end, 'admin')
