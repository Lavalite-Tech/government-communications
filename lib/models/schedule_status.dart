import 'package:flutter/material.dart';

enum ScheduleStatus {
  draft,
  scheduled,
  published,
  failed;

  String get displayName {
    switch (this) {
      case ScheduleStatus.draft:
        return 'Draft';
      case ScheduleStatus.scheduled:
        return 'Scheduled';
      case ScheduleStatus.published:
        return 'Published';
      case ScheduleStatus.failed:
        return 'Failed';
    }
  }

  Color get color {
    switch (this) {
      case ScheduleStatus.draft:
        return Colors.grey;
      case ScheduleStatus.scheduled:
        return Colors.orange;
      case ScheduleStatus.published:
        return Colors.green;
      case ScheduleStatus.failed:
        return Colors.red;
    }
  }

  IconData get icon {
    switch (this) {
      case ScheduleStatus.draft:
        return Icons.drafts;
      case ScheduleStatus.scheduled:
        return Icons.schedule;
      case ScheduleStatus.published:
        return Icons.check_circle;
      case ScheduleStatus.failed:
        return Icons.error;
    }
  }
}