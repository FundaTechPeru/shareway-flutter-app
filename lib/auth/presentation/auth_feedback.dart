import 'dart:async';

import 'package:flutter/material.dart';

import '../../shared/data/shareway_api_client.dart';
import '../../shared/theme/app_theme.dart';

/// Turns an auth/session error into a message for the user.
String friendlyAuthMessage(Object error) {
  if (error is ShareWayApiException) {
    if (error.statusCode == 401) return 'Correo o contraseña incorrectos.';
    if (error.statusCode == 409) return 'Este perfil ya fue registrado.';
    if (error.statusCode == 429) {
      return 'Hay demasiados intentos en este momento. Espera un minuto y vuelve a iniciar sesión.';
    }
    return error.message;
  }
  if (error is TimeoutException) {
    return 'El servidor tardó demasiado en responder. Inténtalo otra vez.';
  }
  return 'No se pudo conectar con ShareWay. Revisa la URL del Gateway y tu conexión.';
}

class AuthMessageBanner extends StatelessWidget {
  const AuthMessageBanner({
    super.key,
    required this.message,
    this.isError = true,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? ShareWayColors.error : ShareWayColors.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: TextStyle(color: color, fontSize: 12)),
    );
  }
}
