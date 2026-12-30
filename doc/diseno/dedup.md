# Deduplicación y código de producto — análisis previo a T-25

> Documento de **análisis**. No trae código, migraciones ni paquetes nuevos.
> Precede a T-25 y recoge los criterios confirmados en **D-72**. Al final hay
> **decisiones para Ernes** (con opciones y recomendación). Las referencias a
> `archivo:línea` apuntan al estado del código al 28/12/2026 (esquema v2).

## 1. Propósito

Definir, antes de escribir código, **cuándo dos registros son la misma compra**
(o el mismo ítem) y qué hace la app en cada caso: fusionar, avisar y dejar
decidir, o no hacer nada. Y aclarar el papel del **código de producto**
(`receipt_item.code`): cuándo existe, cuándo no, y qué no se guarda nunca.

Hay dos momentos donde aparece la deduplicación:

- **Al guardar** un ticket en el propio celular (QR, foto o Novo gasto).
- **Al sincronizar** con el otro celular (la misma compra escaneada en los dos).

## 2. Los 9 criterios de D-72 y su estado en el código

| # | Criterio (D-72) | Estado | Dónde |
|---|-----------------|--------|-------|
| 1a | NFC-e → `access_key` **única** | **Ya existe** | Columna `UNIQUE` en [tables.dart:81](../../lib/core/database/tables.dart#L81); rechazo al guardar en [receipt_repository_drift.dart:33-36](../../lib/modules/receipts/data/receipt_repository_drift.dart#L33-L36); dedup al sincronizar en [sync_merge.dart:77-124](../../lib/modules/sync/data/sync_merge.dart#L77-L124) |
| 1b | …**validando el dígito verificador** | **Hay que agregar (T-28)** | No existe ninguna validación de DV en `lib` (grep sin resultados). Además [sefaz_html_parser.dart:143-147](../../lib/modules/receipts/data/sefaz_html_parser.dart#L143-L147) reduce la clave a **solo dígitos**, lo que rompería una clave **alfanumérica** (ver §3) |
| 1c | Ítem = compra + **número de línea** | **Parcial** | `receipt_item` **no** tiene columna de número de línea ([tables.dart:93-128](../../lib/core/database/tables.dart#L93-L128)). Hoy la identidad es el **orden de inserción** de las filas. Propuesta en §4 |
| 2 | **No** descartar líneas por código ni por desc+cant+total | **Ya existe** | El parser conserva **todas** las filas de producto, sin colapsar iguales ([sefaz_html_parser.dart:85-130](../../lib/modules/receipts/data/sefaz_html_parser.dart#L85-L130)); desde T-27 incluso conserva líneas ilegibles marcadas. Ninguna lógica agrupa líneas idénticas |
| 3 | **Sin clave fiscal** → avisar si coinciden comercio+total+fecha/hora cercana, decide Ernes | **Hay que agregar (T-28)** | Al guardar solo se compara la `access_key` ([receipt_repository_drift.dart:34](../../lib/modules/receipts/data/receipt_repository_drift.dart#L34)). Un ticket sin clave (manual, o foto sin clave) **no** se compara con nada. Ver §7 |
| 4 | Avisar si un **voucher** y una **NFC-e** son la misma compra | **Hay que agregar (T-28)** | No existe. Ver §7 |
| 5 | **No** guardar NSU ni últimos 4 dígitos | **Ya existe (por diseño)** | El esquema no tiene columnas para NSU ni dígitos de tarjeta; el prompt de IA pide **descartar** "dígitos do cartão / número de autorização / CPF" ([ai_receipt_prompt.dart:18](../../lib/modules/ai/data/ai_receipt_prompt.dart#L18)) |
| 6 | **Novo gasto** con código **opcional** | **Ya existe** | El gasto manual no escribe `code` (queda NULL); la columna es nullable ([manual_expense_repository_drift.dart:66-80](../../lib/modules/manual_expenses/data/manual_expense_repository_drift.dart#L66-L80), [tables.dart:98-99](../../lib/core/database/tables.dart#L98-L99)) |
| 7 | **Dos celulares** que registran la misma compra y luego sincronizan | **Ya existe (depende de la sincronización)** | Regla determinista del superviviente en [sync_merge.dart](../../lib/modules/sync/data/sync_merge.dart). Ver §6. **Conservar categorías manuales del descartado** (D7, §6.1) **implementado en T-28 (Inc 3)** |
| 8 | Aclarar **dónde no se llena** `receipt_item.code` | — (análisis) | Ver §8 |
| 9 | Sin **hora real** (medianoche) → comparar **por día** | **Hay que agregar (T-28)** | Forma parte del aviso de §3/§7, que todavía no existe. Ver §7 |

## 3. La clave de acceso (`access_key`)

### 3.1 Formato

La NFC-e (modelo 65) tiene una **clave de acceso de 44 posiciones**. Hasta ahora
era **totalmente numérica**. Con la **NT Conjunta 2025.001** (CNPJ alfanumérico),
las 12 posiciones del CNPJ del emisor pueden contener **letras A–Z además de
dígitos**, por lo que el patrón general pasa a ser:

```
[0-9]{6} [A-Z0-9]{12} [0-9]{26}
└─UF+AAMM┘ └──CNPJ/CPF──┘ └modelo,série,número,tpEmis,código,DV┘
```

- **6** numéricos: UF (2) + AAMM (4).
- **12**: CNPJ/CPF del emisor — **puede ser alfanumérico**.
- **26** numéricos: modelo (2) + série (3) + número (9) + tipo de emisión (1) +
  código numérico (8) + **dígito verificador (1)**.

> ✅/⚠️ **Estado de verificación (actualizado en T-28, Inc 1).** El **módulo 11** y
> el valor `código ASCII − 48` quedaron **confirmados** y el algoritmo se
> **implementó y probó** contra cinco claves de ejemplo acordadas con Ernes
> (numéricas y alfanuméricas, con sus variantes de DV inválido). Un solo
> algoritmo sirve para ambos tipos de clave. Fuentes oficiales:
> - **Módulo 11 (DV):** <https://moc.sped.fazenda.pr.gov.br/NFe_NFCe/VisaoGeral.html>
>   y <http://moc.sped.fazenda.pr.gov.br/NFGAS/TabelasEInformacoes.html> (§4.1; NFGas,
>   misma regla que la NT Conjunta 2025.001).
> - **Valor `ASCII − 48` (conversión alfanumérica):** manual del DV del CNPJ
>   alfanumérico de la Receita Federal —
>   <https://www.gov.br/receitafederal/pt-br/centrais-de-conteudo/publicacoes/documentos-tecnicos/cnpj/manual-dv-cnpj.pdf>.
> - **NT 2025.001 (formato de la clave):** <https://www.nfe.fazenda.gov.br/PORTal/exibirArquivo.aspx?conteudo=5ZkvIZt10mQ%3D>
>   (no se pudo abrir automáticamente — certificado TLS en el portal NF-e).
>
> **Pendiente (único ítem abierto de T-28, cerrada el 30/12/2026):** **probar
> contra una clave alfanumérica real** (hasta ahora solo se validó contra claves
> de ejemplo acordadas con Ernes, numéricas y alfanuméricas) y confirmar la
> **fecha de obligatoriedad** del CNPJ alfanumérico (se menciona julio/2026). El
> código deja esta nota en
> [`access_key.dart`](../../lib/modules/receipts/domain/access_key.dart). Los
> tres incrementos de T-28 (Inc 1 DV + alfanuméricas + corregir/escanear; Inc 2
> aviso de duplicados sin clave fiscal; Inc 3 D7 fusión conserva categorías
> manuales) quedaron **implementados y probados por Ernes en los dos celulares**.

### 3.2 Dígito verificador (módulo 11, versión alfanumérica)

Según las fuentes secundarias (a confirmar, §3.1):

1. Cada carácter vale su **código ASCII menos 48**: así `0`–`9` valen `0`–`9` y
   `A`–`Z` valen `17`–`42`.
2. Sobre los **primeros 43** caracteres se aplican pesos **2, 3, …, 9** de
   **derecha a izquierda**, y el ciclo vuelve a empezar en 2.
3. Se suma todo, se calcula el **resto** de dividir entre 11:
   - resto **0 o 1** → DV = **0**;
   - en otro caso → DV = **11 − resto**.
4. El DV calculado debe coincidir con la **posición 44**.

### 3.3 Reglas de uso de la clave

- **Si el DV no valida** → la app **permite corregir la clave a mano o volver a
  escanear el QR**. Si no se corrige, se guarda `access_key = **NULL**`, se
  **avisa**, y el ticket se deduplica **sin clave fiscal** (§7). Nunca se usa una
  clave con DV inválido para deduplicar.
- Un **DV válido no garantiza** que la lectura sea correcta (una letra bien leída
  en lugar de otra puede dar otro DV válido): es una verificación de integridad,
  no de veracidad.
- **Sin clave** → el valor es **NULL**, nunca `""`. Al guardar se normaliza con
  `AccessKey.normalize` ([receipt_repository_drift.dart:33](../../lib/modules/receipts/data/receipt_repository_drift.dart#L33)), que devuelve NULL cuando no queda nada alfanumérico; la columna admite varios NULL por ser `UNIQUE` en SQLite.
- **Hallazgo (corregido en T-28, Inc 1):** `_parseAccessKey` hacía `_digits(raw)` y **borraba las letras** (habría guardado una clave mutilada con una clave alfanumérica). Ahora normaliza con `AccessKey.normalize` (quita separadores y pasa a mayúsculas, **conservando las letras**). El DV se valida en la pantalla de revisión; la normalización al guardar vive en el repositorio.
- **El CNPJ NO pierde las letras** (respuesta a la pregunta 1 de Ernes): a
  diferencia de la clave, [`_parseCnpj`](../../lib/modules/receipts/data/sefaz_html_parser.dart#L132-L141) usa `_clean` (no `_digits`), así que conserva el texto tal cual, **con** su puntuación (p. ej. `12.345.678/0001-99`) y cualquier letra. Por eso la comparación de comercio por CNPJ (§7, D2) debe **normalizarlo** quitando puntos/barra/guion pero **conservando las letras** (no reducir a dígitos). Esto también afecta al `product_catalog`, que casa por `cnpj` exacto: hoy depende de que la SEFAZ devuelva siempre el CNPJ con el mismo formato.

### 3.4 Clave única y borrado lógico (`deleted = 1`)

La columna `access_key` es `UNIQUE` para **todas** las filas, estén borradas o
no. Hoy esto **no da problemas** porque:

- Al **guardar**, el rechazo de duplicados mira solo los tickets **activos**
  (`deleted = false`, [receipt_repository_drift.dart:90-96](../../lib/modules/receipts/data/receipt_repository_drift.dart#L90-L96)).
- El **único** lugar que marca `deleted = 1` es la **fusión del sync**, y ahí
  **también pone `access_key = NULL`** ([sync_merge.dart:146-152](../../lib/modules/sync/data/sync_merge.dart#L146-L152)). Así el ticket borrado libera la clave.
- **No hay (todavía) una función de "borrar ticket" en la interfaz.**

El riesgo aparece **el día que se agregue borrar un ticket desde la app**: si ese
borrado dejara la `access_key` puesta, volver a escanear el mismo ticket
chocaría con el `UNIQUE` (el chequeo de "activos" lo deja pasar, pero el `INSERT`
falla a nivel de base).

**Regla (decidida, D4):** todo **borrado lógico** de un `receipt` debe poner
`access_key = NULL` (lo mismo que ya hace el sync, [sync_merge.dart:146-152](../../lib/modules/sync/data/sync_merge.dart#L146-L152)).
Como SQLite admite **varios NULL** en una columna `UNIQUE`, con esto el `UNIQUE`
actual **basta**: no hace falta un índice único parcial. Así re-registrar un
ticket borrado siempre funciona.

> **Invariante a mantener:** esta regla debe cumplirse en **cada** camino que
> borre un `receipt`. Hoy el único es el sync (ya la cumple) y **no hay borrado
> en la interfaz**. El futuro "borrar ticket" (si se agrega) tiene que vaciar la
> clave; si lo olvidara, re-escanear ese ticket chocaría con el `UNIQUE`. No veo
> ningún otro caso que esta regla no cubra; si aparece uno, lo traigo antes de
> implementarlo.

## 4. Propuesta: `receipt_item.line_number`

El criterio "ítem = compra + número de línea" necesita un número de línea
**explícito**. Hoy no existe: la identidad es el **orden de inserción**, que es
frágil (reordenar o quitar un ítem cambia a quién "apunta" cada posición).

Propuesta (análisis, sin implementar aquí):

- Nueva columna **`line_number`** (entero) en `receipt_item` = **posición
  original del ítem en el ticket** (1, 2, 3, …).
- **No se renumera** al quitar un ítem: si se borra la línea 2, las demás
  conservan 1, 3, 4, … El número identifica la línea original, no su orden actual.
- El **id del ítem sigue siendo UUID** (no cambia). `line_number` es un dato
  **dentro** del ticket, no una clave global.
- **Admite NULL** en los datos existentes. Para las filas ya guardadas **no se
  inventa** un orden: quedan en NULL (identidad "compra + línea" no aplicable
  retroactivamente; se siguen tratando por su UUID).
- Al escribir un ticket nuevo, se numera según el orden leído del ticket (QR/foto)
  o 1 para el gasto manual.

**Migración (decidida, D5):** **v2 → v3** (hoy `schemaVersion = 2`, [app_database.dart:30](../../lib/core/database/app_database.dart#L30)):
`ALTER TABLE receipt_item ADD COLUMN line_number INTEGER NULL`, **sin backfill**
(las filas viejas quedan NULL). `ADD COLUMN` nullable **conserva los datos
existentes**: no reescribe ni borra filas. Hay que **probarlo** con un test de
migración (abrir una base v2 con datos, migrar a v3, verificar que las filas
siguen intactas y que `line_number` queda NULL en las viejas), igual que el test
`v1 → v2` que ya existe para `receipt.note`.

**Sincronizar un celular en v2 y otro en v3 (D5).** `receipt_item` viaja en el
sync y el payload saliente se arma con `SELECT *` ([sync_payload.dart:19](../../lib/modules/sync/data/sync_payload.dart#L19)), e
`INSERT`/`UPDATE` usan **todas** las columnas del row recibido ([sync_merge.dart:162-178](../../lib/modules/sync/data/sync_merge.dart#L162-L178)). El handshake solo valida una **versión de protocolo** (`v = 1`, [handshake.dart:29](../../lib/modules/sync/data/handshake.dart#L29)), **no** la versión del esquema. Entonces:

- **v2 → v3 (el viejo le manda al nuevo):** funciona. El row no trae
  `line_number`; el celular v3 inserta sin esa columna y queda **NULL** (es
  nullable).
- **v3 → v2 (el nuevo le manda al viejo):** **rompe**. El row **sí** trae
  `line_number`; el celular v2 intenta `INSERT INTO receipt_item (…, line_number)`
  y su base **no tiene** esa columna → error "no such column" → como el merge es
  **todo-o-nada**, la transacción aborta y esa sincronización **falla** (no
  corrompe datos, pero no sincroniza).

**Decisión para T-25 (confirmada):** si las versiones de esquema difieren, los
celulares **no intercambian datos** y se muestra **«Atualize o app nos dois
celulares»**. La detección se apoya en la **versión de protocolo** del handshake
(`_version`, [handshake.dart:29](../../lib/modules/sync/data/handshake.dart#L29)), que hoy es `1` y que **v3 sube a `2`** porque cambió el
esquema sincronizado:

- **v2 recibiendo de v3:** v2 compara con igualdad exacta (`parsed['v'] != 1` →
  rechaza, [handshake.dart:171-172](../../lib/modules/sync/data/handshake.dart#L171-L172)), así que **rechaza** el handshake de v3 y **no** se
  intercambian datos. **La v2 ya instalada no se puede cambiar**, así que mostrará
  su error genérico de "versión no soportada", no el texto amable — pero lo
  importante (no mezclar datos incompatibles) **ya lo cumple sola**.
- **v3 recibiendo de v2:** v3 ve un peer con protocolo `1` (menor que el suyo) y
  **ahí** es donde se agrega el control: v3 **reconoce** que el otro está en una
  versión anterior, **no intercambia** y muestra «Atualize o app nos dois
  celulares».

Es decir: **subir la versión de protocolo** cuando cambia el esquema sirve de
doble llave — la v2 vieja rechaza por su cuenta (gracias a su chequeo de
igualdad ya existente) y la v3 nueva lo detecta y da el mensaje claro. La versión
de esquema de drift (2 vs 3) no viaja; el proxy es la versión de protocolo.

**Cuándo hacerla:** en **T-25**, que ya toca la revisión y los ítems (y muestra el
código del producto). Así la columna entra con ese trabajo en una sola migración.

## 5. No deduplicar líneas iguales (criterio 2)

Un ticket puede tener **dos líneas idénticas legítimas** (dos cafés iguales, dos
unidades cobradas por separado). Por eso **no** se descartan líneas por:

- tener el **mismo código** de producto, ni
- coincidir en **descripción + cantidad + total**.

Esto **ya se cumple**: el parser agrega una entrada por fila de producto y nunca
agrupa ([sefaz_html_parser.dart:85-130](../../lib/modules/receipts/data/sefaz_html_parser.dart#L85-L130)). El `line_number` de §4 refuerza esto: dos líneas iguales se distinguen por su número de línea.

## 6. Dos celulares, misma compra (criterio 7)

> **Respuesta a la pregunta 2 de Ernes (qué gana hoy y qué pasa con las
> categorías editadas a mano en el descartado):** gana el ticket de **mejor
> origen** (`SEFAZ > AI > APP_OCR > MANUAL`) y, a igualdad, el de **menor UUID**;
> el descartado se borra con sus ítems. Las categorías editadas a mano en el
> descartado **se conservan** (D7, §6.1, implementado en T-28 Inc 3): el ganador
> las adopta. Detalle abajo.

Cuando la misma NFC-e se escanea en los dos celulares, hay **dos filas `receipt`
con `id` (UUID) distinto pero la misma `access_key`**. Al sincronizar:

- **Sobrevive una sola**, elegida por un **orden total que ambos celulares
  calculan igual** ([sync_merge.dart:126-144](../../lib/modules/sync/data/sync_merge.dart#L126-L144)):
  1. mejor **origen de extracción**: `SEFAZ > AI > APP_OCR > MANUAL`;
  2. a igualdad de origen, **menor `id`** (UUID) gana.
- Como la regla no depende de **quién sincroniza primero**, los dos celulares
  **convergen** en el mismo superviviente.
- **No se mezclan ni se suman ítems.** El ticket perdedor se marca
  `deleted = 1` y se le borra la `access_key`; sus ítems **desaparecen de los
  reportes** porque estos ya excluyen los tickets borrados (D-62). El superviviente
  se queda con **sus propios** ítems.

### 6.1 Conservar las categorías elegidas a mano (D7)

Aunque no se fusionan ítems (§6), el ticket **ganador conserva las categorías
que el usuario eligió a mano** en el ticket descartado, para no perder ese
trabajo. Regla (debe dar el **mismo resultado en ambos celulares**, sin importar
el orden de sincronización, y ser **idempotente** al repetirla):

- Solo se traslada la categoría cuando el ítem del perdedor tiene
  `category_source = USER` (elección manual). Si **solo uno** de los dos ítems
  emparejados la tiene en USER, **gana esa**; si **ambos** la tienen en USER,
  gana la del **`updated_at` (HLC) más reciente**.
- **Emparejar** el ítem del perdedor con el del ganador:
  1. por **`line_number`** solo si es **confiable en los dos** (no NULL) **y** los
     datos del ítem coinciden (**código** —si ambos lo tienen—, **cantidad**,
     **total**); **no** se compara la descripción (se puede haber editado el
     nombre en T-25, y compararla bloquearía pares válidos). Si el `line_number`
     coincide pero los datos **no**, cae al respaldo;
  2. si no, por **código + cantidad + total**, y **solo** si la coincidencia es
     **única en AMBOS** tickets (no solo en el ganador); cada ítem se usa una
     vez; **códigos distintos nunca emparejan**; uno **con** código y otro **sin**
     tampoco;
  3. si queda **duda** (varios candidatos, o ninguno fiable), **no se traslada**
     la categoría y **se avisa a Ernes** (solo en pantalla, nunca en logs).
- **No** se copian ni se suman ítems: solo puede cambiar el `category_id` /
  `category_source` de un ítem **ya existente** del ganador (que pasa a `USER`).
- **HLC del cambio:** cuando la categoría cambia de verdad, el ítem del ganador
  recibe el **sucesor determinista del mayor** de los dos HLC (mismo tiempo y
  nodo, `counter + 1`; desborde → `physical + 1`, `counter 0`), y `updated_by`
  = el nodo de ese HLC mayor. Es estrictamente mayor que ambas entradas (gana en
  el siguiente sync), **idéntico en los dos celulares** (converge) y, como no se
  aplica si la categoría ya es la misma, **no se re-incrementa** al repetir.

> **Implementado en T-28 (Inc 3, 29/12/2026).** Lógica pura en
> [category_carry_over.dart](../../lib/modules/sync/domain/category_carry_over.dart)
> (`CategoryCarryOver`), aplicada en una **segunda pasada** del merge
> ([sync_merge.dart](../../lib/modules/sync/data/sync_merge.dart), tras procesar
> todas las tablas, dentro de la misma transacción). El aviso viaja hasta la
> pantalla de sync ([lost_category_warning.dart](../../lib/modules/sync/domain/lost_category_warning.dart)).
> **Limitación:** el aviso lo ve el celular que corre la UI de sync (cliente); el
> servidor también aplica la fusión pero no muestra el aviso en esa sesión.
> El **catálogo de producto** (`product_catalog`, por `cnpj + code`) es un
> mitigante complementario que ya viaja.

**Sin clave fiscal:** esta convergencia automática **solo** aplica cuando hay
`access_key` válida. Dos tickets **sin clave** (manuales, o fotos sin clave) que
sean la misma compra **no se fusionan solos**: se **avisa** y decide Ernes (§7).

## 7. Sin clave fiscal: aviso (criterios 3, 4, 9)

Cuando **no hay clave fiscal válida** (gasto manual, foto sin clave, o NFC-e cuyo
DV no valida), no se puede afirmar que dos tickets sean la misma compra. La regla
es **avisar, no fusionar**: la app **señala un posible duplicado** y **decide
Ernes**.

Señal de "posible duplicado" (a confirmar los umbrales, §9) cuando coinciden:

- **Comercio** (D2): se compara por **CNPJ** si **ambos** tickets lo tienen
  (normalizado: sin puntos/barra/guion, **conservando letras**); si **alguno** no
  tiene CNPJ (p. ej. gasto manual o voucher), por **nombre normalizado**
  (minúsculas, sin acentos),
- **Total** (en centavos, exacto), y
- **Fecha/hora cercana**:
  - si **ambos** tickets tienen **hora real**, dentro de una **ventana de X
    minutos** (D1);
  - si **alguno no tiene hora real** (p. ej. **medianoche** porque el ticket no
    la trae — gasto manual usa `isoLocalMidnight`, [manual_expense_repository_drift.dart:47](../../lib/modules/manual_expenses/data/manual_expense_repository_drift.dart#L47)), la comparación se hace **por día** (la medianoche **no** es la hora de la compra, así que no se puede usar como hora).

**Voucher + NFC-e (criterio 4):** un comprobante de pago (voucher POS/TEF) y la
NFC-e de la misma compra pueden convivir. Como el voucher normalmente **no** trae
`access_key` y a menudo trae un **nombre de comercio distinto** (el nombre del
adquirente/maquinita, no el de la tienda), aquí la regla de comercio se
**relaja**: si coinciden **total** y **hora cercana**, se **avisa aunque el
nombre sea distinto** (D2). Nunca se fusionan solos: se avisa y decide Ernes.

Este aviso **no existe todavía** en el código; es trabajo de la **tarea nueva
T-28** (D6), que va después de T-25 y antes de T-26.

## 8. Dónde **no** se llena `receipt_item.code` (criterio 8)

`code` es el **código del producto en el comercio** (no es un identificador
global ni fiscal). Queda **NULL** en estos casos:

- **Novo gasto (manual):** nunca se escribe → siempre NULL ([manual_expense_repository_drift.dart:66-80](../../lib/modules/manual_expenses/data/manual_expense_repository_drift.dart#L66-L80)).
- **QR (SEFAZ)** cuando la fila no trae `.RCod` o viene vacía → NULL ([sefaz_html_parser.dart:96](../../lib/modules/receipts/data/sefaz_html_parser.dart#L96)).
- **Foto (OCR sin IA / IA)** cuando no se detecta un código en la línea → NULL.
- En todos los casos, al guardar un `code` en blanco se normaliza a **NULL**
  (`_nullIfBlank`, [receipt_repository_drift.dart:66](../../lib/modules/receipts/data/receipt_repository_drift.dart#L66)).

Consecuencias:

- El **catálogo de producto** (`product_catalog`, que mapea `cnpj + code →
  categoría`) **solo** puede aprender/sugerir cuando **hay** `cnpj` **y** `code`
  ([receipt_repository_drift.dart:100-107](../../lib/modules/receipts/data/receipt_repository_drift.dart#L100-L107)). Sin código, no hay memoria de categoría por producto.
- En T-25, al **mostrar el código** del producto en la revisión, hay que
  contemplar que puede estar **ausente** (mostrar vacío o un guion, no "null").
- El `code` **no** sirve para deduplicar líneas (§5) ni tickets (§3): es
  informativo y alimenta el catálogo.

## 9. NSU y últimos 4 dígitos (criterio 5)

**Nunca** se guardan el **NSU**, el **número de autorización** ni los **últimos 4
dígitos de la tarjeta**. El esquema **no tiene** columnas para ellos y el prompt
de IA pide **descartarlos** explícitamente ([ai_receipt_prompt.dart:18](../../lib/modules/ai/data/ai_receipt_prompt.dart#L18)). La deduplicación **no** debe apoyarse en estos datos. (Esto ya se cumple; queda escrito para que ninguna mejora futura los introduzca "para desempatar".)

## 10. Ejemplos (datos inventados)

1. **Dos cafés iguales en un ticket.** NFC-e con líneas `1 Café R$ 5,00` y
   `2 Café R$ 5,00`. **No se colapsan**: son dos ítems (§5), distinguibles por
   `line_number` 1 y 2. Total del ticket R$ 10,00.

2. **Dos compras iguales el mismo día, mismo comercio.** Dos NFC-e **distintas**
   (dos `access_key` válidas distintas) de R$ 30,00 en la misma tienda a las
   10:00 y 10:05. Son **compras diferentes**: **no** se deduplican por clave
   (claves distintas). Si **no** tuvieran clave, caerían en el aviso de §7 y
   decidiría Ernes (pueden ser dos compras reales).

3. **Voucher + NFC-e.** Un voucher POS "DÉBITO R$ 42,90" sin clave, y la NFC-e de
   R$ 42,90 del mismo comercio y hora cercana. Se **avisa** que parecen la misma
   compra; Ernes decide si borra el voucher o los deja (§7).

4. **Ticket sin hora.** NFC-e cuya página no trae `HH:MM:SS`, o gasto manual: la
   hora queda en **medianoche**. Para el aviso de §7 se compara **por día**, no
   por hora.

5. **Dos celulares.** Ernes y su pareja escanean la **misma** NFC-e (misma
   `access_key`). Tras sincronizar, **sobrevive una sola** copia (mejor origen;
   desempate por menor UUID), igual en ambos teléfonos; la otra se borra y sus
   ítems salen de los reportes (§6). Si en un teléfono se había recategorizado,
   ese cambio puede perderse (lo mitiga el catálogo por `cnpj + code`).

## 11. Decisiones (confirmadas por Ernes, 28/12/2026)

**D1 — "Hora cercana".** **15 minutos** cuando los dos tickets tienen hora real;
si falta la hora en **alguno** de los dos (medianoche), se compara **por día**
(criterio 9).

**D2 — Comparar el comercio.** Por **CNPJ** si **ambos** lo tienen; si no, por
**nombre normalizado**. En **voucher + NFC-e**, si coinciden **total** y **hora
cercana**, se **avisa aunque el nombre sea distinto** (§7).

**D3 — NFC-e cuyo DV no valida.** La app **permite corregir la clave o escanear el
QR**. Si no se corrige, guarda `access_key = NULL`, **avisa** y aplica la
comparación **sin clave fiscal** (§3.3, §7).

**D4 — Clave única / borrado.** Al borrar, `access_key = NULL`. **Sin índice
parcial**: el `UNIQUE` actual admite varios NULL y basta (§3.4). No hay ningún
caso que esto no cubra, salvo que un futuro borrado olvide vaciar la clave (queda
como invariante en §3.4); si apareciera otro, lo traigo antes.

**D5 — `line_number`.** En **T-25**, migración **v2 → v3**. Hay que **probar que
conserva los datos existentes** y está analizado el caso de sincronizar un celular
en v2 con otro en v3 (§4): v2→v3 funciona, v3→v2 falla el merge; se resuelve en
esa tarea.

**D6 — Tarea nueva de deduplicación/clave: `T-28`** (próximo número libre), en el
**orden después de T-25 y antes de T-26**. Incluye: **validar el DV**, **aceptar
claves alfanuméricas** (y corregir que `_parseAccessKey` no borre letras),
**avisar posibles duplicados** (criterios 3, 4 y 9, con las reglas de §7) y
**conservar las categorías manuales al fusionar (D7, §6.1)**. Antes de
implementarla hay que **leer el PDF oficial** de la NT 2025.001 y el módulo 11
(§3.1).

**D7 — Al fusionar la misma nota, el ganador conserva las categorías elegidas a
mano en el descartado** (§6.1). Solo ítems con `category_source = USER`; si ambos,
gana el HLC más reciente. Emparejar por `line_number` (si es fiable en los dos y
los datos coinciden), si no por código + cantidad + total con **una única**
coincidencia; en caso de duda, **no trasladar y avisar**. **No** sumar ni copiar
ítems; el resultado debe ser **igual en ambos celulares** sin importar el orden y
**al repetir** la sincronización. Trabajo de **T-28** (depende de `line_number`,
T-25).

> Orden de trabajo actualizado (sobre el de D-72): … → **T-24** → `dedup.md` →
> **T-25** → **T-28** → **T-26**.
