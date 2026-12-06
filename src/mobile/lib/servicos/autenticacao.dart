import 'package:local_auth/local_auth.dart';

/// Pede ao usuário que prove quem é (digital/rosto ou PIN/padrão/senha do aparelho).
abstract interface class Autenticador {
  /// Verdadeiro se o aparelho tem algum bloqueio de tela configurado.
  Future<bool> temBloqueio();

  /// Mostra o pedido do sistema; devolve true só se o usuário foi autenticado.
  Future<bool> autenticar(String motivo);
}

/// Usa o `local_auth`: biometria OU credencial do aparelho (`biometricOnly: false`).
class AutenticadorLocal implements Autenticador {
  AutenticadorLocal([LocalAuthentication? local]) : _local = local ?? LocalAuthentication();

  final LocalAuthentication _local;

  @override
  Future<bool> temBloqueio() async {
    try {
      return await _local.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> autenticar(String motivo) async {
    try {
      if (!await temBloqueio()) return false;
      return await _local.authenticate(localizedReason: motivo, biometricOnly: false);
    } catch (_) {
      return false;
    }
  }
}
