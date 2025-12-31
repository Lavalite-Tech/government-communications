// widgets/interaction_stats_widget.dart (ENHANCED WITH NEW ALGORITHM)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/interaction_service.dart';
import '../services/feed_algorithm_service.dart';

class InteractionStatsWidget extends StatefulWidget {
  const InteractionStatsWidget({Key? key}) : super(key: key);

  @override
  State<InteractionStatsWidget> createState() => _InteractionStatsWidgetState();
}

class _InteractionStatsWidgetState extends State<InteractionStatsWidget> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _stats;
  Map<String, dynamic>? _feedStats;
  bool _isLoading = true;
  late TabController _tabController;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      setState(() {
        _selectedIndex = _tabController.index;
      });
    });
    _loadStats();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    setState(() => _isLoading = true);

    try {
      final interactionService = Provider.of<InteractionService>(context, listen: false);
      
      FeedAlgorithmService? feedService;
      try {
        feedService = Provider.of<FeedAlgorithmService>(context, listen: false);
      } catch (e) {
        print('⚠️ FeedAlgorithmService not found in provider tree');
      }

      final stats = await interactionService.getInteractionStats(days: 30);
      
      Map<String, dynamic>? feedStats;
      if (feedService != null) {
        feedStats = await feedService.getFeedStats();
      }

      setState(() {
        _stats = stats;
        _feedStats = feedStats;
        _isLoading = false;
      });
    } catch (e) {
      print('❌ Error loading stats: $e');
      setState(() => _isLoading = false);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load stats: ${e.toString()}'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _loadStats,
            ),
          ),
        );
      }
    }
  }

  double _parseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value) ?? 0.0;
    }
    return 0.0;
  }

  int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              expandedHeight: 200,
              floating: false,
              pinned: true,
              elevation: 0,
              backgroundColor: Colors.transparent,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF667eea),
                        Color(0xFF764ba2),
                      ],
                    ),
                  ),
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 60),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.analytics_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 16),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Feed Analytics',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Your personalized insights',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: IconButton(
                                  icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                                  onPressed: _loadStats,
                                  tooltip: 'Refresh',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(60),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildModernTabBar(),
                    ],
                  ),
                ),
              ),
            ),
          ];
        },
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _stats == null
                ? _buildEmptyStateScreen()
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildOverviewTab(),
                      _buildPreferencesTab(),
                      _buildAlgorithmTab(),
                    ],
                  ),
      ),
    );
  }

  Widget _buildModernTabBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildModernTab(
            icon: Icons.analytics_outlined,
            label: 'Overview',
            index: 0,
          ),
          _buildModernTab(
            icon: Icons.person_outline_rounded,
            label: 'Preferences',
            index: 1,
          ),
          _buildModernTab(
            icon: Icons.psychology_outlined,
            label: 'Algorithm',
            index: 2,
          ),
        ],
      ),
    );
  }

  Widget _buildModernTab({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final isSelected = _selectedIndex == index;
    
    return Expanded(
      child: GestureDetector(
        onTap: () {
          _tabController.animateTo(index);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                  )
                : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: isSelected ? Colors.white : Colors.grey[600],
                size: 22,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey[600],
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyStateScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF667eea).withOpacity(0.1), Color(0xFF764ba2).withOpacity(0.1)],
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.analytics_outlined, size: 64, color: Color(0xFF667eea)),
          ),
          const SizedBox(height: 24),
          Text(
            'No data available',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Start engaging with posts to see your analytics',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _loadStats,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    return RefreshIndicator(
      onRefresh: _loadStats,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Summary Cards Row
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    'Total Interactions',
                    _parseInt(_stats!['data']?['total_interactions']).toString(),
                    Icons.touch_app_rounded,
                    Color(0xFF667eea),
                    subtitle: 'Last 30 days',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    'Engagement Score',
                    _parseInt(_stats!['data']?['total_score']).toString(),
                    Icons.stars_rounded,
                    Color(0xFFf093fb),
                    subtitle: 'Algorithm points',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    'Avg View Time',
                    '${_parseDouble(_stats!['data']?['avg_view_duration']).toStringAsFixed(1)}s',
                    Icons.timer_outlined,
                    Color(0xFF4facfe),
                    ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    'Completion Rate',
                    '${(_parseDouble(_stats!['data']?['completion_rate']) * 100).toStringAsFixed(1)}%',
                    Icons.check_circle_outline_rounded,
                    Color(0xFF43e97b),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            
            // NEW: Feed Strategy Info
            _buildFeedStrategyCard(),
            
            const SizedBox(height: 24),
            
            // Interaction Types Breakdown
            _buildSectionHeader('Interaction Breakdown', Icons.pie_chart_rounded),
            const SizedBox(height: 12),
            _buildInteractionTypesList(),
            
            const SizedBox(height: 24),
            
            // Feed Composition
            if (_feedStats != null) ...[
              _buildSectionHeader('Feed Composition', Icons.dashboard_rounded),
              const SizedBox(height: 12),
              _buildFeedComposition(),
            ],
          ],
        ),
      ),
    );
  }

  // NEW: Feed Strategy Card explaining the new algorithm
  Widget _buildFeedStrategyCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF667eea),
            Color(0xFF764ba2),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF667eea).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Your Feed Strategy',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildStrategyPhase(
            '1',
            'New & Fresh',
            'Latest posts from the last 24 hours appear first',
            Icons.fiber_new_rounded,
          ),
          const SizedBox(height: 12),
          _buildStrategyPhase(
            '2',
            'Smart Shuffle',
            'Once seen, posts are intelligently ranked based on your preferences',
            Icons.shuffle_rounded,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.lightbulb_outline_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Followed users get a boost in the shuffled pool',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.95),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStrategyPhase(String number, String title, String description, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: TextStyle(
                color: Color(0xFF667eea),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreferencesTab() {
    return RefreshIndicator(
      onRefresh: _loadStats,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Creators
            _buildSectionHeader('Top Creators You Engage With', Icons.person_rounded),
            const SizedBox(height: 12),
            _buildTopCreatorsList(),
            
            const SizedBox(height: 24),
            
            // Content Preferences
            _buildSectionHeader('Content Preferences', Icons.category_rounded),
            const SizedBox(height: 12),
            _buildContentPreferences(),
            
            const SizedBox(height: 24),
            
            // Recent Activity
            _buildSectionHeader('Activity Timeline', Icons.timeline_rounded),
            const SizedBox(height: 12),
            _buildActivityTimeline(),
          ],
        ),
      ),
    );
  }

  Widget _buildAlgorithmTab() {
    return RefreshIndicator(
      onRefresh: _loadStats,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Algorithm Info Card
            _buildAlgorithmInfoCard(),
            
            const SizedBox(height: 24),
            
            // NEW: Shuffled Pool Ranking Factors
            _buildSectionHeader('Shuffled Pool Ranking', Icons.shuffle_rounded),
            const SizedBox(height: 12),
            _buildShuffledPoolWeights(),
            
            const SizedBox(height: 24),
            
            // Engagement Signals
            _buildSectionHeader('Your Engagement Signals', Icons.signal_cellular_alt_rounded),
            const SizedBox(height: 12),
            _buildEngagementSignals(),
            
            const SizedBox(height: 24),
            
            // Feed Balance
            _buildSectionHeader('Feed Health', Icons.favorite_rounded),
            const SizedBox(height: 12),
            _buildFeedBalance(),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF667eea), Color(0xFF764ba2)],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricCard(
    String label,
    String value,
    IconData icon,
    Color color, {
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // NEW: Updated weights for shuffled pool
  Widget _buildShuffledPoolWeights() {
    final weights = [
      {'label': 'Following Boost', 'value': 0.5, 'desc': 'Posts from people you follow', 'icon': Icons.people_rounded},
      {'label': 'Recency', 'value': 1.2, 'desc': 'Newer posts ranked higher', 'icon': Icons.schedule_rounded},
      {'label': 'Engagement Quality', 'value': 0.8, 'desc': 'Popular and viral posts', 'icon': Icons.trending_up_rounded},
      {'label': 'Creator Affinity', 'value': 0.3, 'desc': 'Creators you interact with', 'icon': Icons.favorite_rounded},
      {'label': 'Content Type', 'value': 0.25, 'desc': 'Your preferred formats', 'icon': Icons.category_rounded},
      {'label': 'Viral Boost', 'value': 0.4, 'desc': 'Trending content', 'icon': Icons.whatshot_rounded},
    ];

    return Column(
      children: weights.map((w) => _buildWeightCard(
        w['label'] as String,
        w['value'] as double,
        w['desc'] as String,
        w['icon'] as IconData,
      )).toList(),
    );
  }

  Widget _buildWeightCard(String label, double weight, String description, IconData icon) {
    final maxWeight = 1.2;
    final percentage = (weight / maxWeight * 100);
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF667eea).withOpacity(0.1), Color(0xFF764ba2).withOpacity(0.1)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${weight.toStringAsFixed(1)}x',
                  style: TextStyle(
                    color: Color(0xFF667eea),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: percentage / 100,
              minHeight: 8,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlgorithmInfoCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF11998e), Color(0xFF38ef7d)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF11998e).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.psychology_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Smart Feed Algorithm',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Column(
              children: [
                _buildAlgorithmPoint('✨ New posts always appear first'),
                _buildAlgorithmPoint('🔀 Seen posts enter smart shuffle pool'),
                _buildAlgorithmPoint('👥 Following boost in shuffled content'),
                _buildAlgorithmPoint('📊 Personalized based on your behavior'),
                _buildAlgorithmPoint('🔥 Viral and trending content boost'),
                _buildAlgorithmPoint('🎯 Balanced discovery and familiarity'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlgorithmPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Continue with remaining methods...
  Widget _buildInteractionTypesList() {
    final byType = _stats!['data']?['by_type'] as List? ?? [];
    
    if (byType.isEmpty) {
      return _buildEmptyState('No interactions recorded yet', Icons.touch_app_rounded);
    }

    byType.sort((a, b) => (b['count'] ?? 0).compareTo(a['count'] ?? 0));

    return Column(
      children: byType.map<Widget>((item) {
        final type = item['interaction_type'] ?? 'Unknown';
        final count = _parseInt(item['count']);
        final total = byType.fold<int>(0, (sum, i) => sum + _parseInt(i['count']));
        final percentage = total > 0 ? (count / total * 100) : 0.0;
        
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _getInteractionColor(type).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _getInteractionIcon(type),
                            color: _getInteractionColor(type),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _formatInteractionType(type),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        count.toString(),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: _getInteractionColor(type),
                        ),
                      ),
                      Text(
                        '${percentage.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey[500],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: percentage / 100,
                  minHeight: 8,
                  backgroundColor: Colors.grey[200],
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _getInteractionColor(type),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTopCreatorsList() {
    final topCreators = _feedStats?['stats']?['top_creators'] as List? ?? [];
    
    if (topCreators.isEmpty) {
      return _buildEmptyState('No creator interactions yet', Icons.person_rounded);
    }

    return Column(
      children: topCreators.take(5).map<Widget>((creator) {
        final name = creator['name'] ?? 'Unknown';
        final count = _parseInt(creator['interaction_count']);
        
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF667eea).withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    name[0].toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.touch_app_rounded, size: 14, color: Colors.grey[500]),
                        const SizedBox(width: 4),
                        Text(
                          '$count interactions',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.star_rounded, color: Colors.amber, size: 20),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildContentPreferences() {
    final preferences = _feedStats?['stats']?['content_preferences'] as Map? ?? {};
    
    if (preferences.isEmpty) {
      return _buildEmptyState('Building your preferences...', Icons.category_rounded);
    }

    final sortedPrefs = preferences.entries.toList()
      ..sort((a, b) => _parseDouble(b.value).compareTo(_parseDouble(a.value)));

    return Column(
      children: sortedPrefs.map<Widget>((entry) {
        final type = entry.key;
        final score = _parseDouble(entry.value);
        
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(_getContentIcon(type), size: 20, color: Colors.white),
                      ),
                      const SizedBox(width: 14),
                      Text(
                        _formatContentType(type),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF667eea).withOpacity(0.1), Color(0xFF764ba2).withOpacity(0.1)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${score.toStringAsFixed(0)}%',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF667eea),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: score / 100,
                  minHeight: 8,
                  backgroundColor: Colors.grey[200],
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildActivityTimeline() {
    final last7Days = _parseInt(_feedStats?['stats']?['interactions_last_7_days']);
    final total = _parseInt(_feedStats?['stats']?['total_interactions']);
    
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildTimelineItem('Last 7 Days', last7Days, Color(0xFF43e97b), Icons.calendar_today_rounded),
              Container(width: 2, height: 60, decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.grey[300]!, Colors.grey[200]!],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              )),
              _buildTimelineItem('All Time', total, Color(0xFF667eea), Icons.all_inclusive_rounded),
            ],
          ),
          const SizedBox(height: 20),
          if (last7Days > 0 && total > 0)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF43e97b).withOpacity(0.1), Color(0xFF38ef7d).withOpacity(0.1)],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.trending_up_rounded, color: Color(0xFF43e97b), size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'You\'re ${((last7Days / total * 100)).toStringAsFixed(1)}% more active this week!',
                    style: TextStyle(
                      color: Color(0xFF43e97b),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem(String label, int value, Color color, IconData icon) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 12),
        Text(
          value.toString(),
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: color,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[600],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildEngagementSignals() {
    final signals = [
      {'action': 'View', 'weight': 0.1, 'icon': Icons.visibility_rounded, 'color': Color(0xFF667eea)},
      {'action': 'Like', 'weight': 1.0, 'icon': Icons.favorite_rounded, 'color': Color(0xFFf093fb)},
      {'action': 'Comment', 'weight': 2.0, 'icon': Icons.comment_rounded, 'color': Color(0xFF43e97b)},
      {'action': 'Share', 'weight': 3.0, 'icon': Icons.share_rounded, 'color': Color(0xFF764ba2)},
      {'action': 'Save', 'weight': 2.5, 'icon': Icons.bookmark_rounded, 'color': Color(0xFFf093fb)},
      {'action': 'Skip', 'weight': -0.5, 'icon': Icons.skip_next_rounded, 'color': Colors.grey},
    ];

    return Column(
      children: signals.map((s) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (s['color'] as Color).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                s['icon'] as IconData,
                color: s['color'] as Color,
                size: 22,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                s['action'] as String,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: ((s['weight'] as double) >= 0 ? Color(0xFF43e97b) : Colors.red).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${(s['weight'] as double) >= 0 ? '+' : ''}${(s['weight'] as double).toStringAsFixed(1)}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: (s['weight'] as double) >= 0 ? Color(0xFF43e97b) : Colors.red,
                ),
              ),
            ),
          ],
        ),
      )).toList(),
    );
  }

  Widget _buildFeedComposition() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 50,
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    ),
                    borderRadius: BorderRadius.horizontal(left: Radius.circular(12)),
                  ),
                  child: const Center(
                    child: Text(
                      '50%',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 50,
                child: Container(
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFf093fb), Color(0xFFf5576c)],
                    ),
                    borderRadius: BorderRadius.horizontal(right: Radius.circular(12)),
                  ),
                  child: const Center(
                    child: Text(
                      '50%',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildCompositionLegend('Following', Color(0xFF667eea), Icons.people_rounded),
              _buildCompositionLegend('Discovery', Color(0xFFf093fb), Icons.explore_rounded),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: Colors.grey[600]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Your feed balances posts from people you follow with new discoveries',
                    style: TextStyle(
                      color: Colors.grey[700],
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompositionLegend(String label, Color color, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildFeedBalance() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF43e97b).withOpacity(0.1), Color(0xFF38ef7d).withOpacity(0.1)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Color(0xFF43e97b).withOpacity(0.3), width: 2),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF43e97b), Color(0xFF38ef7d)],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.favorite_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              const Text(
                'Feed Health Score',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildBalanceIndicator(
            'Engagement',
            0.75,
            Color(0xFF43e97b),
            'Great! You actively engage with content',
            Icons.touch_app_rounded,
          ),
          const SizedBox(height: 14),
          _buildBalanceIndicator(
            'Diversity',
            0.85,
            Color(0xFF667eea),
            'Excellent variety in your feed',
            Icons.category_rounded,
          ),
          const SizedBox(height: 14),
          _buildBalanceIndicator(
            'Discovery',
            0.60,
            Color(0xFFf093fb),
            'Good balance of new content',
            Icons.explore_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceIndicator(
    String label,
    double value,
    Color color,
    String description,
    IconData icon,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${(value * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 10,
            backgroundColor: Colors.grey[300],
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          description,
          style: TextStyle(
            color: Colors.grey[700],
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF667eea).withOpacity(0.1), Color(0xFF764ba2).withOpacity(0.1)],
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 48, color: Color(0xFF667eea)),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(
                color: Colors.grey[700],
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  String _formatInteractionType(String type) {
    const Map<String, String> typeMap = {
      'view': 'Views',
      'like': 'Likes',
      'comment': 'Comments',
      'share': 'Shares',
      'save': 'Saves',
      'skip': 'Skips',
      'hide': 'Hidden',
      'profile_visit': 'Profile Visits',
      'search': 'Searches',
    };
    return typeMap[type] ?? type;
  }

  String _formatContentType(String type) {
    const Map<String, String> typeMap = {
      'video': 'Videos',
      'image': 'Images',
      'audio': 'Audio',
      'text': 'Text Posts',
      'poll': 'Polls',
    };
    return typeMap[type] ?? type;
  }

  IconData _getContentIcon(String type) {
    const Map<String, IconData> iconMap = {
      'video': Icons.play_circle_rounded,
      'image': Icons.image_rounded,
      'audio': Icons.audiotrack_rounded,
      'text': Icons.text_fields_rounded,
      'poll': Icons.poll_rounded,
    };
    return iconMap[type] ?? Icons.article_rounded;
  }

  IconData _getInteractionIcon(String type) {
    const Map<String, IconData> iconMap = {
      'view': Icons.visibility_rounded,
      'like': Icons.favorite_rounded,
      'comment': Icons.comment_rounded,
      'share': Icons.share_rounded,
      'save': Icons.bookmark_rounded,
      'skip': Icons.skip_next_rounded,
      'hide': Icons.visibility_off_rounded,
      'profile_visit': Icons.person_rounded,
      'search': Icons.search_rounded,
    };
    return iconMap[type] ?? Icons.touch_app_rounded;
  }

  Color _getInteractionColor(String type) {
    const Map<String, Color> colorMap = {
      'view': Color(0xFF667eea),
      'like': Color(0xFFf093fb),
      'comment': Color(0xFF43e97b),
      'share': Color(0xFF764ba2),
      'save': Color(0xFFf5576c),
      'skip': Colors.grey,
      'hide': Colors.red,
      'profile_visit': Color(0xFF4facfe),
      'search': Color(0xFF00f2fe),
    };
    return colorMap[type] ?? Colors.grey;
  }
}