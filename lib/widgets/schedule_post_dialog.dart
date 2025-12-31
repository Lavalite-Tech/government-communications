import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class SchedulePostDialog extends StatefulWidget {
  final Function(DateTime) onSchedule;

  const SchedulePostDialog({
    Key? key,
    required this.onSchedule,
  }) : super(key: key);

  @override
  State<SchedulePostDialog> createState() => _SchedulePostDialogState();
}

class _SchedulePostDialogState extends State<SchedulePostDialog> {
  DateTime? _selectedDateTime;
  final List<ScheduleOption> _quickOptions = [
    ScheduleOption(
      label: 'In 1 Hour',
      icon: Icons.access_time,
      duration: const Duration(hours: 1),
    ),
    ScheduleOption(
      label: 'In 3 Hours',
      icon: Icons.schedule,
      duration: const Duration(hours: 3),
    ),
    ScheduleOption(
      label: 'Tomorrow 9 AM',
      icon: Icons.wb_sunny,
      getDateTime: () {
        final tomorrow = DateTime.now().add(const Duration(days: 1));
        return DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9, 0);
      },
    ),
    ScheduleOption(
      label: 'Tomorrow 6 PM',
      icon: Icons.nightlight,
      getDateTime: () {
        final tomorrow = DateTime.now().add(const Duration(days: 1));
        return DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 18, 0);
      },
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.schedule,
                    color: Colors.blue.shade700,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Schedule Post',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            
            // Quick options
            const Text(
              'Quick Schedule',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 12),
            
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 2.5,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: _quickOptions.length,
              itemBuilder: (context, index) {
                final option = _quickOptions[index];
                return _buildQuickOption(option);
              },
            ),
            
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            
            // Custom date/time
            const Text(
              'Custom Date & Time',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 12),
            
            InkWell(
              onTap: _selectCustomDateTime,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today,
                      color: Colors.blue.shade700,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _selectedDateTime != null
                            ? DateFormat('EEEE, MMM d, y \'at\' h:mm a')
                                .format(_selectedDateTime!)
                            : 'Choose date and time',
                        style: TextStyle(
                          color: _selectedDateTime != null
                              ? Colors.black87
                              : Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 16),
                  ],
                ),
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _selectedDateTime != null
                      ? () {
                          widget.onSchedule(_selectedDateTime!);
                          Navigator.pop(context);
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Schedule'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickOption(ScheduleOption option) {
    return InkWell(
      onTap: () {
        final dateTime = option.getDateTime?.call() ??
            DateTime.now().add(option.duration!);
        
        // Validate
        final minDate = DateTime.now().add(const Duration(minutes: 5));
        if (dateTime.isBefore(minDate)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This time has already passed'),
            ),
          );
          return;
        }
        
        setState(() {
          _selectedDateTime = dateTime;
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _selectedDateTime ==
                  (option.getDateTime?.call() ??
                      DateTime.now().add(option.duration!))
              ? Colors.blue.shade50
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _selectedDateTime ==
                    (option.getDateTime?.call() ??
                        DateTime.now().add(option.duration!))
                ? Colors.blue
                : Colors.grey.shade200,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              option.icon,
              color: Colors.blue.shade700,
              size: 20,
            ),
            const SizedBox(height: 4),
            Text(
              option.label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectCustomDateTime() async {
    final now = DateTime.now();
    final minDate = now.add(const Duration(minutes: 5));
    final maxDate = now.add(const Duration(days: 365));

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime ?? minDate,
      firstDate: minDate,
      lastDate: maxDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.blue,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedDate == null || !mounted) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: _selectedDateTime != null
          ? TimeOfDay.fromDateTime(_selectedDateTime!)
          : TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.blue,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedTime == null || !mounted) return;

    final dateTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    if (dateTime.isBefore(minDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Posts must be scheduled at least 5 minutes in advance'),
        ),
      );
      return;
    }

    setState(() {
      _selectedDateTime = dateTime;
    });
  }
}

class ScheduleOption {
  final String label;
  final IconData icon;
  final Duration? duration;
  final DateTime Function()? getDateTime;

  ScheduleOption({
    required this.label,
    required this.icon,
    this.duration,
    this.getDateTime,
  });
}