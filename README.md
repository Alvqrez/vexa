<div align="center">
  <img src="assets/icon/vexa_icon.png" width="96" alt="Logo de Vexa" />

  <h1>Vexa</h1>

  <p><strong>Finanzas personales con diseño <em>liquid glass</em>: tus cuentas, tus metas y tus inversiones en una sola app, con tus datos en tu teléfono.</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.44-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter 3.44" />
    <img src="https://img.shields.io/badge/Dart-3.12-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart 3.12" />
    <img src="https://img.shields.io/badge/Android-soportado-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Android" />
    <img src="https://img.shields.io/badge/Datos-100%25_locales-1F6FEB?style=for-the-badge" alt="Datos locales" />
  </p>

  <p>
    <a href="#qué-hace">Qué hace</a> ·
    <a href="#empezar">Empezar</a> ·
    <a href="#vexa-intelligence-opcional">Vexa Intelligence</a> ·
    <a href="#arquitectura">Arquitectura</a> ·
    <a href="#documentación">Documentación</a>
  </p>
</div>

---

## Qué es

Vexa es una app de finanzas personales hecha con Flutter. Registra tus cuentas, movimientos, presupuestos, metas, préstamos y suscripciones, y encima de eso te da un resumen claro de cómo vas: un **Coach** con consejos calculados en el dispositivo, una **puntuación Vexa** de 0 a 100, proyecciones de flujo de efectivo y un calendario financiero. También sigue inversiones (cuentas de rendimiento de Mercado Pago y Bitcoin).

Principios que sigue todo el proyecto:

- **Tus datos se quedan contigo.** La base es local (Isar). No hay cuenta, ni nube, ni claves de terceros dentro de la app.
- **El dinero es exacto.** Los saldos se guardan en centavos enteros, nunca sumando decimales flotantes.
- **Nada se inventa.** Cada cifra dice de dónde viene (*Manual*, *En vivo*, *Estimado*, *Desactualizado*). Un dato desconocido se muestra como «—», nunca como 0.
- **Nada actúa por ti.** Las funciones de inversión son solo informativas. Vexa nunca opera ni mueve dinero en un proveedor.

> La interfaz está en español y la plataforma soportada es **Android**. Flutter web no funciona porque Isar 3 no tiene respaldo web ([ADR-010](docs/architecture/EVOLUTION_PLAN.md)); las carpetas de iOS y escritorio existen, pero no se prueban.

## Qué hace

La barra inferior tiene cinco pestañas, más un botón «+» para agregar rápido.

| Pestaña | Para qué sirve |
|---|---|
| **Inicio** | Saldo (o patrimonio si sigues inversiones), gastos del mes, avisos y movimientos recientes. Acciones rápidas para agregar o transferir. |
| **Cuentas** | Tus cuentas como un *rolodex* vertical: arrastra para reordenar, toca una tarjeta para voltearla y ver su detalle, desliza a la izquierda para transferir y a la derecha para agregar. Una cuenta nunca queda en negativo. |
| **Invertir** | Cuentas de rendimiento de Mercado Pago (por saldos: rendimiento = Δsaldo − flujos) y Bitcoin (operaciones, costo promedio ponderado, ganancia realizada y no realizada, precio de CoinGecko con respaldo sin conexión). Activos propios con precio manual, siempre marcados como manuales. |
| **Plan** | Presupuestos por categoría, metas con fecha límite y compromisos: suscripciones, préstamos, movimientos recurrentes y el calendario financiero. |
| **Coach** | Consejos calculados localmente, la puntuación Vexa, la «máquina del tiempo» de proyecciones, retos y logros. |

Además:

- **Importar CSV** de Mercado Pago, de un estado de cuenta genérico o de un broker. Se procesa en el dispositivo, muestra una vista previa con duplicados y cada lote se puede deshacer. ([Guía](docs/integrations/CSV_IMPORT.md))
- **Exportar tus datos** a CSV desde Ajustes.
- **Suscripciones automáticas:** los cargos vencidos se registran solos como movimientos reales.
- **Seguridad:** PIN con bloqueo de pantalla, almacenado con sal en el almacenamiento seguro de la plataforma, y desbloqueo biométrico opcional.
- **Personalización:** fondo y color de acento (8 colores predefinidos o sacado de tu foto), calidad visual Alta/Media/Baja y animaciones que se pueden apagar.
- **Notificaciones** locales, incluido un consejo financiero diario.

## Vista previa

<div align="center">
  <img src="docs/img/vexa_gif.gif" width="260" alt="Recorrido por la app Vexa" />
</div>

## Empezar

### Requisitos

- [Flutter](https://docs.flutter.dev/get-started/install) 3.44 o superior (Dart `^3.12.0`)
- Un teléfono Android o un emulador (Android Studio)
- Opcional, solo para Vexa Intelligence: Python 3.11 o superior

### Ejecutar

```bash
git clone https://github.com/Alvqrez/vexa.git
cd vexa/vexa_finance      # la app vive en esta carpeta

flutter pub get
flutter run
```

### Instalar el APK en tu teléfono

```bash
flutter build apk --release --no-tree-shake-icons
flutter install --release
```

`flutter install` no compila: instala el último APK que ya exista, así que primero compila. El `--no-tree-shake-icons` es necesario porque la app elige algunos íconos de forma dinámica.

### Comandos útiles

```bash
flutter analyze        # análisis estático (debe quedar sin avisos)
flutter test           # pruebas de la app
dart run build_runner build --delete-conflicting-outputs   # regenera Isar tras cambiar un modelo
```

## Vexa Intelligence (opcional)

Un servicio pequeño en Python (FastAPI) que **ejecutas tú, en tu propio equipo**, y al que la app se conecta. Calcula indicadores de mercado y pronósticos probabilísticos de Bitcoin. Cada pronóstico se muestra siempre con su tasa base, su incertidumbre y un veredicto fuera de muestra, y la mayoría de las veces dice «sin ventaja» en lugar de adivinar. Es solo informativo: nunca opera.

- Con el APK *release* solo se aceptan direcciones `https://`; la guía lo resuelve con Tailscale.
- En Windows se enciende y se apaga con doble clic en `intelligence_service/Vexa Intelligence.bat`.
- El token vive en el almacenamiento seguro del teléfono, no en el código.

Empieza por la [guía paso a paso para el APK](docs/intelligence/GUIA_APK_RELEASE.md). Los detalles del servicio están en [intelligence_service/README.md](intelligence_service/README.md) y el contrato de la API en [docs/intelligence/API_CONTRACT.md](docs/intelligence/API_CONTRACT.md).

## Arquitectura

Organizada por funciones (*feature-first*): cada función tiene su capa `domain/` (lógica pura y probada) y su capa `presentation/`.

```text
lib/
├── main.dart · app.dart        # arranque, ProviderScope, suscripciones automáticas
├── core/
│   ├── data/                   # Isar (esquemas), preferencias locales, migraciones
│   ├── money/                  # dinero exacto: centavos enteros y decimales
│   ├── network/                # cliente HTTP (conditional io/web)
│   ├── providers/ services/    # ajustes, apariencia, notificaciones, autenticación
│   └── theme/ utils/ router/   # colores, tipografía, hápticos, transiciones
├── features/
│   ├── home/  accounts/  wallet/        # Inicio, Cuentas, movimientos
│   ├── investments/  import/            # cartera, mercado, importación CSV
│   ├── budget/  goals/  plan/  loans/   # Plan y compromisos
│   ├── subscriptions/  calendar/
│   ├── coach/  challenges/  gamification/  education/
│   ├── intelligence/                    # cliente del servicio Python
│   ├── profile/  auth/  onboarding/  splash/  shell/
│   └── …
└── shared/
    ├── design_system/          # Vx*: glass, componentes, formularios, diálogos
    ├── navigation/             # pestañas (AppTab)
    └── widgets/
intelligence_service/           # servicio Python (FastAPI)
docs/                           # arquitectura, reglas financieras, seguridad, integraciones
```

| Tema | Decisión |
|---|---|
| Estado | Riverpod |
| Base de datos | Isar 3, con cambios siempre aditivos para no romper datos existentes |
| Dinero | Centavos enteros en el libro de efectivo; `Money` y `Quantity` exactos en inversiones |
| Diseño | Sistema *liquid glass* propio (`lib/shared/design_system/`), fuentes Manrope y Geist incluidas |
| Red | Sin claves de terceros en el cliente; CoinGecko sin clave; sin *scraping* ni inicios de sesión automatizados |

Las reglas de cálculo están en [FINANCIAL_RULES.md](docs/architecture/FINANCIAL_RULES.md) y las decisiones, en los ADR de [EVOLUTION_PLAN.md](docs/architecture/EVOLUTION_PLAN.md).

## Documentación

| Documento | Contenido |
|---|---|
| [DESIGN_SYSTEM.md](docs/architecture/DESIGN_SYSTEM.md) | Principios visuales, componentes y movimiento |
| [FINANCIAL_RULES.md](docs/architecture/FINANCIAL_RULES.md) | Cómo se calcula cada cifra |
| [EVOLUTION_PLAN.md](docs/architecture/EVOLUTION_PLAN.md) | Estado del proyecto y decisiones (ADR) |
| [AUDIT.md](docs/architecture/AUDIT.md) | Auditoría inicial |
| [SECURITY_REVIEW.md](docs/security/SECURITY_REVIEW.md) | Revisión de seguridad y privacidad |
| [integrations/README.md](docs/integrations/README.md) | Qué proveedores se pueden y no se pueden integrar, verificado |
| [CSV_IMPORT.md](docs/integrations/CSV_IMPORT.md) | Importación de movimientos |
| [GUIA_APK_RELEASE.md](docs/intelligence/GUIA_APK_RELEASE.md) | Vexa Intelligence con el APK release |

## Contribuir

1. Crea una rama: `git checkout -b feat/mi-cambio`
2. Haz tus cambios y confirma con [Conventional Commits](https://www.conventionalcommits.org/es/).
3. Antes de abrir un Pull Request, corre `flutter analyze` (sin avisos) y `flutter test` (todo en verde).

Reglas del proyecto que conviene conocer: nada de cálculos financieros dentro de widgets (van en `domain/`), nada de `dart:io` en el código de funciones, los cambios de Isar deben ser aditivos, y los colores salen de `context.colors`. El detalle está en [CLAUDE.md](CLAUDE.md).

## Hoja de ruta

- [ ] Respaldo y restauración de tus datos
- [ ] Exportar a PDF
- [ ] Widgets para la pantalla de inicio de Android
- [ ] Integración con GBM cuando exista una vía oficial (hoy se registra con precios manuales)
- [ ] Interfaz en inglés

## Licencia

Copyright © Alvarez. **Todos los derechos reservados.** El código se publica para consulta; no se concede permiso para copiarlo, modificarlo ni redistribuirlo sin autorización del autor.

---

<div align="center">
  Hecho con Flutter por <strong>Alvarez</strong>
</div>
