local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local agencyPed = nil
local agencyBlip = nil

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

-- ============================
--       SPAWN AGENCIA
-- ============================

local function SpawnAgency()
    local hash = LoadModel(Config.Agency.npcModel)
    agencyPed = CreatePed(4, hash, Config.Agency.coords.x, Config.Agency.coords.y, Config.Agency.coords.z - 1.0, Config.Agency.coords.w, false, true)
    SetEntityAsMissionEntity(agencyPed, true, true)
    SetBlockingOfNonTemporaryEvents(agencyPed, true)
    SetPedDiesWhenInjured(agencyPed, false)
    SetPedCanRagdollFromPlayerImpact(agencyPed, false)
    FreezeEntityPosition(agencyPed, true)
    SetEntityInvincible(agencyPed, true)

    if GetResourceState('qb-target') == 'started' then
        exports['qb-target']:AddTargetEntity(agencyPed, {
            options = {{
                type = "client",
                event = "qb-landlord:client:openAgency",
                icon = "fas fa-home",
                label = "Agencia Inmobiliaria",
            }},
            distance = 2.5,
        })
    end

    agencyBlip = AddBlipForCoord(Config.Agency.coords.x, Config.Agency.coords.y, Config.Agency.coords.z)
    SetBlipSprite(agencyBlip, Config.Blip.sprite)
    SetBlipColour(agencyBlip, Config.Blip.color)
    SetBlipScale(agencyBlip, Config.Blip.scale)
    SetBlipAsShortRange(agencyBlip, true)
    BeginTextCommandSetBlipName("STRING")
    AddTextComponentString(Config.Blip.label)
    EndTextCommandSetBlipName(agencyBlip)
end

local function Cleanup()
    if agencyPed and DoesEntityExist(agencyPed) then DeleteEntity(agencyPed) agencyPed = nil end
    if agencyBlip then RemoveBlip(agencyBlip) agencyBlip = nil end
end

-- ============================
--     MENÚ PRINCIPAL
-- ============================

RegisterNetEvent('qb-landlord:client:openAgency', function()
    local menuItems = {
        {
            header = "🏠 Dynasty 8 Inmobiliaria",
            txt = "Compra, vende y alquila propiedades",
            isMenuHeader = true,
        },
        {
            header = "🔍 Ver Propiedades en Venta",
            txt = "Propiedades disponibles para comprar",
            params = { event = "qb-landlord:client:browseProperties" },
        },
        {
            header = "📋 Mis Propiedades",
            txt = "Gestionar tus propiedades",
            params = { event = "qb-landlord:client:myProperties" },
        },
        {
            header = "🏪 Marketplace",
            txt = "Propiedades en venta por otros jugadores",
            params = { event = "qb-landlord:client:marketplace" },
        },
        {
            header = "🔑 Propiedades Alquiladas",
            txt = "Ver propiedades que estás alquilando",
            params = { event = "qb-landlord:client:myRentals" },
        },
        {
            header = "❌ Cerrar",
            params = { event = "qb-menu:client:closeMenu" },
        },
    }

    exports['qb-menu']:openMenu(menuItems)
end)

-- ============================
--   VER PROPIEDADES EN VENTA
-- ============================

RegisterNetEvent('qb-landlord:client:browseProperties', function()
    QBCore.Functions.TriggerCallback('qb-landlord:server:getAvailableProperties', function(properties)
        local menuItems = {
            {
                header = "🏠 Propiedades Disponibles",
                txt = #properties .. " propiedad(es) en venta",
                isMenuHeader = true,
            },
        }

        for _, prop in pairs(properties) do
            table.insert(menuItems, {
                header = prop.label .. " | " .. FormatMoney(prop.currentPrice),
                txt = prop.description .. "<br>📍 Zona: " .. prop.zoneName .. " | Tipo: " .. prop.type ..
                    "<br>💰 Renta sugerida: " .. FormatMoney(prop.rentSuggested) .. "/periodo",
                params = {
                    event = "qb-landlord:client:buyProperty",
                    args = { propertyId = prop.id, price = prop.currentPrice, label = prop.label },
                },
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-landlord:client:openAgency" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-landlord:client:buyProperty', function(data)
    local menuItems = {
        {
            header = "🏠 Comprar: " .. data.label,
            txt = "Precio: " .. FormatMoney(data.price),
            isMenuHeader = true,
        },
        {
            header = "✅ Confirmar Compra",
            txt = "Se deducirá " .. FormatMoney(data.price) .. " de tu cuenta bancaria",
            params = {
                event = "qb-landlord:client:confirmBuy",
                args = data,
            },
        },
        {
            header = "❌ Cancelar",
            params = { event = "qb-landlord:client:browseProperties" },
        },
    }

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-landlord:client:confirmBuy', function(data)
    TriggerServerEvent('qb-landlord:server:buyProperty', data.propertyId)
end)

-- ============================
--    MIS PROPIEDADES
-- ============================

RegisterNetEvent('qb-landlord:client:myProperties', function()
    QBCore.Functions.TriggerCallback('qb-landlord:server:getMyProperties', function(properties)
        local menuItems = {
            {
                header = "📋 Mis Propiedades",
                txt = #properties .. " propiedad(es)",
                isMenuHeader = true,
            },
        }

        if #properties == 0 then
            table.insert(menuItems, {
                header = "No tienes propiedades",
                txt = "Visita 'Ver Propiedades en Venta' para comprar una",
                isMenuHeader = true,
            })
        end

        for _, prop in pairs(properties) do
            local tenantStr = prop.tenantName and ("👤 Inquilino: " .. prop.tenantName) or "🔓 Sin inquilino"
            local rentStr = prop.rentAmount > 0 and ("Renta: " .. FormatMoney(prop.rentAmount)) or "Sin alquiler"

            table.insert(menuItems, {
                header = prop.label .. " | " .. FormatMoney(prop.currentValue),
                txt = tenantStr .. " | " .. rentStr ..
                    "<br>📊 Pagos pendientes: " .. prop.unpaidRent,
                params = {
                    event = "qb-landlord:client:manageProperty",
                    args = { propertyId = prop.id, label = prop.label, hasTenant = prop.tenantName ~= nil },
                },
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-landlord:client:openAgency" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-landlord:client:manageProperty', function(data)
    local menuItems = {
        {
            header = "⚙️ Gestionar: " .. data.label,
            isMenuHeader = true,
        },
        {
            header = "📍 Ver en Mapa",
            txt = "Marcar ubicación en GPS",
            params = {
                event = "qb-landlord:client:markProperty",
                args = data,
            },
        },
        {
            header = "💰 Establecer Renta",
            txt = "Definir el precio de alquiler",
            params = {
                event = "qb-landlord:client:setRent",
                args = data,
            },
        },
    }

    if data.hasTenant then
        table.insert(menuItems, {
            header = "🚪 Desahuciar Inquilino",
            txt = "Expulsar al inquilino actual",
            params = {
                event = "qb-landlord:client:evictTenant",
                args = data,
            },
        })
    end

    table.insert(menuItems, {
        header = "🏪 Poner en Venta",
        txt = "Publicar en el marketplace (tarifa: " .. FormatMoney(Config.Marketplace.listingFee) .. ")",
        params = {
            event = "qb-landlord:client:listForSale",
            args = data,
        },
    })

    table.insert(menuItems, {
        header = "⬅️ Volver",
        params = { event = "qb-landlord:client:myProperties" },
    })

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-landlord:client:markProperty', function(data)
    for _, prop in pairs(Config.Properties) do
        if prop.id == data.propertyId then
            SetNewWaypoint(prop.coords.x, prop.coords.y)
            Notify("📍 Ubicación marcada en el GPS", "primary")
            return
        end
    end
end)

RegisterNetEvent('qb-landlord:client:setRent', function(data)
    local dialog = exports['qb-input']:ShowInput({
        header = "💰 Establecer Renta - " .. data.label,
        submitText = "Confirmar",
        inputs = {{
            type = 'number',
            isRequired = true,
            name = 'rent',
            text = 'Precio de alquiler por periodo',
        }},
    })

    if not dialog then return end
    local rent = tonumber(dialog.rent)
    if not rent or rent < 0 then return end

    TriggerServerEvent('qb-landlord:server:setRent', data.propertyId, rent)
end)

RegisterNetEvent('qb-landlord:client:evictTenant', function(data)
    TriggerServerEvent('qb-landlord:server:evictTenant', data.propertyId)
end)

RegisterNetEvent('qb-landlord:client:listForSale', function(data)
    local dialog = exports['qb-input']:ShowInput({
        header = "🏪 Vender: " .. data.label,
        submitText = "Publicar",
        inputs = {{
            type = 'number',
            isRequired = true,
            name = 'price',
            text = 'Precio de venta deseado',
        }},
    })

    if not dialog then return end
    local price = tonumber(dialog.price)
    if not price or price <= 0 then return end

    TriggerServerEvent('qb-landlord:server:listForSale', data.propertyId, price)
end)

-- ============================
--      MARKETPLACE
-- ============================

RegisterNetEvent('qb-landlord:client:marketplace', function()
    QBCore.Functions.TriggerCallback('qb-landlord:server:getMarketplace', function(listings)
        local menuItems = {
            {
                header = "🏪 Marketplace Inmobiliario",
                txt = #listings .. " propiedad(es) en venta por jugadores",
                isMenuHeader = true,
            },
        }

        for _, listing in pairs(listings) do
            table.insert(menuItems, {
                header = listing.label .. " | " .. FormatMoney(listing.askingPrice),
                txt = listing.description .. "<br>👤 Vendedor: " .. listing.ownerName,
                params = {
                    event = "qb-landlord:client:buyFromMarketplace",
                    args = { propertyId = listing.id, price = listing.askingPrice, label = listing.label },
                },
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-landlord:client:openAgency" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-landlord:client:buyFromMarketplace', function(data)
    TriggerServerEvent('qb-landlord:server:buyFromMarketplace', data.propertyId)
end)

-- ============================
--    ALQUILAR PROPIEDAD
-- ============================

RegisterNetEvent('qb-landlord:client:myRentals', function()
    QBCore.Functions.TriggerCallback('qb-landlord:server:getMyRentals', function(rentals)
        local menuItems = {
            {
                header = "🔑 Mis Alquileres",
                txt = #rentals .. " propiedad(es) alquilada(s)",
                isMenuHeader = true,
            },
        }

        for _, rental in pairs(rentals) do
            table.insert(menuItems, {
                header = rental.label .. " | " .. FormatMoney(rental.rentAmount) .. "/periodo",
                txt = "👤 Propietario: " .. rental.ownerName .. "<br>Pagos pendientes: " .. rental.unpaidRent,
                isMenuHeader = true,
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-landlord:client:openAgency" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

-- Notificaciones del servidor
RegisterNetEvent('qb-landlord:client:notify', function(msg, type)
    Notify(msg, type)
end)

-- ============================
--       INICIALIZACIÓN
-- ============================

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
    SpawnAgency()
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
