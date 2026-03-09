Config = {}

-- Facciones disponibles
Config.Factions = {
    ['police'] = {
        label = "Policía",
        icon = "🚔",
        description = "Tu relación con las fuerzas del orden",
        defaultRep = 0,
        maxRep = 1000,
        minRep = -1000,
    },
    ['mafia'] = {
        label = "Mafia",
        icon = "🎩",
        description = "Tu relación con el crimen organizado",
        defaultRep = 0,
        maxRep = 1000,
        minRep = -1000,
    },
    ['civilians'] = {
        label = "Civiles",
        icon = "👥",
        description = "Tu relación con la comunidad civil",
        defaultRep = 50,
        maxRep = 1000,
        minRep = -1000,
    },
    ['mechanics'] = {
        label = "Mecánicos",
        icon = "🔧",
        description = "Tu relación con los mecánicos",
        defaultRep = 0,
        maxRep = 1000,
        minRep = -1000,
    },
    ['medics'] = {
        label = "Médicos",
        icon = "🏥",
        description = "Tu relación con los servicios médicos",
        defaultRep = 0,
        maxRep = 1000,
        minRep = -1000,
    },
}

-- Niveles de reputación y sus efectos
Config.Levels = {
    { min = -1000, max = -500, name = "Odiado",     color = "#FF0000" },
    { min = -499,  max = -200, name = "Despreciado", color = "#FF4500" },
    { min = -199,  max = -50,  name = "Desconfiado", color = "#FF8C00" },
    { min = -49,   max = 49,   name = "Neutral",     color = "#FFFFFF" },
    { min = 50,    max = 199,  name = "Conocido",    color = "#90EE90" },
    { min = 200,   max = 499,  name = "Respetado",   color = "#32CD32" },
    { min = 500,   max = 1000, name = "Venerado",    color = "#00FF00" },
}

-- Acciones que afectan la reputación
-- event = evento que se escucha, faction = facción afectada, amount = reputación ganada/perdida
Config.Actions = {
    -- Acciones policiales
    {
        event = "qb-reputation:action:arrested",
        faction = "police",
        amount = -100,
        description = "Ser arrestado",
    },
    {
        event = "qb-reputation:action:fined",
        faction = "police",
        amount = -30,
        description = "Recibir una multa",
    },
    {
        event = "qb-reputation:action:helpPolice",
        faction = "police",
        amount = 50,
        description = "Ayudar a la policía",
    },
    {
        event = "qb-reputation:action:reportCrime",
        faction = "police",
        amount = 25,
        description = "Reportar un crimen",
    },

    -- Acciones mafia
    {
        event = "qb-reputation:action:drugSale",
        faction = "mafia",
        amount = 15,
        description = "Vender drogas",
    },
    {
        event = "qb-reputation:action:robbery",
        faction = "mafia",
        amount = 30,
        description = "Completar un robo",
    },
    {
        event = "qb-reputation:action:snitchToPolice",
        faction = "mafia",
        amount = -80,
        description = "Delatar a la mafia",
    },
    {
        event = "qb-reputation:action:completeMission",
        faction = "mafia",
        amount = 40,
        description = "Completar misión ilegal",
    },

    -- Acciones civiles
    {
        event = "qb-reputation:action:helpCivilian",
        faction = "civilians",
        amount = 20,
        description = "Ayudar a un civil",
    },
    {
        event = "qb-reputation:action:donation",
        faction = "civilians",
        amount = 35,
        description = "Hacer una donación",
    },
    {
        event = "qb-reputation:action:assault",
        faction = "civilians",
        amount = -50,
        description = "Agredir a un civil",
    },

    -- Acciones mecánicos
    {
        event = "qb-reputation:action:repairVehicle",
        faction = "mechanics",
        amount = 15,
        description = "Reparar un vehículo",
    },
    {
        event = "qb-reputation:action:buyParts",
        faction = "mechanics",
        amount = 10,
        description = "Comprar piezas",
    },

    -- Acciones médicos
    {
        event = "qb-reputation:action:reviveSomeone",
        faction = "medics",
        amount = 25,
        description = "Revivir a alguien",
    },
    {
        event = "qb-reputation:action:buyMedkit",
        faction = "medics",
        amount = 5,
        description = "Comprar kit médico",
    },
}

-- Efectos de reputación
Config.Effects = {
    -- Descuentos en tiendas según reputación civil
    shopDiscount = {
        faction = "civilians",
        thresholds = {
            { minRep = 200, discount = 0.05 },  -- 5% descuento
            { minRep = 500, discount = 0.10 },  -- 10% descuento
            { minRep = 800, discount = 0.15 },  -- 15% descuento
        },
    },
    -- Descuento en mercado negro según reputación mafia
    blackmarketDiscount = {
        faction = "mafia",
        thresholds = {
            { minRep = 200, discount = 0.10 },
            { minRep = 500, discount = 0.20 },
            { minRep = 800, discount = 0.30 },
        },
    },
    -- Reducción de tiempo en prisión según reputación policial
    jailReduction = {
        faction = "police",
        thresholds = {
            { minRep = 200, reduction = 0.10 },
            { minRep = 500, reduction = 0.20 },
        },
    },
    -- Descuento en mecánico
    mechanicDiscount = {
        faction = "mechanics",
        thresholds = {
            { minRep = 200, discount = 0.10 },
            { minRep = 500, discount = 0.20 },
        },
    },
}

-- Decaimiento natural de reputación (se acerca al 0 con el tiempo)
Config.Decay = {
    enabled = true,
    interval = 60,   -- Minutos entre cada decaimiento
    amount = 1,       -- Puntos que decaen por intervalo
}

-- Comando para ver reputación
Config.Command = "reputacion"
Config.CommandHelp = "Ver tu reputación con todas las facciones"
