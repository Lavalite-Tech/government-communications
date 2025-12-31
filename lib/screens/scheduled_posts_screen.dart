import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';
import '../models/post_model.dart';

class ScheduledPostsScreen extends StatefulWidget {
  final ApiService apiService;

  const ScheduledPostsScreen({
    Key? key,
    required this.apiService,
  }) : super(key: key);

  @override
  State<ScheduledPostsScreen> createState() => _ScheduledPostsScreenState();
}

class _ScheduledPostsScreenState extends State<ScheduledPostsScreen> {
  List<PostModel> _scheduledPosts = [];
  bool _isLoading = true;
  Map<String, dynamic>? _stats;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadScheduledPosts();
    _loadStats();
  }

   @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _startAutoRefresh() {
    // Refresh every 30 seconds to check for published posts
    _refreshTimer = Timer.periodic(Duration(seconds: 30), (timer) {
      if (mounted) {
        _loadScheduledPosts();
        _loadStats();
      }
    });
  }

  Future<void> _loadScheduledPosts() async {
  try {
    setState(() => _isLoading = true);
    
    final response = await widget.apiService.getScheduledPosts();
    
    if (response['status'] == 'success') {
      final data = response['data'];
      final postsData = data['data'] as List;
      
      setState(() {
        _scheduledPosts = postsData
            .map((json) => PostModel.fromJson(json))
            .where((post) => post.status != 'published') // Filter out published posts
            .toList();
        _isLoading = false;
      });
    }
  } catch (e) {
    print('Error loading scheduled posts: $e');
    setState(() => _isLoading = false);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load scheduled posts: $e')),
      );
    }
  }
}

  Future<void> _loadStats() async {
    try {
      final response = await widget.apiService.getSchedulingStats();
      
      if (response['status'] == 'success') {
        setState(() {
          _stats = response['data'];
        });
      }
    } catch (e) {
      print('Error loading stats: $e');
    }
  }

  Future<void> _cancelPost(PostModel post) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Scheduled Post'),
        content: const Text(
          'Are you sure you want to cancel this scheduled post? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await widget.apiService.cancelScheduledPost(post.id);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Scheduled post cancelled')),
        );
        
        _loadScheduledPosts();
        _loadStats();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to cancel post: $e')),
        );
      }
    }
  }

  Future<void> _editScheduleTime(PostModel post) async {
    final now = DateTime.now();
    final minDate = now.add(const Duration(minutes: 5));
    final maxDate = now.add(const Duration(days: 365));

    DateTime? selectedDate = await showDatePicker(
      context: context,
      initialDate: post.timestamp.isAfter(minDate) ? post.timestamp : minDate,
      firstDate: minDate,
      lastDate: maxDate,
    );

    if (selectedDate == null || !mounted) return;

    TimeOfDay? selectedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(post.timestamp),
    );

    if (selectedTime == null || !mounted) return;

    final newScheduledTime = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    if (newScheduledTime.isBefore(minDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Posts must be scheduled at least 5 minutes in advance'),
        ),
      );
      return;
    }

    try {
      await widget.apiService.updateScheduledPost(
        post.id,
        scheduledAt: newScheduledTime,
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Schedule updated successfully')),
        );
        
        _loadScheduledPosts();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update schedule: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scheduled Posts'),
        elevation: 0,
      ),
      body: Column(
        children: [
          if (_stats != null) _buildStatsCard(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _scheduledPosts.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        onRefresh: _loadScheduledPosts,
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _scheduledPosts.length,
                          itemBuilder: (context, index) {
                            return _buildScheduledPostCard(
                              _scheduledPosts[index],
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue.shade400, Colors.blue.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            icon: Icons.schedule,
            label: 'Scheduled',
            value: _stats!['scheduled_count'].toString(),
          ),
          _buildStatItem(
            icon: Icons.drafts,
            label: 'Drafts',
            value: _stats!['draft_count'].toString(),
          ),
          _buildStatItem(
            icon: Icons.error_outline,
            label: 'Failed',
            value: _stats!['failed_count'].toString(),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 28),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.9),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.schedule,
            size: 80,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            'No Scheduled Posts',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Schedule posts to publish them later',
            style: TextStyle(
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduledPostCard(PostModel post) {
    final scheduledTime = post.timestamp;
    final now = DateTime.now();
    final timeUntil = scheduledTime.difference(now);
    
    String timeUntilText;
  if (timeUntil.inDays > 0) {
    timeUntilText = 'in ${timeUntil.inDays} day${timeUntil.inDays > 1 ? 's' : ''}';
  } else if (timeUntil.inHours > 0) {
    timeUntilText = 'in ${timeUntil.inHours} hour${timeUntil.inHours > 1 ? 's' : ''}';
  } else if (timeUntil.inMinutes > 0) {
    timeUntilText = 'in ${timeUntil.inMinutes} minute${timeUntil.inMinutes > 1 ? 's' : ''}';
  } else {
    timeUntilText = 'publishing soon...';
  }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with scheduled time
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.orange.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 16,
                        color: Colors.orange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        timeUntilText,
                        style: const TextStyle(
                          color: Colors.orange,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      _editScheduleTime(post);
                    } else if (value == 'cancel') {
                      _cancelPost(post);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit, size: 18),
                          SizedBox(width: 8),
                          Text('Edit Schedule'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'cancel',
                      child: Row(
                        children: [
                          Icon(Icons.delete, size: 18, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Cancel Post', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // Scheduled date/time
            Row(
            children: [
              const Icon(Icons.access_time, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Text(
                DateFormat('EEEE, MMMM d, y \'at\' h:mm a').format(scheduledTime),
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
            
            // Content
            if (post.content.isNotEmpty)
              Text(
                post.content,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15),
              ),
            
            // Media indicator
            if (post.hasMedia) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      post.mediaType == 'image'
                          ? Icons.image
                          : post.mediaType == 'video'
                              ? Icons.videocam
                              : Icons.audiotrack,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${post.mediaType} attached',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            
            // Poll indicator
            if (post.hasPoll) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.poll,
                      size: 16,
                      color: Colors.blue.shade600,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Poll: ${post.pollQuestion}',
                      style: TextStyle(
                        color: Colors.blue.shade600,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}