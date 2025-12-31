import 'package:flutter/material.dart';
import '../../services/admin_api_service.dart';

class DeletedUsersScreen extends StatefulWidget {
  const DeletedUsersScreen({Key? key}) : super(key: key);

  @override
  State<DeletedUsersScreen> createState() => _DeletedUsersScreenState();
}

class _DeletedUsersScreenState extends State<DeletedUsersScreen> {
  final AdminApiService _apiService = AdminApiService();
  List<Map<String, dynamic>> _deletedUsers = [];
  bool _isLoading = true;
  int _currentPage = 1;
  int _totalPages = 1;

  @override
  void initState() {
    super.initState();
    _loadDeletedUsers();
  }

  Future<void> _loadDeletedUsers() async {
    try {
      setState(() => _isLoading = true);
      
      final result = await _apiService.getDeletedUsers(
        page: _currentPage,
      );

      if (mounted) {
        setState(() {
          _deletedUsers = List<Map<String, dynamic>>.from(result['data']['users'] ?? []);
          _totalPages = result['data']['last_page'] ?? 1;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading deleted users: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar('Failed to load deleted users: $e', true);
      }
    }
  }

  String _getDaysUntilPermanentDeletion(String deletedAt) {
    try {
      final deletionDate = DateTime.parse(deletedAt);
      final permanentDeletionDate = deletionDate.add(const Duration(days: 60));
      final daysLeft = permanentDeletionDate.difference(DateTime.now()).inDays;
      
      return daysLeft > 0 ? '$daysLeft days' : 'EXPIRED';
    } catch (e) {
      return 'Unknown';
    }
  }

  Color _getDaysLeftColor(String daysLeft) {
    if (daysLeft == 'EXPIRED') return Colors.red;
    final days = int.tryParse(daysLeft.split(' ')[0]) ?? 0;
    if (days <= 7) return Colors.red;
    if (days <= 30) return Colors.orange;
    return Colors.green;
  }

  Future<void> _restoreUser(String userId, String userName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Row(
          children: [
            Icon(Icons.restore, color: Colors.green, size: 24),
            SizedBox(width: 8),
            Text('Restore User', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: Text(
          'Are you sure you want to restore $userName? This will:\n\n'
          '• Reactivate their account\n'
          '• Allow them to login again\n'
          '• Restore all their data\n'
          '• Remove from deleted users list',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Restore Account'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _apiService.restoreUser(userId);
        _showSnackBar('User account restored successfully', false);
        
        // Reload the list after a short delay
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            _loadDeletedUsers();
          }
        });
      } catch (e) {
        _showSnackBar('Failed to restore user: $e', true);
      }
    }
  }

  Future<void> _showPermanentDeleteDialog(String userId, String userName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Row(
          children: [
            Icon(Icons.warning_amber, color: Colors.red, size: 24),
            SizedBox(width: 8),
            Text('Permanent Deletion', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withOpacity(0.3)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '🚨 IRREVERSIBLE ACTION',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'This will PERMANENTLY delete the user account:\n\n'
                    '• All user data will be permanently erased\n'
                    '• This action cannot be undone\n'
                    '• No recovery possible\n'
                    '• All posts, comments, and data will be lost',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'User: $userName',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Permanently Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _apiService.permanentDeleteUser(userId);
        _showSnackBar('User account permanently deleted', false);
        
        // Reload the list after a short delay
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            _loadDeletedUsers();
          }
        });
      } catch (e) {
        _showSnackBar('Failed to permanently delete user: $e', true);
      }
    }
  }

  Future<void> _showDeletionDetails(Map<String, dynamic> user) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text(
          'Deletion Details - ${user['name'] ?? 'Unknown'}',
          style: const TextStyle(color: Colors.white),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('User Name', user['name'] ?? 'Unknown', Colors.white),
              _buildDetailRow('Email', user['email'] ?? 'N/A', Colors.white70),
              _buildDetailRow('Deleted On', _formatDate(user['deleted_at']), Colors.orange),
              if (user['deletion_reason'] != null)
                _buildDetailRow('Deletion Reason', user['deletion_reason'], Colors.white70),
              if (user['deleted_by_name'] != null)
                _buildDetailRow('Deleted By', user['deleted_by_name'], Colors.white70),
              
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Recovery Information:',
                      style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Permanent deletion: ${_formatDate(_calculatePermanentDeletionDate(user['deleted_at']))}',
                      style: const TextStyle(color: Colors.blue, fontSize: 12),
                    ),
                    Text(
                      'Days remaining: ${_getDaysUntilPermanentDeletion(user['deleted_at'])}',
                      style: TextStyle(
                        color: _getDaysLeftColor(_getDaysUntilPermanentDeletion(user['deleted_at'])),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year} at ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateString;
    }
  }

  String _calculatePermanentDeletionDate(String deletedAt) {
    try {
      final deletionDate = DateTime.parse(deletedAt);
      final permanentDeletionDate = deletionDate.add(const Duration(days: 60));
      return permanentDeletionDate.toIso8601String();
    } catch (e) {
      return 'Unknown';
    }
  }

  void _showSnackBar(String message, bool isError) {
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildPagination() {
    if (_totalPages <= 1) return const SizedBox.shrink();
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        border: Border(
          top: BorderSide(color: Colors.white.withOpacity(0.08)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            onPressed: _currentPage > 1
                ? () {
                    setState(() => _currentPage--);
                    _loadDeletedUsers();
                  }
                : null,
            icon: const Icon(Icons.chevron_left),
            color: Colors.white,
          ),
          const SizedBox(width: 16),
          Text(
            'Page $_currentPage of $_totalPages',
            style: const TextStyle(color: Colors.white),
          ),
          const SizedBox(width: 16),
          IconButton(
            onPressed: _currentPage < _totalPages
                ? () {
                    setState(() => _currentPage++);
                    _loadDeletedUsers();
                  }
                : null,
            icon: const Icon(Icons.chevron_right),
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: const Text(
          'Deleted Users',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF1A1A1A),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDeletedUsers,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Header Info
          Container(
            padding: const EdgeInsets.all(16),
            color: const Color(0xFF1A1A1A),
            child: const Row(
              children: [
                Icon(Icons.info, color: Colors.blue, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Deleted accounts can be restored within 60 days. After 60 days, they will be permanently deleted.',
                    style: TextStyle(color: Colors.blue, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),

          // Users List
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFFE91E63)),
                  )
                : _deletedUsers.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.people_outline, color: Colors.white54, size: 64),
                            SizedBox(height: 16),
                            Text(
                              'No deleted users found',
                              style: TextStyle(color: Colors.white70, fontSize: 16),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Deleted accounts will appear here',
                              style: TextStyle(color: Colors.white54, fontSize: 14),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _deletedUsers.length,
                        itemBuilder: (context, index) {
                          final user = _deletedUsers[index];
                          final daysLeft = _getDaysUntilPermanentDeletion(user['deleted_at'] ?? '');
                          final isExpired = daysLeft == 'EXPIRED';
                          
                          return Card(
                            color: const Color(0xFF1A1A1A),
                            margin: const EdgeInsets.only(bottom: 12),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: isExpired ? Colors.red.withOpacity(0.3) : Colors.orange.withOpacity(0.3),
                                backgroundImage: user['profile_image'] != null
                                    ? NetworkImage('https://mash.lethuhambo.co.za/storage/${user['profile_image']}')
                                    : null,
                                child: user['profile_image'] == null
                                    ? Text(
                                        user['name']?[0]?.toUpperCase() ?? 'U',
                                        style: TextStyle(
                                          color: isExpired ? Colors.red : Colors.orange,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      )
                                    : null,
                              ),
                              title: Text(
                                user['name'] ?? 'Unknown',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  decoration: isExpired ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(user['email'] ?? '', style: const TextStyle(color: Colors.white70)),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Deleted: ${_formatDate(user['deleted_at'])}',
                                    style: const TextStyle(color: Colors.orange, fontSize: 12),
                                  ),
                                  if (user['deletion_reason'] != null)
                                    Text(
                                      'Reason: ${user['deletion_reason']}',
                                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  Text(
                                    isExpired ? 'READY FOR PERMANENT DELETION' : 'Permanent deletion in: $daysLeft',
                                    style: TextStyle(
                                      color: _getDaysLeftColor(daysLeft),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.info, size: 20),
                                    color: Colors.blue,
                                    onPressed: () => _showDeletionDetails(user),
                                    tooltip: 'View Details',
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.restore, size: 20),
                                    color: Colors.green,
                                    onPressed: () => _restoreUser(user['id'].toString(), user['name'] ?? 'User'),
                                    tooltip: 'Restore User',
                                  ),
                                  if (isExpired)
                                    IconButton(
                                      icon: const Icon(Icons.delete_forever, size: 20),
                                      color: Colors.red,
                                      onPressed: () => _showPermanentDeleteDialog(user['id'].toString(), user['name'] ?? 'User'),
                                      tooltip: 'Permanently Delete',
                                    ),
                                ],
                              ),
                              onTap: () => _showDeletionDetails(user),
                            ),
                          );
                        },
                      ),
          ),

          // Pagination
          _buildPagination(),
        ],
      ),
    );
  }
}