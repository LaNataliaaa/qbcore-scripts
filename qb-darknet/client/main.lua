local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}

-- ============================
--       FUNCIONES UTILS
-- ============================

local function Notify(msg, type)
    QBCore.Functions.Notify(msg, type or 'primary', 5000)
end

-- ============================
--       MENÚ PRINCIPAL
-- ============================

local function OpenDarknet()
    QBCore.Functions.TriggerCallback('qb-darknet:server:getStats', function(stats)
        local menuItems = {
            {
                header = "🌐 DARKNET",
                txt = "Red anónima | " .. (stats and stats.totalAds or 0) .. " anuncios activos | Tu alias: " .. (stats and stats.alias or "???"),
                isMenuHeader = true,
            },
            {
                header = "📋 Ver Anuncios",
                txt = "Explorar anuncios por categoría",
                params = { event = "qb-darknet:client:browseCategories" },
            },
            {
                header = "📝 Publicar Anuncio",
                txt = "Publicar un nuevo anuncio ($" .. Config.PostCost .. ")",
                params = { event = "qb-darknet:client:postAd" },
            },
            {
                header = "📂 Mis Anuncios",
                txt = "Ver y gestionar tus anuncios",
                params = { event = "qb-darknet:client:myAds" },
            },
            {
                header = "📬 Mis Mensajes",
                txt = "Ver mensajes recibidos",
                params = { event = "qb-darknet:client:myMessages" },
            },
        }

        -- Opción de policía para rastrear
        if Config.PoliceTracking.enabled then
            PlayerData = QBCore.Functions.GetPlayerData()
            if PlayerData.job and PlayerData.job.name == Config.PoliceTracking.traceJob
                and PlayerData.job.grade and PlayerData.job.grade.level >= Config.PoliceTracking.traceMinGrade then
                table.insert(menuItems, {
                    header = "🔍 Rastrear Anuncio (Policía)",
                    txt = "Intentar identificar al autor de un anuncio",
                    params = { event = "qb-darknet:client:traceAd" },
                })
            end
        end

        table.insert(menuItems, {
            header = "❌ Cerrar",
            params = { event = "qb-menu:client:closeMenu" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end

-- ============================
--    EXPLORAR CATEGORÍAS
-- ============================

RegisterNetEvent('qb-darknet:client:browseCategories', function()
    local menuItems = {
        {
            header = "📋 Categorías",
            txt = "Selecciona una categoría",
            isMenuHeader = true,
        },
    }

    for _, category in pairs(Config.Categories) do
        table.insert(menuItems, {
            header = category.label,
            txt = category.description,
            params = {
                event = "qb-darknet:client:browseSubcategories",
                args = { categoryId = category.id, categoryLabel = category.label },
            },
        })
    end

    table.insert(menuItems, {
        header = "⬅️ Volver",
        params = { event = "qb-darknet:client:open" },
    })

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-darknet:client:browseSubcategories', function(data)
    local category = nil
    for _, cat in pairs(Config.Categories) do
        if cat.id == data.categoryId then
            category = cat
            break
        end
    end

    if not category then return end

    local menuItems = {
        {
            header = category.label,
            txt = "Subcategorías",
            isMenuHeader = true,
        },
    }

    for _, sub in pairs(category.subcategories) do
        table.insert(menuItems, {
            header = sub.label,
            params = {
                event = "qb-darknet:client:viewAds",
                args = { categoryId = data.categoryId, subcategoryId = sub.id, label = sub.label },
            },
        })
    end

    table.insert(menuItems, {
        header = "⬅️ Volver",
        params = { event = "qb-darknet:client:browseCategories" },
    })

    exports['qb-menu']:openMenu(menuItems)
end)

-- ============================
--      VER ANUNCIOS
-- ============================

RegisterNetEvent('qb-darknet:client:viewAds', function(data)
    QBCore.Functions.TriggerCallback('qb-darknet:server:getAds', function(ads)
        local menuItems = {
            {
                header = data.label,
                txt = #ads .. " anuncio(s) encontrado(s)",
                isMenuHeader = true,
            },
        }

        if #ads == 0 then
            table.insert(menuItems, {
                header = "No hay anuncios en esta categoría",
                isMenuHeader = true,
            })
        else
            for _, ad in pairs(ads) do
                local ratingStr = ad.rating > 0 and (" | ⭐ " .. string.format("%.1f", ad.rating)) or " | Sin valoraciones"
                table.insert(menuItems, {
                    header = ad.title,
                    txt = ad.description .. "<br>👤 " .. ad.alias .. ratingStr .. " | 🕐 " .. ad.timeAgo,
                    params = {
                        event = "qb-darknet:client:viewAdDetail",
                        args = { adId = ad.id, alias = ad.alias, title = ad.title },
                    },
                })
            end
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = {
                event = "qb-darknet:client:browseSubcategories",
                args = { categoryId = data.categoryId, categoryLabel = data.label },
            },
        })

        exports['qb-menu']:openMenu(menuItems)
    end, data.categoryId, data.subcategoryId)
end)

-- ============================
--    DETALLE DE ANUNCIO
-- ============================

RegisterNetEvent('qb-darknet:client:viewAdDetail', function(data)
    local menuItems = {
        {
            header = data.title,
            txt = "Publicado por: " .. data.alias,
            isMenuHeader = true,
        },
        {
            header = "📨 Contactar",
            txt = "Enviar mensaje anónimo al vendedor",
            params = {
                event = "qb-darknet:client:contactSeller",
                args = { adId = data.adId },
            },
        },
        {
            header = "⭐ Valorar vendedor",
            txt = "Dejar una valoración",
            params = {
                event = "qb-darknet:client:rateSeller",
                args = { adId = data.adId },
            },
        },
        {
            header = "⬅️ Volver",
            params = { event = "qb-darknet:client:browseCategories" },
        },
    }

    exports['qb-menu']:openMenu(menuItems)
end)

-- ============================
--    CONTACTAR VENDEDOR
-- ============================

RegisterNetEvent('qb-darknet:client:contactSeller', function(data)
    local dialog = exports['qb-input']:ShowInput({
        header = "📨 Mensaje Anónimo",
        submitText = "Enviar",
        inputs = {
            {
                type = 'text',
                isRequired = true,
                name = 'message',
                text = 'Escribe tu mensaje (se enviará anónimamente)',
            },
        },
    })

    if not dialog then return end
    TriggerServerEvent('qb-darknet:server:contactSeller', data.adId, dialog.message)
end)

-- ============================
--    VALORAR VENDEDOR
-- ============================

RegisterNetEvent('qb-darknet:client:rateSeller', function(data)
    local menuItems = {
        {
            header = "⭐ Valorar Vendedor",
            txt = "Selecciona tu valoración",
            isMenuHeader = true,
        },
    }

    for i = 1, Config.Ratings.maxRating do
        local stars = string.rep("⭐", i)
        table.insert(menuItems, {
            header = stars,
            params = {
                event = "qb-darknet:client:submitRating",
                args = { adId = data.adId, rating = i },
            },
        })
    end

    table.insert(menuItems, {
        header = "❌ Cancelar",
        params = { event = "qb-menu:client:closeMenu" },
    })

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-darknet:client:submitRating', function(data)
    TriggerServerEvent('qb-darknet:server:rateSeller', data.adId, data.rating)
end)

-- ============================
--     PUBLICAR ANUNCIO
-- ============================

RegisterNetEvent('qb-darknet:client:postAd', function()
    local categoryChoices = {}
    local categoryMap = {}

    for _, cat in pairs(Config.Categories) do
        for _, sub in pairs(cat.subcategories) do
            local key = cat.id .. "|" .. sub.id
            table.insert(categoryChoices, { value = key, text = cat.label .. " > " .. sub.label })
            categoryMap[key] = { categoryId = cat.id, subcategoryId = sub.id }
        end
    end

    local dialog = exports['qb-input']:ShowInput({
        header = "📝 Publicar Anuncio ($" .. Config.PostCost .. ")",
        submitText = "Publicar",
        inputs = {
            {
                type = 'text',
                isRequired = true,
                name = 'title',
                text = 'Título del anuncio',
            },
            {
                type = 'text',
                isRequired = true,
                name = 'description',
                text = 'Descripción detallada',
            },
            {
                type = 'number',
                isRequired = false,
                name = 'price',
                text = 'Precio sugerido (opcional, 0 = negociable)',
            },
            {
                type = 'select',
                isRequired = true,
                name = 'category',
                text = 'Categoría',
                options = categoryChoices,
            },
        },
    })

    if not dialog then return end

    local catData = categoryMap[dialog.category]
    if not catData then return end

    TriggerServerEvent('qb-darknet:server:postAd', {
        title = dialog.title,
        description = dialog.description,
        price = tonumber(dialog.price) or 0,
        categoryId = catData.categoryId,
        subcategoryId = catData.subcategoryId,
    })
end)

-- ============================
--      MIS ANUNCIOS
-- ============================

RegisterNetEvent('qb-darknet:client:myAds', function()
    QBCore.Functions.TriggerCallback('qb-darknet:server:getMyAds', function(ads)
        local menuItems = {
            {
                header = "📂 Mis Anuncios",
                txt = #ads .. " anuncio(s) activo(s)",
                isMenuHeader = true,
            },
        }

        for _, ad in pairs(ads) do
            table.insert(menuItems, {
                header = ad.title,
                txt = ad.description .. "<br>📊 Vistas: " .. ad.views .. " | 📨 Contactos: " .. ad.contacts,
                params = {
                    event = "qb-darknet:client:manageAd",
                    args = { adId = ad.id, title = ad.title },
                },
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-darknet:client:open" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

RegisterNetEvent('qb-darknet:client:manageAd', function(data)
    local menuItems = {
        {
            header = data.title,
            isMenuHeader = true,
        },
        {
            header = "🗑️ Eliminar anuncio",
            txt = "Eliminar este anuncio permanentemente",
            params = {
                event = "qb-darknet:client:deleteAd",
                args = { adId = data.adId },
            },
        },
        {
            header = "⬅️ Volver",
            params = { event = "qb-darknet:client:myAds" },
        },
    }

    exports['qb-menu']:openMenu(menuItems)
end)

RegisterNetEvent('qb-darknet:client:deleteAd', function(data)
    TriggerServerEvent('qb-darknet:server:deleteAd', data.adId)
end)

-- ============================
--      MIS MENSAJES
-- ============================

RegisterNetEvent('qb-darknet:client:myMessages', function()
    QBCore.Functions.TriggerCallback('qb-darknet:server:getMyMessages', function(messages)
        local menuItems = {
            {
                header = "📬 Mis Mensajes",
                txt = #messages .. " mensaje(s)",
                isMenuHeader = true,
            },
        }

        for _, msg in pairs(messages) do
            table.insert(menuItems, {
                header = "De: " .. msg.senderAlias .. " | " .. msg.timeAgo,
                txt = "Re: " .. msg.adTitle .. "<br>📝 " .. msg.message,
                isMenuHeader = true,
            })
        end

        table.insert(menuItems, {
            header = "⬅️ Volver",
            params = { event = "qb-darknet:client:open" },
        })

        exports['qb-menu']:openMenu(menuItems)
    end)
end)

-- ============================
--    RASTREO POLICIAL
-- ============================

RegisterNetEvent('qb-darknet:client:traceAd', function()
    local dialog = exports['qb-input']:ShowInput({
        header = "🔍 Rastreo de Anuncio (Policía)",
        submitText = "Rastrear",
        inputs = {
            {
                type = 'number',
                isRequired = true,
                name = 'adId',
                text = 'ID del anuncio a rastrear',
            },
        },
    })

    if not dialog then return end
    local adId = tonumber(dialog.adId)
    if not adId then return end

    Notify("🔍 Iniciando rastreo... Esto puede tardar " .. Config.PoliceTracking.traceTime .. " segundos.", "primary")

    if GetResourceState('progressbar') == 'started' then
        exports['progressbar']:Progress({
            name = "darknet_trace",
            duration = Config.PoliceTracking.traceTime * 1000,
            label = "Rastreando señal...",
            useWhileDead = false,
            canCancel = true,
            controlDisables = { disableMouse = false, disableMovement = false },
        }, function(cancelled)
            if not cancelled then
                TriggerServerEvent('qb-darknet:server:traceAd', adId)
            end
        end)
    else
        Wait(Config.PoliceTracking.traceTime * 1000)
        TriggerServerEvent('qb-darknet:server:traceAd', adId)
    end
end)

RegisterNetEvent('qb-darknet:client:traceResult', function(success, info)
    if success then
        Notify("🔍 Rastreo exitoso: " .. info, "success")
    else
        Notify(Config.Notifications.traceFailed, "error")
    end
end)

-- Recibir notificación de nuevo mensaje
RegisterNetEvent('qb-darknet:client:newMessage', function()
    Notify(Config.Notifications.newContact, "primary")
end)

-- ============================
--       EVENTO PRINCIPAL
-- ============================

RegisterNetEvent('qb-darknet:client:open', function()
    OpenDarknet()
end)

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
end)

RegisterCommand(Config.Command, function()
    OpenDarknet()
end, false)
