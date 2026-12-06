/// Implementações reais (Android) do acompanhamento em segundo plano (T21).
library;

import 'dart:ui' show Color;

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'segundo_plano.dart';

/// Serviço em primeiro plano `dataSync`: só mantém o processo vivo e mostra a
/// notificação fixa; a lógica segue no isolate principal.
class ServicoPrimeiroPlanoAndroid implements ServicoPrimeiroPlano {
  bool _configurado = false;

  void _configurar() {
    if (_configurado) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'acompanhamento',
        channelName: 'Acompanhamento do PC',
        channelDescription: 'Aparece enquanto o PC liga com o app fechado.',
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowAutoRestart: false,
        stopWithTask: true,
      ),
    );
    _configurado = true;
  }

  /// Pede POST_NOTIFICATIONS (Android 13+) quando ainda não foi concedida.
  Future<bool> garantirPermissao() async {
    var p = await FlutterForegroundTask.checkNotificationPermission();
    if (p != NotificationPermission.granted) {
      p = await FlutterForegroundTask.requestNotificationPermission();
    }
    return p == NotificationPermission.granted;
  }

  @override
  Future<bool> iniciar({required String titulo, required String texto}) async {
    try {
      _configurar();
      final r = await FlutterForegroundTask.startService(
        serviceTypes: [ForegroundServiceTypes.dataSync],
        notificationTitle: titulo,
        notificationText: texto,
        notificationIcon: const NotificationIcon(
          metaDataName: 'io.github.enildomartins.controle_pc.ICONE_NOTIFICACAO',
        ),
      );
      return r is ServiceRequestSuccess;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> parar() async {
    try {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {}
  }
}

/// Notificação final comum (não some quando o serviço para).
class NotificadorFinalAndroid implements NotificadorFinal {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _pronto = false;

  Future<void> _inicializar() async {
    if (_pronto) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notificacao'),
      ),
    );
    _pronto = true;
  }

  @override
  Future<void> mostrar({required String titulo, String? texto}) async {
    try {
      await _inicializar();
      await _plugin.show(
        id: 2,
        title: titulo,
        body: texto,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'resultado',
            'Resultado',
            channelDescription: 'Avisa quando o PC termina de ligar.',
            importance: Importance.high,
            priority: Priority.high,
            color: Color(0xFF2EC4B6),
          ),
        ),
      );
    } catch (_) {}
  }
}
