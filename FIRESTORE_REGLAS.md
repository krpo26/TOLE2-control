# Reglas de seguridad de Firestore

Pegalas en Firebase: **Firestore Database → pestaña Reglas**, reemplazá todo lo que haya y tocá **Publicar**.

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn() { return request.auth != null; }
    function profilePath() {
      return /databases/$(database)/documents/users/$(request.auth.uid);
    }
    function active() {
      return signedIn() && exists(profilePath()) && get(profilePath()).data.active == true;
    }
    function isAdmin() { return active() && get(profilePath()).data.role == 'admin'; }
    function has(k) { return isAdmin() || (active() && (k in get(profilePath()).data.permissions)); }
    function noAdminYet() { return !exists(/databases/$(database)/documents/meta/admin); }

    // Marca de que ya existe el administrador (se crea una sola vez).
    match /meta/{doc} {
      allow read: if true;
      allow create: if doc == 'admin' && signedIn() && noAdminYet()
                    && request.resource.data.uid == request.auth.uid;
    }

    // Nombre de usuario -> versión del acceso.
    match /aliases/{id} {
      allow read: if true;
      allow create, update: if isAdmin()
        || (signedIn() && noAdminYet() && request.resource.data.uid == request.auth.uid);
      allow delete: if isAdmin();
    }

    // Perfiles: cada usuario lee el suyo; el admin lee y modifica todos.
    match /users/{uid} {
      allow read: if isAdmin() || (signedIn() && request.auth.uid == uid);
      allow create: if isAdmin()
        || (signedIn() && request.auth.uid == uid && noAdminYet()
            && request.resource.data.role == 'admin');
      allow update, delete: if isAdmin();
    }

    match /tucs/{id} {
      allow read: if active();
      allow create: if has('perm_tucs_add');
      allow update: if has('perm_tucs_edit');
      allow delete: if isAdmin();
    }
    match /fuel_logs/{id} {
      allow read: if active();
      allow create: if has('perm_fuel_add');
      allow update: if has('perm_fuel_edit');
      allow delete: if isAdmin();
    }
    match /mileage_logs/{id} {
      allow read: if active();
      allow create: if has('perm_mileage_add') || has('perm_fuel_add') || has('perm_base_add');
      allow update: if has('perm_mileage_edit') || has('perm_fuel_edit') || has('perm_base_edit');
      allow delete: if isAdmin();
    }
    // Controles de TUC en base (km, aceite, combustible, novedad).
    match /base_checks/{id} {
      allow read: if active();
      allow create: if has('perm_base_add');
      allow update: if has('perm_base_edit');
      allow delete: if isAdmin();
    }
    match /novelties/{id} {
      allow read: if active();
      allow create: if has('perm_notes_add');
      allow update: if has('perm_notes_edit');
      allow delete: if isAdmin();
    }
    // Relevos: los puede abrir y cerrar quien puede cargar datos.
    match /handovers/{id} {
      allow read: if active();
      allow create, update: if has('perm_fuel_add') || has('perm_mileage_add') || has('perm_notes_add');
      allow delete: if isAdmin();
    }

    // Historial de cambios: todos escriben, solo el admin lo lee.
    match /audit_logs/{id} {
      allow read: if isAdmin();
      allow create: if active();
      allow update, delete: if false;
    }
  }
}
```

Para que funcione, en **Authentication → Método de acceso** tiene que estar habilitado *Correo electrónico/contraseña* (ya lo hiciste).
