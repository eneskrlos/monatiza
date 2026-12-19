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

## Convenciones

- Dinero en centavos (`int`). IDs UUID. Columnas comunes de sincronización: `id`, `updated_at` (HLC), `updated_by`, `deleted`.
- Tablas, columnas y valores enum en inglés (ver `plan.md` §5 y §6). Nombres de categorías y textos de la interfaz en pt_BR.
- Código en inglés; interfaz en pt_BR; documentación y conversación con Ernes en español.
- Los tokens de depuración de App Check nunca van al código, al repositorio ni a los logs.
- No se guardan datos de tarjeta, nombre del operador ni número de autorización del ticket.

## Pendientes (no implementar sin respuesta de Ernes)

| ID | Pregunta | Afecta a |
| --- | --- | --- |
| P-01 | Confirmar la ortografía propuesta de las categorías (Aluguel, Internet, Variáveis, Transporte, Supermercado, Limpeza, Cabelo) | T-05 |
| P-02 | Límite diario de pedidos del plan gratuito para el modelo elegido (confirmar en AI Studio) | T-11 |
| P-03 | ¿Ambos ven todos los gastos del hogar, o cada uno solo los suyos? (la sincronización está diseñada para que ambos vean todo) | T-15, T-12 |
| P-04 | ¿Se guarda la foto del ticket en el celular como comprobante? (ocupa espacio y habría que sincronizarla) | T-09, T-15 |
| P-05 | Inyección de dependencias: ¿se resuelve con los providers de Riverpod o con otro mecanismo? | T-01 |
| P-07 | Prompt de sistema definitivo para el modelo de IA (hay un borrador en `plan.md` RF-04) | T-08, T-09 |
| P-09 | Modelo de Gemini: Gemini 3.5 Flash-Lite o Gemini 2.5 Flash-Lite (ambos con plan gratuito y entrada de imagen); confirmar el identificador en la documentación de Firebase AI Logic | T-08, T-09 |

## Glosario

- **NFC-e:** Nota Fiscal de Consumidor Eletrônica, el cupón fiscal brasileño; trae QR y clave de acceso de 44 dígitos.
- **SEFAZ:** Secretaría de Hacienda del estado; su portal muestra la NFC-e al escanear el QR.
- **HLC:** reloj lógico híbrido; hora del celular + contador, nunca retrocede. Decide qué cambio es más reciente al sincronizar.
- **Modo sin IA:** la app procesa los tickets sin llamar a la IA (SEFAZ, ML Kit, catálogo y reglas).
