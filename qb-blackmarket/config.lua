Config = {}

-- Tiempo en minutos para rotar la ubicación del mercado negro
Config.RotationTime = 60

-- Ubicaciones posibles del mercado negro (se elige una al azar cada rotación)
Config.Locations = {
    { coords = vector4(152.12, -3054.23, 5.90, 270.0), label = "Terminal Portuaria" },
    { coords = vector4(1391.27, 3608.72, 38.94, 200.0), label = "Desierto de Sandy Shores" },
    { coords = vector4(-59.23, -2520.43, 7.32, 320.0), label = "Muelle Abandonado" },
    { coords = vector4(2498.18, -384.72, 94.67, 90.0), label = "Cantera de Palmer" },
    { coords = vector4(485.80, -3339.84, 6.07, 170.0), label = "Zona Industrial Sur" },
    { coords = vector4(-1168.07, 4926.36, 224.47, 50.0), label = "Cumbre del Monte Gordo" },
    { coords = vector4(711.87, 4090.74, 34.79, 0.0), label = "Granja Abandonada" },
}

-- NPC Informante (te dice dónde está el mercado negro)
Config.Informants = {
    {
        coords = vector4(141.86, -1040.68, 29.37, 335.0),
        model = "a_m_y_mexthug_01",
        label = "Informante Callejero",
        price = 500,
    },
    {
        coords = vector4(-1823.15, 792.36, 138.09, 135.0),
        model = "g_m_y_mexgoon_01",
        label = "Contacto Sospechoso",
        price = 750,
    },
    {
        coords = vector4(1163.07, -323.75, 69.21, 100.0),
        model = "a_m_m_og_boss_01",
        label = "El Viejo Conocido",
        price = 300,
    },
}

-- Modelo del NPC vendedor del mercado negro
Config.DealerModel = "s_m_y_dealer_01"

-- Items disponibles en el mercado negro
-- basePrice = precio base, category = categoría, minStock/maxStock = rango de stock
Config.Items = {
    -- Armas
    {
        name = "weapon_pistol",
        label = "Pistola 9mm",
        basePrice = 5000,
        category = "weapons",
        minStock = 1,
        maxStock = 5,
    },
    {
        name = "weapon_smg",
        label = "Subfusil",
        basePrice = 15000,
        category = "weapons",
        minStock = 0,
        maxStock = 3,
    },
    {
        name = "weapon_pumpshotgun",
        label = "Escopeta",
        basePrice = 12000,
        category = "weapons",
        minStock = 0,
        maxStock = 3,
    },
    {
        name = "weapon_microsmg",
        label = "Micro SMG",
        basePrice = 10000,
        category = "weapons",
        minStock = 1,
        maxStock = 4,
    },
    {
        name = "weapon_knife",
        label = "Cuchillo Táctico",
        basePrice = 1500,
        category = "weapons",
        minStock = 2,
        maxStock = 8,
    },

    -- Munición
    {
        name = "pistol_ammo",
        label = "Munición de Pistola (x24)",
        basePrice = 500,
        category = "ammo",
        minStock = 5,
        maxStock = 20,
    },
    {
        name = "smg_ammo",
        label = "Munición de SMG (x30)",
        basePrice = 750,
        category = "ammo",
        minStock = 3,
        maxStock = 15,
    },
    {
        name = "shotgun_ammo",
        label = "Cartuchos de Escopeta (x12)",
        basePrice = 600,
        category = "ammo",
        minStock = 3,
        maxStock = 12,
    },

    -- Items ilegales
    {
        name = "lockpick",
        label = "Ganzúa Profesional",
        basePrice = 800,
        category = "tools",
        minStock = 3,
        maxStock = 10,
    },
    {
        name = "advancedlockpick",
        label = "Ganzúa Electrónica",
        basePrice = 2500,
        category = "tools",
        minStock = 1,
        maxStock = 5,
    },
    {
        name = "thermite",
        label = "Termita",
        basePrice = 3500,
        category = "tools",
        minStock = 0,
        maxStock = 3,
    },
    {
        name = "electronickit",
        label = "Kit Electrónico",
        basePrice = 2000,
        category = "tools",
        minStock = 1,
        maxStock = 4,
    },
    {
        name = "armor",
        label = "Chaleco Antibalas",
        basePrice = 5000,
        category = "equipment",
        minStock = 1,
        maxStock = 5,
    },
    {
        name = "heavyarmor",
        label = "Blindaje Pesado",
        basePrice = 10000,
        category = "equipment",
        minStock = 0,
        maxStock = 2,
    },
}

-- Fluctuación de precios (porcentaje min/max respecto al precio base)
Config.PriceFluctuation = {
    min = 0.7,  -- 70% del precio base (mínimo)
    max = 1.5,  -- 150% del precio base (máximo)
}

-- Multiplicador de precio cuando el stock es bajo (escasez = más caro)
Config.ScarcityMultiplier = 1.3

-- Policía mínima online para que el mercado negro esté activo
Config.MinPoliceRequired = 0

-- Blip en el mapa cuando conoces la ubicación (temporal)
Config.BlipDuration = 30 -- minutos que dura el blip después de pagar al informante

Config.BlipSettings = {
    sprite = 458,
    color = 1,
    scale = 0.8,
    label = "Mercado Negro",
}

-- Notificaciones
Config.Notifications = {
    noMoney = "No tienes suficiente dinero en efectivo.",
    locationRevealed = "El informante te ha marcado la ubicación en tu GPS. Tienes %d minutos.",
    purchased = "Has comprado %s por $%s.",
    outOfStock = "Este artículo está agotado.",
    marketClosed = "El mercado negro no está disponible ahora mismo.",
    alreadyKnowLocation = "Ya conoces la ubicación actual del mercado.",
    rotated = "El mercado negro ha cambiado de ubicación.",
}
