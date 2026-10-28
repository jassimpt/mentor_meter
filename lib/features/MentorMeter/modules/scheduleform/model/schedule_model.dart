class ScheduleModel {
  final String? id;
  final String userId;
  final String mentorName;
  final String internName;
  final DateTime scheduleDate;
  final String scheduleTime;
  final String sessionTopic;
  final String? meetLink;
  final String scheduleStatus;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ScheduleModel(
      {this.id,
      required this.userId,
      required this.mentorName,
      required this.internName,
      required this.scheduleDate,
      required this.scheduleTime,
      required this.sessionTopic,
      this.meetLink,
      this.scheduleStatus = 'pending',
      this.createdAt,
      this.updatedAt});

  factory ScheduleModel.fromJson(Map<String, dynamic> json) => ScheduleModel(
        id: json['id'], userId: json['user_id'],
        mentorName: json['mentor_name'],
        internName: json['intern_name'],
        scheduleDate: DateTime.parse(json['schedule_date']),
        // List/update responses use HH:mm; create/complete responses use ISO timestamps.
        scheduleTime: normalizeTime(json['schedule_time'] as String),
        sessionTopic: json['session_topic'], meetLink: json['meet_link'],
        scheduleStatus: json['schedule_status'] ?? 'pending',
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
        updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? ''),
      );

  static String normalizeTime(String time) {
    final clock = time.contains('T') ? time.split('T')[1] : time;
    return clock.substring(0, 5);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        ...toUpdateJson(),
        'created_at': createdAt?.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  Map<String, dynamic> toCreateJson() => toUpdateJson();

  Map<String, dynamic> toUpdateJson() => {
        'mentor_name': mentorName,
        'intern_name': internName,
        'schedule_date': scheduleDate.toIso8601String().split('T').first,
        'schedule_time': normalizeTime(scheduleTime),
        'session_topic': sessionTopic,
        'meet_link': meetLink,
        'schedule_status': scheduleStatus,
      };

  ScheduleModel copyWith(
          {String? id,
          String? userId,
          String? mentorName,
          String? internName,
          DateTime? scheduleDate,
          String? scheduleTime,
          String? sessionTopic,
          String? meetLink,
          String? scheduleStatus,
          DateTime? createdAt,
          DateTime? updatedAt}) =>
      ScheduleModel(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        mentorName: mentorName ?? this.mentorName,
        internName: internName ?? this.internName,
        scheduleDate: scheduleDate ?? this.scheduleDate,
        scheduleTime: scheduleTime ?? this.scheduleTime,
        sessionTopic: sessionTopic ?? this.sessionTopic,
        meetLink: meetLink ?? this.meetLink,
        scheduleStatus: scheduleStatus ?? this.scheduleStatus,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  DateTime get scheduleDateTimeComplete {
    final time = normalizeTime(scheduleTime).split(':');
    return DateTime(scheduleDate.year, scheduleDate.month, scheduleDate.day,
        int.parse(time[0]), int.parse(time[1]));
  }

  bool get isToday {
    final now = DateTime.now();
    return scheduleDate.year == now.year &&
        scheduleDate.month == now.month &&
        scheduleDate.day == now.day;
  }

  bool get isUpcoming => scheduleDateTimeComplete.isAfter(DateTime.now());
  bool get isPast => scheduleDateTimeComplete.isBefore(DateTime.now());

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleModel &&
          id == other.id &&
          userId == other.userId &&
          mentorName == other.mentorName &&
          internName == other.internName &&
          scheduleDate == other.scheduleDate &&
          scheduleTime == other.scheduleTime &&
          sessionTopic == other.sessionTopic &&
          meetLink == other.meetLink &&
          scheduleStatus == other.scheduleStatus &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
      id,
      userId,
      mentorName,
      internName,
      scheduleDate,
      scheduleTime,
      sessionTopic,
      meetLink,
      scheduleStatus,
      createdAt,
      updatedAt);
}
