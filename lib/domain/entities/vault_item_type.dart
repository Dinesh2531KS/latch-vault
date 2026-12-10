enum VaultItemType {
  login('Logins', 'Login'),
  secureNote('Secure Notes', 'Secure Note'),
  confidentialBank('Confidential', 'Confidential Bank');

  final String filterLabel;
  final String singularLabel;
  const VaultItemType(this.filterLabel, this.singularLabel);

  static VaultItemType fromStorage(String? value) {
    return VaultItemType.values.firstWhere(
      (e) => e.name == value || e.filterLabel == value,
      orElse: () => VaultItemType.login,
    );
  }
}