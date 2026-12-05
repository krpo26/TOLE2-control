import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../providers/appearance_provider.dart';
import '../../services/logo_store.dart';
import '../../widgets/app_logo.dart';

/// Solo admin: elegir el logo de inicio (login) y la imagen/logo de la
/// interfaz (barra superior).
class AppLogosScreen extends StatefulWidget {
  const AppLogosScreen({super.key});

  @override
  State<AppLogosScreen> createState() => _AppLogosScreenState();
}

class _AppLogosScreenState extends State<AppLogosScreen> {
  LogoSlot? _busy;

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pick(LogoSlot slot) async {
    setState(() => _busy = slot);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 90,
      );
      if (picked == null) return;
      final Uint8List bytes = await picked.readAsBytes();
      if (bytes.length > 700 * 1024) {
        _snack('La imagen es muy pesada. Elegí una más chica.');
        return;
      }
      if (!mounted) return;
      await context.read<AppearanceProvider>().setLogo(slot, bytes);
      _snack('Logo guardado.');
    } catch (_) {
      _snack('No se pudo abrir la galería o guardar el logo.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _reset(LogoSlot slot) async {
    setState(() => _busy = slot);
    try {
      await context.read<AppearanceProvider>().setLogo(slot, null);
      _snack('Se volvió al logo original.');
    } catch (_) {
      _snack('No se pudo restablecer el logo.');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Widget _section({
    required String title,
    required String help,
    required LogoSlot slot,
    required AppLogoKind kind,
    required bool hasCustom,
  }) {
    final busy = _busy == slot;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(help, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: AppLogo(height: 90, kind: kind),
              ),
            ),
            const SizedBox(height: 4),
            Center(
              child: Text(hasCustom ? 'Logo cargado' : 'Logo original',
                  style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy ? null : () => _pick(slot),
                    icon: busy
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.photo_library_outlined),
                    label: const Text('Elegir imagen'),
                  ),
                ),
                if (hasCustom) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: busy ? null : () => _reset(slot),
                    child: const Text('Original'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<AppearanceProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Logos de la app')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(
            title: 'Logo de inicio',
            help: 'Se ve al ingresar (pantalla de login) y en la '
                'configuración inicial.',
            slot: LogoSlot.login,
            kind: AppLogoKind.login,
            hasCustom: appearance.loginLogo != null,
          ),
          const SizedBox(height: 12),
          _section(
            title: 'Imagen de la interfaz',
            help: 'Se ve en la barra superior de la pantalla de trabajo, '
                'junto al nombre de la app.',
            slot: LogoSlot.interfaceTop,
            kind: AppLogoKind.interfaceTop,
            hasCustom: appearance.interfaceLogo != null,
          ),
          const SizedBox(height: 12),
          const Text(
            'Recomendado: imagen cuadrada o apaisada, con fondo transparente '
            '(PNG). Se reduce sola a 512 px y puede pesar hasta 700 KB. Los '
            'logos se guardan en este celular y van incluidos en el respaldo '
            'de Drive.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
