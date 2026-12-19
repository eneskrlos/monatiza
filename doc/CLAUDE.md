# CLAUDE.md — App de finanzas personales (Flutter, Android)

Este archivo define cómo trabajas en este repositorio. Léelo completo al inicio de cada sesión.

## 1. Fuente de la verdad

- Los únicos documentos válidos para decidir qué construir son los archivos Markdown de `doc/`:
  - `doc/plan.md`: especificación, alcance y tareas numeradas (T-01, T-02, …).
  - `doc/estado.md`: estado de cada tarea.
  - `doc/memory.md`: decisiones tomadas, convenciones y puntos pendientes.
- Si algo no está escrito en esos archivos, **no existe**. No lo agregues.
- Si dos documentos se contradicen, **detente y pregunta** cuál vale.

## 2. Reglas de comportamiento (obligatorias)

1. **No asumas nada.** Si una tarea deja una decisión abierta (un nombre, un paquete, un comportamiento, un texto de la interfaz, un valor por defecto), pregunta antes de escribir código.
2. **No inventes nada.** No agregues funcionalidades, pantallas, campos, tablas, paquetes, dependencias ni reglas de negocio que no estén en `doc/`.
3. **Ante cualquier duda, pregunta y espera la respuesta.** No sigas con una suposición "provisional".
4. **Una tarea a la vez.** Trabaja solo en la tarea que Ernes indique. No adelantes trabajo de otras tareas.
5. **No cambies decisiones registradas** en `doc/memory.md`. Si crees que una decisión está mal, explícalo y pregunta.
6. **Paquetes:** usa solo los paquetes listados en `doc/plan.md` (sección "Stack"). Para agregar otro, pide autorización primero y explica por qué.
7. **Versiones y APIs de terceros:** consulta la documentación oficial (pub.dev, docs del paquete, docs de Firebase —AI Logic y App Check—, docs de Gemini, docs de Android) antes de usar una API. No escribas código de memoria si no estás seguro de la firma de un método.
8. **Datos sensibles:** nunca escribas claves de API, secretos ni datos personales en el código, en logs ni en archivos del repositorio.
9. Responde a Ernes en **español**. La interfaz de la app va en **portugués de Brasil**.

## 3. Flujo de trabajo por tarea (Spec Driven Development)

Para cada tarea T-xx:

1. **Leer:** `CLAUDE.md`, `doc/plan.md` (la tarea y las secciones que referencia), `doc/estado.md` y `doc/memory.md`.
2. **Resumir y preguntar:** escribe a Ernes:
   - qué entendiste de la tarea, en tus palabras;
   - qué archivos y módulos vas a crear o modificar;
   - cómo vas a cumplir cada criterio de aceptación;
   - la lista de dudas (si no hay, dilo explícitamente).
3. **Esperar confirmación** de Ernes. No escribas código antes.
4. **Implementar** con pruebas (unitarias y de widget cuando aplique). Cada criterio de aceptación debe tener al menos una prueba o una verificación manual descrita.
5. **Verificar:** ejecuta `flutter analyze` y `flutter test`. Informa los resultados reales, incluidos los fallos.
6. **Actualizar documentos:**
   - `doc/estado.md`: estado de la tarea, fecha y notas.
   - `doc/memory.md`: solo decisiones que Ernes confirmó durante la tarea, con fecha.
7. **Informar** a Ernes qué se hizo, qué queda pendiente y qué se decidió.

Estados válidos en `doc/estado.md`: `Pendiente`, `En curso`, `Bloqueada (esperando respuesta)`, `En revisión`, `Hecha`.

## 4. Arquitectura: monolito modular (confirmada por Ernes)

Una sola app Flutter, dividida en módulos por funcionalidad.

```
lib/
  main.dart
  app/                  # arranque, rutas, tema, inyección de dependencias
  core/                 # código compartido por todos los módulos
    database/           # drift, cifrado, migraciones
    sync/               # HLC y columnas comunes de sincronización
    money/              # dinero en centavos, formato R$
    security/           # flutter_secure_storage
    ui/                 # tema Forui, widgets comunes, íconos de origen
    l10n/               # textos en pt_BR
  modules/
    <modulo>/
      <modulo>.dart     # API pública del módulo (lo único que otros módulos pueden importar)
      data/             # tablas/DAO de drift, clientes HTTP, repositorios concretos
      domain/           # entidades, reglas de negocio, interfaces de repositorio, casos de uso
      presentation/     # pantallas y widgets (Forui, fl_chart)
test/
  core/
  modules/<modulo>/     # espejo de lib/
```

Módulos previstos (nombres en inglés, a confirmar con Ernes en T-01): `app_lock`, `categories`, `receipts`, `ai`, `manual_expenses`, `reports`, `sync`, `settings`.

Reglas de dependencia:

- Un módulo **no importa** archivos internos (`data/`, `domain/`, `presentation/`) de otro módulo; solo su archivo público `<modulo>.dart`.
- `domain/` no depende de Flutter ni de `data/`.
- Lo que usan varios módulos va en `core/`, nunca copiado.
- Cada módulo tiene sus pruebas en `test/modules/<modulo>/`.

## 5. Convenciones fijas

- Dinero: siempre **centavos en entero** (`int`). Nunca `double` para montos.
- IDs: **UUID** generado en el celular. Nunca autoincrementales.
- Toda tabla de datos tiene: `id`, `updated_at` (HLC), `updated_by` (id de dispositivo), `deleted` (borrado lógico). Tablas y columnas en inglés (D-22).
- Fechas en la base: ISO 8601. En la interfaz: formato brasileño (dd/mm/aaaa, R$ 1.234,56).
- Código (nombres de clases, variables, archivos, carpetas de módulos): en **inglés**. Textos de la interfaz: pt_BR. (D-19)
- Estado: **Riverpod** (D-17). Navegación: **go_router** (D-18).
