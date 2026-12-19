# Estado de las tareas

Última actualización: 19/12/2026 · Estados válidos: `Pendiente`, `En curso`, `Bloqueada (esperando respuesta)`, `En revisión`, `Hecha`.

| ID | Tarea | Estado | Fecha | Notas |
| --- | --- | --- | --- | --- |
| T-01 | Proyecto Flutter, estructura modular, Forui, pt_BR | Hecha | 19/12/2026 | Verificado. `flutter analyze` sin problemas; `flutter test` 5/5; APK debug compilado, instalado y **abierto en el celular** (SM A566E, Android 17 / API 37). Android SDK: command-line tools (API 36, build-tools 36) + NDK r28c |
| T-02 | Base de datos drift cifrada | Hecha | 19/12/2026 | drift 2.36 + SQLite3MultipleCiphers (build hook `sqlite3mc`) + clave de 32 bytes en secure storage. 8 tablas de §5 con columnas comunes; migración v1. `analyze` OK; 13/13 tests (esquema, columnas comunes, cifrado "no abre sin clave"); APK debug compila el cifrado nativo en Android |
| T-03 | Utilidades: HLC, UUID, dinero, fechas | Hecha | 19/12/2026 | HLC (core/sync) con formato ordenable y `nodeId`; UUID v4 (core/sync); dinero centavos↔R$ (core/money); fechas ISO↔dd/mm/aaaa con offset (core/time). `analyze` OK; 40/40 tests |
| T-04 | Bloqueo con local_auth | Hecha | 19/12/2026 | Módulo `app_lock`: arranca bloqueada; se bloquea en `paused`/`detached`; desbloqueo con biometría o credencial del sistema (`local_auth`); mensaje pt_BR si no hay bloqueo de pantalla. Cambios nativos Android (`FlutterFragmentActivity`, `USE_BIOMETRIC`). `analyze` OK; 48/48 tests; APK compila |
| T-05 | Categorías | Pendiente |  | Requiere confirmar la ortografía de las categorías (memory.md, P-01) |
| T-06 | Gasto manual | Pendiente |  |  |
| T-07 | Lectura por QR (SEFAZ) | Pendiente |  |  |
| T-08 | Firebase + App Check + cliente Gemini | Pendiente |  | Antes: confirmar modelo (P-09). App Check con proveedor de depuración (D-21) |
| T-09 | Lectura por foto con Gemini | Pendiente |  |  |
| T-10 | Revisión y guardado del ticket | Pendiente |  |  |
| T-11 | Cuota gratuita de IA y modo sin IA | Bloqueada (esperando respuesta) |  | Falta el límite diario del plan gratuito (P-02) |
| T-12 | Gráficas | Pendiente |  |  |
| T-13 | Sincronización: emparejamiento | Pendiente |  |  |
| T-14 | Sincronización: descubrimiento y canal cifrado | Pendiente |  |  |
| T-15 | Sincronización: intercambio y fusión | Pendiente |  |  |
| T-16 | Copia de seguridad | Pendiente |  |  |
| T-17 | Configuración | Pendiente |  |  |
| T-18 | APK e instalación | Pendiente |  |  |

## Registro de avances

Cada entrada: fecha · tarea · qué se hizo · resultado de `flutter analyze` y `flutter test` · pendientes.

- 19/12/2026 · T-04 · Bloqueo de la app (módulo `app_lock`, RF-08). `Authenticator` (domain) con impl `local_auth` (data); `AppLockController` (Notifier Riverpod) con estados locked/unlocked/unsupported; `AppLockGate` (observa el ciclo de vida, superpone `LockScreen` sobre el contenido). Arranca bloqueada; bloquea en `paused`/`detached`, no en `inactive`/`hidden`; ignora el ciclo de vida durante la autenticación; al reanudar autentica automáticamente + botón "Desbloquear". Si no hay bloqueo de pantalla (`isDeviceSupported()==false`): mensaje pt_BR y sin acceso. Sin interruptor en el MVP. Cambios nativos Android: `MainActivity` → `FlutterFragmentActivity`, permiso `USE_BIOMETRIC`. Textos pt_BR en el ARB. **`flutter analyze`: No issues found. `flutter test`: 48/48.** APK debug compila.
- 19/12/2026 · T-03 · Utilidades comunes. **HLC** (`core/sync/hlc.dart`): tipo `Hlc` con `physical` (ms UTC, 15 dígitos), `counter` (4 hex, error si supera `0xFFFF`) y `nodeId`; `increment`/`receive` nunca retroceden; orden total y parse/format de texto. **UUID v4** (`core/sync/uuid.dart`, paquete `uuid`). **Dinero** (`core/money/money.dart`): `parseToCents` (rechaza >2 decimales), `formatCents`, `formatBrl` con intl pt_BR (espacio no separable `\u00A0` tras `R$`). **Fechas** (`core/time/br_date.dart`): ISO 8601 con offset ↔ `dd/mm/aaaa` (formato numérico manual, sin inicializar locale). **`flutter analyze`: No issues found. `flutter test`: 40/40.**
- 19/12/2026 · T-02 · Base de datos cifrada implementada en `core/database` y `core/security`. drift 2.36 con SQLite3MultipleCiphers vía el build hook de `sqlite3` (`source: sqlite3mc`); clave de 32 bytes (hex) generada y guardada en `flutter_secure_storage`, aplicada con `PRAGMA key`. 8 tablas de §5 con el mixin de columnas comunes (`id`/`updated_at`/`updated_by` TEXT, `deleted` INTEGER); `sync_peer` sin columnas comunes (local). Migración inicial (schemaVersion 1). Providers de Riverpod para la base (D-23). `build.yaml` fija columnas en snake_case (D-22). Paquetes nuevos autorizados: `drift_dev`, `build_runner`, `path_provider`. **`flutter analyze`: No issues found. `flutter test`: 13/13.** APK debug compilado (sqlite3mc nativo para Android, con CMake 3.22.1 y plataforma 35 instaladas por Gradle). Decisiones confirmadas por Ernes: sin claves foráneas, con índices en `receipt_item.receipt_id`, `receipt_item.category_id`, `category.parent_id` y `receipt.user_id`, integridad en repositorios (D-28); enums como TEXT con enums tipados en `domain/` (D-29). Pruebas: 14/14 (incluye la de índices).
- 19/12/2026 · T-01 · **Verificado en dispositivo**: APK debug compilado (`✓ Built app-debug.apk`), instalado y abierto en el celular de Ernes (SM A566E, Android 17 / API 37). Android SDK instalado por Ernes (command-line tools, API 36, build-tools 36; NDK r28c descargado por Gradle). T-01 → Hecha.
- 19/12/2026 · T-01 · Proyecto Flutter 3.50.3 creado (`applicationId com.ernes.monatiza`, solo Android). Estructura monolito modular completa (`lib/{app,core/*,modules/*}` con `.gitkeep` en las vacías). Forui 0.28.1 con tema claro/oscuro según el brillo del sistema (`FTheme.neutral.*.touch`). Estado con Riverpod (`flutter_riverpod` 3.5.0, `ProviderScope`), navegación con go_router 18.2.1 (router vía `goRouterProvider`). Localización pt_BR con `gen_l10n` (ARB base `pt`, `l10n.yaml`). Pantalla placeholder con "Monatiza" centrado. `.gitignore`: añadidos `google-services.json` y `firebase_options.dart`. **`flutter analyze`: No issues found. `flutter test`: 5/5 pasaron.** Pendiente: arranque real en Android (Android SDK no instalado todavía). Nota técnica: la plantilla de Flutter 3.50 usa `material_ui` (Material extraído a su propio paquete) y Forui depende de él; a confirmar con Ernes.
- 18/12/2026 · — · Modelo de datos, esquema de IA y módulos de las tareas renombrados a inglés (D-22); CLAUDE.md apunta a docs de Firebase y Gemini.
- 18/12/2026 · — · App Check: proveedor de depuración, un token por celular (D-21).
- 18/12/2026 · — · Proveedor de IA decidido: Gemini gratis vía Firebase AI Logic (D-20).
- 18/12/2026 · — · Registradas decisiones D-17 a D-19 (Riverpod, go_router, código en inglés); proveedor de IA en revisión (P-08).
- 18/12/2026 · — · Documentos iniciales creados (CLAUDE.md, plan.md, estado.md, memory.md). Sin código todavía.
