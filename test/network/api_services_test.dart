import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_scoket/core/network/api_client.dart';
import 'package:web_scoket/features/MentorMeter/modules/reviewForm/models/review_model.dart';
import 'package:web_scoket/features/MentorMeter/modules/reviewForm/service/review_service.dart';
import 'package:web_scoket/features/MentorMeter/modules/scheduleform/model/schedule_model.dart';
import 'package:web_scoket/features/MentorMeter/modules/scheduleform/service/schedule_service.dart';

Map<String, dynamic> reviewJson(
        {String id = 'review-1',
        String date = '2026-10-28',
        dynamic score = '8.25',
        String mentor = 'Mentor'}) =>
    {
      'id': id,
      'user_id': 'user-1',
      'mentor_name': mentor,
      'intern_name': 'Intern',
      'review_date': date,
      'review_topic': 'Flutter',
      'review_score': score,
      'created_at': '${date}T10:00:00.000Z',
    };
Map<String, dynamic> scheduleJson(
        {String time = '14:30', String status = 'pending'}) =>
    {
      'id': 'schedule-1',
      'user_id': 'user-1',
      'mentor_name': 'Mentor',
      'intern_name': 'Intern',
      'schedule_date': '2026-10-28',
      'schedule_time': time,
      'session_topic': 'Flutter',
      'meet_link': 'https://meet.google.com/example',
      'schedule_status': status,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ApiClient> client(
      Future<http.Response> Function(http.Request) handler) async {
    final api = ApiClient(client: MockClient(handler));
    addTearDown(api.dispose);
    await api
        .setSession({'access_token': 'access', 'refresh_token': 'refresh'});
    return api;
  }

  test('decimal scores support Prisma strings, integers and decimal numbers',
      () {
    for (final score in ['8.25', 8.25, 8]) {
      final review = ReviewModel.fromJson(reviewJson(score: score));
      expect(review.reviewScore, double.parse(score.toString()));
      expect(review.toCreateJson().containsKey('user_id'), false);
      expect(review.toCreateJson().containsKey('id'), false);
    }
  });

  test(
      'schedule clock supports list and raw Prisma responses without timezone shift',
      () {
    for (final time in ['14:30', '14:30:00', '1970-01-01T14:30:00.000Z']) {
      final schedule =
          ScheduleModel.fromJson(scheduleJson(time: time, status: 'completed'));
      expect(schedule.scheduleTime, '14:30');
      expect(schedule.scheduleDateTimeComplete.hour, 14);
      expect(schedule.scheduleStatus, 'completed');
      expect(schedule.meetLink, 'https://meet.google.com/example');
      expect(schedule.toCreateJson()['schedule_time'], '14:30');
      expect(schedule.toCreateJson().containsKey('user_id'), false);
    }
  });

  test('review CRUD matches Next.js methods, paths and payload', () async {
    final methods = <String>[];
    final api = await client((request) async {
      methods.add(request.method);
      if (request.method == 'GET') {
        expect(request.url.path, '/api/reviews');
        return http.Response(jsonEncode([reviewJson()]), 200);
      }
      if (request.method == 'DELETE') {
        expect(request.url.path, '/api/reviews/review-1');
        return http.Response('{"message":"Review deleted successfully"}', 200);
      }
      final body = jsonDecode(request.body) as Map;
      expect(body.keys.toSet(), {
        'mentor_name',
        'intern_name',
        'review_date',
        'review_topic',
        'review_score'
      });
      expect(body['review_score'], 8.25);
      expect(body['review_date'], '2026-10-28');
      expect(request.url.path,
          request.method == 'POST' ? '/api/reviews' : '/api/reviews/review-1');
      return http.Response(jsonEncode(reviewJson()), 200);
    });
    final service = ReviewService(api: api);
    final review = ReviewModel.fromJson(reviewJson());
    await service.createReview(review);
    await service.updateReview('review-1', review);
    expect((await service.getReviewById('review-1'))?.id, 'review-1');
    await service.deleteReview('review-1');
    expect(methods, ['POST', 'PUT', 'GET', 'DELETE']);
  });

  test(
      'review filtering sorts numerically and applies pagination after sorting',
      () async {
    final api = await client((request) async {
      expect(request.url.query, isEmpty);
      return http.Response(
          jsonEncode([
            reviewJson(
                id: 'a', score: '10', date: '2026-10-27', mentor: 'Alice'),
            reviewJson(
                id: 'b', score: '8.25', date: '2026-10-28', mentor: 'Bob'),
            reviewJson(
                id: 'c', score: '9', date: '2026-10-29', mentor: 'Alice'),
          ]),
          200);
    });
    final service = ReviewService(api: api);
    expect(
        (await service.getReviews(
                orderBy: 'review_score', ascending: true, offset: 1, limit: 1))
            .single
            .id,
        'c');
    expect((await service.searchReviews(' alice ')).map((review) => review.id),
        ['c', 'a']);
    expect(
        (await service.getReviewsByDateRange(
                DateTime(2026, 10, 27), DateTime(2026, 10, 28)))
            .map((review) => review.id),
        ['a', 'b']);
  });

  test('schedule create/update/delete/status/complete follow Next.js contracts',
      () async {
    final methods = <String>[];
    final api = await client((request) async {
      methods.add(request.method);
      final path = request.url.path;
      if (path.endsWith('/complete')) {
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {'review_score': 8.25});
        return http.Response(
            jsonEncode({
              'schedule': scheduleJson(
                  time: '1970-01-01T14:30:00.000Z', status: 'completed'),
              'review': reviewJson(),
            }),
            200);
      }
      if (path.endsWith('/status')) {
        expect(request.method, 'PATCH');
        expect(jsonDecode(request.body), {'status': 'cancelled'});
        return http.Response(
            jsonEncode(scheduleJson(status: 'cancelled')), 200);
      }
      if (request.method == 'DELETE') return http.Response('', 204);
      if (request.method == 'GET') {
        expect(path, '/api/schedules');
        return http.Response(jsonEncode([scheduleJson()]), 200);
      }
      final body = jsonDecode(request.body) as Map;
      expect(
          path,
          request.method == 'POST'
              ? '/api/schedules'
              : '/api/schedules/schedule-1');
      expect(body['schedule_time'], '14:30');
      expect(body['meet_link'], 'https://meet.google.com/example');
      expect(body['schedule_status'], 'pending');
      expect(body.containsKey('user_id'), false);
      return http.Response(
          jsonEncode(scheduleJson(time: '1970-01-01T14:30:00.000Z')), 200);
    });
    final service = ScheduleService(api: api);
    final schedule = ScheduleModel.fromJson(scheduleJson());
    await service.createSchedule(schedule);
    await service.updateSchedule('schedule-1', schedule);
    expect((await service.getScheduleById('schedule-1'))?.id, 'schedule-1');
    expect(
        (await service.updateStatus('schedule-1', 'cancelled')).scheduleStatus,
        'cancelled');
    final completed = await service.completeSchedule('schedule-1', 8.25);
    expect(completed.schedule.scheduleStatus, 'completed');
    expect(completed.review.reviewScore, 8.25);
    await service.deleteSchedule('schedule-1');
    expect(methods, ['POST', 'PUT', 'GET', 'PATCH', 'POST', 'DELETE']);
  });
}
