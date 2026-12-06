/// Permisos que el ADMINISTRADOR le da a cada usuario, separados en dos:
/// - CARGAR: agregar datos nuevos.
/// - MODIFICAR: cambiar datos que ya están cargados.
/// Un usuario sin ningún permiso solo puede VER la información.
/// Borrar y administrar usuarios es solo del administrador.
class PermissionDef {
  final String key;
  final String group;
  final String label;
  final String description;

  const PermissionDef(this.key, this.group, this.label, this.description);
}

const String kPermTucsAdd = 'perm_tucs_add';
const String kPermTucsEdit = 'perm_tucs_edit';
const String kPermFuelAdd = 'perm_fuel_add';
const String kPermFuelEdit = 'perm_fuel_edit';
const String kPermMileageAdd = 'perm_mileage_add';
const String kPermMileageEdit = 'perm_mileage_edit';
const String kPermNotesAdd = 'perm_notes_add';
const String kPermNotesEdit = 'perm_notes_edit';

const List<PermissionDef> kPermissionDefs = [
  PermissionDef(kPermTucsAdd, 'TUC', 'Cargar TUC',
      'Agregar TUC nuevos (número y marca).'),
  PermissionDef(kPermTucsEdit, 'TUC', 'Modificar TUC',
      'Cambiar el número y la marca de los TUC existentes.'),
  PermissionDef(kPermFuelAdd, 'Combustible', 'Cargar combustible',
      'Registrar cargas de combustible nuevas.'),
  PermissionDef(kPermFuelEdit, 'Combustible', 'Modificar combustible',
      'Corregir cargas de combustible ya registradas.'),
  PermissionDef(kPermMileageAdd, 'Kilometraje', 'Cargar kilometraje',
      'Registrar kilometrajes nuevos.'),
  PermissionDef(kPermMileageEdit, 'Kilometraje', 'Modificar kilometraje',
      'Corregir kilometrajes ya registrados.'),
  PermissionDef(kPermNotesAdd, 'Novedades y observaciones',
      'Cargar novedades', 'Agregar novedades y observaciones nuevas.'),
  PermissionDef(kPermNotesEdit, 'Novedades y observaciones',
      'Modificar novedades', 'Corregir detalles u observaciones ya cargados.'),
];
