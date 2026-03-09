local QBCore = exports['qb-core']:GetCoreObject()

-- ============================
--    ESTADO DEL MERCADO
-- ============================

local currentLocationIndex = nil
local currentLocation = nil
local shopStock = {}
local shopPrices = {}

-- ============================
--    FUNCIONES DE STOCK
-- ============================

local function GenerateStock()
    shopStock = {}
    shopPrices = {}
    for _, item in pairs(Config.Items) do
        local stock = math.random(item.minStock, item.maxStock)
        shopStock[item.name] = stock

        local fluctuation = math.random(
            math.floor(Config.PriceFluctuation.min * 100),
            math.floor(Config.PriceFluctuation.max * 100)
        ) / 100

        local price = math.floor(item.basePrice * fluctuation)

        -- Aplicar multiplicador de escasez si stock es bajo
        if stock <= 1 and stock > 0 then
            price = math.floor(price * Config.ScarcityMultiplier)
        end

        shopPrices[item.name] = price
    end
end

local function RotateLocation()
    local newIndex = math.random(1, #Config.Locations)
    -- Evitar repetir la misma ubicación
    while newIndex == currentLocationIndex and #Config.Locations > 1 do
        newIndex = math.random(1, #Config.Locations)
    end
    currentLocationIndex = newIndex
    currentLocation = Config.Locations[currentLocationIndex]
    GenerateStock()

    -- Notificar a todos los clientes
    TriggerClientEvent('qb-blackmarket:client:locationRotated', -1, {
        x = currentLocation.coords.x,
        y = currentLocation.coords.y,
        z = currentLocation.coords.z,
        w = currentLocation.coords.w,
    })

    print("[qb-blackmarket] Mercado negro rotado a: " .. currentLocation.label)
end

-- ============================
--        CALLBACKS
-- ============================

QBCore.Functions.CreateCallback('qb-blackmarket:server:getLocation', function(source, cb)
    if currentLocation then
        cb({
            x = currentLocation.coords.x,
            y = currentLocation.coords.y,
            z = currentLocation.coords.z,
            w = currentLocation.coords.w,
        })
    else
        cb(nil)
    end
end)

QBCore.Functions.CreateCallback('qb-blackmarket:server:payInformant', function(source, cb, price)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(false, nil) return end

    local cash = Player.PlayerData.money['cash']
    if cash < price then
        cb(false, nil)
        return
    end

    Player.Functions.RemoveMoney('cash', price, 'blackmarket-informant')

    if currentLocation then
        cb(true, {
            x = currentLocation.coords.x,
            y = currentLocation.coords.y,
            z = currentLocation.coords.z,
            w = currentLocation.coords.w,
        })
    else
        -- Devolver dinero si no hay mercado activo
        Player.Functions.AddMoney('cash', price, 'blackmarket-informant-refund')
        cb(false, nil)
    end
end)

QBCore.Functions.CreateCallback('qb-blackmarket:server:getShopItems', function(source, cb)
    local items = {}
    for _, item in pairs(Config.Items) do
        table.insert(items, {
            name = item.name,
            label = item.label,
            price = shopPrices[item.name] or item.basePrice,
            stock = shopStock[item.name] or 0,
            category = item.category,
        })
    end
    cb(items)
end)

QBCore.Functions.CreateCallback('qb-blackmarket:server:buyItem', function(source, cb, itemName, price)
    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then cb(false) return end

    -- Verificar stock
    if not shopStock[itemName] or shopStock[itemName] <= 0 then
        TriggerClientEvent('QBCore:Notify', source, Config.Notifications.outOfStock, 'error')
        cb(false)
        return
    end

    -- Verificar precio actual (anti-exploit)
    local currentPrice = shopPrices[itemName]
    if not currentPrice or math.abs(currentPrice - price) > 100 then
        TriggerClientEvent('QBCore:Notify', source, "Precio inválido. Intenta de nuevo.", 'error')
        cb(false)
        return
    end

    -- Verificar dinero
    local cash = Player.PlayerData.money['cash']
    if cash < currentPrice then
        TriggerClientEvent('QBCore:Notify', source, Config.Notifications.noMoney, 'error')
        cb(false)
        return
    end

    -- Determinar si es arma o item
    local isWeapon = string.find(itemName, "weapon_") ~= nil

    if isWeapon then
        Player.Functions.RemoveMoney('cash', currentPrice, 'blackmarket-purchase')
        Player.Functions.AddItem(itemName, 1)
        TriggerClientEvent('inventory:client:ItemBox', source, QBCore.Shared.Items[itemName], 'add')
    else
        local added = Player.Functions.AddItem(itemName, 1)
        if not added then
            TriggerClientEvent('QBCore:Notify', source, "No tienes espacio en el inventario.", 'error')
            cb(false)
            return
        end
        Player.Functions.RemoveMoney('cash', currentPrice, 'blackmarket-purchase')
        TriggerClientEvent('inventory:client:ItemBox', source, QBCore.Shared.Items[itemName], 'add')
    end

    shopStock[itemName] = shopStock[itemName] - 1

    -- Aumentar precio por demanda
    shopPrices[itemName] = math.floor(currentPrice * 1.05)

    print("[qb-blackmarket] " .. Player.PlayerData.charinfo.firstname .. " compró " .. itemName .. " por $" .. currentPrice)
    cb(true)
end)

-- ============================
--    INICIALIZACIÓN
-- ============================

CreateThread(function()
    -- Inicializar primera ubicación y stock
    RotateLocation()

    -- Rotación periódica
    while true do
        Wait(Config.RotationTime * 60 * 1000)
        RotateLocation()
    end
end)

-- ============================
--     COMANDOS ADMIN
-- ============================

QBCore.Commands.Add('bmrotate', 'Rotar ubicación del mercado negro (Admin)', {}, false, function(source)
    RotateLocation()
    TriggerClientEvent('QBCore:Notify', source, "Mercado negro rotado manualmente.", 'success')
end, 'admin')

QBCore.Commands.Add('bmstock', 'Regenerar stock del mercado negro (Admin)', {}, false, function(source)
    GenerateStock()
    TriggerClientEvent('QBCore:Notify', source, "Stock del mercado negro regenerado.", 'success')
end, 'admin')

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        currentLocation = nil
        shopStock = {}
        shopPrices = {}
    end
end)
