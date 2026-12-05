import 'package:workmanager/workmanager.dart';

import 'drive_backup_service.dart';
import 'notification_service.dart';

const String _kTaskName = 'relevamiento_tuc_background_upkeep';
const String _kUniqueTaskName = 'relevamiento_tuc_background_upkeep_periodic';

/// Punto de entrada que ejecuta Android en un isolate aparte para correr
/// la tarea en segundo plano, incluso con la app cerrada. El
/// `@pragma('vm:entry-point')` es obligatorio: sin él el compilador puede
/// "podar" esta función y la tarea fallaría en silencio.
///
/// Corre cada ~15 minutos (mínimo de Android para tareas periódicas); cada
/// acción se autolimita a su intervalo real:
/// - Los avisos solo se repiten según la frecuencia de cada tipo.
/// - El respaldo en Drive (solo si el admin tiene sesión y cuenta
///   conectada) solo se sube si pasaron 3 horas o más del último.
@pragma('vm:entry-point')
void backgroundTaskDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    // Primero los avisos (lo más importante y liviano).
    try {
      await NotificationService.instance.init(isBackground: true);
      await NotificationService.instance.checkForCurrentUser();
    } catch (_) {}

    try {
      await DriveBackupService.instance
          .autoSync(minInterval: const Duration(hours: 3));
    } catch (_) {
      // Sin conexión u otra falla: nunca debe hacer que Android deje de
      // reintentar en el próximo ciclo.
    }
    return Future.value(true);
  });
}

/// Registra la tarea periódica (se llama al arrancar la app; es
/// idempotente).
///
/// LIMITACIÓN: Android y iOS restringen cuánto puede correr una app en
/// segundo plano para cuidar batería. Android suele respetar bien los 15
/// minutos; iOS decide el momento exacto, así que puede tardar más.
/// Además, cada vez que se abre la app se revisan los avisos al instante.
class BackgroundService {
  BackgroundService._internal();
  static final BackgroundService instance = BackgroundService._internal();

  Future<void> initializeAndRegister() async {
    try {
      await Workmanager().initialize(
        backgroundTaskDispatcher,
        isInDebugMode: false,
      );
      await Workmanager().registerPeriodicTask(
        _kUniqueTaskName,
        _kTaskName,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
        constraints: Constraints(networkType: NetworkType.notRequired),
      );
    } catch (_) {
      // Si falla el registro, la app sigue funcionando normal: solo se
      // pierde la automatización en segundo plano.
    }
  }
}
