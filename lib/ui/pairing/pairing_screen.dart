import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/session/session_provider.dart';
import '../../features/session/session_state.dart';
import '../../transport/transport_interface.dart';
import '../shared/design_tokens.dart';
import 'radar_painter.dart';

/// Pairing screen with radar animation for discovering hosts.
class PairingScreen extends ConsumerStatefulWidget {
  const PairingScreen({super.key});

  @override
  ConsumerState<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends ConsumerState<PairingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _radarController;
  late final AnimationController _dotBlinkController;
  final List<double> _ringOffsets = [0.0, 0.33, 0.66];
  final _discoveredPeers = <DiscoveredPeer>[];
  StreamSubscription? _peerSub;

  @override
  void initState() {
    super.initState();
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
    _radarController.addListener(() => setState(() {}));

    _dotBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _dotBlinkController.addListener(() => setState(() {}));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startDiscovery();
    });
  }

  void _startDiscovery() {
    final session = ref.read(sessionProvider.notifier);
    session.startDiscovery();

    _peerSub?.cancel();
    _peerSub = session.transport.discoveredPeers.listen((peer) {
      if (!_discoveredPeers.any((p) => p.peerId == peer.peerId)) {
        setState(() => _discoveredPeers.add(peer));
      }
    });
  }

  @override
  void dispose() {
    _radarController.dispose();
    _dotBlinkController.dispose();
    _peerSub?.cancel();
    super.dispose();
  }

  List<double> get _ringProgress {
    final t = _radarController.value;
    return _ringOffsets.map((offset) {
      return ((t + offset) % 1.0);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final sessionState = ref.watch(sessionProvider);
    final size = MediaQuery.of(context).size;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: AppGradients.darkBackground),
          child: SafeArea(
            child: Column(
              children: [
                // Top title
                Padding(
                  padding: const EdgeInsets.only(top: AppDimens.spacingLG),
                  child: Text(
                    'ClassWeave',
                    style: AppTypography.displayLarge.copyWith(
                      color: AppColors.textOnDark,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),

                // Radar area
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: size.width * 0.7,
                      height: size.width * 0.7,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: RadarPainter(
                                ringProgress: _ringProgress,
                              ),
                            ),
                          ),
                          ..._buildDecorationDots(size.width * 0.35),
                          Image.asset(
                            AppAssets.logo,
                            width: AppAssets.logoSize,
                            height: AppAssets.logoSize,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Username display + edit
                Padding(
                  padding: const EdgeInsets.only(bottom: AppDimens.spacingMD),
                  child: _buildUsernameRow(),
                ),

                // Status text
                Padding(
                  padding: const EdgeInsets.only(bottom: AppDimens.spacingSM),
                  child: _buildStatusText(sessionState),
                ),

                // Discovered hosts list
                if (_discoveredPeers.isNotEmpty)
                  _buildPeerList(sessionState),

                // Bottom branding
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: AppDimens.spacingLG,
                    top: AppDimens.spacingSM,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'MEM《移动互联网前沿技术》小组项目',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.textOnDark.withValues(alpha: 0.35),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'v1.0.0',
                        style: AppTypography.caption.copyWith(
                          color: AppColors.textOnDark.withValues(alpha: 0.25),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusText(SessionState sessionState) {
    String text;
    switch (sessionState.phase) {
      case SessionPhase.discovering:
        text = '正在搜索课堂...';
      case SessionPhase.connecting:
        text = '正在连接...';
      case SessionPhase.helloSent:
        text = '正在加入...';
      case SessionPhase.reconnecting:
        text = '正在重连...';
      default:
        text = '正在搜索课堂...';
    }

    return Text(
      text,
      style: AppTypography.bodyLarge.copyWith(color: AppColors.textOnDark.withValues(alpha: 0.7)),
    );
  }

  Widget _buildPeerList(SessionState sessionState) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.spacingLG,
        0,
        AppDimens.spacingLG,
        AppDimens.spacingXXL,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: _discoveredPeers.map((peer) {
          final isConnecting = sessionState.phase == SessionPhase.connecting;
          return Padding(
            padding: const EdgeInsets.only(bottom: AppDimens.spacingSM),
            child: _PeerCard(
              peer: peer,
              isConnecting: isConnecting,
              onTap: () => _connectToPeer(peer),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildUsernameRow() {
    final username = ref.watch(sessionProvider.notifier).username;
    return GestureDetector(
      onTap: _showEditNameDialog,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimens.spacingLG,
          vertical: AppDimens.spacingSM,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppDimens.radiusFull),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person, size: 16,
                color: AppColors.textOnDark.withValues(alpha: 0.7)),
            const SizedBox(width: AppDimens.spacingSM),
            Text(
              username,
              style: AppTypography.label.copyWith(color: AppColors.textOnDark),
            ),
            const SizedBox(width: AppDimens.spacingSM),
            Icon(Icons.edit, size: 14,
                color: AppColors.textOnDark.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }

  void _showEditNameDialog() {
    final sessionNotifier = ref.read(sessionProvider.notifier);
    final controller = TextEditingController(text: sessionNotifier.username);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('修改名字'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '输入新名字'),
          textInputAction: TextInputAction.done,
          onSubmitted: (value) {
            final name = value.trim();
            if (name.isNotEmpty) {
              sessionNotifier.setUsername(name);
            }
            Navigator.of(ctx).pop();
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                sessionNotifier.setUsername(name);
              }
              Navigator.of(ctx).pop();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  void _connectToPeer(DiscoveredPeer peer) {
    ref.read(sessionProvider.notifier).connectToPeer(
          peer.peerId,
          roomName: peer.discoveryInfo?['roomName'] ?? peer.displayName,
        );
  }

  List<Widget> _buildDecorationDots(double radius) {
    final baseColors = [AppColors.pink, AppColors.mint, AppColors.amber];
    final offsets = [
      Offset(-radius * 0.6, -radius * 0.5),
      Offset(radius * 0.7, -radius * 0.3),
      Offset(-radius * 0.3, radius * 0.6),
      Offset(radius * 0.5, radius * 0.55),
      Offset(-radius * 0.75, radius * 0.15),
      Offset(radius * 0.2, -radius * 0.7),
    ];
    final sizes = [8.0, 6.0, 10.0, 5.0, 7.0, 6.0];
    final phaseOffsets = [0.0, 0.3, 0.6, 0.15, 0.45, 0.75];

    return List.generate(offsets.length, (i) {
      final phase = ((_dotBlinkController.value + phaseOffsets[i]) % 1.0);
      final glow = 0.15 + 0.55 * math.sin(phase * math.pi);
      final color = baseColors[i % baseColors.length];

      return Positioned(
        left: radius + offsets[i].dx - sizes[i] / 2,
        top: radius + offsets[i].dy - sizes[i] / 2,
        child: Container(
          width: sizes[i],
          height: sizes[i],
          decoration: BoxDecoration(
            color: color.withValues(alpha: glow),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: glow * 0.5),
                blurRadius: sizes[i] * 1.5,
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _PeerCard extends StatelessWidget {
  final DiscoveredPeer peer;
  final bool isConnecting;
  final VoidCallback onTap;

  const _PeerCard({
    required this.peer,
    required this.isConnecting,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppDimens.radiusCard),
      child: InkWell(
        onTap: isConnecting ? null : onTap,
        borderRadius: BorderRadius.circular(AppDimens.radiusCard),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimens.spacingXL,
            vertical: AppDimens.spacingLG,
          ),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: AppColors.connected,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppDimens.spacingMD),
              Expanded(
                child: Text(
                  peer.discoveryInfo?['roomName'] ?? peer.displayName,
                  style: AppTypography.titleMedium,
                ),
              ),
              if (isConnecting)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.spacingLG,
                    vertical: AppDimens.spacingSM,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppGradients.primaryButton,
                    borderRadius: BorderRadius.circular(AppDimens.radiusFull),
                  ),
                  child: Text(
                    '加入',
                    style: AppTypography.label.copyWith(color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
