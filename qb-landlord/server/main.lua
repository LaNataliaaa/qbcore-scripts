local QBCore = exports['qb-core']:GetCoreObject()

-- ============================
--       BASE DE DATOS
-- ============================

MySQL.ready(function()
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `landlord_properties` (
            `id` VARCHAR(50) PRIMARY KEY,
            `owner_citizenid` VARCHAR(50) DEFAULT NULL,
            `tenant_citizenid` VARCHAR(50) DEFAULT NULL,
            `rent_amount` INT DEFAULT 0,
            `current_value` INT NOT NULL,
            `for_sale` TINYINT DEFAULT 0,
            `asking_price` INT DEFAULT 0,
            `unpaid_rent` INT DEFAULT 0,
            `last_rent_payment` TIMESTAMP NULL,
            `last_tax_payment` TIMESTAMP NULL,
            `purchased_at` TIMESTAMP NULL,
            `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        )
    ]])

    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `landlord_transactions` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `property_id` VARCHAR(50) NOT NULL,
            `type` ENUM('purchase', 'sale', 'rent', 'tax', 'eviction') NOT NULL,
            `from_citizenid` VARCHAR(50) DEFAULT NULL,
            `to_citizenid` VARCHAR(50) DEFAULT NULL,
            `amount` INT NOT NULL,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
    ]])

    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `landlord_zone_values` (
            `zone` VARCHAR(50) PRIMARY KEY,
            `multiplier` FLOAT DEFAULT 1.0,
            `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        )
    ]])

    -- Inicializar propiedades y zonas
    for _, prop in pairs(Config.Properties) do
        local zone = Config.Zones[prop.zone]
        local currentValue = math.floor(prop.basePrice * (zone and zone.baseMultiplier or 1.0))
        MySQL.insert('INSERT IGNORE INTO landlord_properties (id, current_value) VALUES (?, ?)', { prop.id, currentValue })
    end

    for zoneId, zoneData in pairs(Config.Zones) do
        MySQL.insert('INSERT IGNORE INTO landlord_zone_values (zone, multiplier) VALUES (?, ?)', { zoneId, zoneData.baseMultiplier })
    end

    print("[qb-landlord] Base de datos inicializada")
end)

-- ============================
--    FUNCIONES AUXILIARES
-- ============================

local function GetPropertyConfig(propertyId)
    for _, prop in pairs(Config.Properties) do
        if prop.id == propertyId then return prop end
    end
    return nil
end

local function GetPlayerName(citizenid)
    local Player = QBCore.Functions.GetPlayerByCitizenId(citizenid)
    if Player then
        return Player.PlayerData.charinfo.firstname .. " " .. Player.PlayerData.charinfo.lastname
    end
    return "Desconocido"
end

local function LogTransaction(propertyId, type, fromCid, toCid, amount)
    MySQL.insert('INSERT INTO landlord_transactions (property_id, type, from_citizenid, to_citizenid, amount) VALUES (?, ?, ?, ?, ?)',
        { propertyId, type, fromCid, toCid, amount })
end

-- ============================
--       CALLBACKS
-- ============================

QBCore.Functions.CreateCallback('qb-landlord:server:getAvailableProperties', function(source, cb)
    MySQL.query('SELECT * FROM landlord_properties WHERE owner_citizenid IS NULL', {}, function(dbProps)
        local available = {}
        local ownedIds = {}

        if dbProps then
            for _, row in pairs(dbProps) do ownedIds[row.id] = true end
        end

        for _, prop in pairs(Config.Properties) do
            -- Buscar en DB si no tiene dueño
            local dbData = nil
            if dbProps then
                for _, row in pairs(dbProps) do
                    if row.id == prop.id then dbData = row break end
                end
            end

            if dbData or not ownedIds[prop.id] then
                local zone = Config.Zones[prop.zone]
                table.insert(available, {
                    id = prop.id,
                    label = prop.label,
                    description = prop.description,
                    type = prop.type,
                    currentPrice = dbData and dbData.current_value or prop.basePrice,
                    rentSuggested = prop.rentSuggested,
                    zoneName = zone and zone.label or prop.zone,
                })
            end
        end

        cb(available)
    end)
end)

QBCore.Functions.CreateCallback('qb-landlord:server:getMyProperties', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb({}) return end

    MySQL.query('SELECT * FROM landlord_properties WHERE owner_citizenid = ?', { Player.PlayerData.citizenid }, function(result)
        local properties = {}
        if result then
            for _, row in pairs(result) do
                local propConfig = GetPropertyConfig(row.id)
                local tenantName = row.tenant_citizenid and GetPlayerName(row.tenant_citizenid) or nil

                table.insert(properties, {
                    id = row.id,
                    label = propConfig and propConfig.label or row.id,
                    currentValue = row.current_value,
                    tenantName = tenantName,
                    rentAmount = row.rent_amount,
                    unpaidRent = row.unpaid_rent,
                })
            end
        end
        cb(properties)
    end)
end)

QBCore.Functions.CreateCallback('qb-landlord:server:getMarketplace', function(source, cb)
    MySQL.query('SELECT * FROM landlord_properties WHERE for_sale = 1 AND owner_citizenid IS NOT NULL', {}, function(result)
        local listings = {}
        if result then
            for _, row in pairs(result) do
                local propConfig = GetPropertyConfig(row.id)
                table.insert(listings, {
                    id = row.id,
                    label = propConfig and propConfig.label or row.id,
                    description = propConfig and propConfig.description or "",
                    askingPrice = row.asking_price,
                    ownerName = GetPlayerName(row.owner_citizenid),
                })
            end
        end
        cb(listings)
    end)
end)

QBCore.Functions.CreateCallback('qb-landlord:server:getMyRentals', function(source, cb)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb({}) return end

    MySQL.query('SELECT * FROM landlord_properties WHERE tenant_citizenid = ?', { Player.PlayerData.citizenid }, function(result)
        local rentals = {}
        if result then
            for _, row in pairs(result) do
                local propConfig = GetPropertyConfig(row.id)
                table.insert(rentals, {
                    id = row.id,
                    label = propConfig and propConfig.label or row.id,
                    rentAmount = row.rent_amount,
                    ownerName = GetPlayerName(row.owner_citizenid),
                    unpaidRent = row.unpaid_rent,
                })
            end
        end
        cb(rentals)
    end)
end)

-- ============================
--    COMPRAR PROPIEDAD
-- ============================

RegisterNetEvent('qb-landlord:server:buyProperty', function(propertyId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    -- Verificar límite de propiedades
    MySQL.scalar('SELECT COUNT(*) FROM landlord_properties WHERE owner_citizenid = ?', { citizenid }, function(count)
        if count >= Config.MaxProperties then
            TriggerClientEvent('QBCore:Notify', src, "Alcanzaste el límite de " .. Config.MaxProperties .. " propiedades.", "error")
            return
        end

        MySQL.single('SELECT * FROM landlord_properties WHERE id = ? AND owner_citizenid IS NULL', { propertyId }, function(prop)
            if not prop then
                TriggerClientEvent('QBCore:Notify', src, "Esta propiedad ya no está disponible.", "error")
                return
            end

            local price = prop.current_value
            local bank = Player.PlayerData.money['bank']

            if bank < price then
                TriggerClientEvent('QBCore:Notify', src, "No tienes suficiente dinero en el banco.", "error")
                return
            end

            Player.Functions.RemoveMoney('bank', price, 'landlord-buy-property')
            MySQL.update('UPDATE landlord_properties SET owner_citizenid = ?, purchased_at = NOW(), for_sale = 0 WHERE id = ?', { citizenid, propertyId })
            LogTransaction(propertyId, 'purchase', nil, citizenid, price)

            local propConfig = GetPropertyConfig(propertyId)
            TriggerClientEvent('QBCore:Notify', src, "🏠 ¡Felicidades! Compraste " .. (propConfig and propConfig.label or propertyId), "success")
        end)
    end)
end)

-- ============================
--    ESTABLECER RENTA
-- ============================

RegisterNetEvent('qb-landlord:server:setRent', function(propertyId, rentAmount)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    MySQL.update('UPDATE landlord_properties SET rent_amount = ? WHERE id = ? AND owner_citizenid = ?',
        { rentAmount, propertyId, Player.PlayerData.citizenid })
    TriggerClientEvent('QBCore:Notify', src, "💰 Renta establecida: $" .. rentAmount, "success")
end)

-- ============================
--    DESAHUCIAR INQUILINO
-- ============================

RegisterNetEvent('qb-landlord:server:evictTenant', function(propertyId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    MySQL.single('SELECT * FROM landlord_properties WHERE id = ? AND owner_citizenid = ?',
        { propertyId, Player.PlayerData.citizenid }, function(prop)
            if not prop or not prop.tenant_citizenid then return end

            -- Notificar al inquilino si está online
            local tenant = QBCore.Functions.GetPlayerByCitizenId(prop.tenant_citizenid)
            if tenant then
                TriggerClientEvent('qb-landlord:client:notify', tenant.PlayerData.source,
                    "🚪 Has sido desahuciado de tu propiedad alquilada.", "error")
            end

            MySQL.update('UPDATE landlord_properties SET tenant_citizenid = NULL, unpaid_rent = 0 WHERE id = ?', { propertyId })
            LogTransaction(propertyId, 'eviction', prop.tenant_citizenid, Player.PlayerData.citizenid, 0)
            TriggerClientEvent('QBCore:Notify', src, "🚪 Inquilino desahuciado.", "success")
        end)
end)

-- ============================
--    PONER EN VENTA
-- ============================

RegisterNetEvent('qb-landlord:server:listForSale', function(propertyId, askingPrice)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local cash = Player.PlayerData.money['cash']
    if cash < Config.Marketplace.listingFee then
        TriggerClientEvent('QBCore:Notify', src, "Necesitas $" .. Config.Marketplace.listingFee .. " para la tarifa de listado.", "error")
        return
    end

    Player.Functions.RemoveMoney('cash', Config.Marketplace.listingFee, 'landlord-listing-fee')
    MySQL.update('UPDATE landlord_properties SET for_sale = 1, asking_price = ? WHERE id = ? AND owner_citizenid = ?',
        { askingPrice, propertyId, Player.PlayerData.citizenid })
    TriggerClientEvent('QBCore:Notify', src, "🏪 Propiedad publicada en el marketplace por $" .. askingPrice, "success")
end)

-- ============================
--   COMPRAR EN MARKETPLACE
-- ============================

RegisterNetEvent('qb-landlord:server:buyFromMarketplace', function(propertyId)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    local citizenid = Player.PlayerData.citizenid

    MySQL.scalar('SELECT COUNT(*) FROM landlord_properties WHERE owner_citizenid = ?', { citizenid }, function(count)
        if count >= Config.MaxProperties then
            TriggerClientEvent('QBCore:Notify', src, "Alcanzaste el límite de propiedades.", "error")
            return
        end

        MySQL.single('SELECT * FROM landlord_properties WHERE id = ? AND for_sale = 1', { propertyId }, function(prop)
            if not prop then
                TriggerClientEvent('QBCore:Notify', src, "Esta propiedad ya no está en venta.", "error")
                return
            end

            if prop.owner_citizenid == citizenid then
                TriggerClientEvent('QBCore:Notify', src, "No puedes comprar tu propia propiedad.", "error")
                return
            end

            local price = prop.asking_price
            local bank = Player.PlayerData.money['bank']

            if bank < price then
                TriggerClientEvent('QBCore:Notify', src, "No tienes suficiente dinero.", "error")
                return
            end

            local commission = math.floor(price * Config.Marketplace.commissionRate)
            local sellerReceives = price - commission

            Player.Functions.RemoveMoney('bank', price, 'landlord-marketplace-buy')

            -- Pagar al vendedor
            local seller = QBCore.Functions.GetPlayerByCitizenId(prop.owner_citizenid)
            if seller then
                seller.Functions.AddMoney('bank', sellerReceives, 'landlord-marketplace-sale')
                TriggerClientEvent('qb-landlord:client:notify', seller.PlayerData.source,
                    "💰 Tu propiedad se vendió por $" .. price .. " (recibes $" .. sellerReceives .. ")", "success")
            end

            MySQL.update([[
                UPDATE landlord_properties
                SET owner_citizenid = ?, tenant_citizenid = NULL, for_sale = 0, asking_price = 0, unpaid_rent = 0, purchased_at = NOW()
                WHERE id = ?
            ]], { citizenid, propertyId })

            LogTransaction(propertyId, 'sale', prop.owner_citizenid, citizenid, price)
            TriggerClientEvent('QBCore:Notify', src, "🏠 ¡Propiedad comprada exitosamente!", "success")
        end)
    end)
end)

-- ============================
--   COBRO DE RENTAS
-- ============================

CreateThread(function()
    while true do
        Wait(Config.Rent.paymentInterval * 60 * 60 * 1000) -- Convertir horas a ms

        MySQL.query('SELECT * FROM landlord_properties WHERE tenant_citizenid IS NOT NULL AND rent_amount > 0', {}, function(properties)
            if not properties then return end

            for _, prop in pairs(properties) do
                local tenant = QBCore.Functions.GetPlayerByCitizenId(prop.tenant_citizenid)

                if tenant then
                    local bank = tenant.PlayerData.money['bank']
                    if bank >= prop.rent_amount then
                        tenant.Functions.RemoveMoney('bank', prop.rent_amount, 'landlord-rent')
                        TriggerClientEvent('qb-landlord:client:notify', tenant.PlayerData.source,
                            "🏠 Renta cobrada: $" .. prop.rent_amount, "primary")

                        -- Pagar al dueño
                        local owner = QBCore.Functions.GetPlayerByCitizenId(prop.owner_citizenid)
                        if owner then
                            owner.Functions.AddMoney('bank', prop.rent_amount, 'landlord-rent-income')
                            TriggerClientEvent('qb-landlord:client:notify', owner.PlayerData.source,
                                "💰 Renta recibida: $" .. prop.rent_amount, "success")
                        end

                        LogTransaction(prop.id, 'rent', prop.tenant_citizenid, prop.owner_citizenid, prop.rent_amount)
                        MySQL.update('UPDATE landlord_properties SET last_rent_payment = NOW(), unpaid_rent = 0 WHERE id = ?', { prop.id })
                    else
                        -- No puede pagar
                        local unpaid = prop.unpaid_rent + 1
                        MySQL.update('UPDATE landlord_properties SET unpaid_rent = ? WHERE id = ?', { unpaid, prop.id })

                        if tenant then
                            TriggerClientEvent('qb-landlord:client:notify', tenant.PlayerData.source,
                                "⚠️ No pudiste pagar la renta. Impagos: " .. unpaid .. "/" .. Config.Rent.maxUnpaid, "error")
                        end

                        -- Desahucio automático
                        if unpaid >= Config.Rent.maxUnpaid then
                            MySQL.update('UPDATE landlord_properties SET tenant_citizenid = NULL, unpaid_rent = 0 WHERE id = ?', { prop.id })
                            if tenant then
                                TriggerClientEvent('qb-landlord:client:notify', tenant.PlayerData.source,
                                    "🚪 Has sido desahuciado por impago.", "error")
                            end
                            LogTransaction(prop.id, 'eviction', prop.tenant_citizenid, prop.owner_citizenid, 0)
                        end
                    end
                else
                    -- Jugador offline, acumular impago
                    MySQL.update('UPDATE landlord_properties SET unpaid_rent = unpaid_rent + 1 WHERE id = ?', { prop.id })
                end
            end
        end)
    end
end)

-- ============================
--   REVALORIZACIÓN DINÁMICA
-- ============================

if Config.Revaluation.enabled then
    CreateThread(function()
        while true do
            Wait(Config.Revaluation.checkInterval * 60 * 1000)

            -- Contar jugadores por zona
            local zoneCounts = {}
            local players = QBCore.Functions.GetQBPlayers()
            for _, Player in pairs(players) do
                if Player then
                    local ped = GetPlayerPed(Player.PlayerData.source)
                    if ped and DoesEntityExist(ped) then
                        local coords = GetEntityCoords(ped)
                        for _, prop in pairs(Config.Properties) do
                            if #(coords - prop.coords) < 200.0 then
                                zoneCounts[prop.zone] = (zoneCounts[prop.zone] or 0) + 1
                            end
                        end
                    end
                end
            end

            -- Actualizar multiplicadores de zona
            for zoneId, _ in pairs(Config.Zones) do
                local activity = zoneCounts[zoneId] or 0
                local activityBonus = activity * Config.Revaluation.activityBonus
                local randomChange = (math.random(-Config.Revaluation.maxChangePercent, Config.Revaluation.maxChangePercent)) / 100

                MySQL.single('SELECT multiplier FROM landlord_zone_values WHERE zone = ?', { zoneId }, function(row)
                    if row then
                        local newMultiplier = math.max(0.5, math.min(2.0, row.multiplier + randomChange + activityBonus))
                        MySQL.update('UPDATE landlord_zone_values SET multiplier = ? WHERE zone = ?', { newMultiplier, zoneId })

                        -- Actualizar valor de propiedades en esta zona
                        for _, prop in pairs(Config.Properties) do
                            if prop.zone == zoneId then
                                local newValue = math.floor(prop.basePrice * newMultiplier)
                                MySQL.update('UPDATE landlord_properties SET current_value = ? WHERE id = ?', { newValue, prop.id })
                            end
                        end
                    end
                end)
            end
        end
    end)
end
