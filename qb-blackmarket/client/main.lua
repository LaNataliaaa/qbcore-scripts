local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local informantPeds = {}
local dealerPed = nil
local marketBlip = nil
local blipTimeout = nil
local currentMarketLocation = nil
local knownLocation = false

-- ============================
--        FUNCIONES UTILS
-- ============================

local function LoadModel(model)
    local hash = type(model) == 'string' and GetHashKey(model) or model
    if not HasModelLoaded(hash) then
        RequestModel(hash)
        while not HasModelLoaded(hash) do
            Wait(10)
        end
    end
    return hash
end

local function Notify(msg, type)
    QBCore.Functions.Notify(msg, type or 'primary', 5000)
end

local function RemoveMarketBlip()
    if marketBlip then
        RemoveBlip(marketBlip)
        marketBlip = nil
    end
    if blipTimeout then
        ClearTimeout(blipTimeout)
        blipTimeout = nil
    end
    knownLocation = false
end

local function CreateMarketBlip(coords)
    RemoveMarketBlip()
    marketBlip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(marketBlip, Config.BlipSettings.sprite)
    SetBlipColour(marketBlip, Config.BlipSettings.color)
    SetBlipScale(marketBlip, Config.BlipSettings.scale)
    SetBlipAsShortRange(marketBlip, false)
    BeginTextCommandSetBlipName("STRING")
    AddTextComponentString(Config.BlipSettings.label)
    EndTextCommandSetBlipName(marketBlip)
    knownLocation = true

    blipTimeout = SetTimeout(Config.BlipDuration * 60 * 1000, function()
        RemoveMarketBlip()
        Notify("La ubicación del mercado negro ha expirado de tu GPS.", "error")
    end)
end

-- ============================
--    SPAWN NPCs INFORMANTES
-- ============================

local function SpawnInformants()
    for _, informant in pairs(Config.Informants) do
        local hash = LoadModel(informant.model)
        local ped = CreatePed(4, hash, informant.coords.x, informant.coords.y, informant.coords.z - 1.0, informant.coords.w, false, true)
        SetEntityAsMissionEntity(ped, true, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        SetPedDiesWhenInjured(ped, false)
        SetPedCanPlayAmbientAnims(ped, true)
        SetPedCanRagdollFromPlayerImpact(ped, false)
        FreezeEntityPosition(ped, true)
        SetEntityInvincible(ped, true)
        table.insert(informantPeds, ped)

        if GetResourceState('qb-target') == 'started' then
            exports['qb-target']:AddTargetEntity(ped, {
                options = {
                    {
                        type = "client",
                        event = "qb-blackmarket:client:askInformant",
                        icon = "fas fa-user-secret",
                        label = "Hablar con " .. informant.label,
                        informantData = informant,
                    },
                },
                distance = 2.5,
            })
        end
    end
end

local function DeleteInformants()
    for _, ped in pairs(informantPeds) do
        if DoesEntityExist(ped) then
            DeleteEntity(ped)
        end
    end
    informantPeds = {}
end

-- ============================
--    SPAWN NPC DEALER
-- ============================

local function SpawnDealer(coords)
    if dealerPed and DoesEntityExist(dealerPed) then
        DeleteEntity(dealerPed)
        dealerPed = nil
    end

    local hash = LoadModel(Config.DealerModel)
    dealerPed = CreatePed(4, hash, coords.x, coords.y, coords.z - 1.0, coords.w, false, true)
    SetEntityAsMissionEntity(dealerPed, true, true)
    SetBlockingOfNonTemporaryEvents(dealerPed, true)
    SetPedDiesWhenInjured(dealerPed, false)
    SetPedCanPlayAmbientAnims(dealerPed, true)
    SetPedCanRagdollFromPlayerImpact(dealerPed, false)
    FreezeEntityPosition(dealerPed, true)
    SetEntityInvincible(dealerPed, true)

    if GetResourceState('qb-target') == 'started' then
        exports['qb-target']:AddTargetEntity(dealerPed, {
            options = {
                {
                    type = "client",
                    event = "qb-blackmarket:client:openShop",
                    icon = "fas fa-skull-crossbones",
                    label = "Comprar en el Mercado Negro",
                },
            },
            distance = 2.5,
        })
    end
end

local function DeleteDealer()
    if dealerPed and DoesEntityExist(dealerPed) then
        DeleteEntity(dealerPed)
        dealerPed = nil
    end
end

-- ============================
--          EVENTOS
-- ============================

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
    SpawnInformants()
    QBCore.Functions.TriggerCallback('qb-blackmarket:server:getLocation', function(location)
        if location then
            currentMarketLocation = location
            SpawnDealer(vector4(location.x, location.y, location.z, location.w))
        end
    end)
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    DeleteInformants()
    DeleteDealer()
    RemoveMarketBlip()
end)

RegisterNetEvent('QBCore:Client:OnJobUpdate', function(JobInfo)
    PlayerData.job = JobInfo
end)

-- Informante: pagar para saber ubicación
RegisterNetEvent('qb-blackmarket:client:askInformant', function(data)
    if knownLocation then
        Notify(Config.Notifications.alreadyKnowLocation, "error")
        return
    end

    local informant = data.informantData
    local menuItems = {
        {
            header = "🕵️ " .. informant.label,
            txt = "¿Quieres saber dónde está el mercado negro?",
            isMenuHeader = true,
        },
        {
            header = "💰 Pagar $" .. informant.price,
            txt = "Obtener ubicación del mercado negro",
            params = {
                event = "qb-blackmarket:client:payInformant",
                args = { price = informant.price },
            },
        },
        {
            header = "❌ No gracias",
            txt = "Cerrar",
            params = { event = "qb-menu:client:closeMenu" },
        },
    }

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-blackmarket:client:payInformant', function(data)
    QBCore.Functions.TriggerCallback('qb-blackmarket:server:payInformant', function(success, location)
        if success and location then
            currentMarketLocation = location
            SpawnDealer(vector4(location.x, location.y, location.z, location.w))
            CreateMarketBlip(vector3(location.x, location.y, location.z))
            Notify(string.format(Config.Notifications.locationRevealed, Config.BlipDuration), "success")
        else
            Notify(Config.Notifications.noMoney, "error")
        end
    end, data.price)
end)

-- Abrir tienda del mercado negro
RegisterNetEvent('qb-blackmarket:client:openShop', function()
    QBCore.Functions.TriggerCallback('qb-blackmarket:server:getShopItems', function(items)
        if not items or #items == 0 then
            Notify(Config.Notifications.marketClosed, "error")
            return
        end

        local menuItems = {
            {
                header = "🏴‍☠️ Mercado Negro",
                txt = "Precios sujetos a cambios. Stock limitado.",
                isMenuHeader = true,
            },
        }

        for _, item in pairs(items) do
            local stockLabel = item.stock > 0 and ("Stock: " .. item.stock) or "⚠️ AGOTADO"
            local priceLabel = "$" .. QBCore.Shared.GroupDigits(math.floor(item.price))

            table.insert(menuItems, {
                header = item.label .. " | " .. priceLabel,
                txt = item.category:upper() .. " | " .. stockLabel,
                disabled = item.stock <= 0,
                params = {
                    event = "qb-blackmarket:client:buyItem",
                    args = {
                        name = item.name,
                        label = item.label,
                        price = item.price,
                    },
                },
            })
        end

        table.insert(menuItems, {
            header = "❌ Cerrar",
            txt = "",
            params = { event = "qb-menu:client:closeMenu" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-blackmarket:client:buyItem', function(data)
    QBCore.Functions.TriggerCallback('qb-blackmarket:server:buyItem', function(success)
        if success then
            Notify(string.format(Config.Notifications.purchased, data.label, QBCore.Shared.GroupDigits(math.floor(data.price))), "success")
            TriggerEvent('qb-blackmarket:client:openShop')
        end
    end, data.name, data.price)
end)

-- Actualización de ubicación desde el servidor
RegisterNetEvent('qb-blackmarket:client:locationRotated', function(newLocation)
    currentMarketLocation = newLocation
    RemoveMarketBlip()
    DeleteDealer()
    if newLocation then
        SpawnDealer(vector4(newLocation.x, newLocation.y, newLocation.z, newLocation.w))
    end
    Notify(Config.Notifications.rotated, "primary")
end)

-- ============================
--       LIMPIEZA
-- ============================

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        DeleteInformants()
        DeleteDealer()
        RemoveMarketBlip()
    end
end)
