// widgets/verification_badge.dart
import 'package:flutter/material.dart';

class VerificationBadge extends StatelessWidget {
  final double size;
  final String badgeType;

  const VerificationBadge({
    Key? key,
    this.size = 16,
    this.badgeType = 'blue',
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.verified,
      size: size,
      color: _getBadgeColor(),
    );
  }

  Color _getBadgeColor() {
    switch (badgeType) {
      case 'gold':
        return Colors.amber.shade600;
      case 'official':
        return Colors.grey.shade700;
      default:
        return Colors.blue.shade600;
    }
  }
}

// Usage in your widgets:
// VerificationBadge(size: 18, badgeType: user.verificationBadgeType ?? 'blue')