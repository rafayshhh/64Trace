abstract final class AppConstants {
  static const String appName = '64Trace';
  static const String brandName = 'KreateKode';
  static const String tagline = 'Every game leaves a trace.';
  static const String appVersion = '0.1.0';
  static const String userAgent = '64Trace/0.1.0 (KreateKode; open-source)';

  // Public API Base URLs
  static const String chessComBaseUrl = 'https://api.chess.com/pub';
  static const String lichessBaseUrl = 'https://lichess.org/api';

  // Hive CE Box Names
  static const String accountsBox = 'accounts_box';
  static const String settingsBox = 'settings_box';
  static const String gamesBox = 'games_box';
  static const String importMetaBox = 'import_meta_box';
  static const String analysisBox = 'analysis_box';
  static const String trainingBox = 'training_box';

  // Storage Keys
  static const String chessComAccountKey = 'chess_com_account';
  static const String lichessAccountKey = 'lichess_account';
  static const String themeModeKey = 'theme_mode';
}
