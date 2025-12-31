import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Settings & Configuration',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),

          const SizedBox(height: 30),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    _settingsSection('General Settings', [
                      _settingItem('App Name', 'Social Media App'),
                      _settingItem('Version', 'v2.1.0'),
                      _settingItem('Environment', 'Production'),
                      _settingItem('Maintenance Mode', 'Enabled',
                          isToggle: true),
                    ]),
                    const SizedBox(height: 20),
                    _settingsSection('Security', [
                      _settingItem('Two-Factor Auth', 'Enabled', isToggle: true),
                      _settingItem('Password Policy', 'Strong'),
                      _settingItem('Session Timeout', '30 minutes'),
                      _settingItem('IP Whitelist', 'Configure'),
                    ]),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: [
                    _settingsSection('Notifications', [
                      _settingItem('Email Notifications', 'Enabled', isToggle: true),
                      _settingItem('Push Notifications', 'Enabled', isToggle: true),
                      _settingItem('SMS Alerts', 'Disabled', isToggle: true),
                      _settingItem('Report Alerts', 'Enabled', isToggle: true),
                    ]),
                    const SizedBox(height: 20),
                    _settingsSection('Data Management', [
                      _settingItem('Backup Frequency', 'Daily'),
                      _settingItem('Data Retention', '90 days'),
                      _settingItem('Storage Used', '45.2 GB / 100 GB'),
                      _settingItem('Last Backup', '2 hours ago'),
                    ]),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 30),

          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.backup),
                  label: const Text('Backup Now'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2196F3),
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.download),
                  label: const Text('Export Data'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4CAF50),
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.clear_all),
                  label: const Text('Clear Cache'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF9800),
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _settingsSection(String title, List<Widget> items) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 20),
          ...items,
        ],
      ),
    );
  }

  Widget _settingItem(String label, String value, {bool isToggle = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
          isToggle
              ? Switch(
                  value: value == 'Enabled',
                  onChanged: (v) {},
                  activeColor: const Color(0xFFE91E63),
                )
              : Text(value,
                  style:
                      const TextStyle(color: Colors.white, fontSize: 14)),
        ],
      ),
    );
  }
}
