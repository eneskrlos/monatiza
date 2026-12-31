# Plan: App de finanzas personales

Versión 1 · 18/12/2026 · Fuente: documento "Documento inicial: App de finanzas personales".

> Este archivo es la especificación del MVP. Lo que no está aquí no se implementa. Las dudas se preguntan a Ernes (ver `CLAUDE.md`).

## 1. Objetivo

App Android en Flutter, sin servidor ni nube, para que Ernes y su pareja registren sus compras por categoría y vean gráficas de gasto. Lee tickets brasileños (NFC-e) por QR o foto, categoriza los productos con Gemini (plan gratuito, vía Firebase AI Logic), guarda todo en una base SQLite cifrada en cada celular y sincroniza los dos celulares por la wifi de casa.

## 2. Contexto fijo

| Tema | Valor |
| --- | --- |
| País | Brasil |
| Moneda | Real (BRL), formato R$ 1.234,56 |
| Idioma de la interfaz | Portugués de Brasil |
| Plataforma | Android (los dos celulares). Instalación por APK, sin Google Play |
| Usuarios | 2, ambos con rol ADMIN (Ernes y su pareja). Rol MEMBER previsto, sin uso en el MVP |
| Datos | Solo en los celulares. A internet solo salen: la foto o la lista de productos (a Gemini, vía Firebase) y la consulta del QR (a la SEFAZ) |

## 3. Stack

| Capa | Paquete / tecnología | Uso |
| --- | --- | --- |
| Lenguaje y SDK | Flutter ≥ 3.50.0 (exigido por Forui 0.28) | App |
| Interfaz | `forui` 0.28.x | Formularios, Select, OTP Field (PIN), Switch, Toast, temas `FTheme.neutral.light.touch` / `FTheme.neutral.dark.touch` |
| Gráficas | `fl_chart` 1.3.x | Barras y líneas |
| Base de datos | `drift` ≥ 2.32 + `sqlite3` 3.x con SQLite3MultipleCiphers (`PRAGMA key`) | SQLite local cifrada |
| QR | `mobile_scanner` | QR de la NFC-e y QR de emparejamiento |
| Foto | `image_picker`, `image` | Tomar/elegir la foto del ticket; reducir a ~1.500 px y quitar metadatos EXIF/GPS antes de enviarla (D-54) |
| Texto sin IA | `google_mlkit_text_recognition` | Leer la foto en el celular (modo sin IA) |
| IA | `firebase_core`, `firebase_ai`, `firebase_app_check` | Gemini (plan gratuito) vía Firebase AI Logic; sin clave en la app |
| Seguridad | `local_auth` 3.x, `flutter_secure_storage` | Huella; guardar claves |
| Sincronización | `bonsoir`, `cryptography`, `dart:io` (HttpServer) | Descubrimiento mDNS, AES-GCM + HKDF, servidor HTTP local |
| Estado | `flutter_riverpod` (Riverpod) | Gestión de estado |
| Navegación | `go_router` | Rutas |
| Pruebas | `flutter_test` | Unitarias y de widget |
| Ícono | `flutter_launcher_icons` 0.14.4 (solo en `dev_dependencies`) | Generar el ícono de la app (launcher + adaptativo) desde `assets/icon/`; herramienta de build, no se incluye en la app (D-70, autorizado 21/12/2026) |

Decidido el 18/12/2026: Riverpod para el estado, go_router para la navegación y nombres del código en inglés. Pendiente (preguntar en T-01): inyección de dependencias (P-05).

**Proveedor de IA (D-20, 18/12/2026):** Gemini con el plan gratuito vía Firebase AI Logic (ver RF-04).

## 4. Requisitos funcionales

### RF-01 Lectura de tickets (híbrido)

1. El usuario escanea el QR de la NFC-e o toma/elige una foto.
2. **Con QR:** la app abre la consulta pública de la SEFAZ (ejemplo real: `nfce.fazenda.sp.gov.br`) y extrae del HTML: comercio, CNPJ, productos (descripción, código, cantidad, unidad UN/KG, precio unitario, total), total a pagar, forma de pago, fecha de emisión y clave de acceso.
3. **Sin QR, o si la consulta falla:** se usa la foto con Gemini (RF-04). En modo sin IA, con ML Kit (RF-05).
4. La página de la SEFAZ es HTML para personas, no una API: el lector debe tolerar fallos y datos imperfectos (ejemplo observado: "Troco: NaN").
5. Nada se guarda hasta que el usuario confirma en la pantalla de revisión (RF-02).

### RF-02 Revisión y guardado del ticket

1. La pantalla de revisión muestra cada producto con su categoría propuesta (Select de Forui) y su ícono de origen (RF-05).
2. El usuario puede cambiar cualquier categoría.
3. **Producto sin categoría** (`Sem categoria`): aparece resaltado; el usuario elige una categoría existente o crea una nueva (solo ADMIN) con el nombre sugerido por la IA ya escrito. No se puede confirmar con productos en `Sem categoria`, salvo que el usuario lo deje así a propósito.
4. Validaciones antes de guardar:
   - suma de `total_price_cents` de las líneas = `total_cents` del ticket;
   - en productos al peso, `quantity × unit_price_cents` = `total_price_cents` con ± R$ 0,01;
   - fecha válida;
   - `access_key` no repetida (si ya existe, avisar y no duplicar).
5. Al confirmar, la categoría elegida para cada `code` + `cnpj` se guarda en `product_catalog`.
6. No se guardan: dígitos de la tarjeta, nombre del operador de caja, número de autorización. Sí la forma de pago (ej. "Cartão de Débito").
7. La línea de tributos aproximados ("Trib. Aprox") se ignora.
8. Descuentos: línea con precio negativo.

### RF-03 Reglas de categorización

1. Se clasifica **por producto**, no por tienda. Ej.: shampoo comprado en el supermercado → Cabelo.
2. Comida comprada en tienda o supermercado → Supermercado (Comida, Proteína o Bebidas). Comida de restaurante o paladar → Comida fora (todas las líneas del ticket).
3. Café en polvo de supermercado → Supermercado → Comida.
4. A la IA se le envían solo las categorías "hoja" activas (subcategoría, o la categoría si no tiene). La categoría padre se deduce en la app.

### RF-04 Integración con Gemini vía Firebase AI Logic

Decisión del 18/12/2026 (D-20): se usa **Gemini con el plan gratuito de la Gemini Developer API, a través de Firebase AI Logic**. Se descarta Claude Haiku por ahora (requiere cargar créditos y la clave quedaría en el celular).

1. Paquete `firebase_ai` (SDK de Firebase AI Logic para Flutter), backend `FirebaseAI.googleAI()` (Gemini Developer API). La app **no lleva ninguna clave de Gemini**: Firebase la gestiona. Solo lleva la configuración de Firebase.
2. Proyecto de Firebase en el plan gratuito **Spark**, sin cuenta de facturación vinculada.
3. **App Check obligatorio** (`firebase_app_check`) con el **proveedor de depuración** (D-21): cada uno de los dos celulares genera un token de depuración que se registra en la consola de Firebase (Security > App Check > Apps > Manage debug tokens). Sin costo.
   - **Advertencia oficial:** Firebase indica que este proveedor es solo para desarrollo y pruebas; un token válido permite el acceso desde dispositivos no verificados. Por eso: no publicar la app, no subir los tokens al repositorio (nunca en el código ni en logs), y si un celular se pierde o un token se filtra, borrarlo de inmediato en la consola ([guía del proveedor de depuración](https://firebase.google.com/docs/app-check/android/debug-provider)).
   - Opción futura, solo si algún día se publica la app: proveedor Play Integrity vinculado en Play Console ([guía](https://firebase.google.com/docs/app-check/android/play-integrity-provider)).
4. Modelo: **`gemini-3.5-flash-lite`** (confirmado 20/12/2026, resuelve P-09). `gemini-2.5-flash-lite` quedó **retirado** (apagado 20/10/2026) según la página oficial de modelos de Firebase AI Logic (https://firebase.google.com/docs/ai-logic/models); la guía de Flutter recomienda no usar modelos 1.x/2.x. Plan gratuito, entrada de texto e imagen.
5. Salida estructurada: `GenerationConfig(responseMimeType: 'application/json', responseSchema: ...)` con el esquema de la sección 6 construido con `Schema.object`, `Schema.array`, `Schema.enumString`, etc. Limitaciones oficiales: solo se respetan `enum`, `items`, `maxItems`, `nullable`, `properties` y `required` (las descripciones se ignoran); en Firebase AI Logic todos los campos son obligatorios salvo los de `optionalProperties`.
6. Foto: reducir a lado largo ~1.500 px antes de enviar.
7. Con QR, Gemini recibe solo la lista de productos (texto) y devuelve las categorías.
8. Validar siempre la respuesta (JSON válido, categorías existentes, sumas). Si es inválida, ofrecer reintentar o pasar a modo sin IA.
9. **Privacidad (aceptada por Ernes):** en el plan gratuito, Google indica que los datos enviados se usan para mejorar sus productos. Solo se envía la foto del ticket o la lista de productos; nunca datos de la base.
10. Prompt de sistema del camino imagen: **definitivo (P-07 resuelta), ver D-52** en `memory.md` (portugués; incluye "CPF do consumidor" entre los datos a ignorar). El camino texto usa el prompt de D-49.
11. Diseño: el módulo `ai` expone una interfaz de proveedor (por ejemplo `AiReceiptProvider`) para poder cambiar de proveedor (Claude u otro) más adelante sin tocar los demás módulos.

### RF-05 Cuota gratuita de IA y modo sin IA

1. Indicador en la pantalla principal del **uso de la cuota gratuita del día** (por ejemplo "IA hoje: 12 de N pedidos"), con barra de progreso. N = límite de pedidos por día del modelo elegido en el plan gratuito: **500 RPD** (P-02 resuelta, D-59); se guarda como **constante configurable en un solo lugar** porque Google lo cambia seguido.
2. Cada llamada se registra en `ai_usage` (fecha, dispositivo, tokens de entrada y salida que informe la respuesta) y se sincroniza, porque la cuota es **por proyecto** (compartida por los dos celulares). Los límites diarios se reinician a medianoche hora del Pacífico, según la documentación de Gemini.
3. Umbrales: < 80 % normal; 80–99 % aviso; 100 % → modo sin IA automático hasta el reinicio de la cuota.
4. También pasa a modo sin IA si no hay internet o si la API responde que se agotó la cuota (error de límite de uso). El ticket no se pierde.
5. Interruptor manual para activar el modo sin IA.
6. Modo sin IA: QR → SEFAZ igual; foto → ML Kit + reglas para separar descripción, cantidad y precio; categoría → 1) `product_catalog`, 2) `category_rule` por palabra clave, 3) el usuario elige.
7. Íconos de origen por ticket y por producto: IA (destellos), App (celular), Usuario (lápiz).

### RF-06 Gasto manual

Pantalla "Novo gasto" con: Descripción (obligatorio), Monto en R$ (obligatorio), Fecha (obligatorio, hoy por defecto), Categoría (obligatorio), Forma de pago (opcional), Nota (opcional). Se guarda como `receipt` con `source = MANUAL` y una sola línea en `receipt_item`.

### RF-07 Categorías

1. Solo ADMIN crea, renombra, desactiva o fusiona.
2. Con compras asociadas no se borra: se desactiva.
3. Fusionar: mueve los productos a la categoría destino y desactiva la origen.
4. Subcategorías con `parent_id`.
5. Categoría reservada `Sem categoria`.
6. Datos iniciales: ver sección 7.

### RF-08 Bloqueo de la app

1. La app se bloquea al cerrarse o pasar a segundo plano.
2. Desbloqueo con huella o rostro (`local_auth`), con respaldo del PIN/patrón del sistema.
3. PIN propio de la app: fuera del MVP (opcional, posterior).

### RF-09 Gráficas

| Vista | Gráfica | Filtro |
| --- | --- | --- |
| Gasto por categoría | Barras horizontales, de mayor a menor | Mes o rango de fechas |
| Evolución mensual | Línea por mes (total o por categoría) | Últimos 6 o 12 meses |
| Detalle de categoría | Lista de productos con total | Categoría + periodo |

Las sumas se hacen con SQL en SQLite (consultas reactivas de drift). Colores tomados del tema activo (claro/oscuro).

### RF-10 Sincronización entre los dos celulares

1. **Emparejar una vez:** "Vincular celular" muestra un QR con id del dispositivo + secreto aleatorio de 32 bytes; el otro lo escanea. Ambos guardan el secreto en `flutter_secure_storage`.
2. **Descubrir:** anunciar y buscar el servicio `_financas._tcp` con `bonsoir`. Ignorar equipos no emparejados.
3. **Conectar:** servidor HTTP local (`dart:io`). Mensajes cifrados y autenticados con AES-GCM, clave derivada del secreto con HKDF (`cryptography`).
4. **Intercambiar:** enviar filas con `updated_at` mayor que el último HLC recibido por el otro (`sync_peer`).
5. **Fusionar** dentro de una transacción:

| Situación | Regla |
| --- | --- |
| Registro nuevo en un solo celular | Se copia |
| Mismo ticket en los dos | Se detecta por `access_key`; queda uno |
| Mismo registro editado en los dos | Gana el HLC más reciente |
| Registro borrado | Viaja `deleted = 1` |
| Categoría renombrada en los dos | Gana el HLC más reciente |

6. **Cuándo:** solo con el botón "Sincronizar agora" y **con permiso explícito en los dos celulares** (T-29). **No hay sincronización automática al abrir la app** (se elimina el `runAuto` aprobado en T-17/D-67). Quien inicia confirma «Sincronizar com {celular}?»; el otro debe aceptar «{celular} quer sincronizar os gastos. Permitir?»; sin ese «Permitir» en ambos **no se envía ningún gasto, total ni cantidad**. El celular sigue siendo **alcanzable** al abrir (se conserva el servidor y el anuncio mDNS de `SyncPresence`) solo para poder *recibir* esa solicitud. Segundo plano: fuera del MVP.
7. Si el router aísla a los clientes (redes de invitados), los celulares no se ven: mostrar un mensaje claro.

### RF-11 Copia de seguridad

Botón para exportar la base cifrada a un archivo que el usuario guarda donde quiera.

## 5. Modelo de datos (SQLite)

Todas las tablas de datos llevan además: `id` (UUID), `updated_at` (HLC), `updated_by` (id de dispositivo), `deleted` (0/1). Montos en centavos (`int`). Nombres de tablas, columnas y valores en inglés (D-22); los textos que ve el usuario y los nombres de categorías siguen en pt_BR.

| Tabla | Columnas principales |
| --- | --- |
| `user` | id, name, role (`ADMIN` / `MEMBER`), device_id |
| `category` | id, name, parent_id, active |
| `receipt` | id, user_id, source (`QR` / `PHOTO` / `MANUAL`), extraction_source (`SEFAZ` / `AI` / `APP_OCR` / `MANUAL`), merchant, cnpj, access_key (única), issued_at, payment_method, total_cents, note (opcional; añadida en el esquema v2 para la nota del gasto manual, RF-06) |
| `receipt_item` | id, receipt_id, code, description, quantity, unit, unit_price_cents, total_price_cents, category_id, ai_suggested_category, category_source (`AI` / `APP` / `USER`) |
| `product_catalog` | id, cnpj, code, category_id |
| `category_rule` | id, keyword, category_id |
| `ai_usage` | id, date, device_id, input_tokens, output_tokens |
| `sync_peer` | device_id, name, last_hlc_sent, last_hlc_received |

Equivalencias con los nombres en español usados en el documento de diseño: usuario → user, categoria → category, ticket → receipt, producto_ticket → receipt_item, producto_catalogo → product_catalog, regla_categoria → category_rule, consumo_ia → ai_usage, par_sincronizacion → sync_peer, chave_acesso → access_key.

## 6. Esquema de respuesta de la IA

Referencia en JSON Schema. En Firebase AI Logic se construye con `Schema.*`; los campos `description` son solo documentación (Firebase los ignora).

```json
{
  "type": "object",
  "properties": {
    "merchant": {"type": "string"},
    "cnpj": {"type": "string"},
    "access_key": {"type": "string", "description": "44 dígitos sin espacios; vacío si no se lee"},
    "issued_at": {"type": "string", "description": "YYYY-MM-DDTHH:MM:SS; en el ticket viene como dd/mm/aaaa"},
    "currency": {"type": "string"},
    "payment_method": {"type": "string"},
    "total": {"type": "number"},
    "items": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "code": {"type": "string"},
          "description": {"type": "string"},
          "quantity": {"type": "number"},
          "unit": {"type": "string", "enum": ["UN", "KG", "L", "OTHER"]},
          "unit_price": {"type": "number"},
          "total_price": {"type": "number"},
          "category": {"type": "string", "enum": ["<categorías hoja activas, generadas en cada llamada>", "Sem categoria"]},
          "suggested_new_category": {"type": "string", "description": "Solo si category es Sem categoria; vacío en otro caso"}
        },
        "required": ["code", "description", "quantity", "unit", "unit_price", "total_price", "category", "suggested_new_category"],
        "additionalProperties": false
      }
    }
  },
  "required": ["merchant", "cnpj", "access_key", "issued_at", "currency", "payment_method", "total", "items"],
  "additionalProperties": false
}
```

Los nombres de categorías dentro de `category` (por ejemplo "Comida", "Sem categoria") van en pt_BR: son datos, no código.

Los montos del esquema (`total`, `unit_price`, `total_price`) llegan como `number` en reales y se convierten a **centavos enteros con `round()`** (D-55). La fecha `issued_at` sin zona recibe el offset **`-03:00`** (D-55). `suggested_new_category` es **nullable** (D-55/D-49).

## 7. Categorías iniciales

Ortografía en portugués **confirmada por Ernes** el 19/12/2026 (P-01 resuelta; las marcadas con * fueron corregidas por Claude). Sembradas en T-05 con UUIDs fijos (D-39).

| # | Categoría | Subcategorías |
| --- | --- | --- |
| 1 | Gastos fixos | 1.1 Aluguel*, 1.2 Academia, 1.3 Internet* |
| 2 | Variáveis* | 2.1 Energia, 2.2 Água, 2.3 Transporte* |
| 3 | Supermercado* | 3.1 Comida, 3.2 Limpeza*, 3.3 Proteína, 3.4 Bebidas |
| 4 | Farmácia | — |
| 5 | Livraria | — |
| 6 | Papelaria | — |
| 7 | Comida fora | — |
| 8 | Casa (Hogar) | — |
| 9 | Cabelo* | — |
| 10 | Corpo | — |
| 11 | Entretenimento | — |
| — | Sem categoria | Reservada |

## 8. Datos de prueba: ticket real

Supermercado Shibata Jacarei Ltda · CNPJ 50.472.851/0001-05 · Jacareí, SP · NFC-e · emisión 11/12/2026 09:17:46 · Cartão de Débito.

| # | Descripción | Código (SEFAZ) | Cantidad | Unidad | Unitario | Total | Categoría esperada |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 01 | L.ROUPA OMO L PERF 3l | 7891150020689 | 1 | UN | 42,99 | 42,99 | Limpeza |
| 02 | MANT DAVACA C/SAL 200g | 7897318507016 | 1 | UN | 10,99 | 10,99 | Comida |
| 03 | CAFE MELITTA TRAD 500g | 7891021005043 | 1 | UN | 23,90 | 23,90 | Comida |
| 04 | TOMATE ITALIANO kg | 354 | 0,996 | KG | 19,99 | 19,91 | Comida |
| 05 | ALFACE CRESPA und. | 284 | 1 | UN | 4,29 | 4,29 | Comida |
| 06 | MAMAO FORMOSA kg | 116 | 0,952 | KG | 8,99 | 8,56 | Comida |
| 07 | BANANA NANICA kg | 239 | 1,378 | KG | 6,99 | 9,63 | Comida |

Total: R$ 120,27 (7 ítems). Nota: los códigos impresos en el papel difieren de los de la SEFAZ (ej. tomate 02035400000000 en papel). Las fotos originales del ticket y de la consulta SEFAZ las tiene Ernes; pedírselas si una tarea las necesita.

## 9. Tareas del MVP

Cada tarea sigue el flujo de `CLAUDE.md`. Orden recomendado; no empezar una tarea sin la confirmación de Ernes.

| ID | Tarea | Módulo | Depende de | Criterios de aceptación |
| --- | --- | --- | --- | --- |
| T-01 | Crear el proyecto Flutter (Android) con la estructura de monolito modular, Forui con tema claro/oscuro según el sistema y localización pt_BR | app, core/ui, core/l10n | — | Compila y abre una pantalla vacía en Android; carpetas según `CLAUDE.md`; tema cambia con el modo del sistema; Riverpod y go_router configurados; código en inglés; inyección de dependencias preguntada (P-05) y registrada en memory.md |
| T-02 | Base de datos: drift + cifrado (SQLite3MultipleCiphers), clave generada y guardada en secure storage, tablas de la sección 5, migración inicial | core/database, core/security | T-01 | La base no se abre sin la clave; pruebas de creación de tablas y columnas comunes |
| T-03 | Utilidades comunes: HLC, UUID, dinero en centavos y formato R$, fechas BR | core/sync, core/money | T-01 | Pruebas: 120,27 ↔ 12027; "R$ 1.234,56"; HLC nunca retrocede y avanza al recibir uno mayor |
| T-04 | Bloqueo de la app con `local_auth` | app_lock | T-01 | Se bloquea al pasar a segundo plano; desbloquea con huella o PIN del sistema |
| T-05 | Categorías: datos iniciales (sección 7, tras confirmar ortografía), crear, renombrar, desactivar, fusionar; solo ADMIN | categories | T-02, T-03 | Pruebas de cada operación; una categoría con compras no se borra |
| T-06 | Gasto manual (RF-06) | manual_expenses | T-05 | Se guarda como receipt con source MANUAL y una línea; validaciones de campos obligatorios |
| T-07 | Lectura por QR: escanear y leer la consulta SEFAZ-SP (RF-01) | receipts | T-03 | Con el HTML del ticket de la sección 8 (fixture), extrae los 7 productos y el total exactos; si falla, devuelve un error controlado |
| T-08 | Firebase (plan Spark) + App Check (proveedor de depuración) + cliente de Gemini (RF-04) para categorizar una lista de productos (texto) | ai | T-05 | Sin clave de Gemini ni tokens de depuración en el código o el repositorio; App Check activo con un token registrado por celular; envía el esquema con las categorías hoja activas; valida la respuesta; maneja errores y cuota agotada; registra el uso en `ai_usage` |
| T-09 | Lectura por foto con Gemini (RF-04) | receipts, ai | T-08 | Reduce la imagen; devuelve el borrador con el esquema; prueba con respuesta simulada |
| T-10 | Revisión y guardado del ticket (RF-02, RF-03) | receipts | T-07, T-08 | Validaciones de RF-02; flujo de Sem categoria; guarda en product_catalog; access_key no se duplica |
| T-11 | Cuota gratuita de IA y modo sin IA (RF-05) | ai, receipts | T-10 | Indicador; umbrales; cambio automático y manual; ML Kit + catálogo + reglas; íconos de origen. Requiere confirmar el límite diario (P-02) |
| T-12 | Gráficas (RF-09) | reports | T-10, T-06 | Las tres vistas; totales coinciden con la base; claro/oscuro |
| T-13 | Sincronización: emparejamiento por QR (RF-10.1) | sync | T-02, T-03 | El secreto queda en secure storage en ambos celulares |
| T-14 | Sincronización: descubrimiento y canal cifrado (RF-10.2–3) | sync | T-13 | Los dos celulares se encuentran en la misma wifi; un equipo no emparejado es ignorado |
| T-15 | Sincronización: intercambio incremental y fusión (RF-10.4–7) | sync | T-14 | Pruebas de cada regla de fusión; transacción completa o nada |
| T-16 | Exportar copia de seguridad (RF-11) | settings | T-02 | Se genera el archivo cifrado y se puede compartir |
| T-17 | Configuración: modo sin IA, ver uso de la cuota, vincular celular | settings | T-11, T-13 | El secreto de emparejamiento queda en secure storage y nunca se muestra |
| T-18 | Build del APK e instalación en los dos celulares | app | todas | APK firmado instalado y probado en ambos |
| T-19 | Ícono propio de Monatiza ("Banana y berenjena") — retoma lo que D-68 dejó como tarea futura | app | T-18 | `flutter_launcher_icons` 0.14.4 (solo `dev_dependencies`) genera el ícono desde `assets/icon/` sin cambiar los valores del yaml; la monita se ve **completa, sin cortes**, en los dos celulares; APK release firmado con el mismo keystore e instalado **encima** de la app (sin desinstalar, conserva datos locales) |
| T-20 | Rediseño visual de Monatiza (tema de marca claro/oscuro + barra inferior de 3 vistas). **Solo interfaz** — no toca reglas de negocio, base de datos, sincronización, IA ni lectura de tickets. Espec: [doc/diseno/rediseno.md](diseno/rediseno.md) (referencias `vistas_claro.png`/`vistas_escuro.png`) | app, core/ui, reports, settings | T-12, T-17, T-19 | (1) En inicio aparece la monita completa, sin cortes, en lugar de "Monatiza", en claro y oscuro. (2) La barra inferior cambia entre las tres vistas y no aparece en las demás pantallas; el botón atrás de Android y el bloqueo siguen funcionando. (3) Todo lo que hoy se hace desde las tres vistas se sigue pudiendo hacer. (4) El total del mes en inicio coincide con el de Relatórios para el mismo mes (reusa la consulta de Relatórios) y se actualiza al guardar un gasto. (5) En Relatórios las pestañas ocupan una sola línea, el mes se lee "dezembro de 2026" y hay una vista para el período sin gastos. (6) Ningún color escrito a mano en las pantallas: todos salen del tema. (7) Zonas táctiles ≥ 48×48 y botones solo-ícono con etiqueta de accesibilidad. (8) Nada se corta ni se desborda a 360 de ancho ni con la letra del sistema al 130 %. (9) Pruebas de widget de las tres vistas y de la barra inferior; `flutter analyze` y `flutter test` pasan. **(Corrección plegada en T-20, obs. 8 de Ernes):** la barra inferior no corta los nombres y respeta el espacio del sistema (**edge-to-edge**, sin margen fijo), con una prueba con la barra de Android simulada |
| T-21 | Pantalla de desbloqueo con la monita (coherencia de marca con el rediseño) | app_lock, core/ui | T-20 | La pantalla de bloqueo muestra la **monita** (misma imagen y reglas de color de `rediseno.md`, claro/oscuro) en vez del texto "Monatiza"; los textos del **diálogo biométrico** del sistema van en **pt_BR** vía `AndroidAuthMessages` de `local_auth` (textos propuestos por Claude y confirmados por Ernes); si hace falta, se declara `local_auth_android` en `pubspec.yaml` **solo** para esos textos (autorizado por Ernes); el botón "Desbloquear" y el flujo de T-04 siguen igual; prueba de widget |
| T-22 | IA: poder guardar el ticket (corrige "Data inválida") + fecha visible y editable en la revisión | receipts, ai | T-20 | Normaliza de forma robusta `issued_at` de la IA (acepta solo-fecha y formatos comunes); si **no** se puede interpretar queda **vacía** y **nunca** se pone la de hoy sin avisar; fecha **ambigua** → `dd/mm/aaaa`, fecha **imposible** (31/02) → vacía, fecha **futura** → **bloquea** (la fecha del ticket debe ser **hoy o anterior**); la **fecha se muestra y se edita** en la revisión (selector, como Novo gasto): si no se edita conserva la **hora del ticket**, si se edita solo el día conserva esa hora (o medianoche local si no había); con fecha válida se puede **Salvar**; pruebas del parser (varios formatos → ISO; ambigua; imposible→vacía; futura) y de la pantalla, **incluido el flujo completo** (IA solo con fecha → revisión → guardar sin error) |
| T-23 | Categorías reactivas: lista de gestión y desplegable de la revisión reflejan altas al instante | categories, receipts | T-20 | Al crear/renombrar/desactivar una categoría, la **lista de gestión** y el **desplegable de categoría** de la revisión del ticket se actualizan **solos, sin botón**; prueba de que una categoría nueva aparece sin reiniciar |
| T-24 | OCR sin IA: leer **todos** los productos de la foto | receipts | T-20 | El parser de ML Kit (modo sin IA) extrae **todas** las líneas de producto de un ticket con varios (no solo la primera); **antes** se muestra a Ernes el **texto crudo que devuelve ML Kit** con un ticket real para ajustar el parser; si la lectura parece **incompleta**, se **avisa antes de guardar**; pruebas con el texto real como fixture |
| T-25 | Revisión del ticket: editar nombre/descripción del producto (y mostrar su código) | receipts | T-23, `dedup.md` | Permite **editar el nombre/descripción** de cada ítem antes de salvar (OCR que no lo detecta o ticket sin nombre, p. ej. Voucher POS/TEF); **muestra el código del producto** según lo decidido en `dedup.md` (puede estar ausente → mostrar vacío, no "null"); agrega la columna **`receipt_item.line_number`** (migración **v2→v3**, `ADD COLUMN … NULL` sin backfill, con **test de conservación de datos**; la columna viaja en la sincronización). **Sincronización entre versiones de esquema:** si difieren, **no se intercambian datos** y se muestra «Atualize o app nos dois celulares»; se implementa **subiendo la versión de protocolo del handshake** (hoy `1`) a `2`: la **v2 ya instalada** rechaza sola el handshake de v3 (su chequeo `v != 1`, con mensaje genérico, no se puede cambiar) y **v3 detecta** al peer con protocolo anterior y muestra el mensaje amable (ver `dedup.md`/D-75). Pruebas de la edición y el guardado |
| T-26 | Sincronización entre celulares: diagnóstico y arreglo en dispositivo | sync, app | T-20 | Vincular y sincronizar funcionan **entre los dos celulares reales**: tras vincular, el peer aparece en **"Celulares vinculados"** (lista **reactiva**), se descubren en la misma wifi y completan el handshake/intercambio; se corrige lo que lo impide; **causa abierta**: se prueba **cada etapa con logcat de ambos** (anuncio mDNS, descubrimiento, resolución de IP/puerto, conexión TCP, handshake); se declara **`INTERNET` en el manifiesto `main`** y se verifica en el manifiesto final del APK release; **no** se declara `ACCESS_LOCAL_NETWORK` ni se sube el targetSdk a 37 en esta tarea; el arreglo muestra el vínculo **desde el principio** (p. ej. "Vinculado, ainda não sincronizado") y el mensaje de éxito no sugiere que ya sincronizó; depuración **en vivo**, **sin exponer secretos**; se registra la causa raíz y el arreglo |
| T-27 | Lector de QR: soportar NFC-e de otras tiendas de SP (hoy solo funciona con el Shibata) | receipts | T-24 | **Bug de runtime:** el lector de QR solo lee tickets del Shibata; falla con una farmacia y otra tienda de SP que usan **el mismo host y ruta**. **Fase 1 — diagnóstico (sin cambiar la lógica):** diagnóstico temporal por etapas (B URL, C descarga, D parseo) que muestra y **copia** —enmascarado (9=dígito, A=letra), **sin** comercio/productos/clave/CPF/URL completa— host, ruta, versión del QR y nº de parámetros de `p`; código HTTP, nº de redirecciones, host final, Content-Type/charset, tamaño y **tipo** de excepción; selectores hallados, nº de líneas y cuáles fallaron con su campo y la forma del valor; si no hay productos, si parece captcha / nota indisponível / página desconocida; APK release firmado para probar los dos tickets. **Fase 2 — corrección (solo SP, tras ver el diagnóstico):** lista de **hosts oficiales por estado separada del parser** (hoy solo SP, `www.nfce.fazenda.sp.gov.br`, rutas `/qrcode` y `/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx`); **validar el host oficial antes de descargar y en cada redirección**; aceptar http/https, ruta sin distinguir mayúsculas, `|` o `%7C`; interpretar `p` v2/v3 normal/contingência (3/5/8 parámetros); **consultar la URL original sin alterar sus parámetros** (si viene http, consultar por https sin cambiar lo demás); usar el **charset** que indique la respuesta (UTF-8 y latin1); una **línea no legible no se descarta en silencio** → va a la revisión marcada, sin inventar valores, y se compara la suma con el total; **mensajes distintos** para QR inválido / estado aún no soportado / SEFAZ sin respuesta / nota no disponible / página no reconocida, ofreciendo la **foto** en los fallos; pruebas de las dos rutas × cuatro variantes de `p` + host falso rechazado, HTML anonimizado de otras tiendas de SP, y el **Shibata sigue funcionando** |
| T-28 | Clave de acceso: validar el dígito verificador, aceptar claves alfanuméricas y avisar posibles duplicados sin clave fiscal | receipts, sync | T-25, `dedup.md` | **Orden: después de T-25 y antes de T-26.** Según `dedup.md` (D-75). **Validar el DV** de la `access_key` (módulo 11, valor ASCII−48) y **aceptar claves alfanuméricas** (NT 2025.001, patrón `[0-9]{6}[A-Z0-9]{12}[0-9]{26}`); **leer antes el PDF oficial** (moc.sped.fazenda.pr.gov.br y nfe.fazenda.gov.br) y validar contra ejemplos reales. **Corregir `_parseAccessKey`** (hoy hace `_digits` y borraría las letras). Si el DV no valida → dejar **corregir la clave o re-escanear el QR**; si no se corrige, guardar `access_key = NULL`, avisar y deduplicar **sin clave**. **Aviso de posible duplicado sin clave fiscal** (criterios 3, 4, 9): coinciden **comercio** (CNPJ si ambos lo tienen, normalizado sin puntuación pero conservando letras; si no, nombre normalizado), **total** exacto y **fecha/hora cercana** (**15 min** si ambos tienen hora real; **por día** si falta la hora en alguno); en **voucher + NFC-e**, avisar aunque el nombre difiera si coinciden total y hora; **no fusionar solo**: avisa y decide Ernes. **No** usar NSU ni últimos 4 dígitos. **D7 — al fusionar la misma nota (sync), el ganador conserva las categorías elegidas a mano del descartado:** solo ítems con `category_source = USER` (si ambos, gana el HLC más reciente); emparejar por `line_number` si es fiable en los dos y los datos coinciden, si no por código + cantidad + total con **una única** coincidencia, y **en duda no trasladar y avisar**; **no** sumar ni copiar ítems; resultado **igual en ambos celulares** sin importar el orden y **al repetir** el sync. Pruebas de DV (válido/inválido, numérico y alfanumérico), del aviso en cada caso y de D7 (determinismo e idempotencia) |
| T-29 | **Sincronizar solo con permiso en los dos celulares (RF-10.6; reemplaza el auto-sync al abrir de T-17/D-67).** **Problema:** hoy basta abrir la app en ambos para que `runAuto` sincronice sin aviso, y el usuario pierde la noción de los gastos que tenía hasta ese momento. **Comportamiento:** (1) **se elimina el auto-sync al abrir** (`runAuto` en `app.dart`): queda solo el botón «Sincronizar agora»; **se conserva** `SyncPresence` al abrir (servidor HTTP + anuncio mDNS) solo para poder *recibir* una solicitud. (2) Quien inicia confirma «**Sincronizar com {celular}?**» [Cancelar] [Sincronizar]. (3) El otro recibe «**{celular} quer sincronizar os gastos. Permitir?**» [Recusar] [Permitir]. (4) Quien inicia ve «**Aguardando permissão…**» y puede **cancelar**. (5) Si el otro rechaza, quien inicia cancela, pasan **60 s** sin respuesta o se corta la conexión: **no cambia nada en ninguno** y se avisa el **motivo**. (6) **Se pregunta siempre, sin opción de recordar.** **Reglas:** la solicitud aparece **solo tras un handshake válido** (un celular no vinculado nunca la muestra); **no se envía ningún gasto, total ni cantidad antes de «Permitir»**; el permiso lo exige **también el celular que recibe** (servidor), no solo la pantalla de quien inicia, y vale para **una sola** sincronización; la espera de **60 s es aparte** del límite de **20 s** para conectar; si **ambos** tocan «Sincronizar» a la vez, los dos ya aceptaron → **una sola** sincronización sin otra pregunta (desempate por device id, T-26); la solicitud **no borra** lo que se esté cargando en otra pantalla ni se muestra con la **app bloqueada**; si un celular tiene una **versión anterior** de la app, **no sincronizar** y pedir actualizar los dos (se sube la versión del handshake → `SyncPeerOutdated`, D-75). **Resumen al terminar (en cada celular):** gastos **recibidos, modificados y borrados** con «**Ver detalhes**»; **total del mes antes y después** (e indicar si hubo cambios en **otros meses**); aviso de **categorías que no se pudieron conservar** (Inc 3 de T-28) en los **dos** celulares; si no hubo cambios: «**Tudo já estava atualizado**». **Pruebas:** permitir, rechazar, cancelar, 60 s sin respuesta, corte durante la espera, ambos a la vez, celular no vinculado, versión anterior, y **abrir la app en ambos sin que se sincronice nada**. **Enfoque propuesto (a confirmar con Ernes; ver dudas en estado.md):** el permiso va como **paso nuevo entre handshake y exchange** (tras el handshake ya hay un peer válido y aún **no** viajó ninguna fila; el exchange solo ocurre tras «Permitir» en ambos); se sube la versión del handshake a **3**; sin paquetes nuevos (HTTP + diálogo Forui + `Completer`/provider de Riverpod para el puente servidor↔UI). | sync, app, settings, core/l10n | T-15, T-17, T-26 | No hay auto-sync al abrir (abrir ambos no sincroniza nada); «Sincronizar agora» pide confirmación en quien inicia y permiso en el que recibe; sin «Permitir» en ambos no viaja ningún gasto/total/cantidad; rechazo/cancelación/60 s/corte dejan **todo intacto** y avisan el motivo; ambos a la vez = una sola sincronización; peer no vinculado nunca ve la solicitud; versión anterior → no sincroniza y pide actualizar; la solicitud no se muestra con la app bloqueada ni borra lo que se esté cargando; resumen por celular (recibidos/modificados/borrados + «Ver detalhes», total del mes antes/después, aviso de otros meses, categorías no conservadas, o «Tudo já estava atualizado»); pruebas de los 9 casos | 
| T-30 | **Respaldo portable con contraseña + restauración (RF-11, amplía T-16).** **Orden: después de T-29 («sincronizar solo con permiso»).** Hoy T-16 solo copia la base cifrada con la clave de este celular (no derivada de contraseña), así que no se puede abrir en otro aparato (D-66). **Exportar:** re-cifrar la copia con una clave derivada de una **contraseña elegida por el usuario** mediante **Argon2id** con los mínimos de OWASP o más (**19 MiB de memoria, 2 iteraciones, paralelismo 1**), **salt aleatorio en cada copia** y los **parámetros (salt, memoria, iteraciones, paralelismo, versión) guardados en el propio archivo**; pedir la contraseña **dos veces** y avisar que **si se olvida la copia no se puede abrir**; **nunca** guardar ni registrar la contraseña en logs ni en el repositorio. **Restaurar:** validar **archivo, contraseña y versión de esquema/protocolo ANTES de tocar los datos actuales**; mostrar **fecha de la copia y cantidad de gastos** y pedir **confirmación**; si algo falla (archivo inválido, contraseña incorrecta, versión incompatible) los **datos actuales quedan intactos**. **Identidad tras restaurar:** el celular restaurado **no reutiliza el device id** anterior (genera uno nuevo) y **reinicia las marcas de sincronización y los vínculos** (`sync_peer`), para que el otro celular lo trate como **peer nuevo** (pull completo con `since = null`) y el filtro anti-eco (`updated_by != peerId`) no deje afuera los gastos creados en él; las filas restauradas conservan su `updated_by`/HLC originales. **Requiere autorizar un paquete de Argon2id** (no está en el Stack; se confirma al implementar). **Prueba completa:** exportar, **restaurar en una instalación limpia** y comparar **tickets, ítems, categorías y totales**. | settings, core/database, core/security, sync | T-16, T-29, T-02 | Exporta una copia protegida con contraseña (Argon2id, salt y parámetros en el archivo); al restaurar valida archivo, contraseña y versión antes de tocar nada, muestra fecha y nº de gastos y pide confirmación; un fallo deja los datos actuales intactos; el celular restaurado usa device id nuevo y marcas de sync reiniciadas; prueba de exportar→restaurar en instalación limpia comparando tickets, ítems, categorías y totales |

**Tarea futura — QR de otros estados.** Extender el lector a NFC-e de estados distintos de SP. **No** se agrega ningún estado sin su **host oficial** y un **ticket real** para probar. La lista de hosts oficiales por estado (creada en T-27, separada del parser) es el punto de extensión.

**Análisis previo (sin código) — Deduplicación y código de producto → `doc/diseno/dedup.md` (HECHO y aprobado, 28/12/2026, ver D-75).** Documento de análisis que precede a T-25, con los 9 criterios de D-72 verificados en el código. De él salieron: la columna **`receipt_item.line_number`** (se agrega en **T-25**, migración v2→v3) y la **tarea T-28** (validar DV, claves alfanuméricas y aviso de duplicados sin clave fiscal). Decisiones D1–D6 registradas en D-75. No agrega paquetes. **Nota de T-26 (requisito futuro):** `ACCESS_LOCAL_NETWORK` no se declara con targetSdk 36 (el acceso a la red local se concede implícitamente con `INTERNET`, doc oficial); solo haría falta al subir el targetSdk que lo exige.

## 10. Fuera del MVP

Presupuestos y alertas de gasto, metas de ahorro, ingresos, búsqueda en lenguaje natural, importar extractos bancarios, gasto recurrente mensual, PIN propio de la app, sincronización en segundo plano.

**Respaldo portable con contraseña + restauración → registrado como tarea T-30 (30/12/2026).** Antes era "tarea futura": T-16 solo exporta la base cifrada tal cual, que únicamente se abre con la clave de este celular (no derivada de contraseña), así que **no es restaurable si se pierde el aparato** (D-66). Ernes aprobó convertirlo en tarea (opción contraseña + Argon2id); ver **T-30** en la sección 9, que va **después de T-29** («sincronizar solo con permiso»).

Servidor propio (Spring Boot + PostgreSQL): fuera del MVP, como pendiente futuro y solo si se decidiera usar un servidor externo (D-25). Para facilitar esa posible migración, el acceso a datos siempre pasa por interfaces de repositorio en `domain/`, con la implementación concreta en `data/`. No agrega tareas al MVP.
