# RallyScope

App nativa de iPhone, hecha en SwiftUI, para llevar el marcador y las estadísticas de un partido de tenis desde el costado de la cancha.

## Qué problema resuelve

Anotar un partido a mano obliga a seguir el score, el saque y lo que pasó en cada punto sin dejar de mirar el juego. RallyScope lo reduce a tocar quién ganó el punto: calcula games, sets, tie-breaks, rotación de saque y estadísticas. Funciona sin conexión, sin cuentas y sin servidor; los datos quedan en el teléfono.

## Capturas

| Nuevo partido | Marcador en vivo | Estadísticas | Resumen final |
|:---:|:---:|:---:|:---:|
| <img src="docs/capturas/01-nuevo-partido.png" width="200" alt="Formulario de nuevo partido"> | <img src="docs/capturas/02-marcador-en-vivo.png" width="200" alt="Marcador en vivo"> | <img src="docs/capturas/03-estadisticas-en-vivo.png" width="200" alt="Estadísticas en vivo"> | <img src="docs/capturas/04-resumen-final.png" width="200" alt="Resumen final del partido"> |

Capturas tomadas en el simulador, con jugadores de prueba.

## Funciones

- Singles y dobles, con rotación de saque automática y corrección manual del sacador.
- Formatos: mejor de 3 o de 5, set único, súper tie-break decisivo, no-ad, sets cortos o personalizado.
- Inicio desde 0-0 o desde un marcador ya empezado.
- Dos modos de registro: solo marcador, o estadístico (ace, winner, error forzado o no forzado, doble falta y tipo de golpe).
- Deshacer el último punto y editar puntos anteriores desde el historial.
- Estadísticas en vivo: puntos al saque y al resto, primer y segundo saque, break points, entre otras.
- Pausa, abandono y walkover.
- Exportación a JSON y CSV, e imagen PNG del resumen para compartir.

## Tecnologías

- Swift, SwiftUI y SwiftData (iOS 17 o superior).
- Swift Package Manager para el motor de scoring y XCTest / XCUITest para las pruebas.
- XcodeGen para generar el proyecto de Xcode.
- GitHub Actions para correr los tests.
- Sin dependencias de terceros dentro de la app.

## Arquitectura

```
Packages/RallyScopeCore/   Reglas del tenis y estadísticas, en Swift puro
App/RallyScope/            Interfaz SwiftUI, persistencia y exportación
App/RallyScopeTests/       Tests de la app (persistencia, exportación, acciones)
App/RallyScopeUITests/     Recorridos completos en el simulador
docs/                      Producto, arquitectura, reglas y testing
```

La app consume `RallyScopeCore` y guarda, con SwiftData, la configuración del partido, la lista de puntos y el estado del partido. El marcador y las estadísticas se calculan a partir de eso.

## Decisiones técnicas

- **El partido es una secuencia de puntos.** El score actual no se guarda ni se modifica como contador: se recalcula a partir de la configuración (que incluye el marcador inicial, si el partido ya estaba empezado) y de la lista de puntos. Deshacer es quitar el último y recalcular; editar es cambiar uno y recalcular.
- **El motor está separado de la interfaz.** `RallyScopeCore` no importa SwiftUI, UIKit ni SwiftData, se prueba con `swift test` sin simulador y queda disponible para otras plataformas de Apple.
- **Formatos por configuración.** Los presets y el formato personalizado usan la misma estructura (`MatchFormat`), sin caminos especiales por modalidad.
- **Los errores de datos se muestran.** Si un partido guardado no se puede decodificar, la app lo informa en lugar de reemplazarlo por uno vacío; los fallos al escribir en la base local o al exportar generan un aviso.
- **Cero dependencias y cero red en ejecución.** XcodeGen se usa solo en desarrollo.

Más detalle en [arquitectura](docs/architecture.md), [reglas de scoring](docs/scoring-rules.md) y [especificación de producto](docs/product-spec.md).

## Cómo correrlo y testearlo

Motor de scoring (necesita un toolchain de Swift con XCTest, como el de Xcode):

```
cd Packages/RallyScopeCore
swift test
```

Para la app hace falta Xcode:

```
open App/RallyScope.xcodeproj
```

Si `xcode-select` no apunta a Xcode, anteponer `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` a los comandos. Build y tests en el simulador (cambiar `iPhone 17` por uno instalado):

```
xcodebuild -project App/RallyScope.xcodeproj -scheme RallyScope \
  -destination 'platform=iOS Simulator,name=iPhone 17' build

# Tests unitarios de la app
xcodebuild -project App/RallyScope.xcodeproj -scheme RallyScope \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:RallyScopeTests test

# Tests de interfaz
xcodebuild -project App/RallyScope.xcodeproj -scheme RallyScope \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -only-testing:RallyScopeUITests test
```

Si se modifica `App/project.yml`, regenerar el proyecto con `xcodegen generate` desde `App/` (`brew install xcodegen`).

## Estado

- MVP funcional. No está publicado en el App Store.
- Pruebas: 103 del motor, 36 unitarias de la app y 7 de interfaz.
- Pendiente: las estadísticas por jugador en dobles se calculan pero no se muestran; un partido terminado reabierto desde la lista no permite editar puntos; falta una revisión completa de accesibilidad (Dynamic Type y VoiceOver).
- La bitácora con errores encontrados, correcciones y límites conocidos está en [progreso](docs/progress.md), y la estrategia de pruebas en [testing](docs/testing.md).

## Qué aprendí

- **Guardar los hechos y calcular el resto.** Con la lista de puntos como única fuente, deshacer y corregir dejan de ser casos especiales: se cambia la lista y se recalcula. Con contadores habría que revertir a mano cada game, set y estadística.
- **Los tests en verde no prueban que no haya errores.** Con toda la suite pasando, la app aceptaba arrancar un partido en un tie-break ya terminado (10-2) y podía darle el set al jugador equivocado. Apareció al revisar las reglas buscando estados imposibles, y quedó cubierto con tests nuevos.
- **Un error silencioso es peor que uno visible.** Usar `try?` al guardar escondía las fallas: la app seguía como si el punto se hubiera guardado. Ahora avisa.
- **Separar las reglas de la interfaz.** Con el motor en un paquete sin pantallas ni base de datos, las reglas del tenis se prueban sin simulador.

## Cómo se hizo

Lo desarrolló Nicolas Delorte, estudiante de Ingeniería en Sistemas (UTN FRBA), con asistencia de IA: los commits figuran con Claude como coautor.

## Licencia

[MIT](LICENSE)
