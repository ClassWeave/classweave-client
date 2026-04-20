import 'package:flutter/material.dart';

import '../../features/deck/danmaku_provider.dart';
import 'design_tokens.dart';

/// Scrollable message list displaying danmaku items as chat messages.
class MessageList extends StatefulWidget {
  final List<DanmakuItem> items;

  const MessageList({super.key, required this.items});

  @override
  State<MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<MessageList> {
  final _scrollController = ScrollController();

  @override
  void didUpdateWidget(MessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.items.length > oldWidget.items.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return Center(
        child: Text(
          '暂无消息',
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.textSecondary.withValues(alpha: 0.5),
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.spacingLG,
        vertical: AppDimens.spacingSM,
      ),
      itemCount: widget.items.length,
      itemBuilder: (context, index) {
        final item = widget.items[index];
        return _MessageBubble(item: item);
      },
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final DanmakuItem item;

  const _MessageBubble({required this.item});

  @override
  Widget build(BuildContext context) {
    final name = item.senderName ?? '匿名';
    final time = _formatTime(item.createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimens.spacingSM),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: _avatarColor(name),
              borderRadius: BorderRadius.circular(AppDimens.radiusSmall),
            ),
            alignment: Alignment.center,
            child: Text(
              name.isNotEmpty ? name[0] : '?',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: AppDimens.spacingSM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      name,
                      style: AppTypography.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: AppDimens.spacingSM),
                    Text(
                      time,
                      style: AppTypography.caption.copyWith(
                        fontSize: 10,
                        color: AppColors.textSecondary.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(item.text, style: AppTypography.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Color _avatarColor(String name) {
    const colors = [
      AppColors.primary,
      AppColors.pink,
      AppColors.amber,
      AppColors.mint,
      AppColors.coral,
    ];
    return colors[name.hashCode.abs() % colors.length];
  }
}
