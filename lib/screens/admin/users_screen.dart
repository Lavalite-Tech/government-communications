// lib/screens/admin/users_screen.dart

import 'package:flutter/material.dart';
import '../../services/admin_api_service.dart';
import 'direct_message_screen.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({Key? key}) : super(key: key);

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final AdminApiService _apiService = AdminApiService();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _deletionReasonController = TextEditingController();
  
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  int _currentPage = 1;
  int _totalPages = 1;
  String? _selectedRole;
  String _sortBy = 'created_at';
  String _sortOrder = 'desc';
  
  // Suspension options
  int? _selectedDuration;
  final List<int> _durationOptions = [1, 3, 7, 14, 30, 0]; // 0 = permanent

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    try {
      if (mounted) {
        setState(() => _isLoading = true);
      }
      
      final result = await _apiService.getAllUsers(
        page: _currentPage,
        search: _searchController.text.isEmpty ? null : _searchController.text,
        role: _selectedRole,
        sortBy: _sortBy,
        sortOrder: _sortOrder,
      );

      if (mounted) {
        setState(() {
          _users = List<Map<String, dynamic>>.from(result['data']['users']);
          _totalPages = result['data']['last_page'] ?? 1;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading users: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar(
          message: 'Failed to load users: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _deleteUser(String userId, String userName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Delete User', style: TextStyle(color: Colors.white)),
        content: Text(
          'Are you sure you want to delete $userName? This action cannot be undone.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _apiService.deleteUser(userId);
        _showSnackBar(
          message: 'User deleted successfully',
          isError: false,
        );
        _loadUsers();
      } catch (e) {
        _showSnackBar(
          message: 'Failed to delete user: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _showSuspendDialog(String userId, String userName, bool isCurrentlySuspended) async {
    if (isCurrentlySuspended) {
      // If already suspended, just unsuspend
      await _unsuspendUser(userId, userName);
      return;
    }

    // Reset form fields
    _selectedDuration = null;
    _reasonController.clear();

    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1A1A1A),
            title: Text(
              'Suspend User',
              style: const TextStyle(color: Colors.white, fontSize: 20),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Suspending: $userName',
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  const SizedBox(height: 20),
                  
                  // Duration Selection
                  const Text(
                    'Suspension Duration:',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _durationOptions.map((duration) {
                      final isSelected = _selectedDuration == duration;
                      return ChoiceChip(
                        label: Text(
                          duration == 0 ? 'Permanent' : '$duration ${duration == 1 ? 'day' : 'days'}',
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white70,
                          ),
                        ),
                        selected: isSelected,
                        onSelected: (selected) {
                          setDialogState(() {
                            _selectedDuration = selected ? duration : null;
                          });
                        },
                        backgroundColor: const Color(0xFF2A2A2A),
                        selectedColor: const Color(0xFFE91E63),
                      );
                    }).toList(),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Reason Input
                  const Text(
                    'Suspension Reason (Optional):',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reasonController,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Enter reason for suspension...',
                      hintStyle: const TextStyle(color: Colors.white54),
                      filled: true,
                      fillColor: const Color(0xFF2A2A2A),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                  
                  const SizedBox(height: 10),
                  
                  // Summary
                  if (_selectedDuration != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange.withOpacity(0.3)),
                      ),
                      child: Text(
                        _selectedDuration == 0 
                            ? 'User will be permanently suspended'
                            : 'User will be suspended for $_selectedDuration days',
                        style: const TextStyle(color: Colors.orange, fontSize: 14),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
              ),
              ElevatedButton(
                onPressed: _selectedDuration == null 
                    ? null 
                    : () async {
                        Navigator.pop(context);
                        await _suspendUserWithDetails(userId, userName);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE91E63),
                  disabledBackgroundColor: Colors.grey.shade700,
                ),
                child: const Text('Suspend User'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _suspendUserWithDetails(String userId, String userName) async {
    try {
      await _apiService.suspendUserWithDetails(
        userId,
        durationDays: _selectedDuration == 0 ? null : _selectedDuration,
        reason: _reasonController.text.isEmpty ? null : _reasonController.text,
      );
      
      _showSnackBar(
        message: _selectedDuration == 0 
            ? 'User permanently suspended' 
            : 'User suspended for $_selectedDuration days',
        isError: false,
      );
      
      // Use a small delay to ensure UI stability before reloading
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _loadUsers();
        }
      });
    } catch (e) {
      _showSnackBar(
        message: 'Failed to suspend user: $e',
        isError: true,
      );
    }
  }

  Future<void> _unsuspendUser(String userId, String userName) async {
    try {
      await _apiService.unsuspendUser(userId);
      
      _showSnackBar(
        message: 'User unsuspended successfully',
        isError: false,
      );
      
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _loadUsers();
        }
      });
    } catch (e) {
      _showSnackBar(
        message: 'Failed to unsuspend user: $e',
        isError: true,
      );
    }
  }

  Future<void> _viewSuspensionDetails(String userId, String userName) async {
  try {
    final details = await _apiService.getUserSuspensionDetails(userId);
    
    if (mounted) {
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          title: Text(
            'Suspension Details - $userName',
            style: const TextStyle(color: Colors.white),
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: _buildSuspensionDetailsContent(details),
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
  } catch (e) {
    _showSnackBar(
      message: 'Failed to load suspension details: $e',
      isError: true,
    );
  }
}

List<Widget> _buildSuspensionDetailsContent(Map<String, dynamic> details) {
  final isSuspended = details['data']['suspended'] == true;
  
  if (isSuspended) {
    return [
      _buildDetailRow('Status', 'SUSPENDED', Colors.red),
      _buildDetailRow('Type', details['data']['type']?.toString().toUpperCase() ?? 'UNKNOWN', Colors.orange),
      if (details['data']['reason'] != null)
        _buildDetailRow('Reason', details['data']['reason'], Colors.white70),
      if (details['data']['until'] != null)
        _buildDetailRow('Suspended Until', _formatDate(details['data']['until']), Colors.yellow),
      _buildDetailRow('Message', details['data']['message'], Colors.white70),
    ];
  } else {
    return [
      _buildDetailRow('Status', 'ACTIVE', Colors.green),
      _buildDetailRow('Message', 'Account is active', Colors.white70),
    ];
  }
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

  // Helper method to safely show snackbars
  void _showSnackBar({required String message, bool isError = false}) {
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

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 768;
    
    return Column(
      children: [
        // Filters and Search
        Container(
          padding: const EdgeInsets.all(20),
          color: const Color(0xFF1A1A1A),
          child: Column(
            children: [
              Row(
                children: [
                  // Search
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search users...',
                        hintStyle: const TextStyle(color: Colors.white54),
                        prefixIcon: const Icon(Icons.search, color: Colors.white54),
                        filled: true,
                        fillColor: const Color(0xFF2A2A2A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _loadUsers(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Search Button
                  ElevatedButton.icon(
                    onPressed: _loadUsers,
                    icon: const Icon(Icons.search),
                    label: const Text('Search'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE91E63),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 18,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Filters Row
              Row(
                children: [
                  // Role Filter
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedRole,
                      dropdownColor: const Color(0xFF2A2A2A),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Filter by Role',
                        labelStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: const Color(0xFF2A2A2A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('All Roles')),
                        DropdownMenuItem(value: 'user', child: Text('User')),
                        DropdownMenuItem(value: 'admin', child: Text('Admin')),
                      ],
                      onChanged: (value) {
                        setState(() => _selectedRole = value);
                        _loadUsers();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Sort Order
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _sortOrder,
                      dropdownColor: const Color(0xFF2A2A2A),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Sort Order',
                        labelStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: const Color(0xFF2A2A2A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'desc', child: Text('Newest First')),
                        DropdownMenuItem(value: 'asc', child: Text('Oldest First')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _sortOrder = value);
                          _loadUsers();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Users Table/List
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFFE91E63)),
                )
              : _users.isEmpty
                  ? const Center(
                      child: Text(
                        'No users found',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                    )
                  : isMobile
                      ? _buildMobileList()
                      : _buildDesktopTable(),
        ),

        // Pagination
        if (_totalPages > 1) _buildPagination(),
      ],
    );
  }

  // Mobile List View
  Widget _buildMobileList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _users.length,
      itemBuilder: (context, index) {
        final user = _users[index];
        final isSuspended = user['is_suspended'] == true;
        
        return Card(
          color: const Color(0xFF1A1A1A),
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: CircleAvatar(
              backgroundImage: user['profile_image'] != null
                  ? NetworkImage(
                      'https://mash.lethuhambo.co.za/storage/${user['profile_image']}')
                  : null,
              child: user['profile_image'] == null
                  ? Text(user['name']?[0]?.toUpperCase() ?? 'U')
                  : null,
            ),
            title: Text(
              user['name'] ?? 'Unknown',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user['email'] ?? '', style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: user['role'] == 'admin'
                            ? Colors.purple.withOpacity(0.2)
                            : Colors.blue.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        user['role']?.toUpperCase() ?? 'USER',
                        style: TextStyle(
                          color: user['role'] == 'admin' ? Colors.purple : Colors.blue,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isSuspended)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'SUSPENDED',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                if (isSuspended && user['suspended_until'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Until: ${_formatDate(user['suspended_until'])}',
                      style: const TextStyle(color: Colors.orange, fontSize: 10),
                    ),
                  ),
                if (isSuspended && user['suspension_reason'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Reason: ${user['suspension_reason']}',
                      style: const TextStyle(color: Colors.white54, fontSize: 10),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
            trailing: PopupMenuButton(
              icon: const Icon(Icons.more_vert, color: Colors.white),
              color: const Color(0xFF2A2A2A),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'details',
                  child: const Row(
                    children: [
                      Icon(Icons.info, color: Colors.blue, size: 20),
                      SizedBox(width: 8),
                      Text('View Details', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'suspend',
                  child: Row(
                    children: [
                      Icon(
                        isSuspended ? Icons.check_circle : Icons.block,
                        color: Colors.orange,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isSuspended ? 'Unsuspend' : 'Suspend',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: const Row(
                    children: [
                      Icon(Icons.delete_outline, color: Colors.red, size: 20),
                      SizedBox(width: 8),
                      Text('Soft Delete', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'message',
                  child: Row(
                    children: [
                      Icon(Icons.message, color: Colors.blue, size: 20),
                      const SizedBox(width: 8),
                      Text('Send Message', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              ],
              onSelected: (value) {
                if (value == 'message') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DirectMessageScreen(
                        userId: user['id'].toString(),
                        userName: user['name'] ?? 'User',
                      ),
                    ),
                  );
                }
                if (value == 'delete') {
                  _showDeleteWarningDialog(user['id'].toString(), user['name'] ?? 'User');
                } else if (value == 'suspend') {
                  _showSuspendDialog(
                    user['id'].toString(),
                    user['name'] ?? 'User',
                    isSuspended,
                  );
                } else if (value == 'details') {
                  _viewSuspensionDetails(
                    user['id'].toString(),
                    user['name'] ?? 'User',
                  );
                }
              },
              
            ),
          ),
        );
      },
    );
  }

  // Desktop Table View
  Widget _buildDesktopTable() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
        ),
        child: Table(
          columnWidths: const {
            0: FlexColumnWidth(0.8),
            1: FlexColumnWidth(2),
            2: FlexColumnWidth(2.5),
            3: FlexColumnWidth(1.2),
            4: FlexColumnWidth(1.5),
            5: FlexColumnWidth(1.2),
          },
          children: [
            // Header Row
            TableRow(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.white.withOpacity(0.08)),
                ),
              ),
              children: [
                _buildTableHeader('Avatar'),
                _buildTableHeader('Name'),
                _buildTableHeader('Email'),
                _buildTableHeader('Role'),
                _buildTableHeader('Status'),
                _buildTableHeader('Actions'),
              ],
            ),
            // Data Rows
            for (var user in _users)
              TableRow(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Colors.white.withOpacity(0.05)),
                  ),
                ),
                children: [
                  _buildTableCell(
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: CircleAvatar(
                        radius: 20,
                        backgroundImage: user['profile_image'] != null
                            ? NetworkImage(
                                'https://mash.lethuhambo.co.za/storage/${user['profile_image']}')
                            : null,
                        child: user['profile_image'] == null
                            ? Text(user['name']?[0]?.toUpperCase() ?? 'U')
                            : null,
                      ),
                    ),
                  ),
                  _buildTableCell(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user['name'] ?? 'Unknown',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (user['is_suspended'] == true && user['suspension_reason'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Reason: ${user['suspension_reason']}',
                              style: const TextStyle(color: Colors.orange, fontSize: 11),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                  ),
                  _buildTableCell(
                    Text(
                      user['email'] ?? '',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                  _buildTableCell(
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: user['role'] == 'admin'
                            ? Colors.purple.withOpacity(0.2)
                            : Colors.blue.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        user['role']?.toUpperCase() ?? 'USER',
                        style: TextStyle(
                          color: user['role'] == 'admin' ? Colors.purple : Colors.blue,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  _buildTableCell(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: user['is_suspended'] == true
                                ? Colors.red.withOpacity(0.2)
                                : Colors.green.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            user['is_suspended'] == true ? 'SUSPENDED' : 'ACTIVE',
                            style: TextStyle(
                              color: user['is_suspended'] == true ? Colors.red : Colors.green,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        if (user['is_suspended'] == true && user['suspended_until'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Until: ${_formatDate(user['suspended_until'])}',
                              style: const TextStyle(color: Colors.orange, fontSize: 10),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _buildTableCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.info, size: 20),
                          color: Colors.blue,
                          onPressed: () => _viewSuspensionDetails(
                            user['id'].toString(),
                            user['name'] ?? 'User',
                          ),
                          tooltip: 'View Suspension Details',
                        ),
                        IconButton(
                          icon: Icon(
                            user['is_suspended'] == true ? Icons.check_circle : Icons.block,
                            size: 20,
                          ),
                          color: Colors.orange,
                          onPressed: () => _showSuspendDialog(
                            user['id'].toString(),
                            user['name'] ?? 'User',
                            user['is_suspended'] == true,
                          ),
                          tooltip: user['is_suspended'] == true ? 'Unsuspend' : 'Suspend',
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, size: 20),
                          color: Colors.red,
                          onPressed: () => _deleteUser(
                            user['id'].toString(),
                            user['name'] ?? 'User',
                          ),
                          tooltip: 'Delete User',
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.message, size: 20),
                    color: Colors.blue,
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => DirectMessageScreen(
                            userId: user['id'].toString(),
                            userName: user['name'] ?? 'User',
                          ),
                        ),
                      );
                    },
                    tooltip: 'Send System Message',
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableHeader(String text) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _buildTableCell(Widget child) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }

  Widget _buildPagination() {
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
                    _loadUsers();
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
                    _loadUsers();
                  }
                : null,
            icon: const Icon(Icons.chevron_right),
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  Future<void> _showDeleteWarningDialog(String userId, String userName) async {
  _deletionReasonController.clear();

  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      title: const Row(
        children: [
          Icon(Icons.warning, color: Colors.orange, size: 24),
          SizedBox(width: 8),
          Text(
            'Delete User Account',
            style: TextStyle(color: Colors.white, fontSize: 20),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Warning message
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
                    '⚠️ IMPORTANT WARNING',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'This is a SOFT DELETE. The user account will be:',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '• Immediately deactivated and hidden\n'
                    '• Recoverable within 60 days\n'
                    '• Permanently deleted after 60 days\n'
                    '• User cannot login during this period',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 20),
            
            // User info
            Text(
              'User: $userName',
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            
            // Deletion reason
            const Text(
              'Deletion Reason (Required):',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _deletionReasonController,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Explain why this account is being deleted...',
                hintStyle: const TextStyle(color: Colors.white54),
                filled: true,
                fillColor: const Color(0xFF2A2A2A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            
            const SizedBox(height: 16),
            
            // Recovery info
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info, color: Colors.blue, size: 16),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Account can be restored within 60 days from the "Deleted Users" section.',
                      style: TextStyle(color: Colors.blue, fontSize: 12),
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
          child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
        ),
        ElevatedButton(
          onPressed: _deletionReasonController.text.trim().isEmpty
              ? null
              : () async {
                  Navigator.pop(context);
                  await _softDeleteUser(userId, userName);
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            disabledBackgroundColor: Colors.grey.shade700,
          ),
          child: const Text('Soft Delete Account'),
        ),
      ],
    ),
  );
}

// Soft delete user method
Future<void> _softDeleteUser(String userId, String userName) async {
  try {
    await _apiService.softDeleteUser(
      userId,
      reason: _deletionReasonController.text.trim(),
    );
    
    _showSnackBar(
      message: 'Account soft deleted. It can be restored within 60 days.',
      isError: false,
    );
    
    // Use a small delay to ensure UI stability before reloading
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        _loadUsers();
      }
    });
  } catch (e) {
    _showSnackBar(
      message: 'Failed to delete user: $e',
      isError: true,
    );
  }
}

// Restore user method
Future<void> _restoreUser(String userId, String userName) async {
  final confirm = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      title: const Text('Restore User', style: TextStyle(color: Colors.white)),
      content: Text(
        'Are you sure you want to restore $userName? This will reactivate their account.',
        style: const TextStyle(color: Colors.white70),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
          child: const Text('Restore'),
        ),
      ],
    ),
  );

  if (confirm == true) {
    try {
      await _apiService.restoreUser(userId);
      _showSnackBar(
        message: 'User account restored successfully',
        isError: false,
      );
      _loadUsers();
    } catch (e) {
      _showSnackBar(
        message: 'Failed to restore user: $e',
        isError: true,
      );
    }
  }
}
}