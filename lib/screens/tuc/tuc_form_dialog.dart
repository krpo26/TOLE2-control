import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/tuc.dart';
import '../../providers/auth_provider.dart';
import '../../providers/tuc_provider.dart';

/// Alta / edición de un TUC (número y marca). Se muestra en la solapa
/// como "TUC <número> <MARCA>".
Future<void> showTucFormDialog(BuildContext context, {Tuc? existing}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _TucFormDialog(existing: existing),
  );
}

class _TucFormDialog extends StatefulWidget {
  final Tuc? existing;
  const _TucFormDialog({this.existing});

  @override
  State<_TucFormDialog> createState() => _TucFormDialogState();
}

class _TucFormDialogState extends State<_TucFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _number;
  late final TextEditingController _brand;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _number = TextEditingController(text: widget.existing?.number ?? '');
    _brand = TextEditingController(text: widget.existing?.brand ?? '');
  }

  @override
  void dispose() {
    _number.dispose();
    _brand.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final actor = context.read<AuthProvider>().username;
    final error = await context.read<TucProvider>().saveTuc(
          existing: widget.existing,
          number: _number.text,
          brand: _brand.text,
          actor: actor,
        );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Agregar TUC' : 'Editar TUC'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _number,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
 border: const OutlineInputBorder(),
                labelText: 'Número de TUC (ej. 6185)',
                prefixIcon: Icon(Icons.tag),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _brand,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
 border: const OutlineInputBorder(),
                labelText: 'Marca',
                prefixIcon: Icon(Icons.directions_bus_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: _saving ? null : _save, child: const Text('Guardar')),
      ],
    );
  }
}
