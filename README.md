# RallyScope

App iOS nativa (offline, sin login, sin cloud) para llevar el marcador y
estadísticas detalladas de partidos de tenis, pensada para usarse con el
teléfono al lado de la cancha.

Ver especificación completa en [`docs/product-spec.md`](docs/product-spec.md).

## Estado actual

Ver [`docs/progress.md`](docs/progress.md) para el estado real y verificado
del proyecto (qué compila, qué tests corren, qué está bloqueado y por qué).

## Estructura

```
Packages/RallyScopeCore/   Motor de reglas de tenis + estadísticas, Swift puro
                            (sin SwiftUI/UIKit/SwiftData), testeable con
                            `swift test` sin necesitar Xcode.
App/                        Proyecto Xcode (target iOS). Se crea una vez que
                            Xcode esté instalado en la máquina de desarrollo.
docs/                       Especificación, arquitectura, reglas de scoring,
                            estrategia de testing y bitácora de progreso.
```

## Cómo correr los tests del motor de scoring

Requiere únicamente Swift Command Line Tools (no hace falta Xcode):

```
cd Packages/RallyScopeCore
swift test
```

## Cómo abrir/compilar la app iOS

Requiere Xcode (no las Command Line Tools solas). Una vez creado el proyecto
en `App/`:

```
open App/RallyScope.xcodeproj
```

o vía CLI:

```
xcodebuild -project App/RallyScope.xcodeproj -scheme RallyScope \
  -destination 'platform=iOS Simulator,name=iPhone 15' build test
```

## Principios del proyecto

- Cero dependencias externas por defecto.
- Cero networking en runtime.
- El dominio de scoring es independiente de SwiftUI para permitir, en el
  futuro, watchOS/iPadOS sin reescribir las reglas.
- El partido se modela como una secuencia de puntos (eventos); el score y las
  estadísticas siempre se derivan de esa secuencia, nunca se mutan contadores
  a mano. Esto es lo que hace posible un undo/edición confiables.
