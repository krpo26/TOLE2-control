import 'package:flutter_test/flutter_test.dart';
import 'package:relevamiento_tuc/models/permissions.dart';
import 'package:relevamiento_tuc/models/user_account.dart';
import 'package:relevamiento_tuc/services/admin_code.dart';

UserAccount _user(List<String> perms) => UserAccount(
      id: 'u',
      username: 'juan',
      passwordHash: 'x',
      role: UserRole.user,
      permissions: perms,
    );

void main() {
  test('el código de administrador correcto se acepta y otros no', () {
    expect(AdminCode.verify('33540980'), isTrue);
    expect(AdminCode.verify(' 33540980 '), isTrue);
    expect(AdminCode.verify('33540981'), isFalse);
    expect(AdminCode.verify(''), isFalse);
  });

  test('cargar y modificar son permisos separados', () {
    final u = _user([kPermFuelAdd]);
    expect(u.can(kPermFuelAdd), isTrue);
    expect(u.can(kPermFuelEdit), isFalse);
    expect(u.can(kPermMileageAdd), isFalse);
  });

  test('un permiso viejo (sin separar) vale para cargar y modificar', () {
    final u = _user(['perm_fuel']);
    expect(u.can(kPermFuelAdd), isTrue);
    expect(u.can(kPermFuelEdit), isTrue);
    expect(u.can(kPermNotesAdd), isFalse);
  });

  test('un usuario sin permisos solo ve', () {
    final u = _user([]);
    for (final p in kPermissionDefs) {
      expect(u.can(p.key), isFalse);
    }
  });
}
