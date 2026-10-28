import 'package:web_scoket/core/network/api_client.dart';
import 'package:web_scoket/core/network/api_records.dart';
import 'package:web_scoket/features/MentorMeter/modules/reviewForm/models/review_model.dart';
import '../model/schedule_model.dart';

class ScheduleCompletion {
  const ScheduleCompletion({required this.schedule, required this.review});
  final ScheduleModel schedule;
  final ReviewModel review;
}

class ScheduleService {
  ScheduleService({ApiClient? api}) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  String _path(String id) => '/api/schedules/${Uri.encodeComponent(id)}';

  Future<ScheduleModel> createSchedule(ScheduleModel schedule) async =>
      ScheduleModel.fromJson(
          await _api.post('/api/schedules', schedule.toCreateJson()));

  Future<List<ScheduleModel>> getSchedules(
          {int? limit,
          int? offset,
          String? orderBy = 'schedule_date',
          bool ascending = true}) =>
      _list(
          orderBy: orderBy ?? 'schedule_date',
          ascending: ascending,
          limit: limit,
          offset: offset);

  Future<List<ScheduleModel>> _list(
      {required String orderBy,
      required bool ascending,
      int? limit,
      int? offset,
      bool Function(Map<String, dynamic>)? where}) async {
    final response = await _api.get('/api/schedules');
    return selectRecords(response,
            orderBy: orderBy,
            ascending: ascending,
            limit: limit,
            offset: offset,
            where: where)
        .map(ScheduleModel.fromJson)
        .toList();
  }

  Future<ScheduleModel?> getScheduleById(String scheduleId) async {
    final schedules = await getSchedules();
    for (final schedule in schedules) {
      if (schedule.id == scheduleId) return schedule;
    }
    return null;
  }

  Future<ScheduleModel> updateSchedule(
          String scheduleId, ScheduleModel schedule) async =>
      ScheduleModel.fromJson(
          await _api.put(_path(scheduleId), schedule.toUpdateJson()));

  Future<void> deleteSchedule(String scheduleId) async {
    await _api.delete(_path(scheduleId));
  }

  Future<ScheduleModel> updateStatus(String scheduleId, String status) async {
    if (!['pending', 'completed', 'cancelled'].contains(status)) {
      throw const ApiException('Invalid schedule status.');
    }
    return ScheduleModel.fromJson(
        await _api.patch('${_path(scheduleId)}/status', {'status': status}));
  }

  Future<ScheduleCompletion> completeSchedule(
      String scheduleId, double reviewScore) async {
    if (!reviewScore.isFinite || reviewScore < 1 || reviewScore > 10) {
      throw const ApiException('Review score must be between 1 and 10.');
    }
    final data = await _api
        .post('${_path(scheduleId)}/complete', {'review_score': reviewScore});
    return ScheduleCompletion(
        schedule: ScheduleModel.fromJson(data['schedule']),
        review: ReviewModel.fromJson(data['review']));
  }

  Future<List<ScheduleModel>> getSchedulesByDateRange(
          DateTime startDate, DateTime endDate,
          {String orderBy = 'schedule_date', bool ascending = true}) =>
      _list(
          orderBy: orderBy,
          ascending: ascending,
          where: (record) =>
              inDateRange(record['schedule_date'], startDate, endDate));

  Future<List<ScheduleModel>> searchSchedules(String searchTerm,
          {String orderBy = 'schedule_date', bool ascending = true}) =>
      _list(
          orderBy: orderBy,
          ascending: ascending,
          where: (record) => matchesSearch(record, searchTerm,
              ['mentor_name', 'intern_name', 'session_topic']));

  Future<List<ScheduleModel>> getUpcomingSchedules(
          {int? limit,
          String orderBy = 'schedule_date',
          bool ascending = true}) =>
      _list(
          orderBy: orderBy,
          ascending: ascending,
          limit: limit,
          where: (record) =>
              record['schedule_date']
                  .toString()
                  .split('T')
                  .first
                  .compareTo(dateOnly(DateTime.now())) >=
              0);

  Future<List<ScheduleModel>> getPastSchedules(
          {int? limit,
          String orderBy = 'schedule_date',
          bool ascending = false}) =>
      _list(
          orderBy: orderBy,
          ascending: ascending,
          limit: limit,
          where: (record) =>
              record['schedule_date']
                  .toString()
                  .split('T')
                  .first
                  .compareTo(dateOnly(DateTime.now())) <
              0);

  Future<List<ScheduleModel>> getTodaySchedules() => _list(
      orderBy: 'schedule_time',
      ascending: true,
      where: (record) =>
          record['schedule_date'].toString().split('T').first ==
          dateOnly(DateTime.now()));
}
