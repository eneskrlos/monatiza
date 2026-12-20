# Setup de Firebase (T-08)

Pasos para que la app use **Gemini vía Firebase AI Logic** (plan gratuito Spark) con **App Check**. El repositorio es **público**: ningún archivo con configuración o secretos se sube (ver §4). Esta guía no contiene claves, tokens ni identificadores; usa valores genéricos.

## 1. Proyecto y API (una sola vez, en la consola)

1. Crear un proyecto en la consola de Firebase (plan **Spark**, gratuito).
2. En **AI Logic**, habilitar la **Gemini Developer API** (no la de Vertex). Esto no requiere tarjeta.
3. No se crea ni se copia ninguna clave de API: `firebase_ai` la obtiene en tiempo de ejecución a través de Firebase. **Nunca** poner una clave de IA en el código (D-20).

## 2. Registrar la app Android y generar la config (por máquina de desarrollo)

Con Flutter en el PATH y el CLI de FlutterFire instalado (`dart pub global activate flutterfire_cli`, queda en `~/.pub-cache/bin`):

```bash
export PATH="$HOME/development/flutter/bin:$PATH"
export PATH="$HOME/.pub-cache/bin:$PATH"
cd <ruta-del-proyecto>/monatiza
flutterfire configure
```

Seleccionar el proyecto y la plataforma **Android** (`applicationId com.ernes.monatiza`). El comando genera:

- `lib/firebase_options.dart` — `DefaultFirebaseOptions.currentPlatform`.
- `android/app/google-services.json`.
- `firebase.json` — referencia de proyecto/app (sin secretos).
- En Gradle, el plugin `com.google.gms.google-services` (en `android/app/build.gradle.kts` y `android/settings.gradle.kts`).

`firebase_options.dart` y `google-services.json` **no son secretos de alta sensibilidad**, pero al ser el repo público se mantienen **fuera del control de versiones** (§4). Cada máquina de desarrollo corre `flutterfire configure` para regenerarlos localmente.

## 3. App Check (proveedor de depuración, D-21)

La app activa App Check con el **proveedor de depuración** en `lib/app/firebase_bootstrap.dart`:

```dart
await FirebaseAppCheck.instance.activate(
  providerAndroid: const AndroidDebugProvider(),
);
```

> Nota de API: `firebase_app_check` 0.5.3 usa `providerAndroid: const AndroidDebugProvider()` (no el antiguo `androidProvider: AndroidProvider.debug`).

Para registrar el token de depuración **por celular** (una vez por dispositivo):

1. Ejecutar la app en el celular (`flutter run` o instalar el APK debug).
2. En `logcat`/consola de Flutter buscar la línea de App Check con el **debug token** (un UUID).
3. En la consola de Firebase: **App Check → Apps → (la app Android) → Manage debug tokens → Add debug token**, pegar el token y guardarlo.
4. Repetir en el segundo celular.

**El token de depuración nunca va al código, al repositorio ni a los logs del repo** (D-21). Es válido solo para desarrollo; si algún día se publica la app se cambiaría a Play Integrity.

## 4. Lo que NO se sube (repo público)

En `.gitignore`:

- `lib/firebase_options.dart`
- `android/app/google-services.json`

Y por convención del proyecto (D-21 y reglas de datos sensibles de `CLAUDE.md`):

- Claves de API de IA (no existen en el código).
- Tokens de depuración de App Check.
- `google-services.json` de ningún entorno.

## 5. Inicialización tolerante (modo sin IA, D-50)

`bootstrapFirebase()` intenta inicializar Firebase + App Check y, si falta la config o algo falla, **captura el error y devuelve `false`** en lugar de romper el arranque. `main.dart` pasa ese booleano al `firebaseReadyProvider`:

- `true` → `aiCategorizerProvider` entrega `FirebaseAiCategorizer`.
- `false` → entrega un categorizador que lanza `AiNotConfiguredException` (la app funciona sin IA).

Así el repositorio público **compila y arranca aunque no tenga la configuración de Firebase**. El modo sin IA automático con fallback a SEFAZ/ML Kit/catálogo es la tarea **T-11**.

## 6. Modelo

Modelo de IA: **`gemini-3.5-flash-lite`** (plan gratuito, texto e imagen), vía `FirebaseAI.googleAI().generativeModel(...)`. Ver D-48. Fuente oficial: <https://firebase.google.com/docs/ai-logic/models>.
