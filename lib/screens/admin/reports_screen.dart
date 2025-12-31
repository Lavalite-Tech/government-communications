import 'package:flutter/material.dart';
import '../../services/admin_api_service.dart';
import '../../models/report_admin_model.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'widgets/report_details_dialog.dart';
import 'widgets/resolve_report_dialog.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({Key? key}) : super(key: key);

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final AdminApiService _apiService = AdminApiService();

  List<ReportAdminModel> _reports = [];
  bool _isLoading = false;
  String _selectedStatus = 'pending';
  int _currentPage = 1;
  bool _hasMore = true;

  int _pendingCount = 0;
  int _resolvedCount = 0;
  int _dismissedCount = 0;

  @override
  void initState() {
    super.initState();
    _loadReports();
    _loadStats();
  }

  Future<void> _loadReports({bool refresh = false}) async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    if (refresh) {
      _reports.clear();
      _currentPage = 1;
      _hasMore = true;
    }

    try {
      final result = await _apiService.getReports(
        page: _currentPage,
        status: _selectedStatus,
      );

      if (result['status'] == 'success') {
        final data = result['data'];
        final reportsList = (data['data'] as List)
            .map((json) => ReportAdminModel.fromJson(json))
            .toList();

        setState(() {
          if (refresh) {
            _reports = reportsList;
          } else {
            _reports.addAll(reportsList);
          }
          _hasMore = data['next_page_url'] != null;
          _currentPage++;
        });
      }
    } catch (e) {
      _showError('Failed to load reports: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadStats() async {
    try {
      final pending = await _apiService.getReports(status: 'pending', page: 1);
      final resolved = await _apiService.getReports(status: 'resolved', page: 1);
      final dismissed = await _apiService.getReports(status: 'dismissed', page: 1);

      if (!mounted) return;

      setState(() {
        _pendingCount = pending['data']['total'] ?? 0;
        _resolvedCount = resolved['data']['total'] ?? 0;
        _dismissedCount = dismissed['data']['total'] ?? 0;
      });
    } catch (_) {}
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E0E0E),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(24),
              sliver: SliverToBoxAdapter(child: _buildHeader()),
            ),

            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverToBoxAdapter(child: _buildStats()),
            ),

            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              sliver: SliverToBoxAdapter(child: _buildFilters()),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            _reports.isEmpty && !_isLoading
                ? SliverToBoxAdapter(child: _buildEmptyState())
                : SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    sliver: SliverList.builder(
                      itemCount: _reports.length + (_hasMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _reports.length) {
                          return _buildLoadMoreButton();
                        }
                        return _buildReportItem(_reports[index]);
                      },
                    ),
                  ),

            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  // HEADER
  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Reports & Moderation',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        ElevatedButton.icon(
          onPressed: () {
            _loadReports(refresh: true);
            _loadStats();
          },
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        )
      ],
    );
  }

  // STATS CARDS
  Widget _buildStats() {
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: [
        _statCard('Pending', _pendingCount, Colors.orange, Icons.pending_actions),
        _statCard('Resolved', _resolvedCount, Colors.green, Icons.check),
        _statCard('Dismissed', _dismissedCount, Colors.grey, Icons.cancel),
      ],
    );
  }

  Widget _statCard(String title, int value, Color color, IconData icon) {
    return Container(
      width: 170,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B1B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 10),
          Text(
            '$value',
            style: TextStyle(
              color: color,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  // FILTER TABS
  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          _filterTab('Pending', 'pending'),
          _filterTab('Resolved', 'resolved'),
          _filterTab('Dismissed', 'dismissed'),
        ],
      ),
    );
  }

  Widget _filterTab(String label, String status) {
    final selected = status == _selectedStatus;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedStatus = status);
          _loadReports(refresh: true);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? Colors.blue : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.grey,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  // EMPTY STATE
  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Icon(Icons.inbox, size: 60, color: Colors.grey.shade700),
          const SizedBox(height: 12),
          Text(
            "No ${_selectedStatus} reports",
            style: TextStyle(fontSize: 18, color: Colors.grey.shade400),
          ),
        ],
      ),
    );
  }

  // LOAD MORE
  Widget _buildLoadMoreButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: ElevatedButton(
          onPressed: _isLoading ? null : () => _loadReports(),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text("Load More"),
        ),
      ),
    );
  }

  // REPORT ITEM
  Widget _buildReportItem(ReportAdminModel report) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // MAIN ROW
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: report.statusColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.flag, color: report.statusColor, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.reasonFormatted,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Reported by ${report.reporterName} • ${timeago.format(report.createdAt)}",
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (report.additionalInfo != null) ...[
            const SizedBox(height: 12),
            Text(
              "Details: ${report.additionalInfo}",
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],

          const SizedBox(height: 16),
          const Divider(color: Colors.white12),

          const SizedBox(height: 16),

          // ACTION BUTTONS
          if (report.status == 'pending')
            Row(
              children: [
                _actionBtn("View", Icons.visibility, Colors.blue,
                    () => _showReportDetailsDialog(report)),
                const SizedBox(width: 8),
                _actionBtn("Resolve", Icons.check, Colors.green,
                    () => _showResolveDialog(report)),
                const SizedBox(width: 8),
                _actionBtn("Dismiss", Icons.close, Colors.grey,
                    () => _dismissReport(report)),
              ],
            )
          else
            _actionBtn("View Details", Icons.visibility, Colors.blue,
                () => _showReportDetailsDialog(report)),
        ],
      ),
    );
  }

  Widget _actionBtn(
      String text, IconData icon, Color color, VoidCallback onTap) {
    return Expanded(
      child: ElevatedButton.icon(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        icon: Icon(icon, size: 18),
        label: Text(text),
      ),
    );
  }

  // DIALOGS
  void _showReportDetailsDialog(ReportAdminModel report) {
    showDialog(
      context: context,
      builder: (context) => ReportDetailsDialog(report: report),
    );
  }

  void _showResolveDialog(ReportAdminModel report) {
    showDialog(
      context: context,
      builder: (context) => ResolveReportDialog(
        report: report,
        onResolved: () {
          _loadReports(refresh: true);
          _loadStats();
        },
      ),
    );
  }

  Future<void> _dismissReport(ReportAdminModel report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Dismiss Report'),
        content: const Text('This action cannot be undone. Continue?'),
        actions: [
          TextButton(
            child: const Text("Cancel"),
            onPressed: () => Navigator.pop(context, false),
          ),
          ElevatedButton(
            child: const Text("Dismiss"),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
          )
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _apiService.updateReportStatus(
        report.id,
        status: 'dismissed',
      );

      _loadReports(refresh: true);
      _loadStats();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report dismissed'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      _showError('Failed: $e');
    }
  }
}
