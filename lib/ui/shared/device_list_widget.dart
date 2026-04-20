import 'package:flutter/material.dart';

import '../../core/models/device_info.dart';
import 'design_tokens.dart';

/// Sidebar device list for tablet layout.
class DeviceListWidget extends StatelessWidget {
  final List<DeviceInfo> devices;

  const DeviceListWidget({super.key, required this.devices});

  @override
  Widget build(BuildContext context) {
    if (devices.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppDimens.spacingLG),
        child: Text(
          '暂无其他设备',
          style: AppTypography.caption,
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: devices.length,
      separatorBuilder: (context, index) => const SizedBox(height: AppDimens.spacingXS),
      itemBuilder: (_, index) {
        final device = devices[index];
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.spacingMD,
            vertical: AppDimens.spacingXS,
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: device.isOnline ? AppColors.connected : AppColors.disconnected,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppDimens.spacingSM),
              Expanded(
                child: Text(
                  device.username.isNotEmpty ? device.username : device.deviceId,
                  style: AppTypography.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
