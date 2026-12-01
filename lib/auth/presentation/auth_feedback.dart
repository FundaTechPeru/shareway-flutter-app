import 'dart:async';

import 'package:flutter/material.dart';

import '../../shared/data/shareway_api_client.dart';
import '../../shared/theme/app_theme.dart';

/// Error codes after which the code challenge cannot be used anymore and the
/// user has to start again from the login.
const verificationRestartCodes = {
  'CHALLENGE_LOCKED',
  'CHALLENGE_UNAVAILABLE',
  'RESEND_LIMIT_REACHED',
};

/// Whether [error] means the challenge is over and the user must go back to
/// the login.
bool requiresNewSignIn(Object error) =>
    error is ShareWayApiException &&
    verificationRestartCodes.contains(error.code);

const invalidCurrentPasswordMessage = 'La contraseña actual no es correcta.';
const passwordUnchangedMessage =
    'La nueva contraseña debe ser distinta de la actual.';
const adminAccountMessage = 'Esta cuenta no se puede eliminar desde aquí.';

/// Message for the account actions (edit profile, password, deletion).
/// A `400` is a validation error of the sent data.
String friendlyAccountMessage(Object error) {
  if (error is ShareWayApiException &&
      error.code == null &&
      error.statusCode == 400) {
    return 'Revisa los datos ingresados e inténtalo de nuevo.';
  }
  return friendlyAuthMessage(error);
}

/// Turns an auth/session error into a message for the user.
String friendlyAuthMessage(Object error) {
  if (error is ShareWayApiException) {
    final codeMessage = _messageForCode(error);
    if (codeMessage != null) return codeMessage;
    if (error.statusCode == 401) return 'Correo o contraseña incorrectos.';
    if (error.statusCode == 409) return 'Este perfil ya fue registrado.';
    if (error.statusCode == 429) {
      return 'Hay muchas solicitudes. Espera un momento e inténtalo de nuevo.';
    }
    return error.message;
  }
  if (error is TimeoutException) {
    return 'El servidor tardó demasiado en responder. Inténtalo otra vez.';
  }
  return 'No se pudo conectar con ShareWay. Revisa la URL del Gateway y tu conexión.';
}

String? _messageForCode(ShareWayApiException error) {
  switch (error.code) {
    case 'INVALID_CODE':
      final remaining = error.remainingAttempts;
      if (remaining == null) return 'Código incorrecto.';
      return remaining == 1
          ? 'Código incorrecto. Te queda 1 intento.'
          : 'Código incorrecto. Te quedan $remaining intentos.';
    case 'CODE_EXPIRED':
      return 'El código venció. Pide uno nuevo.';
    case 'CHALLENGE_LOCKED':
      return 'Demasiados intentos. Vuelve a iniciar sesión.';
    case 'CHALLENGE_UNAVAILABLE':
      return 'Este código ya no es válido. Vuelve a iniciar sesión.';
    case 'RESEND_COOLDOWN':
      return 'Espera a que termine la cuenta regresiva para pedir otro código.';
    case 'RESEND_LIMIT_REACHED':
      return 'Ya no puedes pedir más códigos. Vuelve a iniciar sesión.';
    case 'EMAIL_DELIVERY_FAILED':
      return 'No pudimos enviar el correo. Intenta de nuevo en unos minutos.';
    case 'INVALID_CURRENT_PASSWORD':
      return invalidCurrentPasswordMessage;
    case 'PASSWORD_UNCHANGED':
      return passwordUnchangedMessage;
    case 'ADMIN_ACCOUNT':
      return adminAccountMessage;
  }
  return null;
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
