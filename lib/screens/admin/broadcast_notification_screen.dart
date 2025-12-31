// lib/screens/admin/broadcast_notification_screen.dart

import 'package:flutter/material.dart';
import '../../services/admin_api_service.dart';

class BroadcastNotificationScreen extends StatefulWidget {
  const BroadcastNotificationScreen({Key? key}) : super(key: key);

  @override
  State<BroadcastNotificationScreen> createState() => _BroadcastNotificationScreenState();
}

class _BroadcastNotificationScreenState extends State<BroadcastNotificationScreen> {
  final AdminApiService _apiService = AdminApiService();
  final _formKey = GlobalKey<FormState>();
  
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  final TextEditingController _actionUrlController = TextEditingController();
  final TextEditingController _actionTextController = TextEditingController();
  
  String _selectedPriority = 'normal';
  bool _isDismissible = true;
  bool _isSending = false;
  DateTime? _expiresAt;

  final List<Map<String, dynamic>> _priorityOptions = [
    {'value': 'low', 'label': 'Low', 'color': Colors.grey},
    {'value': 'normal', 'label': 'Normal', 'color': Colors.blue},
    {'value': 'high', 'label': 'High', 'color': Colors.orange},
    {'value': 'urgent', 'label': 'Urgent', 'color': Colors.red},
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _actionUrlController.dispose();
    _actionTextController.dispose();
    super.dispose();
  }

  Future<void> _selectExpiryDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (date != null) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );

      if (time != null) {
        setState(() {
          _expiresAt = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
        });
      }
    }
  }

  Future<void> _sendBroadcast() async {
  if (!_formKey.currentState!.validate()) return;

  setState(() => _isSending = true);

  try {
    await _apiService.createBroadcast(
      title: _titleController.text.trim(),
      message: _messageController.text.trim(),
      actionUrl: _actionUrlController.text.trim().isEmpty 
          ? null 
          : _actionUrlController.text.trim(),
      actionText: _actionTextController.text.trim().isEmpty 
          ? null 
          : _actionTextController.text.trim(),
      priority: _selectedPriority,
      isDismissible: _isDismissible,
      expiresAt: _expiresAt,
    );

    if (mounted) {
      // Clear form first
      _titleController.clear();
      _messageController.clear();
      _actionUrlController.clear();
      _actionTextController.clear();
      setState(() {
        _selectedPriority = 'normal';
        _isDismissible = true;
        _expiresAt = null;
      });
      
      // Pop the screen
      Navigator.pop(context, true); // Return true to indicate success
      
      // Show success message after navigation
      Future.delayed(const Duration(milliseconds: 100), () {
        final navigatorContext = Navigator.of(context).context;
        if (navigatorContext.mounted) {
          ScaffoldMessenger.of(navigatorContext).showSnackBar(
            const SnackBar(
              content: Text('Broadcast notification sent successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      });
    }
  } catch (e) {
    print('❌ Error sending broadcast: $e'); // Add detailed logging
    
    if (mounted) {
      setState(() => _isSending = false);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send broadcast: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Create Broadcast Notification'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Priority Selection
              const Text(
                'Priority Level',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: _priorityOptions.map((option) {
                  final isSelected = _selectedPriority == option['value'];
                  return ChoiceChip(
                    label: Text(option['label']),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _selectedPriority = option['value']);
                      }
                    },
                    selectedColor: option['color'],
                    backgroundColor: const Color(0xFF2A2A2A),
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 24),

              // Title
              _buildTextField(
                controller: _titleController,
                label: 'Title',
                hint: 'Enter notification title',
                maxLength: 255,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Title is required';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 20),

              // Message
              _buildTextField(
                controller: _messageController,
                label: 'Message',
                hint: 'Enter your message',
                maxLines: 5,
                maxLength: 2000,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Message is required';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 24),

              // Action Section
              const Text(
                'Action Button (Optional)',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),

              _buildTextField(
                controller: _actionTextController,
                label: 'Button Text',
                hint: 'e.g., View Details',
                maxLength: 50,
              ),

              const SizedBox(height: 12),

              _buildTextField(
                controller: _actionUrlController,
                label: 'Action URL',
                hint: 'e.g., /posts/123',
              ),

              const SizedBox(height: 24),

              // Settings
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text(
                        'Allow users to dismiss',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'Users can close this notification',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      value: _isDismissible,
                      onChanged: (value) {
                        setState(() => _isDismissible = value);
                      },
                      activeColor: const Color(0xFFE91E63),
                    ),
                    const Divider(color: Color(0xFF2A2A2A)),
                    ListTile(
                      title: const Text(
                        'Expiry Date',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: Text(
                        _expiresAt != null
                            ? 'Expires: ${_expiresAt!.day}/${_expiresAt!.month}/${_expiresAt!.year} ${_expiresAt!.hour}:${_expiresAt!.minute.toString().padLeft(2, '0')}'
                            : 'No expiry date',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_expiresAt != null)
                            IconButton(
                              icon: const Icon(Icons.clear, color: Colors.red),
                              onPressed: () {
                                setState(() => _expiresAt = null);
                              },
                            ),
                          IconButton(
                            icon: const Icon(
                              Icons.calendar_today,
                              color: Color(0xFFE91E63),
                            ),
                            onPressed: _selectExpiryDate,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Send Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSending ? null : _sendBroadcast,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE91E63),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSending
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Send Broadcast to All Users',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    int maxLines = 1,
    int? maxLength,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          maxLines: maxLines,
          maxLength: maxLength,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white54),
            filled: true,
            fillColor: const Color(0xFF2A2A2A),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.all(16),
            counterStyle: const TextStyle(color: Colors.white54),
          ),
        ),
      ],
    );
  }
}