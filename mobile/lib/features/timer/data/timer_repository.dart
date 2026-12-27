import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../../planning/domain/plan_model.dart';

class TimerStatusResponse {
  final String serverTime;
  final String? planId;
  final String? planDate;
  final PlanItemModel? activeItem;
  final List<PlanItemModel> items;
  final int? wakingSeconds;

  const TimerStatusResponse({
    required this.serverTime,
    this.planId,
    this.planDate,
    this.activeItem,
    required this.items,
    this.wakingSeconds,
  });

  factory TimerStatusResponse.fromJson(Map<String, dynamic> json) {
    final activeItemJson = json['activeItem'];
    final itemsList = (json['items'] as List<dynamic>?) ?? [];

    return TimerStatusResponse(
      serverTime: json['serverTime'] as String,
      planId: json['planId'] as String?,
      planDate: json['planDate'] as String?,
      wakingSeconds: json['wakingSeconds'] as int?,
      activeItem: activeItemJson != null
          ? PlanItemModel.fromJson(activeItemJson as Map<String, dynamic>)
          : null,
      items: itemsList
          .map((item) => PlanItemModel.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class TimerActionResponse {
  final PlanItemModel item;
  final PlanItemModel? autoPausedItem;
  final DateTime serverTime;
  const TimerActionResponse({
    required this.item,
    required this.serverTime,
    this.autoPausedItem,
  });
}

class TimerResetResponse {
  final PlanItemModel planItem;
  final int wipedSeconds;
  final int newWakingSeconds;
  final DateTime serverTime;
  final bool isNoOp;
  const TimerResetResponse({
    required this.planItem,
    required this.wipedSeconds,
    required this.newWakingSeconds,
    required this.serverTime,
    required this.isNoOp,
  });
}

class TimerRepository {
  final Dio _dio;

  TimerRepository(this._dio);

  Future<TimerActionResponse> startTimer(String planItemId) async {
    try {
      final response = await _dio.post(
        '/api/timer/start',
        data: {'planItemId': planItemId},
      );

      final data = response.data['data'] as Map<String, dynamic>;
      return TimerActionResponse(
        item: PlanItemModel.fromJson(
          data['activeItem'] as Map<String, dynamic>,
        ),
        autoPausedItem: data['autoPausedItem'] == null
            ? null
            : PlanItemModel.fromJson(
                data['autoPausedItem'] as Map<String, dynamic>,
              ),
        serverTime: DateTime.parse(data['serverTime'] as String),
      );
    } on DioException catch (e) {
      final msg =
          e.response?.data?['error'] ?? e.message ?? 'Failed to start timer';
      throw Exception(msg);
    }
  }

  Future<TimerActionResponse> pauseTimer(String planItemId) async {
    try {
      final response = await _dio.post(
        '/api/timer/pause',
        data: {'planItemId': planItemId},
      );
      final data = response.data['data'] as Map<String, dynamic>;
      return TimerActionResponse(
        item: PlanItemModel.fromJson(
          data['pausedItem'] as Map<String, dynamic>,
        ),
        serverTime: DateTime.parse(data['serverTime'] as String),
      );
    } on DioException catch (e) {
      final msg =
          e.response?.data?['error'] ?? e.message ?? 'Failed to pause timer';
      throw Exception(msg);
    }
  }

  Future<TimerResetResponse> resetTimer(String planItemId) async {
    try {
      final response = await _dio.post('/api/timer/$planItemId/reset');
      final data = response.data['data'] as Map<String, dynamic>;
      return TimerResetResponse(
        planItem: PlanItemModel.fromJson(data['planItem'] as Map<String, dynamic>),
        wipedSeconds: data['wipedSeconds'] as int,
        newWakingSeconds: data['newWakingSeconds'] as int,
        serverTime: DateTime.parse(data['serverTime'] as String),
        isNoOp: data['isNoOp'] as bool? ?? false,
      );
    } on DioException catch (e) {
      final msg = e.response?.data?['error'] ?? e.message ?? 'Failed to reset timer';
      throw Exception(msg);
    }
  }

  Future<TimerStatusResponse> getStatus([String? date]) async {
    try {
      final response = await _dio.get(
        '/api/timer/status',
        queryParameters: date != null ? {'date': date} : null,
      );

      final data = response.data['data'] as Map<String, dynamic>;
      return TimerStatusResponse.fromJson(data);
    } on DioException catch (e) {
      final msg =
          e.response?.data?['error'] ?? e.message ?? 'Failed to fetch status';
      throw Exception(msg);
    }
  }
}

final timerRepositoryProvider = Provider<TimerRepository>((ref) {
  final dio = ref.watch(dioProvider);
  return TimerRepository(dio);
});
