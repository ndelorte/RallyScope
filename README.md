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
App/                        Proyecto Xcode (target iOS + RallyScopeTests +
                            RallyScopeUITests). App/project.yml es la fuente
                            de verdad del proyecto (generado con XcodeGen);
                            el .xcodeproj generado también está commiteado,
                            así que abrir el proyecto no requiere instalar
                            XcodeGen.
docs/                       Especificación, arquitectura, reglas de scoring,
                            estrategia de testing y bitácora de progreso.
```

## Cómo correr los tests del motor de scoring

Requiere únicamente Swift Command Line Tools (no hace falta Xcode):

```
cd Packages/RallyScopeCore
swift test
```

## Cómo abrir/compilar/testear la app iOS

Requiere Xcode. Para abrir:

```
open App/RallyScope.xcodeproj
```

Si `xcode-select` no apunta a tu instalación de Xcode, prefijá los comandos
de línea de comandos con `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

Build para el simulador:

```
xcodebuild -project App/RallyScope.xcodeproj -scheme RallyScope \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

Tests unitarios de la app:

```
xcodebuild -project App/RallyScope.xcodeproj -scheme RallyScope \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:RallyScopeTests test
```

Tests de UI (recorren la app real en el Simulator; el primero también sirve
como suite de revisión visual, ya que captura una screenshot en cada
pantalla clave):

```
xcodebuild -project App/RallyScope.xcodeproj -scheme RallyScope \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:RallyScopeUITests test
```

Si modificás `App/project.yml` (agregás archivos, targets, etc.), regenerá
el proyecto con `xcodegen generate` desde `App/` (requiere
`brew install xcodegen`) y commiteá el `.xcodeproj` actualizado.

## Principios del proyecto

- Cero dependencias externas por defecto.
- Cero networking en runtime.
- El dominio de scoring es independiente de SwiftUI para permitir, en el
  futuro, watchOS/iPadOS sin reescribir las reglas.
- El partido se modela como una secuencia de puntos (eventos); el score y las
  estadísticas siempre se derivan de esa secuencia, nunca se mutan contadores
  a mano. Esto es lo que hace posible un undo/edición confiables.
