Config = {}

-- Intervalo entre posibles desastres (minutos)
Config.CheckInterval = 45

-- Probabilidad de que ocurra un desastre cada intervalo (porcentaje)
Config.DisasterChance = 25

-- Duración mínima y máxima de desastres (minutos)
Config.MinDuration = 5
Config.MaxDuration = 15

-- Alerta previa antes del desastre (segundos)
Config.WarningTime = 30

-- Tipos de desastres
Config.Disasters = {
    -- Terremoto
    earthquake = {
        label = "🌋 Terremoto",
        description = "Un terremoto sacude Los Santos",
        weight = 25, -- Peso relativo para selección aleatoria
        effects = {
            screenShake = true,
            shakeIntensity = 0.5,
            shakeDuration = 8000,
            shakeInterval = 15000,   -- Cada cuánto se repite la sacudida
            damageVehicles = true,
            vehicleDamageAmount = 50,
            pedStumble = true,       -- Los peds tropiezan
        },
        warning = "⚠️ ALERTA SÍSMICA: Se detectó actividad sísmica. Aléjese de edificios.",
        active = "🌋 ¡TERREMOTO! Busque un espacio abierto.",
        ended = "✅ La actividad sísmica ha cesado.",
    },

    -- Tormenta eléctrica severa
    storm = {
        label = "⛈️ Tormenta Severa",
        description = "Tormenta eléctrica con vientos fuertes",
        weight = 30,
        effects = {
            rain = true,
            thunder = true,
            lightningStrikes = true,
            lightningInterval = 10000,
            lightningDamageRadius = 5.0,
            lightningDamage = 30,
            windForce = 50.0,
            fogDensity = 0.5,
        },
        warning = "⚠️ ALERTA METEOROLÓGICA: Tormenta severa aproximándose. Busque refugio.",
        active = "⛈️ ¡TORMENTA SEVERA! Evite espacios abiertos. Riesgo de rayos.",
        ended = "✅ La tormenta ha pasado. Condiciones normalizándose.",
    },

    -- Apagón
    blackout = {
        label = "🔌 Apagón General",
        description = "Corte masivo de electricidad",
        weight = 20,
        effects = {
            disableLights = true,
            disableTrafficLights = true,
            nightVisionAdvantage = true,
            reducedVisibility = true,
            fogDensity = 0.3,
        },
        warning = "⚠️ AVISO: Se reportan sobrecargas en la red eléctrica.",
        active = "🔌 ¡APAGÓN GENERAL! La ciudad está a oscuras.",
        ended = "✅ Servicio eléctrico restaurado.",
    },

    -- Ola de calor
    heatwave = {
        label = "🌡️ Ola de Calor",
        description = "Temperaturas extremas en la ciudad",
        weight = 15,
        effects = {
            heatHaze = true,
            staminaDrain = true,
            staminaDrainMultiplier = 3.0,
            vehicleOverheat = true,
            overHeatChance = 15, -- % de probabilidad de que un vehículo se sobrecaliente
        },
        warning = "⚠️ ALERTA POR CALOR: Temperaturas extremas previstas. Manténgase hidratado.",
        active = "🌡️ ¡OLA DE CALOR! Evite esfuerzos excesivos. Hidratación recomendada.",
        ended = "✅ Las temperaturas vuelven a la normalidad.",
    },

    -- Niebla tóxica
    toxicfog = {
        label = "☁️ Niebla Tóxica",
        description = "Fuga de gas tóxico cubre una zona",
        weight = 10,
        effects = {
            fogDensity = 0.9,
            healthDrain = true,
            healthDrainAmount = 2,
            healthDrainInterval = 5000,
            needGasMask = true, -- Item 'gasmask' protege
            reducedVisibility = true,
        },
        warning = "⚠️ EMERGENCIA QUÍMICA: Fuga tóxica detectada. Use máscara de gas.",
        active = "☁️ ¡NIEBLA TÓXICA! Busque refugio o use máscara de gas.",
        ended = "✅ Los niveles tóxicos han descendido a niveles seguros.",
    },
}

-- Zonas afectadas por desastres (si está vacío, afecta a toda la ciudad)
Config.AffectedZones = {
    { center = vector3(215.0, -810.0, 30.0), radius = 500.0, label = "Centro de LS" },
    { center = vector3(-1037.0, -2737.0, 20.0), radius = 400.0, label = "Aeropuerto" },
    { center = vector3(1692.0, 3585.0, 35.0), radius = 300.0, label = "Sandy Shores" },
    { center = vector3(-282.0, -953.0, 31.0), radius = 600.0, label = "Downtown" },
}

-- Recompensas por sobrevivir/ayudar durante desastres
Config.Rewards = {
    survivalBonus = 500,         -- Por sobrevivir un desastre
    rescueReward = 1000,         -- Para paramédicos que revivan durante desastres
    emergencyJobBonus = 1.5,     -- Multiplicador de pago para trabajos de emergencia
}

-- Trabajos de emergencia que reciben bonus
Config.EmergencyJobs = { "police", "ambulance" }

-- Blip temporal durante desastre
Config.DisasterBlip = {
    sprite = 126,
    color = 1,
    scale = 1.5,
    flash = true,
}
