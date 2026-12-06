import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/permissions.dart';
import '../models/tuc.dart';
import '../models/user_account.dart';
import '../providers/auth_provider.dart';
import '../providers/survey_provider.dart';
import '../providers/tuc_provider.dart';
import '../services/drive_backup_service.dart';
import '../services/notification_service.dart';
import '../services/sync_service.dart';
import '../utils/constants.dart';
import '../widgets/app_logo.dart';
import '../widgets/common.dart';
import '../widgets/survey_header.dart';
import 'admin/app_logos_screen.dart';
import 'admin/audit_log_screen.dart';
import 'admin/backup_screen.dart';
import 'admin/user_management_screen.dart';
import 'appearance_settings_screen.dart';
import 'auth/change_password_screen.dart';
import 'notification_settings_screen.dart';
import 'tuc/tuc_form_dialog.dart';
import 'tuc/tuc_view.dart';

enum _MenuAction {
  appearance,
  password,
  notifications,
  users,
  audit,
  backup,
  logos,
  uploadCloud,
  logout
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  /// Si el admin conectó una cuenta de Drive, sube un respaldo nuevo
  /// (como máximo cada 15 minutos). Los usuarios comunes no hacen nada.
  void _autoBackup() {
    if (context.read<AuthProvider>().isAdmin) {
      DriveBackupService.instance.autoSync();
    }
  }

  /// Al administrador que todavía no eligió un Google Drive se le ofrece
  /// elegirlo (si dice "Más tarde", se vuelve a preguntar a los 3 días).
  Future<void> _promptDrive() async {
    if (!context.read<AuthProvider>().isAdmin) return;
    if (await DriveBackupService.instance.isConfigured()) return;
    final prefs = await SharedPreferences.getInstance();
    final until =
        DateTime.tryParse(prefs.getString('drive_prompt_until') ?? '');
    if (until != null && DateTime.now().isBefore(until)) return;
    if (!mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.cloud_upload_outlined),
        title: const Text('Respaldo en Google Drive'),
        content: const Text(
            'Elegí el Google Drive donde querés guardar el respaldo en la '
            'nube. Es una carpeta privada: solo la ves vos.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Más tarde')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Elegir Drive')),
        ],
      ),
    );
    await prefs.setString('drive_prompt_until',
        DateTime.now().add(const Duration(days: 3)).toIso8601String());
    if (go == true && mounted) {
      Navigator.push(
          context, MaterialPageRoute(builder: (_) => const BackupScreen()));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _autoBackup();
      NotificationService.instance.checkForCurrentUser();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _autoBackup();
      _promptDrive();
      NotificationService.instance.checkForCurrentUser();
      context.read<TucProvider>().load();
      context.read<SurveyProvider>().load(context.read<AuthProvider>().username);
    });
  }

  Future<void> _onMenu(_MenuAction a) async {
    switch (a) {
      case _MenuAction.appearance:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AppearanceSettingsScreen()));
        break;
      case _MenuAction.password:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ChangePasswordScreen()));
        break;
      case _MenuAction.notifications:
        Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => const NotificationSettingsScreen()));
        break;
      case _MenuAction.logos:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AppLogosScreen()));
        break;
      case _MenuAction.users:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const UserManagementScreen()));
        break;
      case _MenuAction.audit:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AuditLogScreen()));
        break;
      case _MenuAction.backup:
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const BackupScreen()));
        break;
      case _MenuAction.uploadCloud:
        final go = await confirmDialog(context,
            title: 'Subir datos a la nube',
            message: 'Se suben a la nube todos los TUC, relevos, combustible, '
                'kilometraje y novedades que están guardados en este celular. '
                'Sirve después de restaurar un respaldo.',
            confirmLabel: 'Subir');
        if (!go || !mounted) return;
        final n = await SyncService.instance.uploadAllLocal();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Subiendo $n registros a la nube…')));
        break;
      case _MenuAction.logout:
        final ok = await confirmDialog(context,
            title: 'Cerrar sesión',
            message: '¿Querés cerrar la sesión?',
            confirmLabel: 'Cerrar sesión');
        if (!ok || !mounted) return;
        // Para que el próximo usuario empiece con su propio nombre.
        await context.read<SurveyProvider>().update(surveyor: '');
        if (!mounted) return;
        await context.read<AuthProvider>().logout();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final tp = context.watch<TucProvider>();
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(height: 30, kind: AppLogoKind.interfaceTop),
            const SizedBox(width: 8),
            const Flexible(
                child: Text(kAppTitle, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          const _SyncButton(),
          PopupMenuButton<_MenuAction>(
            onSelected: _onMenu,
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(
                    '${user?.username ?? ''} · ${user?.role.label ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              if (auth.isAdmin)
                const PopupMenuItem(
                    value: _MenuAction.password,
                    child: ListTile(
                        leading: Icon(Icons.lock_outline),
                        title: Text('Cambiar contraseña'))),
              const PopupMenuItem(
                  value: _MenuAction.appearance,
                  child: ListTile(
                      leading: Icon(Icons.palette_outlined),
                      title: Text('Tema y letra'))),
              const PopupMenuItem(
                  value: _MenuAction.notifications,
                  child: ListTile(
                      leading: Icon(Icons.notifications_outlined),
                      title: Text('Notificaciones'))),
              if (auth.isAdmin) ...const [
                PopupMenuItem(
                    value: _MenuAction.users,
                    child: ListTile(
                        leading: Icon(Icons.manage_accounts_outlined),
                        title: Text('Usuarios y permisos'))),
                PopupMenuItem(
                    value: _MenuAction.audit,
                    child: ListTile(
                        leading: Icon(Icons.history),
                        title: Text('Historial de cambios'))),
                const PopupMenuItem(
                    value: _MenuAction.uploadCloud,
                    child: ListTile(
                        leading: Icon(Icons.cloud_upload_outlined),
                        title: Text('Subir datos a la nube'))),
                PopupMenuItem(
                    value: _MenuAction.backup,
                    child: ListTile(
                        leading: Icon(Icons.cloud_sync_outlined),
                        title: Text('Respaldo en Google Drive'))),
                PopupMenuItem(
                    value: _MenuAction.logos,
                    child: ListTile(
                        leading: Icon(Icons.image_outlined),
                        title: Text('Logos de la app'))),
              ],
              const PopupMenuItem(
                  value: _MenuAction.logout,
                  child: ListTile(
                      leading: Icon(Icons.logout),
                      title: Text('Cerrar sesión'))),
            ],
          ),
        ],
      ),
      body: !tp.loaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const SurveyHeader(),
                Expanded(
                  child: tp.tucs.isEmpty
                      ? EmptyState(
                          icon: Icons.directions_bus_outlined,
                          message: auth.can(kPermTucsAdd)
                              ? 'Todavía no hay ningún TUC. Agregá el primero.'
                              : 'Todavía no hay ningún TUC cargado. '
                                  'Pedile al administrador que habilite o '
                                  'cargue uno.',
                          action: auth.can(kPermTucsAdd)
                              ? FilledButton.icon(
                                  onPressed: () => showTucFormDialog(context),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Agregar TUC'),
                                )
                              : null,
                        )
                      : _TucTabs(tucs: tp.tucs),
                ),
              ],
            ),
    );
  }
}

/// Una solapa por TUC ("TUC 6185 MARCA") y el botón para agregar más.
class _TucTabs extends StatefulWidget {
  final List<Tuc> tucs;
  const _TucTabs({required this.tucs});

  @override
  State<_TucTabs> createState() => _TucTabsState();
}

class _TucTabsState extends State<_TucTabs> with TickerProviderStateMixin {
  late TabController _controller;
  List<String> _ids = [];

  @override
  void initState() {
    super.initState();
    _ids = widget.tucs.map((t) => t.id).toList();
    final selected = context.read<TucProvider>().selectedId;
    final idx = _ids.indexOf(selected ?? '');
    _controller = _makeController(idx < 0 ? 0 : idx);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TucProvider>().selectTuc(_ids[_controller.index]);
      }
    });
  }

  TabController _makeController(int initialIndex) {
    final c = TabController(
        length: _ids.length, vsync: this, initialIndex: initialIndex);
    c.addListener(_onTabChanged);
    return c;
  }

  void _onTabChanged() {
    if (_controller.indexIsChanging) return;
    if (_controller.index < _ids.length) {
      context.read<TucProvider>().selectTuc(_ids[_controller.index]);
    }
  }

  @override
  void didUpdateWidget(covariant _TucTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = widget.tucs.map((t) => t.id).toList();
    if (listEquals(ids, _ids)) return;

    final selected = context.read<TucProvider>().selectedId;
    final currentId = _controller.index < _ids.length
        ? _ids[_controller.index]
        : null;
    _controller.removeListener(_onTabChanged);
    _controller.dispose();
    _ids = ids;
    var idx = ids.indexOf(selected ?? currentId ?? '');
    if (idx < 0) idx = 0;
    _controller = _makeController(idx);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TucProvider>().selectTuc(_ids[_controller.index]);
      }
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onTabChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = context.watch<AuthProvider>().can(kPermTucsAdd);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TabBar(
                controller: _controller,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [for (final t in widget.tucs) Tab(text: t.label)],
              ),
            ),
            if (canAdd)
              IconButton(
                tooltip: 'Agregar TUC',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => showTucFormDialog(context),
              ),
          ],
        ),
        const Divider(height: 1),
        Expanded(
          child: TabBarView(
            controller: _controller,
            // Se cambia de TUC tocando la solapa; así el deslizamiento
            // horizontal queda libre para las pestañas de adentro.
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final t in widget.tucs) TucView(key: ValueKey(t.id), tuc: t),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ícono de la nube: muestra si está sincronizado, esperando conexión o con
/// error. Al tocarlo fuerza la sincronización.
class _SyncButton extends StatelessWidget {
  const _SyncButton();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SyncInfo>(
      valueListenable: SyncService.instance.info,
      builder: (context, info, _) {
        final IconData icon;
        Color? color;
        if (!info.active || info.error != null) {
          icon = Icons.cloud_off_outlined;
          color = Theme.of(context).colorScheme.error;
        } else if (info.running || info.pending > 0) {
          icon = Icons.cloud_sync_outlined;
          color = Colors.orange;
        } else {
          icon = Icons.cloud_done_outlined;
          color = Colors.green;
        }
        return IconButton(
          tooltip: info.label,
          icon: Icon(icon, color: color),
          onPressed: () {
            SyncService.instance.push();
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(info.label)));
          },
        );
      },
    );
  }
}
