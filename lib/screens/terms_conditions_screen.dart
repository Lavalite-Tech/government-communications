import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class TermsAndConditionsScreen extends StatelessWidget {
  const TermsAndConditionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms & Conditions'),
        elevation: 0,
        backgroundColor: theme.colorScheme.surface,
        foregroundColor: theme.colorScheme.onSurface,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF0A0A0A),
                    Color(0xFF1A1A2E),
                  ],
                )
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFF8FAFC),
                    Color(0xFFE2E8F0),
                  ],
                ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: theme.colorScheme.primary.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.description_outlined,
                          color: theme.colorScheme.primary,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Terms & Conditions',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Last Updated: November 2024',
                      style: TextStyle(
                        fontSize: 14,
                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Introduction
              _buildSection(
                theme,
                'Introduction',
                'Welcome to Mash Chat! By creating an account and using our services, you agree to be bound by these Terms and Conditions. Please read them carefully before proceeding.',
              ),

              _buildSection(
                theme,
                '1. Acceptance of Terms',
                'By accessing or using Mash Chat, you acknowledge that you have read, understood, and agree to be bound by these Terms and Conditions and our Privacy Policy. If you do not agree, please do not use our services.',
              ),

              _buildSection(
                theme,
                '2. Age Requirements',
                'Mash Chat is rated for users aged 13 and above. By creating an account, you confirm that you are at least 13 years old. Users under 18 should have parental or guardian consent to use this service.',
              ),

              _buildSection(
                theme,
                '3. User Accounts',
                'You are responsible for:\n\n'
                '• Maintaining the confidentiality of your account credentials\n'
                '• All activities that occur under your account\n'
                '• Providing accurate and current information during registration\n'
                '• Notifying us immediately of any unauthorized access\n\n'
                'We reserve the right to suspend or terminate accounts that violate these terms.',
              ),

              _buildSection(
                theme,
                '4. Acceptable Use Policy',
                'You agree NOT to:\n\n'
                '• Post content that is illegal, harmful, threatening, abusive, harassing, defamatory, or otherwise objectionable\n'
                '• Engage in cyberbullying, harassment, or hate speech\n'
                '• Share explicit, violent, or age-inappropriate content\n'
                '• Impersonate others or misrepresent your identity\n'
                '• Spam, scam, or engage in fraudulent activities\n'
                '• Violate intellectual property rights\n'
                '• Attempt to hack, disrupt, or compromise the platform\n'
                '• Use bots or automated systems without authorization',
              ),

              _buildSection(
                theme,
                '5. Content Ownership and Rights',
                'You retain ownership of content you post on Mash Chat. However, by posting content, you grant us a worldwide, non-exclusive, royalty-free license to use, display, reproduce, and distribute your content on our platform.\n\n'
                'You represent that you have all necessary rights to the content you post and that it does not violate any third-party rights.',
              ),

              _buildSection(
                theme,
                '6. Content Moderation',
                'We reserve the right to:\n\n'
                '• Review, monitor, and moderate user-generated content\n'
                '• Remove content that violates these terms\n'
                '• Suspend or terminate accounts for violations\n'
                '• Report illegal activities to appropriate authorities\n\n'
                'While we strive to maintain a safe environment, we are not responsible for all user-generated content.',
              ),

              _buildSection(
                theme,
                '7. Privacy and Data Protection',
                'Your privacy is important to us. We collect, use, and protect your personal information as described in our Privacy Policy. By using Mash Chat, you consent to our data practices.\n\n'
                'Key points:\n'
                '• We collect registration information and usage data\n'
                '• We use data to provide and improve services\n'
                '• We implement security measures to protect your data\n'
                '• We do not sell your personal information to third parties',
              ),

              _buildSection(
                theme,
                '8. Intellectual Property',
                'All content, features, and functionality of Mash Chat (including design, logos, graphics, and software) are owned by us and protected by copyright, trademark, and other intellectual property laws.\n\n'
                'You may not reproduce, modify, or distribute our proprietary content without explicit permission.',
              ),

              _buildSection(
                theme,
                '9. Third-Party Links and Services',
                'Mash Chat may contain links to third-party websites or services. We are not responsible for the content, privacy practices, or terms of these external sites. Use them at your own discretion.',
              ),

              _buildSection(
                theme,
                '10. Disclaimers and Limitations of Liability',
                'Mash Chat is provided "as is" without warranties of any kind. We do not guarantee:\n\n'
                '• Uninterrupted or error-free service\n'
                '• Complete security or data protection\n'
                '• Accuracy of user-generated content\n\n'
                'To the fullest extent permitted by law, we are not liable for any indirect, incidental, or consequential damages arising from your use of the service.',
              ),

              _buildSection(
                theme,
                '11. Termination',
                'We reserve the right to suspend or terminate your account at any time for:\n\n'
                '• Violation of these Terms and Conditions\n'
                '• Fraudulent or illegal activity\n'
                '• At our sole discretion to protect the platform\n\n'
                'You may also delete your account at any time through the app settings.',
              ),

              _buildSection(
                theme,
                '12. Changes to Terms',
                'We may update these Terms and Conditions from time to time. We will notify users of significant changes via the app or email. Continued use after changes constitutes acceptance of the new terms.',
              ),

              _buildSection(
                theme,
                '13. Governing Law',
                'These Terms and Conditions are governed by the laws of South Africa. Any disputes shall be resolved in the courts of South Africa.',
              ),

              _buildSection(
                theme,
                '14. Reporting Violations',
                'If you encounter content or behavior that violates these terms, please report it through:\n\n'
                '• The in-app report feature\n'
                '• Email: support@lavalite.co.za\n\n'
                'We take all reports seriously and will investigate promptly.',
              ),

              const SizedBox(height: 24),

              // Contact Information
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: theme.colorScheme.onSurface.withOpacity(0.1),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.contact_support_outlined,
                          color: theme.colorScheme.primary,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Contact Us',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'If you have any questions about these Terms and Conditions, please contact us:',
                      style: TextStyle(
                        fontSize: 14,
                        color: theme.colorScheme.onSurface.withOpacity(0.8),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildContactItem(
                      theme,
                      Icons.email_outlined,
                      'Email',
                      'support@lavalite.co.za',
                      'mailto:support@lavalite.co.za',
                    ),
                    const SizedBox(height: 12),
                    _buildContactItem(
                      theme,
                      Icons.email_outlined,
                      'Legal Inquiries',
                      'support@lavalite.co.za',
                      'mailto:support@lavalite.co.za',
                    ),
                    const SizedBox(height: 12),
                    _buildContactItem(
                      theme,
                      Icons.language_outlined,
                      'Website',
                      'www.lavalite.co.za',
                      'https://www.lavalite.co.za',
                    ),
                    const SizedBox(height: 12),
                    _buildContactItem(
                      theme,
                      Icons.phone_outlined,
                      'Phone',
                      '+27 (0) 79 981 9576',
                      'tel:+27799819576',
                    ),
                    const SizedBox(height: 12),
                    _buildContactItem(
                      theme,
                      Icons.location_on_outlined,
                      'Address',
                      'Mbombela, Mpumalanga, South Africa',
                      null,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Acceptance Statement
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: theme.colorScheme.primary.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      color: theme.colorScheme.primary,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'By using Mash Chat, you acknowledge that you have read and understood these Terms and Conditions and agree to be bound by them.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: theme.colorScheme.onSurface.withOpacity(0.8),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(ThemeData theme, String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: TextStyle(
              fontSize: 14,
              color: theme.colorScheme.onSurface.withOpacity(0.8),
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactItem(
    ThemeData theme,
    IconData icon,
    String label,
    String value,
    String? url,
  ) {
    return InkWell(
      onTap: url != null ? () => _launchUrl(url) : null,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: theme.colorScheme.primary.withOpacity(0.8),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 14,
                      color: url != null
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurface.withOpacity(0.9),
                      fontWeight: FontWeight.w500,
                      decoration: url != null ? TextDecoration.underline : null,
                    ),
                  ),
                ],
              ),
            ),
            if (url != null)
              Icon(
                Icons.arrow_forward_ios,
                size: 14,
                color: theme.colorScheme.onSurface.withOpacity(0.4),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _launchUrl(String urlString) async {
    final url = Uri.parse(urlString);
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }
}