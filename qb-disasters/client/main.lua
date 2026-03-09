local QBCore = exports['qb-core']:GetCoreObject()
local PlayerData = {}
local activeDisaster = nil
local disasterBlips = {}
local effectsThread = nil

-- ============================
--       FUNCIONES UTILS
-- ============================

local function Notify(msg, type, duration)
    QBCore.Functions.Notify(msg, type or 'primary', duration or 7000)
end

local function IsInZone(coords, zone)
    return #(coords - zone.center) <= zone.radius
end

local function IsPlayerInAffectedZone()
    if not activeDisaster then return false end
    local playerCoords = GetEntityCoords(PlayerPedId())

    if not activeDisaster.zone then return true end -- Todo el mapa

    return IsInZone(playerCoords, activeDisaster.zone)
end

local function HasGasMask()
    local items = PlayerData.items
    if not items then return false end
    for _, item in pairs(items) do
        if item and item.name == "gasmask" then return true end
    end
    return false
end

-- ============================
--     EFECTOS VISUALES
-- ============================

local function ApplyScreenShake(intensity, duration)
    ShakeGameplayCam('MEDIUM_EXPLOSION_SHAKE', intensity)
    SetTimeout(duration, function()
        StopGameplayCamShaking(true)
    end)
end

local function CreateLightningStrike(coords)
    local groundZ = coords.z
    -- Efecto visual de rayo
    local startCoords = vector3(coords.x + math.random(-2, 2), coords.y + math.random(-2, 2), groundZ + 100.0)
    UseParticleFxAsset("core")
    RequestNamedPtfxAsset("core")
    while not HasNamedPtfxAssetLoaded("core") do Wait(10) end
    SetPtfxAssetNextCall("core")
    StartParticleFxNonLoopedAtCoord("exp_grd_bzgas_smoke", coords.x, coords.y, groundZ, 0.0, 0.0, 0.0, 2.0, false, false, false)

    -- Efecto de luz
    CreateLightWithRangeAndShadow(coords.x, coords.y, groundZ + 50.0, 255, 255, 255, 200.0, 100.0, 50.0)

    -- Sonido de trueno
    PlaySoundFromCoord(-1, "Thunder", coords.x, coords.y, groundZ, "DLC_HEIST_FLEECA_SOUNDSET", false, 500.0, false)
end

-- ============================
--    THREAD DE EFECTOS
-- ============================

local function StartDisasterEffects(disasterType, config, zone)
    local effects = config.effects
    local running = true

    activeDisaster = {
        type = disasterType,
        config = config,
        effects = effects,
        zone = zone,
        running = true,
    }

    -- Thread principal de efectos
    CreateThread(function()
        while activeDisaster and activeDisaster.running do
            if not IsPlayerInAffectedZone() then
                Wait(2000)
                goto continue
            end

            local ped = PlayerPedId()

            -- Terremoto: Sacudida de pantalla
            if effects.screenShake then
                ApplyScreenShake(effects.shakeIntensity or 0.3, effects.shakeDuration or 5000)
                if effects.pedStumble then
                    SetPedToRagdoll(ped, 1000, 1000, 0, false, false, false)
                end
                Wait(effects.shakeInterval or 15000)
                goto continue
            end

            -- Tormenta: Rayos
            if effects.lightningStrikes then
                local playerCoords = GetEntityCoords(ped)
                local strikeCoords = vector3(
                    playerCoords.x + math.random(-100, 100),
                    playerCoords.y + math.random(-100, 100),
                    playerCoords.z
                )
                CreateLightningStrike(strikeCoords)

                -- Daño si está muy cerca
                local dist = #(playerCoords - strikeCoords)
                if dist < (effects.lightningDamageRadius or 5.0) then
                    local currentHealth = GetEntityHealth(ped)
                    SetEntityHealth(ped, currentHealth - (effects.lightningDamage or 30))
                    Notify("⚡ ¡Un rayo cayó muy cerca de ti!", "error")
                end

                Wait(effects.lightningInterval or 10000)
                goto continue
            end

            -- Niebla tóxica: Drenar salud
            if effects.healthDrain then
                if not (effects.needGasMask and HasGasMask()) then
                    local currentHealth = GetEntityHealth(ped)
                    if currentHealth > 120 then
                        SetEntityHealth(ped, currentHealth - (effects.healthDrainAmount or 2))
                    end
                end
                Wait(effects.healthDrainInterval or 5000)
                goto continue
            end

            -- Ola de calor: Drenar stamina
            if effects.staminaDrain then
                RestorePlayerStamina(PlayerId(), -(effects.staminaDrainMultiplier or 2.0))
                Wait(3000)
                goto continue
            end

            Wait(5000)
            ::continue::
        end
    end)

    -- Thread de efectos climáticos
    if effects.rain or effects.fogDensity then
        CreateThread(function()
            while activeDisaster and activeDisaster.running do
                if effects.rain then
                    SetWeatherTypeNowPersist("THUNDER")
                    SetRainLevel(1.0)
                    SetWindSpeed(effects.windForce or 30.0)
                end

                if effects.fogDensity then
                    SetFogDensity(effects.fogDensity)
                end

                if effects.disableLights then
                    SetArtificialLightsState(true)
                end

                if effects.heatHaze then
                    SetWeatherTypeNowPersist("EXTRASUNNY")
                    SetTimecycleModifier("NG_filmic08")
                    SetTimecycleModifierStrength(0.3)
                end

                Wait(1000)
            end

            -- Restaurar al terminar
            ClearWeatherTypePersist()
            SetRainLevel(0.0)
            SetWindSpeed(0.0)
            SetFogDensity(0.0)
            SetArtificialLightsState(false)
            ClearTimecycleModifier()
        end)
    end

    -- Thread de daño a vehículos (terremoto)
    if effects.damageVehicles then
        CreateThread(function()
            while activeDisaster and activeDisaster.running do
                if IsPlayerInAffectedZone() then
                    local ped = PlayerPedId()
                    local vehicle = GetVehiclePedIsIn(ped, false)
                    if vehicle ~= 0 then
                        local health = GetVehicleEngineHealth(vehicle)
                        SetVehicleEngineHealth(vehicle, health - (effects.vehicleDamageAmount or 30))
                    end
                end
                Wait(20000)
            end
        end)
    end

    -- Thread de sobrecalentamiento de vehículos (ola de calor)
    if effects.vehicleOverheat then
        CreateThread(function()
            while activeDisaster and activeDisaster.running do
                if IsPlayerInAffectedZone() then
                    local ped = PlayerPedId()
                    local vehicle = GetVehiclePedIsIn(ped, false)
                    if vehicle ~= 0 and math.random(1, 100) <= (effects.overHeatChance or 15) then
                        SetVehicleEngineHealth(vehicle, -1.0)
                        Notify("🌡️ ¡Tu vehículo se ha sobrecalentado!", "error")
                    end
                end
                Wait(30000)
            end
        end)
    end
end

local function StopDisasterEffects()
    if activeDisaster then
        activeDisaster.running = false
        activeDisaster = nil
    end

    -- Limpiar efectos
    ClearWeatherTypePersist()
    SetRainLevel(0.0)
    SetWindSpeed(0.0)
    SetFogDensity(0.0)
    SetArtificialLightsState(false)
    ClearTimecycleModifier()
    StopGameplayCamShaking(true)

    -- Eliminar blips
    for _, blip in pairs(disasterBlips) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
    disasterBlips = {}
end

-- ============================
--       BLIPS DE DESASTRE
-- ============================

local function CreateDisasterBlips(zone, label)
    if zone then
        local blip = AddBlipForRadius(zone.center.x, zone.center.y, zone.center.z, zone.radius)
        SetBlipColour(blip, Config.DisasterBlip.color)
        SetBlipAlpha(blip, 128)
        table.insert(disasterBlips, blip)

        local pointBlip = AddBlipForCoord(zone.center.x, zone.center.y, zone.center.z)
        SetBlipSprite(pointBlip, Config.DisasterBlip.sprite)
        SetBlipColour(pointBlip, Config.DisasterBlip.color)
        SetBlipScale(pointBlip, Config.DisasterBlip.scale)
        SetBlipFlashes(pointBlip, Config.DisasterBlip.flash)
        BeginTextCommandSetBlipName("STRING")
        AddTextComponentString("⚠️ " .. label)
        EndTextCommandSetBlipName(pointBlip)
        table.insert(disasterBlips, pointBlip)
    end
end

-- ============================
--       EVENTOS SERVIDOR
-- ============================

RegisterNetEvent('qb-disasters:client:warning', function(disasterType, zone)
    local config = Config.Disasters[disasterType]
    if not config then return end

    Notify(config.warning, "error", 15000)
    PlaySoundFrontend(-1, "CHARACTERS_ACTIVE_FLASH", "HUD_FRONTEND_DEFAULT_SOUNDSET", false)
end)

RegisterNetEvent('qb-disasters:client:start', function(disasterType, zoneData)
    local config = Config.Disasters[disasterType]
    if not config then return end

    local zone = nil
    if zoneData then
        zone = { center = vector3(zoneData.x, zoneData.y, zoneData.z), radius = zoneData.radius }
    end

    Notify(config.active, "error", 15000)
    PlaySoundFrontend(-1, "MP_WAVE_COMPLETE", "HUD_FRONTEND_DEFAULT_SOUNDSET", false)

    CreateDisasterBlips(zone, config.label)
    StartDisasterEffects(disasterType, config, zone)
end)

RegisterNetEvent('qb-disasters:client:end', function(disasterType)
    local config = Config.Disasters[disasterType]
    if config then
        Notify(config.ended, "success", 10000)
    end
    StopDisasterEffects()
end)

RegisterNetEvent('qb-disasters:client:survivalReward', function(amount)
    Notify("💰 Bonus de supervivencia: +$" .. amount, "success")
end)

-- ============================
--       INICIALIZACIÓN
-- ============================

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    PlayerData = QBCore.Functions.GetPlayerData()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    PlayerData = {}
    StopDisasterEffects()
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        StopDisasterEffects()
    end
end)
