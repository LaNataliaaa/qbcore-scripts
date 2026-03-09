Config = {}

-- Nombre del trabajo (debe registrarse en qb-core/shared/jobs.lua)
Config.JobName = "construction"

-- Ubicación de la oficina principal
Config.Office = {
    coords = vector4(-131.69, -944.25, 27.27, 250.0),
    npcModel = "s_m_y_construct_01",
    label = "Oficina de Construcción",
}

-- Blip
Config.Blip = {
    enabled = true,
    sprite = 566,
    color = 47,
    scale = 0.8,
    label = "Constructora Los Santos",
}

-- Niveles de progresión
Config.Levels = {
    {
        grade = 0,
        name = "Peón",
        icon = "🔨",
        xpRequired = 0,
        payPerTask = 150,
        tasks = { "carry_materials", "sweep", "dig" },
    },
    {
        grade = 1,
        name = "Obrero",
        icon = "⚒️",
        xpRequired = 500,
        payPerTask = 250,
        tasks = { "carry_materials", "sweep", "dig", "weld", "cement" },
    },
    {
        grade = 2,
        name = "Operario",
        icon = "🏗️",
        xpRequired = 1500,
        payPerTask = 400,
        tasks = { "weld", "cement", "crane", "demolition" },
    },
    {
        grade = 3,
        name = "Capataz",
        icon = "👷",
        xpRequired = 3500,
        payPerTask = 600,
        tasks = { "crane", "demolition", "blueprint", "supervise" },
    },
    {
        grade = 4,
        name = "Ingeniero",
        icon = "📐",
        xpRequired = 7000,
        payPerTask = 1000,
        tasks = { "blueprint", "supervise", "design", "inspect" },
    },
}

-- XP ganada por tarea completada
Config.XPPerTask = {
    carry_materials = 10,
    sweep = 5,
    dig = 15,
    weld = 25,
    cement = 20,
    crane = 35,
    demolition = 40,
    blueprint = 30,
    supervise = 20,
    design = 50,
    inspect = 45,
}

-- Definición de tareas
Config.Tasks = {
    carry_materials = {
        label = "📦 Transportar Materiales",
        description = "Lleva materiales al punto de construcción",
        duration = 10000,
        anim = { dict = "anim@heists@box_carry@", clip = "idle" },
        prop = { model = "prop_box_wood02a", bone = 57005, offset = { x = 0.0, y = 0.0, z = -0.15 } },
    },
    sweep = {
        label = "🧹 Barrer Zona",
        description = "Limpia el área de trabajo",
        duration = 8000,
        anim = { dict = "anim@amb@world_human_janitor@male@idle_a", clip = "idle_a" },
    },
    dig = {
        label = "⛏️ Excavar",
        description = "Excava en el terreno",
        duration = 12000,
        anim = { dict = "anim@amb@world_human_gardener_plant@male@base", clip = "base" },
    },
    weld = {
        label = "🔥 Soldar",
        description = "Suelda estructuras metálicas",
        duration = 15000,
        anim = { dict = "anim@amb@world_human_welding@male@base", clip = "base" },
    },
    cement = {
        label = "🪣 Verter Cemento",
        description = "Vierte cemento en los cimientos",
        duration = 12000,
        anim = { dict = "anim@amb@world_human_gardener_plant@male@base", clip = "base" },
    },
    crane = {
        label = "🏗️ Operar Grúa",
        description = "Opera la grúa para mover materiales",
        duration = 20000,
        anim = { dict = "anim@heists@fleeca_bank@ig_7_jetski_owner", clip = "owner_idle" },
    },
    demolition = {
        label = "💥 Demolición",
        description = "Demoler estructura existente",
        duration = 18000,
        anim = { dict = "melee@large_wpn@streamed_core", clip = "ground_attack_0" },
    },
    blueprint = {
        label = "📋 Leer Planos",
        description = "Estudia y analiza los planos del proyecto",
        duration = 10000,
        anim = { dict = "missheistdockssetup1clipboard@base", clip = "base" },
    },
    supervise = {
        label = "👀 Supervisar",
        description = "Supervisa el trabajo de los obreros",
        duration = 8000,
        anim = { dict = "amb@world_human_clipboard@male@idle_a", clip = "idle_a" },
    },
    design = {
        label = "✏️ Diseñar",
        description = "Diseña nuevas estructuras",
        duration = 15000,
        anim = { dict = "missheistdockssetup1clipboard@base", clip = "base" },
    },
    inspect = {
        label = "🔍 Inspeccionar",
        description = "Inspecciona la calidad de la construcción",
        duration = 12000,
        anim = { dict = "amb@world_human_clipboard@male@idle_a", clip = "idle_a" },
    },
}

-- Zonas de trabajo (sitios de construcción)
Config.WorkZones = {
    {
        label = "Proyecto Centro Comercial",
        center = vector3(-147.56, -942.80, 27.27),
        radius = 30.0,
        taskSpots = {
            vector3(-145.22, -940.15, 27.27),
            vector3(-150.83, -945.44, 27.27),
            vector3(-143.17, -948.62, 27.27),
            vector3(-152.90, -938.33, 27.27),
        },
    },
    {
        label = "Renovación del Puerto",
        center = vector3(-212.85, -2398.82, 8.22),
        radius = 40.0,
        taskSpots = {
            vector3(-210.50, -2396.10, 8.22),
            vector3(-215.70, -2401.50, 8.22),
            vector3(-208.33, -2402.88, 8.22),
            vector3(-217.12, -2395.66, 8.22),
        },
    },
    {
        label = "Torres Residenciales",
        center = vector3(390.45, -1012.33, 29.33),
        radius = 25.0,
        taskSpots = {
            vector3(388.20, -1010.55, 29.33),
            vector3(392.70, -1014.10, 29.33),
            vector3(386.88, -1015.22, 29.33),
            vector3(394.15, -1009.44, 29.33),
        },
    },
}

-- Proyectos colectivos
Config.Projects = {
    {
        id = "mall",
        label = "🏬 Centro Comercial Vinewood",
        description = "Construcción de un nuevo centro comercial",
        totalTasks = 200,
        reward = 50000, -- Reward total repartido entre participantes
    },
    {
        id = "port",
        label = "⚓ Renovación del Puerto",
        description = "Modernización del puerto de Los Santos",
        totalTasks = 300,
        reward = 75000,
    },
    {
        id = "towers",
        label = "🏢 Torres Residenciales",
        description = "Dos torres de apartamentos de lujo",
        totalTasks = 250,
        reward = 60000,
    },
}

-- Bonus por completar turno completo (X tareas seguidas)
Config.ShiftBonus = {
    tasksRequired = 10,
    bonusMultiplier = 1.5,
}
