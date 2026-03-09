# 🎮 QBCore Scripts Collection

Colección de 10 scripts innovadores para servidores de FiveM con framework **QBCore**.

## 📦 Scripts Incluidos

| # | Script | Descripción |
|---|--------|-------------|
| 1 | **qb-blackmarket** | Mercado negro dinámico con ubicación rotativa, NPC informante y precios por oferta/demanda |
| 2 | **qb-reputation** | Sistema de reputación por facciones (policía, mafia, civiles, mecánicos, médicos) |
| 3 | **qb-casino** | Casino interactivo con ruleta, blackjack, tragamonedas y sistema de fichas |
| 4 | **qb-darknet** | App darknet anónima con anuncios, mensajería, valoraciones y rastreo policial |
| 5 | **qb-construction** | Trabajo de construcción con 5 niveles de progresión y proyectos colectivos |
| 6 | **qb-disasters** | Desastres naturales dinámicos (terremoto, tormenta, apagón, ola de calor, niebla tóxica) |
| 7 | **qb-detective** | Investigación criminal con huellas, ADN, casquillos y cámaras de seguridad |
| 8 | **qb-landlord** | Sistema inmobiliario con compra, alquiler, marketplace y revalorización dinámica |
| 9 | **qb-underground** | Peleas clandestinas con apuestas, ranking, cinturones y redadas policiales |
| 10 | **qb-bounty** | Cazarrecompensas con tablero de buscados, rastreo por zonas y ranking |

## 🔧 Requisitos

- [QBCore Framework](https://github.com/qbcore-framework)
- [oxmysql](https://github.com/overextended/oxmysql)
- [qb-target](https://github.com/qbcore-framework/qb-target)
- [qb-menu](https://github.com/qbcore-framework/qb-menu)
- [qb-input](https://github.com/qbcore-framework/qb-input)

## 📥 Instalación

1. Copia la carpeta del script deseado a tu directorio `resources/[qb]/`
2. Añade `ensure nombre-del-script` en tu `server.cfg`
3. Reinicia el servidor — las tablas de base de datos se crean automáticamente

### Items requeridos (añadir a `qb-core/shared/items.lua`)

```lua
['casino_chip'] = { name = 'casino_chip', label = 'Ficha de Casino', weight = 10, type = 'item', image = 'casino_chip.png', unique = false, useable = true, shouldClose = true, description = 'Ficha del casino' },
['evidence_bag'] = { name = 'evidence_bag', label = 'Bolsa de Evidencia', weight = 100, type = 'item', image = 'evidence_bag.png', unique = true, useable = true, shouldClose = true, description = 'Bolsa para recoger evidencia' },
['dna_kit'] = { name = 'dna_kit', label = 'Kit de ADN', weight = 200, type = 'item', image = 'dna_kit.png', unique = false, useable = true, shouldClose = true, description = 'Kit para análisis de ADN' },
['fingerprint_scanner'] = { name = 'fingerprint_scanner', label = 'Escáner de Huellas', weight = 500, type = 'item', image = 'fingerprint_scanner.png', unique = false, useable = true, shouldClose = true, description = 'Escáner portátil de huellas dactilares' },
['camera'] = { name = 'camera', label = 'Cámara', weight = 500, type = 'item', image = 'camera.png', unique = false, useable = true, shouldClose = true, description = 'Cámara fotográfica' },
['gasmask'] = { name = 'gasmask', label = 'Máscara de Gas', weight = 1000, type = 'item', image = 'gasmask.png', unique = false, useable = true, shouldClose = true, description = 'Protege contra gases tóxicos' },
['bleach'] = { name = 'bleach', label = 'Lejía', weight = 500, type = 'item', image = 'bleach.png', unique = false, useable = true, shouldClose = true, description = 'Lejía industrial para limpieza' },
```

### Job requerido (añadir a `qb-core/shared/jobs.lua`)

```lua
['construction'] = {
    label = 'Construcción',
    defaultDuty = true,
    offDutyPay = false,
    grades = {
        ['0'] = { name = 'Peón', payment = 50 },
        ['1'] = { name = 'Obrero', payment = 75 },
        ['2'] = { name = 'Oficial', payment = 100 },
        ['3'] = { name = 'Capataz', payment = 150 },
        ['4'] = { name = 'Ingeniero', payment = 200 },
    },
},
```

## 📋 Estructura de cada script

```
qb-scriptname/
├── fxmanifest.lua    -- Manifiesto del recurso
├── config.lua        -- Configuración ajustable
├── client/
│   └── main.lua      -- Lógica del cliente
└── server/
    └── main.lua      -- Lógica del servidor
```

## 📄 Licencia

GPL-3.0
