// lib/screens/admin/verification_review_screen.dart

import 'package:flutter/material.dart';
import '../../services/admin_api_service.dart';

class VerificationReviewScreen extends StatefulWidget {
  const VerificationReviewScreen({Key? key}) : super(key: key);

  @override
  State<VerificationReviewScreen> createState() => _VerificationReviewScreenState();
}

class _VerificationReviewScreenState extends State<VerificationReviewScreen> {
  final AdminApiService _apiService = AdminApiService();
  final TextEditingController _searchController = TextEditingController();
  
  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;
  int _currentPage = 1;
  int _totalPages = 1;
  String? _selectedStatus;
  String? _selectedCategory;
  
  final List<String> _statuses = ['all', 'pending', 'approved', 'rejected'];
  final List<String> _categories = ['all', 'celebrity', 'brand', 'journalist', 'government', 'organization', 'other'];

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRequests() async {
    try {
      if (mounted) {
        setState(() => _isLoading = true);
      }
      
      final result = await _apiService.getVerificationRequests(
        page: _currentPage,
        status: _selectedStatus == 'all' ? null : _selectedStatus,
        category: _selectedCategory == 'all' ? null : _selectedCategory,
        search: _searchController.text.isEmpty ? null : _searchController.text,
      );

      if (mounted) {
        setState(() {
          _requests = List<Map<String, dynamic>>.from(result['data']['requests']);
          _totalPages = result['data']['last_page'] ?? 1;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading verification requests: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar(message: 'Failed to load requests: $e', isError: true);
      }
    }
  }

  Future<void> _viewRequestDetails(String requestId) async {
    try {
      final result = await _apiService.getVerificationRequestDetails(requestId);
      final request = result['data'];
      
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VerificationRequestDetailScreen(request: request),
          ),
        ).then((value) {
          if (value == true) {
            _loadRequests();
          }
        });
      }
    } catch (e) {
      _showSnackBar(message: 'Failed to load details: $e', isError: true);
    }
  }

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
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Search by name...',
                        hintStyle: const TextStyle(color: Colors.white54),
                        prefixIcon: const Icon(Icons.search, color: Colors.white54),
                        filled: true,
                        fillColor: const Color(0xFF2A2A2A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _loadRequests(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _loadRequests,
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
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedStatus ?? 'all',
                      dropdownColor: const Color(0xFF2A2A2A),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Status',
                        labelStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: const Color(0xFF2A2A2A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: _statuses.map((status) {
                        return DropdownMenuItem(
                          value: status,
                          child: Text(status.toUpperCase()),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() => _selectedStatus = value);
                        _currentPage = 1;
                        _loadRequests();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedCategory ?? 'all',
                      dropdownColor: const Color(0xFF2A2A2A),
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Category',
                        labelStyle: const TextStyle(color: Colors.white70),
                        filled: true,
                        fillColor: const Color(0xFF2A2A2A),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      items: _categories.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(category.toUpperCase()),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() => _selectedCategory = value);
                        _currentPage = 1;
                        _loadRequests();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Requests List
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: Color(0xFFE91E63)),
                )
              : _requests.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.verified_outlined,
                            size: 64,
                            color: Colors.white.withOpacity(0.3),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No verification requests found',
                            style: TextStyle(color: Colors.white70, fontSize: 16),
                          ),
                        ],
                      ),
                    )
                  : isMobile
                      ? _buildMobileList()
                      : _buildDesktopList(),
        ),

        // Pagination
        if (_totalPages > 1) _buildPagination(),
      ],
    );
  }

  Widget _buildMobileList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _requests.length,
      itemBuilder: (context, index) {
        final request = _requests[index];
        final user = request['user'] as Map<String, dynamic>?;
        final status = request['status'] ?? 'pending';
        
        return Card(
          color: const Color(0xFF1A1A1A),
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () => _viewRequestDetails(request['id'].toString()),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundImage: user?['profile_image'] != null
                            ? NetworkImage(
                                'https://mash.lethuhambo.co.za/storage/${user!['profile_image']}')
                            : null,
                        child: user?['profile_image'] == null
                            ? Text(user?['name']?[0]?.toUpperCase() ?? 'U')
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              request['full_name'] ?? 'Unknown',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '@${user?['username'] ?? 'unknown'}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildStatusBadge(status),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildCategoryChip(request['category'] ?? 'other'),
                  const SizedBox(height: 8),
                  Text(
                    request['reason'] ?? 'No reason provided',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Applied: ${_formatDate(request['created_at'])}',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDesktopList() {
    return ListView.builder(
      padding: const EdgeInsets.all(24),
      itemCount: _requests.length,
      itemBuilder: (context, index) {
        final request = _requests[index];
        final user = request['user'] as Map<String, dynamic>?;
        final status = request['status'] ?? 'pending';
        
        return Card(
          color: const Color(0xFF1A1A1A),
          margin: const EdgeInsets.only(bottom: 16),
          child: InkWell(
            onTap: () => _viewRequestDetails(request['id'].toString()),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundImage: user?['profile_image'] != null
                        ? NetworkImage(
                            'https://mash.lethuhambo.co.za/storage/${user!['profile_image']}')
                        : null,
                    child: user?['profile_image'] == null
                        ? Text(
                            user?['name']?[0]?.toUpperCase() ?? 'U',
                            style: const TextStyle(fontSize: 24),
                          )
                        : null,
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              request['full_name'] ?? 'Unknown',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '@${user?['username'] ?? 'unknown'}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(width: 12),
                            _buildCategoryChip(request['category'] ?? 'other'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          request['reason'] ?? 'No reason provided',
                          style: const TextStyle(color: Colors.white70, fontSize: 14),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.calendar_today, size: 14, color: Colors.white54),
                            const SizedBox(width: 4),
                            Text(
                              'Applied: ${_formatDate(request['created_at'])}',
                              style: const TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                            if (request['reviewed_at'] != null) ...[
                              const SizedBox(width: 16),
                              Icon(Icons.check_circle, size: 14, color: Colors.white54),
                              const SizedBox(width: 4),
                              Text(
                                'Reviewed: ${_formatDate(request['reviewed_at'])}',
                                style: const TextStyle(color: Colors.white54, fontSize: 12),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  _buildStatusBadge(status),
                  const SizedBox(width: 16),
                  Icon(
                    Icons.chevron_right,
                    color: Colors.white54,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    IconData icon;
    
    switch (status) {
      case 'approved':
        color = Colors.green;
        icon = Icons.check_circle;
        break;
      case 'rejected':
        color = Colors.red;
        icon = Icons.cancel;
        break;
      default:
        color = Colors.orange;
        icon = Icons.pending;
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            status.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String category) {
    final icons = {
      'celebrity': '⭐',
      'brand': '🏢',
      'journalist': '📰',
      'government': '🏛️',
      'organization': '🤝',
      'other': '📋',
    };
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '${icons[category] ?? '📋'} ${category.toUpperCase()}',
        style: const TextStyle(
          color: Colors.blue,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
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
                    _loadRequests();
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
                    _loadRequests();
                  }
                : null,
            icon: const Icon(Icons.chevron_right),
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateTime = DateTime.parse(date.toString());
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    } catch (e) {
      return date.toString();
    }
  }
}

// DETAIL SCREEN
class VerificationRequestDetailScreen extends StatefulWidget {
  final Map<String, dynamic> request;

  const VerificationRequestDetailScreen({
    Key? key,
    required this.request,
  }) : super(key: key);

  @override
  State<VerificationRequestDetailScreen> createState() => _VerificationRequestDetailScreenState();
}

class _VerificationRequestDetailScreenState extends State<VerificationRequestDetailScreen> {
  final AdminApiService _apiService = AdminApiService();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _rejectionController = TextEditingController();
  
  String _selectedBadgeType = 'blue';
  bool _isProcessing = false;

  @override
  void dispose() {
    _notesController.dispose();
    _rejectionController.dispose();
    super.dispose();
  }

  Future<void> _approveRequest() async {
    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          title: const Text('Approve Verification', style: TextStyle(color: Colors.white)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Select Badge Type:',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...[
                  {'value': 'blue', 'label': 'Blue Verified', 'icon': Icons.verified, 'color': Colors.blue},
                  {'value': 'gold', 'label': 'Gold Verified', 'icon': Icons.verified, 'color': Colors.amber},
                  {'value': 'official', 'label': 'Official', 'icon': Icons.verified, 'color': Colors.grey},
                ].map((badge) {
                  return RadioListTile<String>(
                    title: Row(
                      children: [
                        Icon(badge['icon'] as IconData, color: badge['color'] as Color, size: 20),
                        const SizedBox(width: 8),
                        Text(badge['label'] as String, style: const TextStyle(color: Colors.white)),
                      ],
                    ),
                    value: badge['value'] as String,
                    groupValue: _selectedBadgeType,
                    onChanged: (value) {
                      setDialogState(() => _selectedBadgeType = value!);
                    },
                  );
                }).toList(),
                const SizedBox(height: 16),
                TextField(
                  controller: _notesController,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Admin Notes (Optional)',
                    labelStyle: const TextStyle(color: Colors.white70),
                    hintText: 'Add internal notes...',
                    hintStyle: const TextStyle(color: Colors.white54),
                    filled: true,
                    fillColor: const Color(0xFF2A2A2A),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _processApproval();
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              child: const Text('Approve'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _processApproval() async {
    setState(() => _isProcessing = true);
    
    try {
      await _apiService.approveVerificationRequest(
        widget.request['id'].toString(),
        badgeType: _selectedBadgeType,
        adminNotes: _notesController.text.isEmpty ? null : _notesController.text,
      );
      
      if (mounted) {
        _showSnackBar('Verification approved successfully', isError: false);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to approve: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _rejectRequest() async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Reject Verification', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Rejection Reason (Required):',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rejectionController,
              maxLines: 4,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Explain why this request is being rejected...',
                hintStyle: const TextStyle(color: Colors.white54),
                filled: true,
                fillColor: const Color(0xFF2A2A2A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _notesController,
              maxLines: 2,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Admin Notes (Optional)',
                labelStyle: const TextStyle(color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF2A2A2A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: _rejectionController.text.trim().isEmpty
                ? null
                : () async {
                    Navigator.pop(context);
                    await _processRejection();
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              disabledBackgroundColor: Colors.grey,
            ),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  Future<void> _processRejection() async {
    setState(() => _isProcessing = true);
    
    try {
      await _apiService.rejectVerificationRequest(
        widget.request['id'].toString(),
        reason: _rejectionController.text.trim(),
        adminNotes: _notesController.text.isEmpty ? null : _notesController.text,
      );
      
      if (mounted) {
        _showSnackBar('Verification rejected', isError: false);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to reject: $e', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.request['user'] as Map<String, dynamic>?;
    final status = widget.request['status'] ?? 'pending';
    final isPending = status == 'pending';
    
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Verification Request Details'),
        elevation: 0,
      ),
      body: _isProcessing
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFE91E63)))
          : SingleChildScrollView(
              child: Column(
                children: [
                  // Header Section
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF1A1A1A),
                          const Color(0xFF121212),
                        ],
                      ),
                    ),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundImage: user?['profile_image'] != null
                              ? NetworkImage(
                                  'https://mash.lethuhambo.co.za/storage/${user!['profile_image']}')
                              : null,
                          child: user?['profile_image'] == null
                              ? Text(
                                  user?['name']?[0]?.toUpperCase() ?? 'U',
                                  style: const TextStyle(fontSize: 40),
                                )
                              : null,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          widget.request['full_name'] ?? 'Unknown',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '@${user?['username'] ?? 'unknown'}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildStatusBadge(status),
                      ],
                    ),
                  ),

                  // Details Section
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildInfoCard(
                          title: 'Application Details',
                          children: [
                            _buildInfoRow('Category', _getCategoryDisplay(widget.request['category'])),
                            _buildInfoRow('Applied', _formatDate(widget.request['created_at'])),
                            if (widget.request['reviewed_at'] != null)
                              _buildInfoRow('Reviewed', _formatDate(widget.request['reviewed_at'])),
                          ],
                        ),
                        
                        const SizedBox(height: 16),
                        
                        _buildInfoCard(
                          title: 'Verification Reason',
                          children: [
                            Text(
                              widget.request['reason'] ?? 'No reason provided',
                              style: const TextStyle(color: Colors.white70, fontSize: 14),
                            ),
                          ],
                        ),
                        
                        if (widget.request['website_url'] != null) ...[
                          const SizedBox(height: 16),
                          _buildInfoCard(
                            title: 'Website',
                            children: [
                              Text(
                                widget.request['website_url'],
                                style: const TextStyle(color: Colors.blue, fontSize: 14),
                              ),
                            ],
                          ),
                        ],
                        
                        if (widget.request['social_media_links'] != null) ...[
                          const SizedBox(height: 16),
                          _buildInfoCard(
                            title: 'Social Media Links',
                            children: [
                              Text(
                                widget.request['social_media_links'],
                                style: const TextStyle(color: Colors.white70, fontSize: 14),
                              ),
                            ],
                          ),
                        ],
                        
                        const SizedBox(height: 16),
                        
                        _buildInfoCard(
                          title: 'Documents',
                          children: [
                            if (widget.request['identity_document'] != null)
                              _buildDocumentButton(
                                'Identity Document',
                                widget.request['identity_document'],
                                Icons.badge,
                              ),
                            if (widget.request['proof_document'] != null) ...[
                              const SizedBox(height: 8),
                              _buildDocumentButton(
                                'Proof of Notability',
                                widget.request['proof_document'],
                                Icons.description,
                              ),
                            ],
                          ],
                        ),
                        
                        if (widget.request['admin_notes'] != null) ...[
                          const SizedBox(height: 16),
                          _buildInfoCard(
                            title: 'Admin Notes',
                            children: [
                              Text(
                                widget.request['admin_notes'],
                                style: const TextStyle(color: Colors.white70, fontSize: 14),
                              ),
                            ],
                          ),
                        ],
                        
                        if (widget.request['rejection_reason'] != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.red.withOpacity(0.3)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.cancel, color: Colors.red, size: 20),
                                    SizedBox(width: 8),
                                    Text(
                                      'Rejection Reason',
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.request['rejection_reason'],
                                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: isPending
          ? Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A),
                border: Border(
                  top: BorderSide(color: Colors.white.withOpacity(0.08)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _rejectRequest,
                      icon: const Icon(Icons.cancel),
                      label: const Text('Reject'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _approveRequest,
                      icon: const Icon(Icons.check_circle),
                      label: const Text('Approve'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    IconData icon;
    
    switch (status) {
      case 'approved':
        color = Colors.green;
        icon = Icons.check_circle;
        break;
      case 'rejected':
        color = Colors.red;
        icon = Icons.cancel;
        break;
      default:
        color = Colors.orange;
        icon = Icons.pending;
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Text(
            status.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard({required String title, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentButton(String label, String path, IconData icon) {
    return ElevatedButton.icon(
      onPressed: () {
        // TODO: Implement document viewing
        _showSnackBar('Document viewing coming soon', isError: false);
      },
      icon: Icon(icon),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF2A2A2A),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  String _getCategoryDisplay(dynamic category) {
    final icons = {
      'celebrity': '⭐ Celebrity',
      'brand': '🏢 Brand',
      'journalist': '📰 Journalist',
      'government': '🏛️ Government',
      'organization': '🤝 Organization',
      'other': '📋 Other',
    };
    return icons[category] ?? '📋 Other';
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dateTime = DateTime.parse(date.toString());
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return date.toString();
    }
  }
}