import '../nucleo/energia/controle_de_energia.dart';

class RelogioReal implements Relogio {
  const RelogioReal();

  @override
  DateTime agora() => DateTime.now();

  @override
  Future<void> esperar(Duration duracao) => Future<void>.delayed(duracao);
}
