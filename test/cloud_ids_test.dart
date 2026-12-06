import 'package:flutter_test/flutter_test.dart';
import 'package:relevamiento_tuc/services/cloud_ids.dart';

void main() {
  test('el usuario no distingue mayúsculas ni espacios de los costados', () {
    expect(CloudIds.hex(' Juan '), CloudIds.hex('juan'));
    expect(CloudIds.email('JUAN', 1), CloudIds.email('juan', 1));
  });

  test('el correo es válido aunque el usuario tenga tildes o espacios', () {
    final e = CloudIds.email('José Pérez', 1);
    expect(RegExp(r'^[a-z0-9]+@relevamiento-tuc\.app$').hasMatch(e), isTrue);
  });

  test('cambiar la contraseña crea una versión nueva del acceso', () {
    expect(CloudIds.email('juan', 2), isNot(CloudIds.email('juan', 1)));
    expect(CloudIds.email('juan', 2), contains('-2@'));
  });

  test('usuarios muy largos se rechazan', () {
    expect(CloudIds.usernameTooLong('a' * 28), isFalse);
    expect(CloudIds.usernameTooLong('a' * 29), isTrue);
    expect(CloudIds.email('a' * 28, 3).split('@').first.length, lessThanOrEqualTo(64));
  });
}
