import 'package:flutter/material.dart';

import '../../features/session/session_state.dart';
import 'design_tokens.dart';

/// Floating status pill showing connection state and participant count.
class ConnectionStatusBar extends StatelessWidget {
  final SessionState session;

  const ConnectionStatusBar({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final (color, text) = _statusInfo;
    final onlineCount = session.devices.where((d) => d.isOnline).length;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.spacingLG,
        vertical: AppDimens.spacingSM,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppDimens.radiusFull),
        boxShadow: const [AppDimens.cardShadow],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppDimens.spacingSM),
          Text(
            text,
            style: AppTypography.caption.copyWith(color: AppColors.textPrimary),
          ),
          if (onlineCount > 0) ...[
            const SizedBox(width: AppDimens.spacingSM),
            Text(
              '· $onlineCount人在线',
              style: AppTypography.caption,
            ),
          ],
        ],
      ),
    );
  }

  (Color, String) get _statusInfo {
    switch (session.phase) {
      case SessionPhase.active:
        return (AppColors.connected, session.connectedHostName ?? '已连接');
      case SessionPhase.connecting:
      case SessionPhase.helloSent:
      case SessionPhase.syncing:
        return (AppColors.connecting, '连接中...');
      case SessionPhase.reconnecting:
        return (AppColors.warning, '重连中...');
      default:
        return (AppColors.disconnected, '未连接');
    }
  }
}
