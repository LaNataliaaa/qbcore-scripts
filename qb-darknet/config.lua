Config = {}

-- Comando para abrir la darknet
Config.Command = "darknet"
Config.CommandHelp = "Abrir la Darknet"

-- Costo de publicar un anuncio
Config.PostCost = 500

-- Duración de anuncios en horas antes de expirar
Config.AdDuration = 48

-- Máximo de anuncios activos por jugador
Config.MaxAdsPerPlayer = 3

-- Categorías de anuncios
Config.Categories = {
    {
        id = "services",
        label = "🔧 Servicios",
        description = "Ofrece o busca servicios",
        subcategories = {
            { id = "hitman", label = "🎯 Sicario" },
            { id = "hacker", label = "💻 Hacker" },
            { id = "driver", label = "🚗 Conductor" },
            { id = "bodyguard", label = "🛡️ Guardaespaldas" },
            { id = "smuggler", label = "📦 Contrabandista" },
        },
    },
    {
        id = "weapons",
        label = "🔫 Armas",
        description = "Compra/venta de armas",
        subcategories = {
            { id = "pistols", label = "🔫 Pistolas" },
            { id = "rifles", label = "💥 Rifles" },
            { id = "melee", label = "🔪 Cuerpo a cuerpo" },
            { id = "ammo", label = "📦 Munición" },
        },
    },
    {
        id = "drugs",
        label = "💊 Sustancias",
        description = "Compra/venta de sustancias",
        subcategories = {
            { id = "weed", label = "🌿 Hierba" },
            { id = "coke", label = "❄️ Cocaína" },
            { id = "meth", label = "🧪 Meta" },
            { id = "pills", label = "💊 Pastillas" },
        },
    },
    {
        id = "vehicles",
        label = "🚙 Vehículos",
        description = "Vehículos robados o modificados",
        subcategories = {
            { id = "stolen", label = "🔓 Robados" },
            { id = "parts", label = "⚙️ Piezas" },
            { id = "plates", label = "🪪 Placas falsas" },
        },
    },
    {
        id = "other",
        label = "❓ Otros",
        description = "Otros anuncios",
        subcategories = {
            { id = "info", label = "🔍 Información" },
            { id = "misc", label = "📋 Misceláneos" },
        },
    },
}

-- Sistema de alias anónimos
Config.Aliases = {
    adjectives = {
        "Shadow", "Dark", "Silent", "Ghost", "Phantom",
        "Crimson", "Black", "Iron", "Night", "Toxic",
        "Neon", "Cyber", "Rogue", "Venom", "Savage",
    },
    nouns = {
        "Wolf", "Viper", "Hawk", "Fox", "Raven",
        "Spider", "Cobra", "Scorpion", "Panther", "Shark",
        "Jackal", "Reaper", "Wraith", "Specter", "Hunter",
    },
}

-- Sistema de valoraciones
Config.Ratings = {
    enabled = true,
    maxRating = 5,
    minTransactionsToShow = 1, -- Mínimo de transacciones para mostrar rating
}

-- Policía puede rastrear anuncios
Config.PoliceTracking = {
    enabled = true,
    traceJob = "police",
    traceMinGrade = 3,       -- Grado mínimo para rastrear
    traceCost = 0,            -- Costo de rastrear (en dinero de la policía/fondos del dept.)
    traceTime = 30,           -- Segundos que tarda en rastrear
    traceSuccessChance = 70,  -- Porcentaje de éxito al rastrear
}

-- Notificaciones
Config.Notifications = {
    adPosted = "📡 Anuncio publicado en la Darknet",
    adExpired = "⏰ Tu anuncio en la Darknet ha expirado",
    adDeleted = "🗑️ Anuncio eliminado",
    noMoney = "💸 No tienes suficiente dinero en efectivo",
    maxAds = "📋 Has alcanzado el máximo de anuncios activos",
    rated = "⭐ Valoración registrada",
    traced = "🔍 Rastreo completado",
    traceFailed = "❌ No se pudo rastrear el origen del anuncio",
    contactSent = "📨 Mensaje de contacto enviado",
    newContact = "📬 Alguien respondió a tu anuncio en la Darknet",
}
