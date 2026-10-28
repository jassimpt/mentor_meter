import 'package:web_scoket/core/network/api_client.dart';
import 'package:web_scoket/core/network/api_records.dart';
import '../models/review_model.dart';

class ReviewService {
  ReviewService({ApiClient? api}) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  Future<ReviewModel> createReview(ReviewModel review) async =>
      ReviewModel.fromJson(
          await _api.post('/api/reviews', review.toCreateJson()));

  Future<List<ReviewModel>> getReviews(
          {int? limit,
          int? offset,
          String? orderBy = 'created_at',
          bool ascending = false}) async =>
      _list(
          orderBy: orderBy ?? 'created_at',
          ascending: ascending,
          limit: limit,
          offset: offset);

  Future<List<ReviewModel>> _list(
      {required String orderBy,
      required bool ascending,
      int? limit,
      int? offset,
      bool Function(Map<String, dynamic>)? where}) async {
    final response = await _api.get('/api/reviews');
    return selectRecords(response,
            orderBy: orderBy,
            ascending: ascending,
            limit: limit,
            offset: offset,
            where: where)
        .map(ReviewModel.fromJson)
        .toList();
  }

  // The Next.js item route supports PUT/DELETE, but does not expose GET.
  Future<ReviewModel?> getReviewById(String reviewId) async {
    final reviews = await getReviews();
    for (final review in reviews) {
      if (review.id == reviewId) return review;
    }
    return null;
  }

  Future<ReviewModel> updateReview(String reviewId, ReviewModel review) async =>
      ReviewModel.fromJson(await _api.put(
          '/api/reviews/${Uri.encodeComponent(reviewId)}',
          review.toUpdateJson()));

  Future<void> deleteReview(String reviewId) async {
    await _api.delete('/api/reviews/${Uri.encodeComponent(reviewId)}');
  }

  Future<List<ReviewModel>> getReviewsByDateRange(
          DateTime startDate, DateTime endDate,
          {String orderBy = 'review_date', bool ascending = true}) =>
      _list(
          orderBy: orderBy,
          ascending: ascending,
          where: (record) =>
              inDateRange(record['review_date'], startDate, endDate));

  Future<List<ReviewModel>> searchReviews(String searchTerm,
          {String orderBy = 'created_at', bool ascending = false}) =>
      _list(
          orderBy: orderBy,
          ascending: ascending,
          where: (record) => matchesSearch(record, searchTerm,
              ['mentor_name', 'intern_name', 'review_topic']));
}
