// screens/sports/sports_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/sports_service.dart';
import '../../models/fixture_model.dart';
import 'fixture_details_screen.dart';
import 'package:intl/intl.dart';

class SportsScreen extends StatefulWidget {
  const SportsScreen({Key? key}) : super(key: key);

  @override
  State<SportsScreen> createState() => _SportsScreenState();
}

class _SportsScreenState extends State<SportsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<LeagueModel> _leagues = [];
  String? _selectedLeagueId;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadLeagues();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadLeagues() async {
    try {
      final sportsService = Provider.of<SportsService>(context, listen: false);
      final response = await sportsService.getLeagues();
      
      if (response['status'] == 'success') {
        setState(() {
          _leagues = (response['data'] as List)
              .map((json) => LeagueModel.fromJson(json))
              .toList();
          if (_leagues.isNotEmpty) {
            _selectedLeagueId = _leagues.first.id;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading leagues: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.sports_soccer,
                color: Colors.green,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'Sports',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
            child: TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorWeight: 3,
              labelStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.normal,
              ),
              tabs: const [
                Tab(
                  icon: Icon(Icons.circle, size: 8, color: Colors.red),
                  text: 'Live',
                  iconMargin: EdgeInsets.zero,
                  height: 48,
                ),
                Tab(text: 'Upcoming'),
                Tab(text: 'Results'),
              ],
            ),
          ),
        ),
        actions: [
          if (_leagues.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(right: 8),
              child: PopupMenuButton<String>(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.filter_list, size: 20),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                onSelected: (value) {
                  setState(() => _selectedLeagueId = value);
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: null,
                    child: Row(
                      children: [
                        Icon(Icons.apps, size: 20),
                        SizedBox(width: 12),
                        Text('All Leagues'),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  ...(_leagues.map((league) => PopupMenuItem(
                    value: league.id,
                    child: Row(
                      children: [
                        if (league.logo != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.network(
                              league.logo!,
                              width: 20,
                              height: 20,
                              errorBuilder: (_, __, ___) => const Icon(Icons.sports, size: 20),
                            ),
                          )
                        else
                          const Icon(Icons.sports, size: 20),
                        const SizedBox(width: 12),
                        Expanded(child: Text(league.name)),
                      ],
                    ),
                  ))),
                ],
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _LiveFixturesTab(leagueId: _selectedLeagueId),
                _UpcomingFixturesTab(leagueId: _selectedLeagueId),
                _ResultsTab(leagueId: _selectedLeagueId),
              ],
            ),
    );
  }
}

class _LiveFixturesTab extends StatefulWidget {
  final String? leagueId;

  const _LiveFixturesTab({this.leagueId});

  @override
  State<_LiveFixturesTab> createState() => _LiveFixturesTabState();
}

class _LiveFixturesTabState extends State<_LiveFixturesTab> {
  List<FixtureModel> _fixtures = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFixtures();
    Future.delayed(const Duration(seconds: 30), _autoRefresh);
  }

  Future<void> _autoRefresh() async {
    if (mounted) {
      await _loadFixtures();
      Future.delayed(const Duration(seconds: 30), _autoRefresh);
    }
  }

  Future<void> _loadFixtures() async {
    try {
      final sportsService = Provider.of<SportsService>(context, listen: false);
      final response = await sportsService.getLiveFixtures();
      
      if (response['status'] == 'success') {
        setState(() {
          _fixtures = (response['data']['data'] as List)
              .map((json) => FixtureModel.fromJson(json))
              .toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading live fixtures: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_fixtures.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.sports_soccer, size: 64, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            const Text(
              'No live matches',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Check back soon!',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFixtures,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _fixtures.length,
        itemBuilder: (context, index) {
          return _FixtureCard(fixture: _fixtures[index]);
        },
      ),
    );
  }
}

class _UpcomingFixturesTab extends StatefulWidget {
  final String? leagueId;

  const _UpcomingFixturesTab({this.leagueId});

  @override
  State<_UpcomingFixturesTab> createState() => _UpcomingFixturesTabState();
}

class _UpcomingFixturesTabState extends State<_UpcomingFixturesTab> {
  List<FixtureModel> _fixtures = [];
  bool _isLoading = true;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _loadFixtures();
  }

  @override
  void didUpdateWidget(_UpcomingFixturesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leagueId != widget.leagueId) {
      _loadFixtures();
    }
  }

  Future<void> _loadFixtures() async {
    setState(() => _isLoading = true);
    
    try {
      final sportsService = Provider.of<SportsService>(context, listen: false);
      final response = await sportsService.getFixtures(
        leagueId: widget.leagueId,
        status: 'upcoming',
        page: _currentPage,
      );
      
      if (response['status'] == 'success') {
        setState(() {
          _fixtures = (response['data']['data'] as List)
              .map((json) => FixtureModel.fromJson(json))
              .toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading upcoming fixtures: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_fixtures.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.calendar_today, size: 64, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            const Text(
              'No upcoming matches',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFixtures,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _fixtures.length,
        itemBuilder: (context, index) {
          return _FixtureCard(fixture: _fixtures[index]);
        },
      ),
    );
  }
}

class _ResultsTab extends StatefulWidget {
  final String? leagueId;

  const _ResultsTab({this.leagueId});

  @override
  State<_ResultsTab> createState() => _ResultsTabState();
}

class _ResultsTabState extends State<_ResultsTab> {
  List<FixtureModel> _fixtures = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFixtures();
  }

  @override
  void didUpdateWidget(_ResultsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leagueId != widget.leagueId) {
      _loadFixtures();
    }
  }

  Future<void> _loadFixtures() async {
    setState(() => _isLoading = true);
    
    try {
      final sportsService = Provider.of<SportsService>(context, listen: false);
      final response = await sportsService.getFixtures(
        leagueId: widget.leagueId,
        status: 'finished',
      );
      
      if (response['status'] == 'success') {
        setState(() {
          _fixtures = (response['data']['data'] as List)
              .map((json) => FixtureModel.fromJson(json))
              .toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading results: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_fixtures.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.history, size: 64, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            Text(
              widget.leagueId != null 
                  ? 'No results for this league' 
                  : 'No recent results',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFixtures,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _fixtures.length,
        itemBuilder: (context, index) {
          return _FixtureCard(fixture: _fixtures[index]);
        },
      ),
    );
  }
}

class _FixtureCard extends StatelessWidget {
  final FixtureModel fixture;

  const _FixtureCard({required this.fixture});

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('MMM dd, HH:mm');
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => FixtureDetailsScreen(fixtureId: fixture.id),
              ),
            );
          },
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // League info with live badge
                Row(
                  children: [
                    if (fixture.leagueLogo != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.network(
                          fixture.leagueLogo!,
                          width: 18,
                          height: 18,
                          errorBuilder: (_, __, ___) => const SizedBox(),
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        fixture.leagueName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                    if (fixture.isLive)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'LIVE',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                
                // Match info
                Row(
                  children: [
                    // Home team
                    Expanded(
                      child: Column(
                        children: [
                          if (fixture.homeTeamLogo != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                fixture.homeTeamLogo!,
                                width: 48,
                                height: 48,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.sports_soccer, size: 28),
                                ),
                              ),
                            )
                          else
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: Colors.grey[200],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.sports_soccer, size: 28),
                            ),
                          const SizedBox(height: 12),
                          Text(
                            fixture.homeTeamName,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // Score or time
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          if (fixture.hasScore)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${fixture.homeScore}',
                                  style: const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    ':',
                                    style: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w300,
                                      color: Colors.grey[400],
                                    ),
                                  ),
                                ),
                                Text(
                                  '${fixture.awayScore}',
                                  style: const TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            )
                          else
                            Text(
                              dateFormat.format(fixture.fixtureDate),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: fixture.isLive 
                                  ? Colors.red.withOpacity(0.1) 
                                  : Colors.grey.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              fixture.statusDisplay,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: fixture.isLive ? Colors.red : Colors.grey[700],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // Away team
                    Expanded(
                      child: Column(
                        children: [
                          if (fixture.awayTeamLogo != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                fixture.awayTeamLogo!,
                                width: 48,
                                height: 48,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.grey[200],
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.sports_soccer, size: 28),
                                ),
                              ),
                            )
                          else
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: Colors.grey[200],
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.sports_soccer, size: 28),
                            ),
                          const SizedBox(height: 12),
                          Text(
                            fixture.awayTeamName,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                
                // Comments count
                if (fixture.commentsCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.comment_outlined,
                            size: 16,
                            color: Theme.of(context).primaryColor,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${fixture.commentsCount}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}