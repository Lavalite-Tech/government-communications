import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/welcome_message_model.dart';
import '../services/welcome_message_service.dart';

class WelcomeMessageWidget extends StatefulWidget {
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;

  const WelcomeMessageWidget({
    super.key,
    this.onTap,
    this.margin,
  });

  @override
  State<WelcomeMessageWidget> createState() => _WelcomeMessageWidgetState();
}

class _WelcomeMessageWidgetState extends State<WelcomeMessageWidget> {
  @override
  void initState() {
    super.initState();
    // Load welcome message when widget initializes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadWelcomeMessage();
    });
  }

  Future<void> _loadWelcomeMessage() async {
    final service = Provider.of<WelcomeMessageService>(context, listen: false);
    if (service.shouldShowNewMessage()) {
      await service.getPersonalizedWelcomeMessage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<WelcomeMessageService>(
      builder: (context, service, child) {
        if (service.isLoading) {
          return _buildLoadingWidget();
        }

        final message = service.currentMessage;
        if (message == null || message.isExpired) {
          return const SizedBox.shrink();
        }

        return _buildMessageWidget(context, message, service);
      },
    );
  }

  Widget _buildLoadingWidget() {
    return Container(
      margin: widget.margin ?? const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(right: 12),
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Loading your personalized message...',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageWidget(
    BuildContext context, 
    WelcomeMessage message, 
    WelcomeMessageService service,
  ) {
    // Track that user saw this message
    service.trackMessageInteraction(message.id);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: Container(
        key: ValueKey(message.id),
        margin: widget.margin ?? const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap ?? () {
              // Refresh message on tap
              service.getPersonalizedWelcomeMessage();
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: _getMessageGradient(context, message.type),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _buildMessageIcon(message.type),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message.message,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        _buildMessageSubtitle(context, message.type),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.refresh_rounded,
                    color: Colors.white.withOpacity(0.7),
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageIcon(String type) {
    IconData icon;
    switch (type) {
      case WelcomeMessageService.TYPE_TIME_BASED:
        final hour = DateTime.now().hour;
        if (hour < 12) {
          icon = Icons.wb_sunny_rounded;
        } else if (hour < 17) {
          icon = Icons.light_mode_rounded;
        } else if (hour < 21) {
          icon = Icons.nightlight_round;
        } else {
          icon = Icons.nightlight_round;
        }
        break;
      case WelcomeMessageService.TYPE_TRENDING:
        icon = Icons.trending_up_rounded;
        break;
      case WelcomeMessageService.TYPE_USER_ACTIVITY:
        icon = Icons.analytics_rounded;
        break;
      case WelcomeMessageService.TYPE_SOCIAL:
        icon = Icons.people_alt_rounded;
        break;
      case WelcomeMessageService.TYPE_APP_STATS:
        icon = Icons.insights_rounded;
        break;
      default:
        icon = Icons.emoji_emotions_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    );
  }

  Widget _buildMessageSubtitle(BuildContext context, String type) {
    String subtitle;
    switch (type) {
      case WelcomeMessageService.TYPE_TIME_BASED:
        subtitle = 'Based on your time';
        break;
      case WelcomeMessageService.TYPE_TRENDING:
        subtitle = 'Trending now';
        break;
      case WelcomeMessageService.TYPE_USER_ACTIVITY:
        subtitle = 'Your activity';
        break;
      case WelcomeMessageService.TYPE_SOCIAL:
        subtitle = 'Social update';
        break;
      case WelcomeMessageService.TYPE_APP_STATS:
        subtitle = 'App insights';
        break;
      default:
        subtitle = 'Personalized for you';
    }

    return Text(
      subtitle,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: Colors.white.withOpacity(0.8),
      ),
    );
  }

  LinearGradient _getMessageGradient(BuildContext context, String type) {
    switch (type) {
      case WelcomeMessageService.TYPE_TIME_BASED:
        final hour = DateTime.now().hour;
        if (hour < 12) {
          // Morning gradient
          return LinearGradient(
            colors: [
              Colors.orange.shade400,
              Colors.orange.shade600,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );
        } else if (hour < 17) {
          // Afternoon gradient
          return LinearGradient(
            colors: [
              Colors.blue.shade400,
              Colors.purple.shade500,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );
        } else {
          // Evening/Night gradient
          return LinearGradient(
            colors: [
              Colors.purple.shade600,
              Colors.blue.shade800,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          );
        }
      case WelcomeMessageService.TYPE_TRENDING:
        return LinearGradient(
          colors: [
            Colors.red.shade400,
            Colors.orange.shade500,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case WelcomeMessageService.TYPE_USER_ACTIVITY:
        return LinearGradient(
          colors: [
            Colors.green.shade500,
            Colors.teal.shade600,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case WelcomeMessageService.TYPE_SOCIAL:
        return LinearGradient(
          colors: [
            Colors.purple.shade500,
            Colors.pink.shade500,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      default:
        return LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary,
            Theme.of(context).colorScheme.primary.withOpacity(0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
    }
  }
}