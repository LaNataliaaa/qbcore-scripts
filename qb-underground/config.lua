Config = {}

-- Ubicaciones del ring de pelea (rota aleatoriamente)
Config.FightLocations = {
    {
        label = "Sótano del Puerto",
        center = vector3(1087.73, -2005.68, 31.11),
        ringCenter = vector3(1087.73, -2005.68, 31.11),
        ringRadius = 8.0,
        npcCoords = vector4(1083.50, -2002.10, 31.11, 180.0),
    },
    {
        label = "Almacén La Mesa",
        center = vector3(970.07, -129.26, 74.06),
        ringCenter = vector3(970.07, -129.26, 74.06),
        ringRadius = 8.0,
        npcCoords = vector4(966.80, -126.50, 74.06, 200.0),
    },
    {
        label = "Parking Subterráneo",
        center = vector3(215.37, -809.22, 30.73),
        ringCenter = vector3(215.37, -809.22, 30.73),
        ringRadius = 8.0,
        npcCoords = vector4(212.10, -806.55, 30.73, 160.0),
    },
}

-- NPC organizador
Config.OrganizerModel = "g_m_y_lost_03"

-- Horario de peleas (horas del juego)
Config.ActiveHours = {
    start = 20, -- 8 PM
    finish = 4,  -- 4 AM
}

-- Configuración de peleas
Config.Fight = {
    entryFee = 1000,       -- Costo de inscripción
    minHealth = 120,       -- Salud mínima para pelear (sin armadura)
    roundTime = 120,       -- Segundos por round
    maxRounds = 3,         -- Máximo de rounds
    healAfterFight = true, -- Curar después de la pelea
    weaponsAllowed = false, -- Permitir armas (false = solo puños)
    ringRadius = 8.0,      -- Radio del ring
    countdownTime = 5,     -- Cuenta regresiva antes de pelear
}

-- Sistema de apuestas
Config.Betting = {
    enabled = true,
    minBet = 500,
    maxBet = 50000,
    houseCut = 0.10, -- 10% para la casa
}

-- Ranking y cinturones
Config.Ranking = {
    enabled = true,
    titles = {
        { minWins = 0, title = "Novato", icon = "🥊" },
        { minWins = 3, title = "Peleador", icon = "💪" },
        { minWins = 10, title = "Contendiente", icon = "🔥" },
        { minWins = 25, title = "Campeón", icon = "🏆" },
        { minWins = 50, title = "Leyenda", icon = "👑" },
    },
    winReward = 2500,      -- Dinero por ganar
    loseReward = 500,      -- Consuelo por perder
    championBonus = 5000,  -- Bonus extra si eres campeón+
}

-- Redadas policiales
Config.PoliceRaid = {
    enabled = true,
    raidChance = 10,           -- % de probabilidad por pelea
    minPoliceOnline = 2,       -- Policías mínimos para que haya redada
    warningTime = 15,          -- Segundos de aviso antes de la redada
    fineAmount = 5000,         -- Multa si te atrapan
    escapeRadius = 100.0,      -- Radio para escapar
    policeAlertMessage = "📡 Actividad sospechosa reportada. Posibles peleas clandestinas.",
}

-- Blip (solo aparece cuando conoces la ubicación)
Config.Blip = {
    sprite = 311,
    color = 1,
    scale = 0.7,
    label = "Pelea Clandestina",
}
