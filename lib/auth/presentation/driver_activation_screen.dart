import 'package:flutter/material.dart';

import '../../driver/domain/driver_api_models.dart';
import '../../shared/theme/app_theme.dart';
import 'auth_feedback.dart';

/// Lets a signed-in passenger create their driver profile. It is opened from
/// the passenger profile ("Quiero ser conductor"); it is never mandatory.
class DriverActivationScreen extends StatefulWidget {
  const DriverActivationScreen({
    super.key,
    required this.account,
    required this.onActivate,
  });

  final DriverAccountSnapshot account;
  final Future<void> Function({
    required String licenseNumber,
    required EmergencyContactData emergencyContact,
  })
  onActivate;

  @override
  State<DriverActivationScreen> createState() => _DriverActivationScreenState();
}

class _DriverActivationScreenState extends State<DriverActivationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _license = TextEditingController();
  final _contactName = TextEditingController();
  final _contactPhone = TextEditingController();
  final _relationship = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _license.dispose();
    _contactName.dispose();
    _contactPhone.dispose();
    _relationship.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onActivate(
        licenseNumber: _license.text,
        emergencyContact: EmergencyContactData(
          name: _contactName.text.trim(),
          phone: _contactPhone.text.trim(),
          relationship: _relationship.text.trim(),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = friendlyAuthMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Quiero ser conductor')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        children: [
          Text(
            'Activa tu perfil de conductor',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 7),
          Text(
            'Cuenta: ${widget.account.fullName} · ${widget.account.email}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          if (_error != null) ...[
            AuthMessageBanner(message: _error!),
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _license,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Número de licencia'),
            validator: (value) {
              final license = value?.trim() ?? '';
              if (!RegExp(r'^[A-Za-z0-9]{8,12}$').hasMatch(license)) {
                return 'Usa entre 8 y 12 letras o números.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _contactName,
            decoration: const InputDecoration(
              labelText: 'Contacto de emergencia',
            ),
            validator: _required,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _contactPhone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Celular de contacto'),
            validator: (value) {
              final phone = value?.trim() ?? '';
              if (!RegExp(r'^\+?\d{9,15}$').hasMatch(phone)) {
                return 'Ingresa de 9 a 15 dígitos.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _relationship,
            decoration: const InputDecoration(labelText: 'Parentesco'),
            validator: _required,
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Crear perfil de conductor'),
          ),
          const SizedBox(height: 9),
          const Text(
            'Tu perfil quedará pendiente de verificación hasta que revisen tus documentos.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ShareWayColors.muted, fontSize: 11),
          ),
        ],
      ),
    ),
  );
}

String? _required(String? value) =>
    value == null || value.trim().isEmpty ? 'Completa este dato.' : null;
