# Estado de las tareas

Última actualización: 19/12/2026 · Estados válidos: `Pendiente`, `En curso`, `Bloqueada (esperando respuesta)`, `En revisión`, `Hecha`.

| ID | Tarea | Estado | Fecha | Notas |
| --- | --- | --- | --- | --- |
| T-01 | Proyecto Flutter, estructura modular, Forui, pt_BR | Hecha | 19/12/2026 | Verificado. `flutter analyze` sin problemas; `flutter test` 5/5; APK debug compilado, instalado y **abierto en el celular** (SM A566E, Android 17 / API 37). Android SDK: command-line tools (API 36, build-tools 36) + NDK r28c |
| T-02 | Base de datos drift cifrada | Pendiente |  |  |
| T-03 | Utilidades: HLC, UUID, dinero, fechas | Pendiente |  |  |
| T-04 | Bloqueo con local_auth | Pendiente |  |  |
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

- 19/12/2026 · T-01 · **Verificado en dispositivo**: APK debug compilado (`✓ Built app-debug.apk`), instalado y abierto en el celular de Ernes (SM A566E, Android 17 / API 37). Android SDK instalado por Ernes (command-line tools, API 36, build-tools 36; NDK r28c descargado por Gradle). T-01 → Hecha.
- 19/12/2026 · T-01 · Proyecto Flutter 3.50.3 creado (`applicationId com.ernes.monatiza`, solo Android). Estructura monolito modular completa (`lib/{app,core/*,modules/*}` con `.gitkeep` en las vacías). Forui 0.28.1 con tema claro/oscuro según el brillo del sistema (`FTheme.neutral.*.touch`). Estado con Riverpod (`flutter_riverpod` 3.5.0, `ProviderScope`), navegación con go_router 18.2.1 (router vía `goRouterProvider`). Localización pt_BR con `gen_l10n` (ARB base `pt`, `l10n.yaml`). Pantalla placeholder con "Monatiza" centrado. `.gitignore`: añadidos `google-services.json` y `firebase_options.dart`. **`flutter analyze`: No issues found. `flutter test`: 5/5 pasaron.** Pendiente: arranque real en Android (Android SDK no instalado todavía). Nota técnica: la plantilla de Flutter 3.50 usa `material_ui` (Material extraído a su propio paquete) y Forui depende de él; a confirmar con Ernes.
- 18/12/2026 · — · Modelo de datos, esquema de IA y módulos de las tareas renombrados a inglés (D-22); CLAUDE.md apunta a docs de Firebase y Gemini.
- 18/12/2026 · — · App Check: proveedor de depuración, un token por celular (D-21).
- 18/12/2026 · — · Proveedor de IA decidido: Gemini gratis vía Firebase AI Logic (D-20).
- 18/12/2026 · — · Registradas decisiones D-17 a D-19 (Riverpod, go_router, código en inglés); proveedor de IA en revisión (P-08).
- 18/12/2026 · — · Documentos iniciales creados (CLAUDE.md, plan.md, estado.md, memory.md). Sin código todavía.
