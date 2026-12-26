import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/dio_client.dart';

/// Account-scoped recovery snapshots. Never replay an unconfirmed timer command.
class TimerStore {
  static const storage = FlutterSecureStorage();
  late final Future<String?> _accountKey = _key();
  Future<String?> _key() async {
    final token = await AuthInterceptor.getAccessToken();
    if (token == null) return null;
    final claims = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))),
    ) as Map;
    final id = claims['userId'] ?? claims['sub'];
    return id == null ? null : 'timer_snapshot_v1_$id';
  }

  Future<Map<String, dynamic>?> read() async {
    try {
      final key = await _accountKey;
      if (key == null) return null;
      final value = await storage.read(key: key);
      return value == null ? null : jsonDecode(value) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> write(Map<String, dynamic> snapshot) async {
    try {
      final key = await _accountKey;
      if (key != null) {
        await storage.write(key: key, value: jsonEncode(snapshot));
      }
    } catch (_) {
      /* Server remains authoritative if local storage is unavailable. */
    }
  }
}

final timerStoreProvider = Provider<TimerStore>((ref) => TimerStore());

enum ClockView { analog, digital }

final clockViewProvider = NotifierProvider<ClockViewPreference, ClockView>(
  ClockViewPreference.new,
);

class ClockViewPreference extends Notifier<ClockView> {
  int _revision = 0;
  @override
  ClockView build() {
    Future.microtask(() async {
      final revision = _revision;
      try {
        final saved = await TimerStore.storage.read(key: 'clock_view');
        if (ref.mounted && revision == _revision) {
          state = saved == 'digital' ? ClockView.digital : ClockView.analog;
        }
      } catch (_) {}
    });
    return ClockView.analog;
  }

  Future<void> select(ClockView view) async {
    _revision++;
    state = view;
    try {
      await TimerStore.storage.write(key: 'clock_view', value: view.name);
    } catch (_) {}
  }
}
