# Monatiza

App Android de finanzas personales del hogar (dos celulares, sin servidor ni
nube). Registra compras por categoría, lee tickets NFC-e de Brasil (QR de la
SEFAZ o foto con IA), guarda todo en una base SQLite **cifrada** local y
sincroniza los dos celulares por wifi. Interfaz en **portugués de Brasil**.

La especificación vive en `doc/` (`plan.md`, `estado.md`, `memory.md`) y las
reglas de trabajo en `CLAUDE.md`. Este README cubre solo cómo **compilar,
firmar e instalar** la app (tarea T-18).

---

## 1. Entorno de desarrollo

Flutter y el Android SDK **no están en el PATH** por defecto. Exportá antes de
usarlos:

```bash
export PATH="$HOME/development/flutter/bin:$PATH"          # Flutter 3.50.3
export ANDROID_HOME="$HOME/Android/Sdk"
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
export JAVA_HOME="$HOME/.sdkman/candidates/java/21.0.2-open"  # necesario para compilar el APK
```

- `applicationId`: `com.ernes.monatiza` · versión: `1.0.0+1` · minSdk 24.
- La laptop tiene poca RAM: corré las pruebas **por lotes** con
  `flutter test --concurrency=1 <carpeta>` (el `flutter test` completo puede
  agotar la memoria).

## 2. Configuración de Firebase (para la IA)

`android/app/google-services.json` y `lib/firebase_options.dart` están en
`.gitignore` (repo **público**: nunca se suben). Si faltan, la app igual
compila y corre en **modo sin IA** (D-50). Para (re)generarlos: `flutterfire
configure`.

---

## 3. Firmar e instalar el APK (T-18)

El APK de distribución va **firmado con un keystore propio** (criterio del
plan). Las contraseñas y el keystore **nunca** se versionan.

### 3.1. Crear el keystore (una sola vez)

```bash
keytool -genkey -v \
  -keystore ~/monatiza-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias monatiza
```

`keytool` te pedirá una **contraseña del keystore** y tus datos. Elegí una
contraseña fuerte y anotala (ver 3.4). Guardá `monatiza-release.jks` **fuera
del repo** (p. ej. en tu carpeta personal).

### 3.2. Crear `android/key.properties`

Copiá la plantilla y completá con tus valores reales:

```bash
cp android/key.properties.example android/key.properties
```

```properties
storePassword=TU_CONTRASEÑA_DEL_KEYSTORE
keyPassword=TU_CONTRASEÑA_DE_LA_CLAVE     # suele ser la misma que la del keystore
keyAlias=monatiza
storeFile=/home/ernes/monatiza-release.jks  # ruta ABSOLUTA al .jks
```

`android/key.properties` está en `.gitignore`: **no lo subas**. Si Gradle no
encuentra este archivo, el build release cae a la firma de *debug* (para que el
repo público siga compilando), pero **ese APK no es el que hay que instalar**.

### 3.3. Compilar el APK release

```bash
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk
```

El APK universal pesa ~130 MB (incluye las tres ABIs y los modelos de ML Kit).
Para APKs más chicos por arquitectura (el celular es `arm64-v8a`):

```bash
flutter build apk --release --split-per-abi
# → app-arm64-v8a-release.apk (el que instalan los celulares modernos)
```

> Nota: el release **no usa R8/minificación** (`isMinifyEnabled = false`): no
> necesitamos reducir tamaño para dos celulares y así evitamos que R8 recorte
> clases usadas por reflexión (drift, Firebase) o choque con los reconocedores
> de idioma opcionales de ML Kit.

### 3.4. ⚠️ Respaldo del keystore y la contraseña (IMPORTANTE)

- **Guardá dos copias** del archivo `monatiza-release.jks` en lugares seguros
  (p. ej. un disco externo y un gestor de contraseñas / nube cifrada).
- **Anotá la contraseña** del keystore y del alias en tu gestor de contraseñas.
- **Si perdés el keystore o la contraseña, no podrás publicar una actualización
  firmada con la misma identidad.** Android se niega a actualizar un APK si la
  firma no coincide: tendrías que **desinstalar** la app (perdiendo sus datos
  locales) e instalar la nueva desde cero. Como no hay nube, la única copia de
  los datos sería el otro celular sincronizado y/o un backup exportado (RF-11).

### 3.5. Instalar en cada celular

Con el celular conectado por USB y la **depuración USB** activada:

```bash
adb devices                 # confirmá que aparece el celular
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

(O copiá el `.apk` al celular y abrilo con el gestor de archivos, permitiendo
"instalar apps de orígenes desconocidos").

Verificar la firma del APK:

```bash
$ANDROID_HOME/build-tools/<version>/apksigner verify --print-certs \
  build/app/outputs/flutter-apk/app-release.apk
```

---

## 4. App Check: registrar el token de depuración por celular

La app usa App Check con el **proveedor de depuración** (D-21). Sin costo, pero
cada celular genera un **token** que hay que registrar en Firebase para que
Gemini (la IA) responda. **Hay que hacerlo en los DOS celulares** (cada uno
tiene su propio token).

Por cada celular:

1. Instalá y **abrí la app** (hacé una acción de IA, p. ej. foto de un ticket).
2. Con el celular conectado por USB, capturá el token del Logcat:
   ```bash
   adb logcat | grep -i "DebugAppCheckProvider"
   ```
   Aparece una línea del tipo *"Enter this debug secret into the allow list …:
   `<TOKEN>`"*.
3. En la **consola de Firebase** → **App Check** → pestaña **Apps** → la app
   Android `com.ernes.monatiza` → menú ⋮ → **Manage debug tokens** → **Add debug
   token**: pegá el token y ponele un nombre (p. ej. "Celular Ernes").
4. Repetí en el otro celular.

> El token de depuración es un secreto: **nunca** lo pongas en el código, en el
> repo ni en logs del proyecto (D-21). Esta guía no lo guarda en ningún lado.

---

## 5. Checklist de pruebas en los dos celulares

"Probado en ambos" (criterio de T-18): verificar en **cada** celular, salvo lo
marcado como "entre ambos". Anotá el resultado en `doc/estado.md`.

**Arranque y seguridad (RF-08)**
- [ ] La app abre **bloqueada** y pide biometría/credencial del sistema; se
      desbloquea y se re-bloquea al mandarla al fondo.
- [ ] En un celular sin bloqueo de pantalla, muestra el aviso y no deja entrar.

**Gasto manual y categorías (RF-06, RF-07)**
- [ ] Registrar un gasto manual (descripción, monto, categoría, fecha) y verlo.
- [ ] En Configurações → Categorias: crear, renombrar, desactivar y fundir.
- [ ] En Configurações → Regras: crear y borrar una regla palabra→categoría.

**Lectura de tickets (RF-01, RF-04)**
- [ ] Escanear el **QR** de un ticket NFC-e y que traiga ítems de la SEFAZ-SP.
- [ ] Sacar **foto** de un ticket con IA activa → borrador categorizado.
- [ ] Revisión (RF-02): valida suma=total, flujo de *Sem categoria*, guarda; no
      duplica por `access_key`.

**IA, cuota y modo sem IA (RF-05)**
- [ ] El indicador "IA hoje: X de 500" se actualiza; colores verde/ámbar/rojo.
- [ ] Interruptor **"Modo sem IA"** (en Configurações): con él activo, la foto
      usa ML Kit (origen APP) y no consume cuota.
- [ ] Íconos de origen (IA / App / Usuário) por ítem en la revisión.

**Gráficas (RF-09)**
- [ ] Las tres vistas (gasto por categoría, evolução mensal, detalhe) muestran
      totales coherentes con lo cargado; se ven bien en claro y oscuro.

**Sincronización (RF-10) — entre ambos**
- [ ] Emparejar: un celular muestra el QR en "Vincular celular", el otro lo
      escanea; ambos quedan emparejados.
- [ ] En la misma wifi se descubren; **Sincronizar agora** intercambia y
      muestra "N recebidos, M enviados".
- [ ] Un gasto creado en un celular aparece en el otro tras sincronizar.
- [ ] El **mismo ticket** cargado en los dos (p. ej. QR en uno, foto en otro)
      queda **deduplicado** tras sincronizar (gana el de mejor origen).
- [ ] **Auto-sync al abrir la app**: al reabrir, sincroniza solo en segundo
      plano (sin bloquear la UI) cuando hay red y no hay otro sync en curso.
- [ ] Mensaje de red de invitados cuando el router aísla a los clientes.

**Backup (RF-11)**
- [ ] Configurações → Exportar backup genera el `.db` cifrado y abre la hoja de
      compartir; el aviso de "solo se abre en este celular" está visible.

**Configuração (T-17)**
- [ ] Editar el **nombre de este celular** y el **nombre del otro celular**
      vinculado; los cambios persisten (y el nombre propio sincroniza).
