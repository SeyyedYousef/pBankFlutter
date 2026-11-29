/// Data Repository Implementation for Profile Feature Slice (Theme Preference & Hardware Security State).
class ProfileRepositoryImpl {
  int _selectedThemeIndex = 0;

  int getSelectedThemeIndex() => _selectedThemeIndex;

  void saveSelectedThemeIndex(int index) {
    _selectedThemeIndex = index.clamp(0, 2);
  }
}
