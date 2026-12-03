import '../../../shared/database/encrypted_db.dart';

/// Data Repository Implementation for Profile Feature Slice:
/// Persists theme mode, font scale, 2FA state, passkey credentials, and privacy rules
/// inside encrypted local storage (`PBankLocalDatabase`).
class ProfileRepositoryImpl {
  ProfileRepositoryImpl({PBankLocalDatabase? localDb}) : _localDb = localDb;

  final PBankLocalDatabase? _localDb;
  int _selectedThemeIndex = 0;
  double _fontScale = 1.0;

  int getSelectedThemeIndex() {
    final saved = _localDb?.getPreference('theme_index');
    if (saved != null) {
      return (int.tryParse(saved) ?? _selectedThemeIndex).clamp(0, 2);
    }
    return _selectedThemeIndex;
  }

  void saveSelectedThemeIndex(int index) {
    _selectedThemeIndex = index.clamp(0, 2);
    _localDb?.setPreference('theme_index', _selectedThemeIndex.toString());
  }

  double getFontScale() {
    final saved = _localDb?.getPreference('font_scale');
    if (saved != null) {
      return (double.tryParse(saved) ?? _fontScale).clamp(0.9, 1.2);
    }
    return _fontScale;
  }

  void saveFontScale(double scale) {
    _fontScale = scale.clamp(0.9, 1.2);
    _localDb?.setPreference('font_scale', _fontScale.toStringAsFixed(2));
  }
}
