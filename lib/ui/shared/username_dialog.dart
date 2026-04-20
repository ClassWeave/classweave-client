import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design_tokens.dart';

/// Username entry screen shown on first launch.
class UsernameScreen extends StatefulWidget {
  final void Function(String username) onSubmit;

  const UsernameScreen({super.key, required this.onSubmit});

  @override
  State<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends State<UsernameScreen> {
  final _controller = TextEditingController();
  bool _canSubmit = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      setState(() => _canSubmit = _controller.text.trim().isNotEmpty);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: AppGradients.darkBackground),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimens.spacingXXL),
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

                  const Spacer(),

                  // Logo
                  Image.asset(
                    AppAssets.logo,
                    width: AppAssets.logoSize,
                    height: AppAssets.logoSize,
                  ),
                  const SizedBox(height: AppDimens.spacingXXL),

                  // Title
                  Text(
                    '欢迎加入 ClassWeave',
                    style: AppTypography.displayMedium.copyWith(
                      color: AppColors.textOnDark,
                    ),
                  ),
                  const SizedBox(height: AppDimens.spacingSM),
                  Text(
                    '请输入你的名字',
                    style: AppTypography.bodyLarge.copyWith(
                      color: AppColors.textOnDark.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: AppDimens.spacingXXL),

                  // Name input
                  TextField(
                    controller: _controller,
                    textAlign: TextAlign.center,
                    style: AppTypography.titleMedium.copyWith(
                      color: AppColors.textOnDark,
                    ),
                    decoration: InputDecoration(
                      hintText: '你的名字',
                      hintStyle: TextStyle(
                        color: AppColors.textOnDark.withValues(alpha: 0.4),
                      ),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(
                          color: AppColors.textOnDark.withValues(alpha: 0.3),
                        ),
                      ),
                      focusedBorder: const UnderlineInputBorder(
                        borderSide: BorderSide(color: AppColors.textOnDark),
                      ),
                    ),
                    cursorColor: AppColors.textOnDark,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: _canSubmit ? (_) => _submit() : null,
                  ),
                  const SizedBox(height: AppDimens.spacingXL),

                  // Submit button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _canSubmit ? _submit : null,
                      child: const Text(
                        '开始',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),

                  const Spacer(),

                  // Bottom branding
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppDimens.spacingLG),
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
      ),
    );
  }

  void _submit() {
    widget.onSubmit(_controller.text.trim());
  }
}
