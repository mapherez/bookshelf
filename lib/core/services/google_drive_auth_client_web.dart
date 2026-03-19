// ignore_for_file: non_constant_identifier_names

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:http/http.dart' as http;

import 'google_drive_auth_client.dart';
import 'google_drive_config.dart';

GoogleDriveAuthClient createGoogleDriveAuthClient() =>
    WebGoogleDriveAuthClient();

@JS('google')
external _GoogleNamespace? get _google;

@JS()
@staticInterop
class _GoogleNamespace {}

extension _GoogleNamespaceExtension on _GoogleNamespace {
  external _GoogleAccountsNamespace? get accounts;
}

@JS()
@staticInterop
class _GoogleAccountsNamespace {}

extension _GoogleAccountsNamespaceExtension on _GoogleAccountsNamespace {
  external _GoogleOauth2Namespace? get oauth2;
}

@JS()
@staticInterop
class _GoogleOauth2Namespace {}

extension _GoogleOauth2NamespaceExtension on _GoogleOauth2Namespace {
  external _GoogleTokenClient initTokenClient(_GoogleTokenClientConfig config);
}

@JS()
@staticInterop
class _GoogleTokenClient {}

extension _GoogleTokenClientExtension on _GoogleTokenClient {
  external void requestAccessToken(_GoogleTokenRequestConfig config);
}

@JS()
@staticInterop
@anonymous
class _GoogleTokenClientConfig {
  external factory _GoogleTokenClientConfig({
    JSString client_id,
    JSString scope,
    JSFunction callback,
  });
}

@JS()
@staticInterop
@anonymous
class _GoogleTokenRequestConfig {
  external factory _GoogleTokenRequestConfig({JSString prompt});
}

@JS()
@staticInterop
class _GoogleTokenResponse {}

extension _GoogleTokenResponseExtension on _GoogleTokenResponse {
  external JSString? get access_token;

  external JSString? get error;
}

class WebGoogleDriveAuthClient implements GoogleDriveAuthClient {
  WebGoogleDriveAuthClient({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;
  String? _accessToken;

  @override
  bool get isConfigured => GoogleDriveConfig.isConfigured;

  @override
  Future<String> requestAccessToken({bool interactive = false}) async {
    if (!isConfigured) {
      throw StateError('GOOGLE_DRIVE_CLIENT_ID is not configured.');
    }

    final google = _google;
    if (google == null) {
      throw StateError('Google Identity Services script is not loaded.');
    }

    final oauth2 = google.accounts?.oauth2;
    if (oauth2 == null) {
      throw StateError('Google OAuth client is unavailable on this page.');
    }

    final completer = Completer<String>();
    final client = oauth2.initTokenClient(
      _GoogleTokenClientConfig(
        client_id: GoogleDriveConfig.clientId.toJS,
        scope: GoogleDriveConfig.filesScope.toJS,
        callback: ((_GoogleTokenResponse response) {
          try {
            final accessToken = response.access_token?.toDart;
            final error = response.error?.toDart;
            if (accessToken != null && accessToken.isNotEmpty) {
              _accessToken = accessToken;
              if (!completer.isCompleted) {
                completer.complete(accessToken);
              }
              return;
            }

            if (!completer.isCompleted) {
              completer.completeError(
                StateError(
                  error ??
                      'Google authentication did not return an access token.',
                ),
              );
            }
          } catch (error, stackTrace) {
            if (!completer.isCompleted) {
              completer.completeError(error, stackTrace);
            }
          }
        }).toJS,
      ),
    );

    client.requestAccessToken(
      _GoogleTokenRequestConfig(prompt: (interactive ? 'consent' : '').toJS),
    );

    return completer.future;
  }

  @override
  Future<GoogleDriveUserProfile> fetchCurrentUserProfile() async {
    final accessToken =
        _accessToken ?? await requestAccessToken(interactive: true);
    final response = await _httpClient.get(
      Uri.parse(
        'https://www.googleapis.com/drive/v3/about?fields=user(displayName,emailAddress)',
      ),
      headers: {'Authorization': 'Bearer $accessToken'},
    );

    if (response.statusCode >= 400) {
      throw StateError(
        'Failed to fetch Google Drive profile (${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final user = Map<String, dynamic>.from(decoded['user'] as Map);
    final email = (user['emailAddress'] as String? ?? '').trim();
    final displayName = (user['displayName'] as String? ?? '').trim();

    if (email.isEmpty) {
      throw StateError(
        'Google Drive profile did not include an email address.',
      );
    }

    return GoogleDriveUserProfile(
      email: email,
      displayName: displayName.isEmpty ? email : displayName,
    );
  }

  @override
  Future<void> disconnect() async {
    _accessToken = null;
  }
}
