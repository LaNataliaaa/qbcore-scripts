Config = {}

-- NPC de la inmobiliaria
Config.Agency = {
    coords = vector4(-706.42, 268.57, 83.14, 270.0),
    npcModel = "a_f_y_business_01",
    label = "Agencia Inmobiliaria Dynasty 8",
}

-- Blip
Config.Blip = {
    sprite = 374,
    color = 2,
    scale = 0.8,
    label = "Inmobiliaria Dynasty 8",
}

-- Propiedades disponibles para compra
Config.Properties = {
    {
        id = "apt_alta_01",
        label = "Apartamento Alta Street #1",
        description = "Apartamento moderno en el centro de la ciudad",
        type = "apartment",
        basePrice = 150000,
        rentSuggested = 2000,
        coords = vector3(-271.38, -938.28, 31.22),
        enterCoords = vector4(-271.38, -938.28, 31.22, 200.0),
        zone = "downtown",
    },
    {
        id = "house_vinewood_01",
        label = "Casa Vinewood Hills",
        description = "Casa de lujo con vistas a la ciudad",
        type = "house",
        basePrice = 500000,
        rentSuggested = 7000,
        coords = vector3(-1025.58, 663.18, 153.68),
        enterCoords = vector4(-1025.58, 663.18, 153.68, 30.0),
        zone = "vinewood",
    },
    {
        id = "apt_vespucci_01",
        label = "Apartamento Vespucci Beach",
        description = "Apartamento frente al mar",
        type = "apartment",
        basePrice = 200000,
        rentSuggested = 3000,
        coords = vector3(-1177.05, -1505.38, 4.38),
        enterCoords = vector4(-1177.05, -1505.38, 4.38, 305.0),
        zone = "beach",
    },
    {
        id = "house_paleto_01",
        label = "Casa Rural Paleto Bay",
        description = "Cabaña acogedora en el campo",
        type = "house",
        basePrice = 80000,
        rentSuggested = 1000,
        coords = vector3(-365.53, 6213.93, 31.49),
        enterCoords = vector4(-365.53, 6213.93, 31.49, 130.0),
        zone = "paleto",
    },
    {
        id = "warehouse_01",
        label = "Almacén Industrial",
        description = "Almacén grande en zona industrial",
        type = "warehouse",
        basePrice = 300000,
        rentSuggested = 4500,
        coords = vector3(1065.52, -2006.83, 31.04),
        enterCoords = vector4(1065.52, -2006.83, 31.04, 270.0),
        zone = "industrial",
    },
    {
        id = "apt_eclipse_01",
        label = "Penthouse Eclipse Towers",
        description = "Penthouse de lujo con todas las comodidades",
        type = "penthouse",
        basePrice = 1000000,
        rentSuggested = 15000,
        coords = vector3(-773.71, 312.22, 85.70),
        enterCoords = vector4(-773.71, 312.22, 85.70, 0.0),
        zone = "vinewood",
    },
}

-- Revalorización de zonas (multiplicadores que cambian dinámicamente)
Config.Zones = {
    downtown = { label = "Centro", baseMultiplier = 1.0 },
    vinewood = { label = "Vinewood", baseMultiplier = 1.3 },
    beach = { label = "Playa", baseMultiplier = 1.1 },
    paleto = { label = "Paleto Bay", baseMultiplier = 0.7 },
    industrial = { label = "Industrial", baseMultiplier = 0.9 },
}

-- Contrato de alquiler
Config.Rent = {
    paymentInterval = 24, -- Horas entre pagos de renta (en horas reales del servidor)
    maxUnpaid = 3,        -- Máximo de pagos sin pagar antes de desahucio
    depositMultiplier = 2, -- Depósito = N meses de renta
}

-- Impuestos por propiedad (porcentaje del valor)
Config.Tax = {
    enabled = true,
    rate = 0.02,          -- 2% del valor de la propiedad como impuesto periódico
    interval = 168,       -- Horas entre cobros de impuesto (168h = 1 semana)
}

-- Marketplace
Config.Marketplace = {
    listingFee = 5000,      -- Costo de publicar una propiedad en venta
    commissionRate = 0.05,  -- 5% de comisión por venta
}

-- Máximo de propiedades por jugador
Config.MaxProperties = 5

-- Revalorización dinámica
Config.Revaluation = {
    enabled = true,
    checkInterval = 60,     -- Minutos entre checks de revalorización
    maxChangePercent = 5,   -- Cambio máximo por check (%)
    activityBonus = 0.01,   -- Bonus por cada jugador activo en la zona
}
