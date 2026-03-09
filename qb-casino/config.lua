Config = {}

-- Ubicación principal del casino
Config.CasinoLocation = vector3(924.92, 46.80, 81.11)

-- NPCs del casino
Config.NPCs = {
    roulette = {
        coords = vector4(925.58, 46.34, 80.11, 270.0),
        model = "s_f_y_casino_01",
        label = "Crupier de Ruleta",
    },
    blackjack = {
        coords = vector4(929.12, 48.50, 80.11, 180.0),
        model = "s_m_y_casino_01",
        label = "Crupier de Blackjack",
    },
    slots = {
        coords = vector4(932.45, 46.10, 80.11, 90.0),
        model = "s_f_y_casino_01",
        label = "Tragamonedas",
    },
    cashier = {
        coords = vector4(921.20, 47.85, 80.11, 0.0),
        model = "s_m_m_highsec_04",
        label = "Cajero del Casino",
    },
}

-- ============================
--        RULETA
-- ============================
Config.Roulette = {
    minBet = 100,
    maxBet = 50000,
    cooldown = 10, -- segundos entre apuestas
    -- Tipos de apuesta y multiplicadores
    betTypes = {
        { id = "red", label = "🔴 Rojo", multiplier = 2 },
        { id = "black", label = "⚫ Negro", multiplier = 2 },
        { id = "green", label = "🟢 Verde (0)", multiplier = 14 },
        { id = "odd", label = "Impar", multiplier = 2 },
        { id = "even", label = "Par", multiplier = 2 },
        { id = "1-12", label = "1ª Docena (1-12)", multiplier = 3 },
        { id = "13-24", label = "2ª Docena (13-24)", multiplier = 3 },
        { id = "25-36", label = "3ª Docena (25-36)", multiplier = 3 },
    },
    -- Números rojos en la ruleta europea
    redNumbers = {1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36},
}

-- ============================
--       BLACKJACK
-- ============================
Config.Blackjack = {
    minBet = 200,
    maxBet = 100000,
    cooldown = 5,
    blackjackPays = 2.5, -- Blackjack paga 2.5x
    winPays = 2.0,       -- Victoria normal paga 2x
}

-- ============================
--      TRAGAMONEDAS
-- ============================
Config.Slots = {
    minBet = 50,
    maxBet = 10000,
    cooldown = 3,
    symbols = { "🍒", "🍋", "🔔", "⭐", "💎", "7️⃣" },
    -- Pagos: 3 iguales
    payouts = {
        ["🍒"] = 3,
        ["🍋"] = 5,
        ["🔔"] = 8,
        ["⭐"] = 12,
        ["💎"] = 20,
        ["7️⃣"] = 50,
    },
    -- 2 iguales pagan la mitad
    twoMatchMultiplier = 0.5,
}

-- ============================
--      FICHAS / CHIPS
-- ============================
Config.Chips = {
    itemName = "casino_chip",
    buyRate = 1,    -- $1 = 1 ficha
    sellRate = 0.95, -- 1 ficha = $0.95 (el casino se lleva 5%)
}

-- ============================
--      ANTI-ADICCIÓN
-- ============================
Config.AntiAddiction = {
    enabled = true,
    maxBetsPerHour = 100,
    warningAt = 80,
    warningMessage = "⚠️ Llevas muchas apuestas. Recuerda jugar con responsabilidad.",
    limitMessage = "🚫 Has alcanzado el límite de apuestas por hora. Vuelve más tarde.",
}

-- ============================
--       VIP ROOM
-- ============================
Config.VIP = {
    enabled = true,
    minChipsRequired = 50000, -- Fichas mínimas para entrar al VIP
    betMultiplier = 5,        -- Las apuestas VIP multiplican los límites x5
    label = "🌟 Sala VIP",
}

-- Blip del casino
Config.Blip = {
    enabled = true,
    sprite = 679,
    color = 5,
    scale = 0.9,
    label = "Casino Diamond",
}
