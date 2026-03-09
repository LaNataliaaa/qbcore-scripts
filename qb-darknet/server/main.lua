local QBCore = exports['qb-core']:GetCoreObject()

-- ============================
--       BASE DE DATOS
-- ============================

MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `darknet_ads` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `citizenid` VARCHAR(50) NOT NULL,
            `alias` VARCHAR(100) NOT NULL,
            `title` VARCHAR(200) NOT NULL,
            `description` TEXT NOT NULL,
            `price` INT DEFAULT 0,
            `category_id` VARCHAR(50) NOT NULL,
            `subcategory_id` VARCHAR(50) NOT NULL,
            `views` INT DEFAULT 0,
            `contacts` INT DEFAULT 0,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            `expires_at` TIMESTAMP NOT NULL,
            `active` TINYINT DEFAULT 1
        )
    ]])

    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `darknet_messages` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `ad_id` INT NOT NULL,
            `sender_citizenid` VARCHAR(50) NOT NULL,
            `sender_alias` VARCHAR(100) NOT NULL,
            `receiver_citizenid` VARCHAR(50) NOT NULL,
            `message` TEXT NOT NULL,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            `read_status` TINYINT DEFAULT 0
        )
    ]])

    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `darknet_ratings` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `citizenid` VARCHAR(50) NOT NULL,
            `rated_citizenid` VARCHAR(50) NOT NULL,
            `rating` INT NOT NULL,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            UNIQUE KEY `unique_rating` (`citizenid`, `rated_citizenid`)
        )
    ]])

    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `darknet_aliases` (
            `citizenid` VARCHAR(50) PRIMARY KEY,
            `alias` VARCHAR(100) NOT NULL UNIQUE
        )
    ]])

    print("[qb-darknet] Base de datos inicializada")
end)

-- ============================
--    FUNCIONES AUXILIARES
-- ============================

local function GenerateAlias()
    local adj = Config.Aliases.adjectives[math.random(1, #Config.Aliases.adjectives)]
    local noun = Config.Aliases.nouns[math.random(1, #Config.Aliases.nouns)]
    local num = math.random(100, 999)
    return adj .. noun .. num
end

local function GetOrCreateAlias(citizenid, cb)
    MySQL.scalar('SELECT alias FROM darknet_aliases WHERE citizenid = ?', { citizenid }, function(alias)
        if alias then
            cb(alias)
        else
            local newAlias = GenerateAlias()
            MySQL.insert('INSERT IGNORE INTO darknet_aliases (citizenid, alias) VALUES (?, ?)', { citizenid, newAlias })
            cb(newAlias)
        end
    end)
end

local function GetUserRating(citizenid, cb)
    MySQL.query('SELECT AVG(rating) as avg_rating, COUNT(*) as count FROM darknet_ratings WHERE rated_citizenid = ?', { citizenid }, function(result)
        if result and result[1] then
            cb(result[1].avg_rating or 0, result[1].count or 0)
        else
            cb(0, 0)
        end
    end)
end

local function TimeAgo(timestamp)
    local now = os.time()
    local created = timestamp
    if type(timestamp) == "string" then
        -- Parse MySQL timestamp
        local pattern = "(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)"
        local y, m, d, h, min, s = timestamp:match(pattern)
        if y then
            created = os.time({ year = y, month = m, day = d, hour = h, min = min, sec = s })
        else
            return "hace un momento"
        end
    end

    local diff = now - created
    if diff < 60 then return "hace un momento"
    elseif diff < 3600 then return "hace " .. math.floor(diff / 60) .. " min"
    elseif diff < 86400 then return "hace " .. math.floor(diff / 3600) .. " h"
    else return "hace " .. math.floor(diff / 86400) .. " días"
    end
end

-- ============================
--       CALLBACKS
-- ============================

QBCore.Functions.CreateCallback('qb-darknet:server:getStats', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(nil) return end

    local citizenid = Player.PlayerData.citizenid
    GetOrCreateAlias(citizenid, function(alias)
        MySQL.scalar('SELECT COUNT(*) FROM darknet_ads WHERE active = 1 AND expires_at > NOW()', {}, function(totalAds)
            cb({
                alias = alias,
                totalAds = totalAds or 0,
            })
        end)
    end)
end)

QBCore.Functions.CreateCallback('qb-darknet:server:getAds', function(source, cb, categoryId, subcategoryId)
    MySQL.query([[
        SELECT a.id, a.alias, a.title, a.description, a.price, a.created_at,
               COALESCE(AVG(r.rating), 0) as rating
        FROM darknet_ads a
        LEFT JOIN darknet_aliases al ON a.citizenid = al.citizenid
        LEFT JOIN darknet_ratings r ON a.citizenid = r.rated_citizenid
        WHERE a.category_id = ? AND a.subcategory_id = ? AND a.active = 1 AND a.expires_at > NOW()
        GROUP BY a.id
        ORDER BY a.created_at DESC
        LIMIT 20
    ]], { categoryId, subcategoryId }, function(result)
        local ads = {}
        if result then
            for _, row in pairs(result) do
                -- Incrementar vistas
                MySQL.update('UPDATE darknet_ads SET views = views + 1 WHERE id = ?', { row.id })

                table.insert(ads, {
                    id = row.id,
                    alias = row.alias,
                    title = row.title,
                    description = row.description,
                    price = row.price,
                    rating = row.rating or 0,
                    timeAgo = TimeAgo(row.created_at),
                })
            end
        end
        cb(ads)
    end)
end)

QBCore.Functions.CreateCallback('qb-darknet:server:getMyAds', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb({}) return end

    MySQL.query('SELECT * FROM darknet_ads WHERE citizenid = ? AND active = 1 ORDER BY created_at DESC', { Player.PlayerData.citizenid }, function(result)
        local ads = {}
        if result then
            for _, row in pairs(result) do
                table.insert(ads, {
                    id = row.id,
                    title = row.title,
                    description = row.description,
                    views = row.views,
                    contacts = row.contacts,
                })
            end
        end
        cb(ads)
    end)
end)

QBCore.Functions.CreateCallback('qb-darknet:server:getMyMessages', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb({}) return end

    MySQL.query([[
        SELECT m.*, a.title as ad_title
        FROM darknet_messages m
        LEFT JOIN darknet_ads a ON m.ad_id = a.id
        WHERE m.receiver_citizenid = ?
        ORDER BY m.created_at DESC
        LIMIT 30
    ]], { Player.PlayerData.citizenid }, function(result)
        local messages = {}
        if result then
            for _, row in pairs(result) do
                table.insert(messages, {
                    id = row.id,
                    adTitle = row.ad_title or "Anuncio eliminado",
                    senderAlias = row.sender_alias,
                    message = row.message,
                    timeAgo = TimeAgo(row.created_at),
                })
            end
        end

        MySQL.update('UPDATE darknet_messages SET read_status = 1 WHERE receiver_citizenid = ?', { Player.PlayerData.citizenid })
        cb(messages)
    end)
end)

-- ============================
--     ACCIONES DEL JUGADOR
-- ============================

RegisterNetEvent('qb-darknet:server:postAd', function(data)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid
    local cash = Player.PlayerData.money['cash']

    if cash < Config.PostCost then
        TriggerClientEvent('QBCore:Notify', src, Config.Notifications.noMoney, 'error')
        return
    end

    -- Verificar límite de anuncios
    MySQL.scalar('SELECT COUNT(*) FROM darknet_ads WHERE citizenid = ? AND active = 1', { citizenid }, function(count)
        if count >= Config.MaxAdsPerPlayer then
            TriggerClientEvent('QBCore:Notify', src, Config.Notifications.maxAds, 'error')
            return
        end

        GetOrCreateAlias(citizenid, function(alias)
            Player.Functions.RemoveMoney('cash', Config.PostCost, 'darknet-post-ad')

            local expiresAt = os.date("%Y-%m-%d %H:%M:%S", os.time() + (Config.AdDuration * 3600))

            MySQL.insert([[
                INSERT INTO darknet_ads (citizenid, alias, title, description, price, category_id, subcategory_id, expires_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ]], { citizenid, alias, data.title, data.description, data.price, data.categoryId, data.subcategoryId, expiresAt })

            TriggerClientEvent('QBCore:Notify', src, Config.Notifications.adPosted, 'success')
        end)
    end)
end)

RegisterNetEvent('qb-darknet:server:deleteAd', function(adId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    MySQL.update('UPDATE darknet_ads SET active = 0 WHERE id = ? AND citizenid = ?', { adId, Player.PlayerData.citizenid })
    TriggerClientEvent('QBCore:Notify', src, Config.Notifications.adDeleted, 'success')
end)

RegisterNetEvent('qb-darknet:server:contactSeller', function(adId, message)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local senderCitizenid = Player.PlayerData.citizenid

    GetOrCreateAlias(senderCitizenid, function(senderAlias)
        MySQL.single('SELECT citizenid FROM darknet_ads WHERE id = ? AND active = 1', { adId }, function(ad)
            if not ad then return end

            MySQL.insert([[
                INSERT INTO darknet_messages (ad_id, sender_citizenid, sender_alias, receiver_citizenid, message)
                VALUES (?, ?, ?, ?, ?)
            ]], { adId, senderCitizenid, senderAlias, ad.citizenid, message })

            MySQL.update('UPDATE darknet_ads SET contacts = contacts + 1 WHERE id = ?', { adId })

            TriggerClientEvent('QBCore:Notify', src, Config.Notifications.contactSent, 'success')

            -- Notificar al vendedor si está online
            local seller = QBCore.Functions.GetPlayerByCitizenId(ad.citizenid)
            if seller then
                TriggerClientEvent('qb-darknet:client:newMessage', seller.PlayerData.source)
            end
        end)
    end)
end)

RegisterNetEvent('qb-darknet:server:rateSeller', function(adId, rating)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    MySQL.single('SELECT citizenid FROM darknet_ads WHERE id = ?', { adId }, function(ad)
        if not ad then return end
        if ad.citizenid == citizenid then
            TriggerClientEvent('QBCore:Notify', src, "No puedes valorarte a ti mismo", 'error')
            return
        end

        MySQL.query([[
            INSERT INTO darknet_ratings (citizenid, rated_citizenid, rating)
            VALUES (?, ?, ?)
            ON DUPLICATE KEY UPDATE rating = ?
        ]], { citizenid, ad.citizenid, rating, rating })

        TriggerClientEvent('QBCore:Notify', src, Config.Notifications.rated, 'success')
    end)
end)

-- ============================
--    RASTREO POLICIAL
-- ============================

RegisterNetEvent('qb-darknet:server:traceAd', function(adId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    if Player.PlayerData.job.name ~= Config.PoliceTracking.traceJob then return end
    if Player.PlayerData.job.grade.level < Config.PoliceTracking.traceMinGrade then return end

    local success = math.random(1, 100) <= Config.PoliceTracking.traceSuccessChance

    if success then
        MySQL.single('SELECT citizenid FROM darknet_ads WHERE id = ?', { adId }, function(ad)
            if not ad then
                TriggerClientEvent('qb-darknet:client:traceResult', src, false)
                return
            end

            local target = QBCore.Functions.GetPlayerByCitizenId(ad.citizenid)
            if target then
                local charinfo = target.PlayerData.charinfo
                TriggerClientEvent('qb-darknet:client:traceResult', src, true,
                    "Sospechoso: " .. charinfo.firstname .. " " .. charinfo.lastname .. " (CID: " .. ad.citizenid .. ")")
            else
                TriggerClientEvent('qb-darknet:client:traceResult', src, true,
                    "CID encontrado: " .. ad.citizenid .. " (no está en línea)")
            end
        end)
    else
        TriggerClientEvent('qb-darknet:client:traceResult', src, false)
    end
end)

-- ============================
--  LIMPIEZA DE ANUNCIOS EXPIRADOS
-- ============================

CreateThread(function()
    while true do
        Wait(30 * 60 * 1000) -- Cada 30 minutos
        MySQL.update('UPDATE darknet_ads SET active = 0 WHERE expires_at < NOW() AND active = 1')
    end
end)
