import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/permissions.dart';
import '../../models/tuc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/tuc_provider.dart';
import '../../widgets/common.dart';
import 'fuel_tab.dart';
import 'mileage_tab.dart';
import 'novelties_tab.dart';
import 'tuc_form_dialog.dart';

/// Contenido de la solapa de un TUC: pestañas Combustible, Kilometraje
/// y Novedades (detalles u observaciones).
class TucView extends StatefulWidget {
  final Tuc tuc;
  const TucView({super.key, required this.tuc});

  @override
  State<TucView> createState() => _TucViewState();
}

class _TucViewState extends State<TucView> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<TucProvider>().loadTuc(widget.tuc.id);
    });
  }

  Future<void> _deleteTuc() async {
    final ok = await confirmDialog(
      context,
      title: 'Eliminar ${widget.tuc.label}',
      message: 'Se van a borrar también TODAS sus cargas de combustible, '
          'kilometrajes y novedades. Esta acción no se puede deshacer.',
      confirmLabel: 'Eliminar todo',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final actor = context.read<AuthProvider>().username;
    await context.read<TucProvider>().deleteTuc(widget.tuc, actor: actor);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final auth = context.watch<AuthProvider>();
    final tuc = widget.tuc;

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(tuc.label,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ),
                if (auth.can(kPermTucs))
                  IconButton(
                    tooltip: 'Editar TUC',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => showTucFormDialog(context, existing: tuc),
                  ),
                if (auth.isAdmin)
                  IconButton(
                    tooltip: 'Eliminar TUC',
                    icon: Icon(Icons.delete_outline,
                        color: Theme.of(context).colorScheme.error),
                    onPressed: _deleteTuc,
                  ),
              ],
            ),
          ),
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.local_gas_station), text: 'Combustible'),
              Tab(icon: Icon(Icons.speed), text: 'Kilometraje'),
              Tab(icon: Icon(Icons.notes), text: 'Novedades'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                FuelTab(tuc: tuc),
                MileageTab(tuc: tuc),
                NoveltiesTab(tuc: tuc),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
