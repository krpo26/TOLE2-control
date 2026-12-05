import 'package:intl/intl.dart';

final DateFormat kDateTimeFmt = DateFormat('dd/MM/yyyy HH:mm');
final DateFormat kDateFmt = DateFormat('dd/MM/yyyy');
final NumberFormat _intFmt = NumberFormat('#,##0', 'es_AR');
final NumberFormat _decFmt = NumberFormat('#,##0.##', 'es_AR');

String fmtDateTime(DateTime d) => kDateTimeFmt.format(d);
String fmtDate(DateTime d) => kDateFmt.format(d);
String fmtInt(num n) => _intFmt.format(n);
String fmtLiters(double n) => '${_decFmt.format(n)} L';
String fmtKm(num n) => '${_intFmt.format(n)} km';

/// Acepta "45,5" y "45.5".
double? parseDecimal(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

/// Acepta "123456", "123.456" y "123 456".
int? parseKm(String text) =>
    int.tryParse(text.trim().replaceAll('.', '').replaceAll(' ', ''));
