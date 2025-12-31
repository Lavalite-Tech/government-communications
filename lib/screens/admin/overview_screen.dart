import 'package:flutter/material.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    int gridCount = 4;
    if (width < 500) gridCount = 1;
    else if (width < 900) gridCount = 2;
    else if (width < 1400) gridCount = 3;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dashboard Overview',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text('Welcome back, Admin', style: TextStyle(color: Colors.grey)),
                  ],
                ),

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE91E63), Color(0xFFAB47BC)],
                    ),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.calendar_today, color: Colors.white, size: 16),
                      SizedBox(width: 8),
                      Text('Last 30 Days', style: TextStyle(color: Colors.white)),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),

            // Stats Grid
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: gridCount,
              crossAxisSpacing: 20,
              mainAxisSpacing: 20,
              childAspectRatio: width < 600 ? 1.2 : 1.6,
              children: [
                _statCard('Total Users', '124,589', '+12.5%', Icons.people, const Color(0xFF4CAF50)),
                _statCard('Active Posts', '45,234', '+8.2%', Icons.post_add, const Color(0xFF2196F3)),
                _statCard('Engagement', '892K', '+23.1%', Icons.favorite, const Color(0xFFE91E63)),
                _statCard('Revenue', '\$89,432', '+15.8%', Icons.attach_money, const Color(0xFFFF9800)),
              ],
            ),

            const SizedBox(height: 30),

            // Charts
            width < 900
                ? Column(
                    children: [
                      _chartCard(),
                      const SizedBox(height: 20),
                      _recentActivityCard(),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: _chartCard()),
                      const SizedBox(width: 20),
                      Expanded(child: _recentActivityCard()),
                    ],
                  ),

            const SizedBox(height: 30),

            _recentUsersTable(width),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String title, String value, String change, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  change,
                  style: const TextStyle(color: Colors.green, fontSize: 12),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(value,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          Text(title, style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _chartCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('User Growth', style: TextStyle(fontSize: 20, color: Colors.white)),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: Center(
              child: Text(
                '📈 Chart Placeholder',
                style: TextStyle(color: Colors.grey.withOpacity(0.6)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recentActivityCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Recent Activity', style: TextStyle(fontSize: 20, color: Colors.white)),
          const SizedBox(height: 20),
          _activity('New user registered', '2 mins ago', Icons.person_add, Colors.green),
          _activity('Post reported', '15 mins ago', Icons.report, Colors.orange),
          _activity('User banned', '1 hour ago', Icons.block, Colors.red),
          _activity('Payment received', '2 hours ago', Icons.payment, Colors.blue),
        ],
      ),
    );
  }

  Widget _activity(String title, String time, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.white)),
                Text(time, style: TextStyle(color: Colors.grey.withOpacity(0.7), fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _recentUsersTable(double width) {
    bool isMobile = width < 700;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Recent Users', style: TextStyle(fontSize: 20, color: Colors.white)),
              TextButton(onPressed: () {}, child: const Text('View All')),
            ],
          ),

          const SizedBox(height: 20),

          if (isMobile)
            Column(
              children: _mobileUserCards(),
            )
          else
            Table(
              columnWidths: const {
                0: FlexColumnWidth(2),
                1: FlexColumnWidth(2),
                2: FlexColumnWidth(1),
                3: FlexColumnWidth(1),
                4: FlexColumnWidth(2),
              },
              children: [
                _tableHeaderRow(),
                ..._tableRows(),
              ],
            ),
        ],
      ),
    );
  }

  TableRow _tableHeaderRow() {
    return TableRow(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white24, width: 0.2))),
      children: const [
        _headerCell('User'),
        _headerCell('Email'),
        _headerCell('Status'),
        _headerCell('Joined'),
        _headerCell('Actions'),
      ],
    );
  }

  List<TableRow> _tableRows() {
    final data = [
      ['John Doe', 'john@example.com', 'Active', '2 days ago'],
      ['Jane Smith', 'jane@example.com', 'Active', '5 days ago'],
      ['Mike Johnson', 'mike@example.com', 'Suspended', '1 week ago'],
    ];

    return data.map((user) {
      return TableRow(
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white12))),
        children: [
          _tableCell(user[0]),
          _tableCell(user[1]),
          _tableCell(
            user[2],
            color: user[2] == 'Active' ? Colors.green : Colors.orange,
          ),
          _tableCell(user[3]),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                IconButton(icon: const Icon(Icons.edit, color: Colors.blue, size: 18), onPressed: () {}),
                IconButton(icon: const Icon(Icons.delete, color: Colors.red, size: 18), onPressed: () {}),
              ],
            ),
          ),
        ],
      );
    }).toList();
  }

  List<Widget> _mobileUserCards() {
    final users = [
      ['John Doe', 'john@example.com', 'Active', '2 days ago'],
      ['Jane Smith', 'jane@example.com', 'Active', '5 days ago'],
      ['Mike Johnson', 'mike@example.com', 'Suspended', '1 week ago'],
    ];

    return users.map((u) {
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF222222),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(u[0], style: const TextStyle(color: Colors.white, fontSize: 16)),
            Text(u[1], style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 6),
            Text(
              u[2],
              style: TextStyle(
                color: u[2] == 'Active' ? Colors.green : Colors.orange,
              ),
            ),
            Text(u[3], style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 6),
            Row(
              children: [
                IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () {}),
                IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () {}),
              ],
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _tableCell(String text, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Text(text, style: TextStyle(color: color ?? Colors.white)),
    );
  }
}

class _headerCell extends StatelessWidget {
  final String text;
  const _headerCell(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Text(text, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
    );
  }
}
