import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shareway_flutter_app/auth/domain/auth_models.dart';
import 'package:shareway_flutter_app/auth/presentation/verify_code_screen.dart';
import 'package:shareway_flutter_app/shared/data/shareway_api_client.dart';
import 'package:shareway_flutter_app/shared/theme/app_theme.dart';

const _challenge = VerificationChallenge(
  challengeId: 'challenge-1',
  purpose: VerificationPurpose.emailVerification,
  maskedEmail: 'l***@upc.edu.pe',
  expiresIn: 600,
  resendAvailableIn: 3,
);

class _Harness {
  final verified = <String>[];
  int resends = 0;
  final restarts = <String>[];
  Object? verifyError;
  Object? resendError;
}

Future<_Harness> _pumpScreen(
  WidgetTester tester, {
  VerificationChallenge challenge = _challenge,
  _Harness? harness,
}) async {
  final h = harness ?? _Harness();
  final navigatorKey = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      navigatorKey: navigatorKey,
      home: const Scaffold(body: Text('root')),
    ),
  );
  navigatorKey.currentState!.push(
    MaterialPageRoute<void>(
      builder: (_) => VerifyCodeScreen(
        challenge: challenge,
        onVerify: (challenge, code) async {
          h.verified.add(code);
          final error = h.verifyError;
          if (error != null) throw error;
        },
        onResend: (challenge) async {
          h.resends++;
          final error = h.resendError;
          if (error != null) throw error;
          return challenge.copyWith(expiresIn: 600, resendAvailableIn: 5);
        },
        onRestartRequired: h.restarts.add,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return h;
}

Finder _otpBox(int index) => find.byKey(ValueKey('otp-$index'));

TextButton _resendButton(WidgetTester tester) => tester.widget<TextButton>(
  find.ancestor(
    of: find.text('Reenviar código'),
    matching: find.byType(TextButton),
  ),
);

void main() {
  testWidgets('shows the email verification copy, not SMS', (tester) async {
    await _pumpScreen(tester);

    expect(find.text('Verifica tu correo'), findsOneWidget);
    expect(
      find.text('Enviamos un código de 6 dígitos a l***@upc.edu.pe.'),
      findsOneWidget,
    );
    expect(find.textContaining('SMS'), findsNothing);
    final firstBox = tester.widget<TextField>(_otpBox(0));
    expect(firstBox.keyboardType, TextInputType.number);
    expect(firstBox.autofillHints, contains(AutofillHints.oneTimeCode));
  });

  testWidgets('2FA challenges use the two-step title', (tester) async {
    await _pumpScreen(
      tester,
      challenge: const VerificationChallenge(
        challengeId: 'c',
        purpose: VerificationPurpose.login2fa,
        maskedEmail: 'l***@upc.edu.pe',
        expiresIn: 300,
        resendAvailableIn: 0,
      ),
    );
    expect(find.text('Verificación en dos pasos'), findsOneWidget);
  });

  testWidgets('pasting the 6 digits submits automatically', (tester) async {
    final h = await _pumpScreen(tester);

    await tester.enterText(_otpBox(0), '123456');
    await tester.pumpAndSettle();

    expect(h.verified, ['123456']);
    expect(find.byType(VerifyCodeScreen), findsNothing);
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('typing the last digit submits automatically', (tester) async {
    final h = await _pumpScreen(tester);

    for (var i = 0; i < 6; i++) {
      await tester.enterText(_otpBox(i), '${i + 1}');
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(h.verified, ['123456']);
  });

  testWidgets('a wrong code shows the remaining attempts and clears', (
    tester,
  ) async {
    final h = _Harness()
      ..verifyError = const ShareWayApiException(
        400,
        'Invalid code',
        code: 'INVALID_CODE',
        remainingAttempts: 2,
      );
    await _pumpScreen(tester, harness: h);

    await tester.enterText(_otpBox(0), '000000');
    await tester.pumpAndSettle();

    expect(
      find.text('Código incorrecto. Te quedan 2 intentos.'),
      findsOneWidget,
    );
    expect(find.byType(VerifyCodeScreen), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      final box = tester.widget<TextField>(_otpBox(i));
      expect(box.controller!.text, isEmpty);
    }
  });

  testWidgets('an expired code asks for a new one', (tester) async {
    final h = _Harness()
      ..verifyError = const ShareWayApiException(
        400,
        'Expired',
        code: 'CODE_EXPIRED',
      );
    await _pumpScreen(tester, harness: h);

    await tester.enterText(_otpBox(0), '123456');
    await tester.pumpAndSettle();

    expect(find.text('El código venció. Pide uno nuevo.'), findsWidgets);
  });

  testWidgets('a locked challenge sends the user back to the login', (
    tester,
  ) async {
    final h = _Harness()
      ..verifyError = const ShareWayApiException(
        423,
        'Locked',
        code: 'CHALLENGE_LOCKED',
      );
    await _pumpScreen(tester, harness: h);

    await tester.enterText(_otpBox(0), '123456');
    await tester.pumpAndSettle();

    expect(h.restarts, ['Demasiados intentos. Vuelve a iniciar sesión.']);
  });

  testWidgets('resend stays disabled during the countdown', (tester) async {
    final h = await _pumpScreen(tester);

    expect(find.text('Puedes pedir otro código en 0:03'), findsOneWidget);
    expect(_resendButton(tester).onPressed, isNull);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Puedes pedir otro código en 0:02'), findsOneWidget);
    expect(_resendButton(tester).onPressed, isNull);

    await tester.pump(const Duration(seconds: 2));
    expect(_resendButton(tester).onPressed, isNotNull);

    await tester.tap(find.text('Reenviar código'));
    await tester.pump();
    await tester.pump();

    expect(h.resends, 1);
    expect(find.text('Te enviamos un código nuevo.'), findsOneWidget);
    expect(find.text('Puedes pedir otro código en 0:05'), findsOneWidget);
    expect(_resendButton(tester).onPressed, isNull);
  });

  testWidgets('RESEND_COOLDOWN keeps the button blocked with its countdown', (
    tester,
  ) async {
    final h = _Harness()
      ..resendError = const ShareWayApiException(
        429,
        'Cooldown',
        code: 'RESEND_COOLDOWN',
        retryAfter: 20,
      );
    await _pumpScreen(
      tester,
      harness: h,
      challenge: _challenge.copyWith(resendAvailableIn: 0),
    );

    await tester.tap(find.text('Reenviar código'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Puedes pedir otro código en 0:20'), findsOneWidget);
    expect(_resendButton(tester).onPressed, isNull);
  });

  testWidgets('no more resends sends the user back to the login', (
    tester,
  ) async {
    final h = _Harness()
      ..resendError = const ShareWayApiException(
        429,
        'Limit',
        code: 'RESEND_LIMIT_REACHED',
      );
    await _pumpScreen(
      tester,
      harness: h,
      challenge: _challenge.copyWith(resendAvailableIn: 0),
    );

    await tester.tap(find.text('Reenviar código'));
    await tester.pumpAndSettle();

    expect(h.restarts, [
      'Ya no puedes pedir más códigos. Vuelve a iniciar sesión.',
    ]);
  });

  testWidgets('"Volver" discards the challenge', (tester) async {
    final h = await _pumpScreen(tester);

    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();

    expect(find.byType(VerifyCodeScreen), findsNothing);
    expect(h.verified, isEmpty);
  });
}
