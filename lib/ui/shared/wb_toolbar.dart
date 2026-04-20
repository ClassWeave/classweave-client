import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/whiteboard/wb_tool_state.dart';
import 'design_tokens.dart';

/// Floating pill-shaped whiteboard toolbar.
class WbToolbar extends ConsumerWidget {
  final VoidCallback? onClear;

  const WbToolbar({super.key, this.onClear});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toolConfig = ref.watch(wbToolProvider);
    final toolNotifier = ref.read(wbToolProvider.notifier);

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppDimens.radiusFull),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.spacingLG,
            vertical: AppDimens.spacingSM,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(AppDimens.radiusFull),
            boxShadow: const [AppDimens.cardShadow],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ToolButton(
                icon: Icons.edit,
                isActive: toolConfig.tool == WbTool.pen,
                onTap: () => toolNotifier.setTool(WbTool.pen),
              ),
              _ToolButton(
                icon: Icons.text_fields,
                isActive: toolConfig.tool == WbTool.text,
                onTap: () => toolNotifier.setTool(WbTool.text),
              ),
              _ToolButton(
                icon: Icons.sticky_note_2_outlined,
                isActive: toolConfig.tool == WbTool.note,
                onTap: () => toolNotifier.setTool(WbTool.note),
              ),
              _ToolButton(
                icon: Icons.crop_square,
                isActive: toolConfig.tool == WbTool.shape,
                onTap: () => toolNotifier.setTool(WbTool.shape),
              ),
              _ToolButton(
                icon: Icons.cleaning_services_outlined,
                isActive: toolConfig.tool == WbTool.eraser,
                onTap: () => toolNotifier.setTool(WbTool.eraser),
              ),

              const SizedBox(width: AppDimens.spacingSM),
              Container(
                width: 1,
                height: 24,
                color: AppColors.textSecondary.withValues(alpha: 0.2),
              ),
              const SizedBox(width: AppDimens.spacingSM),

              // Color picker (simplified)
              _ColorDot(
                color: toolConfig.color,
                onTap: () => _showColorPicker(context, toolNotifier),
              ),

              const SizedBox(width: AppDimens.spacingSM),

              // Stroke width indicator
              GestureDetector(
                onTap: () => _cycleStrokeWidth(toolNotifier, toolConfig.strokeWidth),
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  child: Container(
                    width: toolConfig.strokeWidth.clamp(2, 8),
                    height: toolConfig.strokeWidth.clamp(2, 8),
                    decoration: BoxDecoration(
                      color: AppColors.textPrimary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),

              if (onClear != null) ...[
                const SizedBox(width: AppDimens.spacingSM),
                Container(
                  width: 1,
                  height: 24,
                  color: AppColors.textSecondary.withValues(alpha: 0.2),
                ),
                const SizedBox(width: AppDimens.spacingSM),
                _ToolButton(
                  icon: Icons.delete_outline,
                  isActive: false,
                  onTap: onClear,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showColorPicker(BuildContext context, WbToolNotifier notifier) {
    final colors = [
      Colors.black,
      const Color(0xFFEF4444),
      const Color(0xFF3B82F6),
      const Color(0xFF10B981),
      const Color(0xFFF59E0B),
      const Color(0xFF8B5CF6),
    ];

    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(AppDimens.spacingXL),
        child: Wrap(
          spacing: AppDimens.spacingMD,
          children: colors.map((c) => GestureDetector(
            onTap: () {
              notifier.setColor(c);
              Navigator.pop(context);
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey.shade300),
              ),
            ),
          )).toList(),
        ),
      ),
    );
  }

  void _cycleStrokeWidth(WbToolNotifier notifier, double current) {
    final widths = [2.0, 4.0, 6.0, 8.0];
    final idx = widths.indexOf(current);
    final next = widths[(idx + 1) % widths.length];
    notifier.setStrokeWidth(next);
  }
}

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final VoidCallback? onTap;

  const _ToolButton({
    required this.icon,
    required this.isActive,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primaryBg : Colors.transparent,
          borderRadius: BorderRadius.circular(AppDimens.radiusSmall),
        ),
        child: Icon(
          icon,
          size: 20,
          color: isActive ? AppColors.primary : AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  final Color color;
  final VoidCallback onTap;

  const _ColorDot({required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.grey.shade300, width: 1.5),
        ),
      ),
    );
  }
}
