Config = {}

-- NPC del tablero de bounties
Config.BountyBoard = {
    coords = vector4(428.72, -980.37, 30.71, 90.0),
    npcModel = "csb_undercover",
    label = "Tablero de Recompensas",
}

-- Blip
Config.Blip = {
    enabled = true,
    sprite = 487,
    color = 1,
    scale = 0.8,
    label = "Oficina de Cazarrecompensas",
}

-- Generación automática de bounties
Config.AutoBounty = {
    enabled = true,
    -- Nivel de búsqueda mínimo para generar bounty automáticamente
    minWantedLevel = 3,
    -- Bounty base por nivel de búsqueda
    bountyPerLevel = {
        [1] = 1000,
        [2] = 2500,
        [3] = 5000,
        [4] = 10000,
        [5] = 25000,
    },
}

-- Bounties manuales (jugadores pueden poner bounty sobre otros)
Config.ManualBounty = {
    enabled = true,
    minAmount = 1000,
    maxAmount = 100000,
    anonymous = true,  -- El que pone el bounty es anónimo
}

-- Configuración del cazarrecompensas
Config.Hunter = {
    maxActiveBounties = 3,    -- Máximo de contratos activos simultáneos
    trackingCooldown = 60,    -- Segundos entre rastreos
    trackingRadius = 150.0,   -- Radio de la zona mostrada (no ubicación exacta)
    captureRadius = 3.0,      -- Radio para capturar al objetivo
    captureTime = 10000,      -- Tiempo para capturar (ms)
    deliveryPoint = vector4(440.04, -981.14, 30.69, 90.0), -- Punto de entrega
}

-- Recompensas y penalizaciones
Config.Rewards = {
    hunterCut = 0.85,         -- El cazador recibe 85% del bounty
    agencyCut = 0.15,         -- La agencia se queda 15%
    failPenalty = 500,         -- Penalización por fallar un contrato
    bonusAlive = 1.5,          -- Multiplicador por captura con vida
}

-- Estados de bounty
Config.Status = {
    active = "active",
    accepted = "accepted",
    completed = "completed",
    expired = "expired",
    failed = "failed",
}

-- Duración del bounty antes de expirar (horas)
Config.BountyDuration = 48

-- Rastreo por zonas (el rastreo muestra una zona, no la ubicación exacta)
Config.TrackingZones = {
    { label = "Centro de LS", center = vector3(215.0, -810.0, 30.0), radius = 300.0 },
    { label = "Vinewood", center = vector3(311.0, 170.0, 104.0), radius = 400.0 },
    { label = "Playa Vespucci", center = vector3(-1172.0, -1572.0, 4.0), radius = 350.0 },
    { label = "Aeropuerto", center = vector3(-1037.0, -2737.0, 20.0), radius = 400.0 },
    { label = "Sandy Shores", center = vector3(1692.0, 3585.0, 35.0), radius = 500.0 },
    { label = "Paleto Bay", center = vector3(-275.0, 6224.0, 31.0), radius = 300.0 },
    { label = "Autopista Norte", center = vector3(1707.0, 1519.0, 80.0), radius = 600.0 },
    { label = "Puerto LS", center = vector3(73.0, -2553.0, 6.0), radius = 350.0 },
    { label = "Mirror Park", center = vector3(1081.0, -708.0, 58.0), radius = 300.0 },
    { label = "La Mesa", center = vector3(830.0, -2100.0, 30.0), radius = 400.0 },
}

-- Ranking de cazarrecompensas
Config.Ranking = {
    titles = {
        { minCaptures = 0, title = "Principiante", icon = "🔰" },
        { minCaptures = 5, title = "Rastreador", icon = "🔍" },
        { minCaptures = 15, title = "Cazador", icon = "🎯" },
        { minCaptures = 30, title = "Cazador Élite", icon = "⚡" },
        { minCaptures = 50, title = "Leyenda", icon = "👑" },
    },
}
