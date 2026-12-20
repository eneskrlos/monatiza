# Memoria del proyecto

Decisiones confirmadas por Ernes, convenciones y puntos pendientes. Solo se agrega aquí lo que Ernes confirmó. Cada entrada lleva fecha.

## Decisiones tomadas

| ID | Fecha | Decisión | Motivo |
| --- | --- | --- | --- |
| D-01 | 17/12/2026 | País Brasil, moneda real (BRL), interfaz en portugués de Brasil | Contexto de uso |
| D-02 | 17/12/2026 | Categorías iniciales y subcategorías de `plan.md` §7; numeración de Supermercado corregida (3.1–3.4) | Lista enviada por Ernes |
| D-03 | 17/12/2026 | Gasto manual entra en el MVP | Hay pagos sin ticket (alquiler, luz, transporte) |
| D-04 | 17/12/2026 | Producto sin categoría: preguntar al usuario o permitir crear una nueva | Pedido de Ernes |
| D-05 | 17/12/2026 | Comida de tienda o supermercado → Supermercado; de restaurante o paladar → Comida fora; café en polvo de supermercado → Supermercado → Comida | Criterio de Ernes |
| D-06 | 17/12/2026 | La app muestra la categoría de cada producto y el usuario revisa y corrige **antes** de guardar | Pedido de Ernes |
| D-07 | 17/12/2026 | Lectura híbrida: primero QR de la NFC-e (SEFAZ), foto con IA como respaldo (hoy Gemini, ver D-20) | Elegido por Ernes |
| D-08 | 17/12/2026 | Sin nube: todo en el celular con Flutter + SQLite. Se descartan Spring Boot y PostgreSQL | Los datos no deben estar en la nube |
| D-09 | 17/12/2026 | La IA puede leer el ticket (la foto o la lista de productos sale del celular). Con D-20 el destino es Google | Confirmado por Ernes |
| D-10 | 17/12/2026 | Sincronizar los dos celulares por la wifi de casa | Pedido de Ernes |
| D-11 | 17/12/2026 | Indicador de consumo de IA y modo sin IA con íconos de origen (IA / App / Usuario). (La parte de la clave de Claude en el celular quedó sin efecto con D-20) | Confirmado por Ernes |
| D-12 | 17/12/2026 | Los dos celulares son Android; instalación por APK | Confirmado por Ernes |
| D-13 | 18/12/2026 | Interfaz con Forui; gráficas con fl_chart | Elegido por Ernes |
| D-14 | 18/12/2026 | Metodología Spec Driven Development con Claude Code; `doc/` (plan, estado, memory) es la fuente de la verdad | Pedido de Ernes |
| D-15 | 18/12/2026 | Arquitectura monolito modular: módulos por funcionalidad en `lib/modules/` con capas data/domain/presentation; compartido en `lib/core/` | Confirmado por Ernes |
| D-16 | 17/12/2026 | ~~Modelo de IA: `claude-haiku-5-5`~~. **Reemplazada por D-20 el 18/12/2026** | — |
| D-17 | 18/12/2026 | Gestión de estado con Riverpod | Elegido por Ernes |
| D-18 | 18/12/2026 | Navegación con go_router | Elegido por Ernes |
| D-20 | 18/12/2026 | IA: Gemini con el plan gratuito de la Gemini Developer API vía Firebase AI Logic (`firebase_ai`), proyecto Firebase en plan Spark, App Check obligatorio. Sin clave de IA en la app. Ernes acepta que en el plan gratuito Google use los datos enviados para mejorar sus productos | No pagar créditos por ahora y no exponer la clave |
| D-21 | 18/12/2026 | App Check con el proveedor de depuración: un token registrado por celular, sin costo. Firebase lo recomienda solo para desarrollo; se acepta porque la app no se publica y son dos celulares. Play Console / Play Integrity queda como opción futura solo si se publica la app | Sin costo |
| D-22 | 18/12/2026 | Modelo de datos y esquema de la IA en inglés (tablas, columnas, valores enum: `receipt`, `receipt_item`, `total_price_cents`, etc.). Interfaz y nombres de categorías siguen en pt_BR | Coherencia con D-19 |
| D-19 | 18/12/2026 | Nombres en el código (clases, variables, archivos) en inglés; interfaz en pt_BR | Elegido por Ernes |
| D-23 | 19/12/2026 | Inyección de dependencias: se resuelve con los **providers de Riverpod** (resuelve P-05). Sin `get_it` ni otro mecanismo | Ya está Riverpod en el stack (D-17); evita una dependencia extra |
| D-24 | 19/12/2026 | `material_ui` queda autorizado como dependencia: es el paquete donde Flutter 3.50 trasladó Material (`MaterialApp`, `GlobalMaterialLocalizations`, etc.). Lo usan la plantilla de `flutter create` y Forui. No es un paquete "extra" del stack, sino parte del framework actual | Aprobado por Ernes |
| D-25 | 19/12/2026 | El servidor propio (Spring Boot + PostgreSQL) queda fuera del MVP como pendiente futuro, solo si se usa un servidor externo. El acceso a datos siempre es por interfaces de repositorio (`domain/`) con la implementación en `data/`, para facilitar esa migración | Pedido de Ernes |
| D-26 | 19/12/2026 | Se elimina la columna `ai_usage.estimated_cost_usd`: con el plan gratuito de Gemini no hay costo que estimar. `ai_usage` guarda solo `input_tokens` y `output_tokens` | Gemini gratis (D-20); el costo no aplica |
| D-27 | 19/12/2026 | Cifrado de la base con **SQLite3MultipleCiphers** vía el build hook de `sqlite3` (`hooks: user_defines: sqlite3: source: sqlite3mc`) y `PRAGMA key`. Se descartan `sqlcipher_flutter_libs` y `sqlite3_flutter_libs` (EOL). Paquetes nuevos autorizados para T-02: `drift_dev`, `build_runner`, `path_provider` | Forma recomendada en drift 2.32+; coincide con el plan |
| D-28 | 19/12/2026 | **Sin claves foráneas** en la base (el borrado lógico y la fusión por HLC insertan filas en cualquier orden). En su lugar, índices en `receipt_item.receipt_id`, `receipt_item.category_id`, `category.parent_id` y `receipt.user_id`. La integridad referencial se valida en los repositorios (`data/`) | Evitar que las FK estrictas rompan la sincronización |
| D-29 | 19/12/2026 | Columnas de enums guardadas como **TEXT** con los valores del plan (`ADMIN`, `QR`, `APP_OCR`, …). Los enums tipados viven en el `domain/` de cada módulo | Faltaba definir la representación |
| D-30 | 19/12/2026 | **Formato del HLC** (`updated_at`): `<physical>-<counter>-<nodeId>`, con `physical` en ms epoch UTC a 15 dígitos, `counter` en 4 hex y `nodeId` = device id (para orden total entre los dos celulares). Si el `counter` supera `0xFFFF` se lanza un error (no se reinicia) | Orden lexicográfico = cronológico; desempate total |
| D-31 | 19/12/2026 | **UUID v4** (paquete `uuid`, autorizado como dependencia directa) para los IDs de todas las filas, generados en el celular. Utilidad en `core/sync` | IDs únicos sin servidor |
| D-32 | 19/12/2026 | **Fechas**: se guardan en ISO 8601 **con offset** (los tickets SEFAZ traen `-03:00`); la interfaz muestra `dd/mm/aaaa`. Utilidad en `core/time` | Preservar la zona horaria del ticket |
| D-33 | 19/12/2026 | **Dinero**: el parseo rechaza montos con más de 2 decimales; el formato usa intl pt_BR, con **espacio no separable (`\u00A0`)** tras `R$`. Utilidad en `core/money` | Reglas de formato brasileñas |
| D-34 | 19/12/2026 | **Bloqueo (RF-08)**: la app arranca bloqueada y se bloquea en `paused`/`detached` (no en `inactive`/`hidden`), ignorando el ciclo de vida mientras una autenticación está en curso. Desbloqueo con `local_auth` (`biometricOnly: false` → biometría o credencial del sistema; `persistAcrossBackgrounding: true`). Al reanudar: autenticación automática + botón "Desbloquear". Sin interruptor para desactivarlo en el MVP | Confirmado por Ernes |
| D-35 | 19/12/2026 | Si el dispositivo **no tiene bloqueo de pantalla** (`isDeviceSupported() == false`), se muestra el mensaje pt_BR "Configure um bloqueio de tela no dispositivo para usar o Monatiza" y **no se permite el acceso** | Pedido de Ernes |
| D-36 | 19/12/2026 | Cambios nativos Android para `local_auth`: `MainActivity` extiende `FlutterFragmentActivity` y se añade el permiso `USE_BIOMETRIC` en el manifest | Requisito del plugin |
| D-37 | 19/12/2026 | **Device id** (`updated_by` y `nodeId` del HLC): UUID generado una vez por dispositivo y guardado en `flutter_secure_storage` (`core/sync/DeviceIdentity`, clave `device_id`). Era el punto que T-03 dejó fuera | Toda fila necesita `updated_by`; cada celular debe tener un id estable y distinto |
| D-38 | 19/12/2026 | **Reloj HLC vivo** (`core/sync/HlcClock`): mantiene el HLC actual en memoria y entrega uno estrictamente mayor en cada escritura (`issue()`). Se inicializa con el mayor `updated_at` presente en la base (o la hora de pared si está vacía) para no retroceder tras reiniciar | Hacía falta un reloj con estado, no solo el tipo `Hlc` de T-03 |
| D-39 | 19/12/2026 | **Semilla de categorías con UUIDs fijos** (iguales en ambos celulares) e **HLC mínima fija** (`seedHlc = 000000000000000-0000-seed`, `updated_by = seed`), para que al sincronizar converjan en una sola fila por categoría y cualquier edición real les gane. `seedInitialCategories()` es idempotente (`insertOrIgnore`) y se llama en el primer arranque, no en la migración | Evitar duplicados tras sincronizar |
| D-40 | 19/12/2026 | **Autorización ADMIN** con el enum `UserRole` (ADMIN/MEMBER) en `categories/domain`: las operaciones de escritura reciben el rol del actor y lanzan `AdminRequiredException` si no es ADMIN (RF-07.1). Aún no hay sesión; la UI pasará ADMIN | Cumplir "solo ADMIN" sin sesión todavía |
| D-41 | 19/12/2026 | **Fusionar** mueve las referencias en `receipt_item`, `product_catalog` y `category_rule`, **reparenta** las subcategorías de la origen a la destino y desactiva la origen, todo en una transacción con **un único HLC** por operación. **Protecciones**: `Sem categoria` no se renombra/desactiva/fusiona/borra (`ReservedCategoryException`); no se borra una categoría con compras (`CategoryHasReceiptsException`) ni con subcategorías activas (`CategoryHasChildrenException`): se desactiva (RF-07.2/07.3/07.5) | Confirmado por Ernes |
| D-42 | 19/12/2026 | `activeLeafCategories()` devuelve las categorías hoja activas **excluyendo la reservada** `Sem categoria` (la IA la recibe aparte en el esquema de RF-04) | Lista que se enviará a Gemini (RF-03.4/RF-04.4) |
| D-43 | 19/12/2026 | **Columna `receipt.note`** (TEXT, nullable) para la nota del gasto manual (RF-06), que no existía en §5. Se añade con **migración a `schemaVersion 2`** (`onUpgrade` → `addColumn`). Prueba de migración v1→v2 en `test/core/database/migration_test.dart`. Registrada también en `plan.md` §5 | RF-06 pedía "Nota" sin columna; Ernes eligió añadirla |
| D-44 | 19/12/2026 | **Usuario local por dispositivo** (`core/identity/CurrentUserService`): como no hay sesión en el MVP, en el primer uso se siembra una fila `user` por celular (rol `ADMIN`, `device_id` = D-37, nombre inicial **"NOMBRE"**, editable luego p. ej. en T-17). Su id es el `receipt.user_id`. Tras sincronizar, cada celular ve los dos usuarios | `receipt.user_id` es obligatorio y necesita un valor estable y sincronizable |
| D-45 | 19/12/2026 | **`issued_at` de un gasto manual** = la fecha elegida a **medianoche local con el offset del dispositivo** (ISO 8601 con offset, D-32). Helper `BrDate.isoLocalMidnight` | El gasto manual no tiene hora; conservar la convención de fecha con zona |
| D-47 | 20/12/2026 | **Lectura por QR de la SEFAZ-SP (RF-01)**. Paquetes nuevos autorizados: **`html`** (parsear el DOM) y **`mobile_scanner`** (ya en el Stack para QR). `SefazClient` (interfaz) con impl `dart:io` `HttpClient` (UA genérico `Monatiza/1.0` sin datos personales, UTF-8, timeout). `SefazHtmlParser` produce un `ReceiptDraft` en memoria (merchant, cnpj, accessKey, issuedAt ISO con `-03:00`, paymentMethod, totalCents, items[code, description, quantity, unit UN/KG/L/OTHER, unit_price, total]) **sin categoría** (se asigna en revisión/IA). Descuentos = línea negativa. Se **ignoran** Trib.Aprox (Lei 12.741), Troco, dígitos de tarjeta, operador y nº de autorización. Errores controlados: `SefazFetchException` (red/HTTP) y `SefazParseException` (HTML inesperado o falta ítems/total/fecha). Tolera datos imperfectos. La página tiene anti-bot (TSPD): si devuelve un reto en vez del ticket, el parser lanza error controlado y la app cae a foto/IA (RF-01.3). Escáner con `mobile_scanner` (permiso `CAMERA`). **Fixture de prueba = HTML real de Ernes** (7 ítems, total 53,31; distinto al ticket ilustrativo de §8). Las validaciones de RF-02 (suma = total, etc.) van en T-10 | Confirmado por Ernes |
| D-46 | 19/12/2026 | **Gasto manual (RF-06)**: se guarda 1 `receipt` (`source=MANUAL`, `extraction_source=MANUAL`) + 1 `receipt_item` (`quantity=1`, `unit='UN'`, `unit_price_cents=total_price_cents=total_cents`, `category_source='USER'`), en una transacción. Validaciones: descripción no vacía, **monto > 0**, categoría existente y activa, con `Sem categoria` **excluida** del selector y de la validación. Pantalla "Novo gasto" con **Forui** (ruta `/novo-gasto`); el selector de fecha usa el **date picker de Material** (`material_ui`) por la complejidad del date field de Forui 0.28 | Confirmado por Ernes |

## Convenciones

- Dinero en centavos (`int`). IDs UUID. Columnas comunes de sincronización: `id`, `updated_at` (HLC), `updated_by`, `deleted`. Tipos: `id`/`updated_at`/`updated_by` TEXT, `deleted` INTEGER 0/1. `sync_peer` es contabilidad local y **no** lleva columnas comunes.
- Clave de cifrado de la base: 32 bytes aleatorios en hex, en `flutter_secure_storage` (nunca en código ni logs), aplicada con `PRAGMA key`.
- Tablas, columnas y valores enum en inglés (ver `plan.md` §5 y §6). Nombres de categorías y textos de la interfaz en pt_BR.
- Código en inglés; interfaz en pt_BR; documentación y conversación con Ernes en español.
- Los tokens de depuración de App Check nunca van al código, al repositorio ni a los logs.
- El repositorio es público: `google-services.json` y `firebase_options.dart` están en `.gitignore` y no se suben (confirmado por Ernes, 19/12/2026).
- No se guardan datos de tarjeta, nombre del operador ni número de autorización del ticket.

## Pendientes (no implementar sin respuesta de Ernes)

| ID | Pregunta | Afecta a |
| --- | --- | --- |
| ~~P-01~~ | **Resuelta 19/12/2026**: Ernes confirmó la ortografía de las categorías de §7 (Aluguel, Internet, Variáveis, Transporte, Supermercado, Limpeza, Cabelo, etc.). Sembradas tal cual en T-05 | T-05 (hecha) |
| P-02 | Límite diario de pedidos del plan gratuito para el modelo elegido (confirmar en AI Studio) | T-11 |
| P-03 | ¿Ambos ven todos los gastos del hogar, o cada uno solo los suyos? (la sincronización está diseñada para que ambos vean todo) | T-15, T-12 |
| P-04 | ¿Se guarda la foto del ticket en el celular como comprobante? (ocupa espacio y habría que sincronizarla) | T-09, T-15 |
| P-07 | Prompt de sistema definitivo para el modelo de IA (hay un borrador en `plan.md` RF-04) | T-08, T-09 |
| P-09 | Modelo de Gemini: Gemini 3.5 Flash-Lite o Gemini 2.5 Flash-Lite (ambos con plan gratuito y entrada de imagen); confirmar el identificador en la documentación de Firebase AI Logic | T-08, T-09 |

## Glosario

- **NFC-e:** Nota Fiscal de Consumidor Eletrônica, el cupón fiscal brasileño; trae QR y clave de acceso de 44 dígitos.
- **SEFAZ:** Secretaría de Hacienda del estado; su portal muestra la NFC-e al escanear el QR.
- **HLC:** reloj lógico híbrido; hora del celular + contador, nunca retrocede. Decide qué cambio es más reciente al sincronizar.
- **Modo sin IA:** la app procesa los tickets sin llamar a la IA (SEFAZ, ML Kit, catálogo y reglas).
