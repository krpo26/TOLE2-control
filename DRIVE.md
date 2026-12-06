# Respaldo con Google Drive — configuración (una sola vez)

El respaldo en Drive lo usa **solo el administrador**: elige la cuenta de Google en
*Menú ⋮ → Respaldo y exportación → Elegir cuenta de Google Drive*. La app crea en ese Drive la carpeta
**"Relevamiento TUC - Respaldo"** con un archivo que se va actualizando (Drive guarda el historial de
versiones). No se comparte con nadie y la app solo ve los archivos que ella misma creó (permiso `drive.file`).

Para que Google acepte la app hay que registrarla. Como la app ya usa el proyecto de Google Cloud de
Firebase (`relevamiento-tuc`), buena parte ya está hecha:

- Al cargar el SHA-1 en Firebase (Configuración del proyecto → Tus apps), Firebase crea solo el
  *ID de cliente de OAuth Android* (paso 5). Se puede verificar en Google Cloud → APIs y servicios → Credenciales.
- Falta **habilitar Google Drive API** (paso 3) y configurar la **pantalla de consentimiento** (paso 4) en
  ese mismo proyecto, agregando como usuario de prueba el mail del Drive que va a elegir el admin.

Pasos completos:

1. **SHA-1 de la firma.** En Codemagic, el último paso del build ("Mostrar firma del APK") imprime
   `SHA1: ...`. También sirve:
   ```bash
   keytool -list -v -keystore relevamientotuc-release.jks -alias <tu alias>
   ```
2. **Google Cloud Console** (console.cloud.google.com) → crear un proyecto nuevo (ej. "Relevamiento TUC").
3. **APIs y servicios → Biblioteca → Google Drive API → Habilitar.**
4. **Pantalla de consentimiento de OAuth:** tipo *Externo*, nombre de la app, tu mail. Agregá el permiso
   `.../auth/drive.file`. Mientras esté en modo *Prueba*, agregá el mail de la cuenta de Drive del admin en
   **Usuarios de prueba**.
5. **Credenciales → Crear credenciales → ID de cliente de OAuth → Android:**
   - Nombre del paquete: `com.relevamientotuc.app`
   - Huella SHA-1: la del paso 1.
6. Compilá e instalá la app y, como admin, elegí la cuenta de Google Drive.

| Mensaje | Causa |
|---|---|
| `ApiException: 10` / `DEVELOPER_ERROR` | Falta el SHA-1 o el paquete no coincide (paso 5). |
| `ApiException: 12500` / `sign_in_failed` | Consentimiento sin configurar o falta el mail de prueba (paso 4). |
| `403` / `accessNotConfigured` | Drive API sin habilitar (paso 3). |
| El selector de cuentas no aparece | Mismo caso que el 10: falta la huella. |

Si cambiás la keystore, hay que registrar el SHA-1 nuevo.

## Restaurar en otro celular
Instalá la app, creá un administrador cualquiera, conectá la **misma** cuenta de Drive y tocá
*Restaurar desde Drive*. Los datos (incluidos los usuarios) se reemplazan por los del respaldo y hay que volver a ingresar.
