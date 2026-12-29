import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/gradient_button.dart';
import 'partner_connection_controller.dart';

/// Allows the second user to enter a partner's invitation code.
class EnterInvitationCodeScreen extends ConsumerStatefulWidget {
  const EnterInvitationCodeScreen({super.key});

  @override
  ConsumerState<EnterInvitationCodeScreen> createState() =>
      _EnterInvitationCodeScreenState();
}

class _EnterInvitationCodeScreenState
    extends ConsumerState<EnterInvitationCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final invitation = await ref
        .read(partnerConnectionControllerProvider.notifier)
        .submitInvitationCode(_codeController.text);

    if (invitation != null && mounted) {
      context.pushReplacement('/partner/incoming-request');
    }
  }

  @override
  Widget build(BuildContext context) {
    final action = ref.watch(partnerConnectionControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Enter Invitation Code')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Enter the 8-character code shared by your partner.',
                      style: context.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: AppConstants.spacingLg),
                    if (action.errorMessage != null) ...[
                      Text(
                        action.errorMessage!,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                      const SizedBox(height: AppConstants.spacingMd),
                    ],
                    TextFormField(
                      controller: _codeController,
                      enabled: !action.isLoading,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Invitation Code',
                        hintText: 'ABCD-2345',
                        prefixIcon: Icon(Icons.vpn_key_outlined),
                      ),
                      validator: (value) {
                        final cleaned = (value ?? '').replaceAll(
                          RegExp(r'[^A-Za-z0-9]'),
                          '',
                        );
                        if (cleaned.length < 6) {
                          return 'Enter a valid invitation code';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppConstants.spacingLg),
                    GradientButton(
                      label: 'Verify Code',
                      isLoading: action.isLoading,
                      onPressed: action.isLoading ? null : _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
