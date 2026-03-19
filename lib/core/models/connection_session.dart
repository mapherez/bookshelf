enum ConnectionProvider {
  google;

  String get value => switch (this) {
    ConnectionProvider.google => 'google',
  };

  static ConnectionProvider? fromValue(String? value) {
    return switch (value) {
      'google' => ConnectionProvider.google,
      _ => null,
    };
  }
}

class ConnectionSession {
  const ConnectionSession._({
    required this.provider,
    required this.accountId,
    required this.email,
    required this.displayName,
  });

  const ConnectionSession.guest()
    : this._(provider: null, accountId: null, email: null, displayName: null);

  factory ConnectionSession.google({
    required String accountId,
    required String email,
    String? displayName,
  }) {
    final normalizedAccountId = accountId.trim().toLowerCase();
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedDisplayName = displayName?.trim();

    if (normalizedAccountId.isEmpty) {
      throw ArgumentError.value(accountId, 'accountId', 'Must not be empty.');
    }
    if (normalizedEmail.isEmpty) {
      throw ArgumentError.value(email, 'email', 'Must not be empty.');
    }

    return ConnectionSession._(
      provider: ConnectionProvider.google,
      accountId: normalizedAccountId,
      email: normalizedEmail,
      displayName: normalizedDisplayName?.isEmpty == true
          ? null
          : normalizedDisplayName,
    );
  }

  factory ConnectionSession.fromJson(Map<String, dynamic> json) {
    final provider = ConnectionProvider.fromValue(json['provider'] as String?);
    if (provider == null) {
      return const ConnectionSession.guest();
    }

    return ConnectionSession.google(
      accountId: json['accountId'] as String? ?? '',
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String?,
    );
  }

  final ConnectionProvider? provider;
  final String? accountId;
  final String? email;
  final String? displayName;

  bool get isGuest => provider == null;
  bool get isConnected => !isGuest;

  String get storageKey =>
      isGuest ? 'guest' : '${provider!.value}:${accountId!}';

  String get summaryLabel {
    if (isGuest) {
      return 'Guest mode';
    }

    return displayName ?? email ?? accountId!;
  }

  Map<String, dynamic> toJson() {
    return {
      'provider': provider?.value,
      'accountId': accountId,
      'email': email,
      'displayName': displayName,
    };
  }
}
