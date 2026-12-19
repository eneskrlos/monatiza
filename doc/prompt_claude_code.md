# Prompts para Claude Code

Copia el bloque que corresponda en Claude Code, dentro de la carpeta del repositorio. Este archivo es para Ernes; no hace falta guardarlo en el repositorio.

## 1. Primera sesión (arranque)

```text
Vas a trabajar en este repositorio con la metodología Spec Driven Development.

Antes de cualquier otra cosa:
1. Lee completos CLAUDE.md, doc/plan.md, doc/estado.md y doc/memory.md.
2. Esos documentos son la única fuente de la verdad. No asumas nada y no inventes nada que no esté escrito en ellos.
3. Si algo no está claro, falta información o hay contradicciones, pregúntame y espera mi respuesta antes de seguir.

Cuando termines de leer, respóndeme en español con:
- un resumen de 5 a 10 líneas del proyecto, para confirmar que lo entendiste;
- la arquitectura (monolito modular) explicada con tus palabras;
- la lista de pendientes de doc/memory.md que afectan a la tarea T-01;
- tus dudas.

No escribas código ni crees archivos en esta respuesta.
```

## 2. Cada tarea

Cambia `T-XX` por la tarea que quieras implementar.

```text
Vamos a trabajar la tarea T-XX de doc/plan.md.

Sigue el flujo de CLAUDE.md, sección 3:
1. Lee CLAUDE.md y los documentos de doc/ (plan, estado, memory).
2. Antes de escribir código, respóndeme con:
   - qué entendiste de la tarea;
   - qué archivos y módulos vas a crear o modificar;
   - cómo vas a cumplir cada criterio de aceptación;
   - tus dudas (si no tienes, dilo).
3. Espera mi confirmación.
4. Implementa solo T-XX, con pruebas.
5. Ejecuta flutter analyze y flutter test y dime los resultados reales.
6. Actualiza doc/estado.md y, solo con lo que yo confirmé, doc/memory.md.

Recuerda: no asumas nada, no inventes nada fuera de los documentos de doc/ y pregúntame ante cualquier duda.
```

## 3. Cuando Claude Code se desvíe

```text
Detente. Eso no está en doc/plan.md ni en doc/memory.md. Muéstrame en qué parte de los documentos te basaste; si no está escrito, deshaz ese cambio y pregúntame.
```
