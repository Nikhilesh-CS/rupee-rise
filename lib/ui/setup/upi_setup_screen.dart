import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rupee_rise/app/config.dart';
import 'package:rupee_rise/app/theme.dart';
import 'package:rupee_rise/model/auth_state.dart';
import 'package:rupee_rise/model/upi_link.dart';
import 'package:rupee_rise/state/app_providers.dart';
import 'package:rupee_rise/state/auth_providers.dart';
import 'package:rupee_rise/ui/common/entrance_motion.dart';
import 'package:rupee_rise/ui/common/glass_card.dart';
import 'package:rupee_rise/ui/common/hero_header.dart';
import 'package:rupee_rise/ui/common/pill_button.dart';

/// First-time device-only UPI ID setup screen shown right after Google sign-in.
/// Users can save immediately or skip and configure it later in Profile.
class UpiSetupScreen extends ConsumerStatefulWidget {
  const UpiSetupScreen({super.key, this.onFinished});

  final VoidCallback? onFinished;

  @override
  ConsumerState<UpiSetupScreen> createState() => _UpiSetupScreenState();
}

class _UpiSetupScreenState extends ConsumerState<UpiSetupScreen> {
  final _upiController = TextEditingController();
  final _nameController = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final gate = ref.read(authGateProvider);
    if (gate is AuthGateMember) {
      _nameController.text = gate.user.displayName;
    }
  }

  @override
  void dispose() {
    _upiController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final normalized = UpiLink.normalizeUpiId(_upiController.text);
    if (!UpiLink.isValidUpiId(normalized)) {
      setState(() {
        _error = 'Enter a valid UPI ID (for example: 9876543210@jio).';
      });
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    await ref
        .read(upiSettingsProvider.notifier)
        .save(upiId: normalized, accountName: _nameController.text.trim());
    if (mounted) {
      setState(() => _saving = false);
      widget.onFinished?.call();
    }
  }

  Future<void> _skip() async {
    await ref.read(upiSettingsProvider.notifier).skipSetup();
    widget.onFinished?.call();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.onyx,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HeroHeader(
              eyebrow: 'One-Time Setup',
              title: 'Add your UPI ID',
              subtitle: AppConfig.deviceOnlyNote,
              bottomPadding: 80,
            ),
            Transform.translate(
              offset: const Offset(0, -36),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: EntranceMotion(
                  child: GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DESTINATION UPI ID',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.subHeaderOnDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _upiController,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.next,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.white,
                          ),
                          decoration: _fieldDecoration(
                            hint: 'example: number@jio',
                            errorText: _error,
                          ),
                          onChanged: (_) {
                            if (_error != null) {
                              setState(() => _error = null);
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'ACCOUNT NAME (SHOWN IN UPI APP)',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.subHeaderOnDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _nameController,
                          textInputAction: TextInputAction.done,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.white,
                          ),
                          decoration: _fieldDecoration(
                            hint: 'Your savings account name',
                          ),
                          onSubmitted: (_) => _save(),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          AppConfig.deviceOnlyNote,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.cyberYellow,
                          ),
                        ),
                        const SizedBox(height: 20),
                        PillButton(
                          label: 'Save UPI ID',
                          isLoading: _saving,
                          onPressed: _save,
                        ),
                        const SizedBox(height: 12),
                        PillButton(
                          label: 'Skip for now',
                          variant: PillButtonVariant.outline,
                          onPressed: _saving ? null : _skip,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Text(
                AppConfig.privacyNote,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.subHeaderOnDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({required String hint, String? errorText}) {
    return InputDecoration(
      hintText: hint,
      errorText: errorText,
      hintStyle: const TextStyle(color: Color(0x88FFFFFF)),
      filled: true,
      fillColor: AppColors.charcoal,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.gray),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.gray),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.cyberYellow, width: 1.5),
      ),
    );
  }
}
