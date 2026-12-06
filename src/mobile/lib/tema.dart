import 'package:material_ui/material_ui.dart';

/// Cores dos estados do PC (direção visual do plano).
class CoresEstado {
  const CoresEstado._();

  static const ligado = Color(0xFF4CC38A);
  static const ligando = Color(0xFFE8A33D);
  static const travado = Color(0xFFE5484D);
  static const desligado = Color(0xFF6B7280);
}

const _fonteTexto = 'IBMPlexSans';
const _fonteNumero = 'IBMPlexMono';

/// Estilo para números (W, °C, %, GB): Plex Mono com algarismos tabulares.
const estiloNumero = TextStyle(
  fontFamily: _fonteNumero,
  fontWeight: FontWeight.w500,
  fontSize: 20,
  fontFeatures: [FontFeature.tabularFigures()],
);

ThemeData _montar({
  required Brightness brilho,
  required Color fundo,
  required Color superficie,
  required Color linha,
  required Color texto,
  required Color secundario,
}) {
  final esquema = ColorScheme(
    brightness: brilho,
    primary: CoresEstado.ligando,
    onPrimary: const Color(0xFF141619),
    secondary: CoresEstado.ligado,
    onSecondary: const Color(0xFF141619),
    error: CoresEstado.travado,
    onError: const Color(0xFFFFFFFF),
    surface: superficie,
    onSurface: texto,
    onSurfaceVariant: secundario,
    outline: linha,
    outlineVariant: linha,
  );
  final forma = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    useMaterial3: true,
    brightness: brilho,
    colorScheme: esquema,
    fontFamily: _fonteTexto,
    scaffoldBackgroundColor: fundo,
    dividerTheme: DividerThemeData(color: linha, thickness: 1, space: 1),
    appBarTheme: AppBarThemeData(
      backgroundColor: fundo,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(elevation: 0, color: superficie, shadowColor: Colors.transparent),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(elevation: 0, shape: forma),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(elevation: 0, shape: forma),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        elevation: 0,
        shape: forma,
        side: BorderSide(color: linha),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: forma)),
  );
}

final ThemeData temaEscuro = _montar(
  brilho: Brightness.dark,
  fundo: const Color(0xFF141619),
  superficie: const Color(0xFF1E2125),
  linha: const Color(0xFF2C3036),
  texto: const Color(0xFFECEDEE),
  secundario: const Color(0xFF9BA1A6),
);

final ThemeData temaClaro = _montar(
  brilho: Brightness.light,
  fundo: const Color(0xFFF6F7F8),
  superficie: const Color(0xFFFFFFFF),
  linha: const Color(0xFFDDE0E3),
  texto: const Color(0xFF16181B),
  secundario: const Color(0xFF5F666C),
);
