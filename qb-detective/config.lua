Config = {}

-- Trabajo requerido para usar herramientas de detective
Config.RequiredJob = "police"
Config.MinGrade = 2 -- Detective (grado 2+)

-- Tipos de evidencia que se generan por crimen
Config.EvidenceTypes = {
    fingerprint = {
        label = "🔍 Huella Dactilar",
        icon = "fas fa-fingerprint",
        collectTime = 8000,   -- ms para recoger
        analysisTime = 15000, -- ms para analizar en laboratorio
        decayTime = 30,       -- Minutos antes de que desaparezca
        requiredItem = "evidence_bag",
    },
    dna = {
        label = "🧬 Muestra de ADN",
        icon = "fas fa-dna",
        collectTime = 10000,
        analysisTime = 20000,
        decayTime = 45,
        requiredItem = "dna_kit",
    },
    bullet_casing = {
        label = "💥 Casquillo de Bala",
        icon = "fas fa-circle",
        collectTime = 5000,
        analysisTime = 10000,
        decayTime = 60,
        requiredItem = "evidence_bag",
    },
    blood = {
        label = "🩸 Muestra de Sangre",
        icon = "fas fa-droplet",
        collectTime = 10000,
        analysisTime = 25000,
        decayTime = 20,
        requiredItem = "dna_kit",
    },
    tire_tracks = {
        label = "🛞 Huellas de Neumático",
        icon = "fas fa-tire",
        collectTime = 12000,
        analysisTime = 15000,
        decayTime = 40,
        requiredItem = "camera",
    },
    witness = {
        label = "👁️ Testimonio",
        icon = "fas fa-eye",
        collectTime = 15000,
        analysisTime = 0,
        decayTime = 120,
        requiredItem = nil,
    },
}

-- Crímenes que generan evidencia automáticamente
Config.CrimeEvents = {
    shooting = {
        label = "Tiroteo",
        evidence = { "fingerprint", "bullet_casing", "blood" },
        maxEvidence = 4,
    },
    robbery = {
        label = "Robo",
        evidence = { "fingerprint", "dna" },
        maxEvidence = 3,
    },
    carjack = {
        label = "Robo de Vehículo",
        evidence = { "fingerprint", "tire_tracks" },
        maxEvidence = 2,
    },
    assault = {
        label = "Agresión",
        evidence = { "dna", "blood", "witness" },
        maxEvidence = 3,
    },
    murder = {
        label = "Homicidio",
        evidence = { "fingerprint", "dna", "bullet_casing", "blood" },
        maxEvidence = 6,
    },
}

-- Laboratorio de análisis
Config.Lab = {
    coords = vector4(473.60, -983.25, 30.71, 180.0),
    npcModel = "s_m_m_scientist_01",
    label = "Laboratorio Forense",
    blip = {
        sprite = 525,
        color = 38,
        scale = 0.7,
        label = "Laboratorio Forense LSPD",
    },
}

-- Cámaras de seguridad
Config.SecurityCameras = {
    {
        coords = vector3(25.72, -1346.83, 29.50),
        label = "Cámara - Tienda 24/7 Strawberry",
        radius = 50.0,
    },
    {
        coords = vector3(-48.52, -1757.52, 29.42),
        label = "Cámara - Gasolinera Davis",
        radius = 40.0,
    },
    {
        coords = vector3(372.33, 326.96, 103.57),
        label = "Cámara - Banco Central",
        radius = 60.0,
    },
    {
        coords = vector3(-1222.29, -906.98, 12.33),
        label = "Cámara - Joyería Vangelico",
        radius = 45.0,
    },
    {
        coords = vector3(1159.75, -314.49, 69.21),
        label = "Cámara - Zona Industrial",
        radius = 50.0,
    },
}

-- Items necesarios (deben existir en qb-core/shared/items.lua)
Config.Items = {
    evidence_bag = { label = "Bolsa de Evidencia", price = 50 },
    dna_kit = { label = "Kit de ADN", price = 200 },
    camera = { label = "Cámara Forense", price = 150 },
    fingerprint_scanner = { label = "Escáner de Huellas", price = 500 },
}

-- Probabilidad de que el criminal deje evidencia limpia (no identificable)
Config.CleanEvidenceChance = 15 -- 15%

-- Item para limpiar evidencia (para criminales)
Config.CleaningItem = "bleach"
Config.CleanRadius = 10.0 -- Radio en el que se limpian evidencias
Config.CleanTime = 15000  -- Tiempo para limpiar
