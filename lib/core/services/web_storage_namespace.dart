class WebStorageNamespace {
  const WebStorageNamespace._(this.id);

  static const guest = WebStorageNamespace._('guest');

  factory WebStorageNamespace.googleAccount(String accountId) {
    final normalizedAccountId = accountId.trim();
    if (normalizedAccountId.isEmpty) {
      throw ArgumentError.value(accountId, 'accountId', 'Must not be empty.');
    }

    return WebStorageNamespace._('google:$normalizedAccountId');
  }

  factory WebStorageNamespace.custom(String id) {
    final normalizedId = id.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be empty.');
    }

    return WebStorageNamespace._(normalizedId);
  }

  final String id;

  bool get isGuest => id == guest.id;

  String scopedDocumentKey(String baseKey) => '$id::document::$baseKey';

  String scopedSettingsKey(String baseKey) => '$id::settings::$baseKey';

  String scopedCoverKey(String assetId) => '$id::cover::$assetId';

  bool isScopedCoverRecordKey(String key) => key.startsWith('$id::cover::');

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WebStorageNamespace &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => id;
}
