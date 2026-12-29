import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../authentication/presentation/auth_controller.dart';
import '../../partner_connection/presentation/partner_connection_controller.dart';
import '../domain/location_models.dart';
import 'location_controller.dart';

/// Consent-based Camera Assistance:
/// - Requires explicit per-session approval from the receiving partner.
/// - Camera only activates when the receiving partner opens this visible screen and taps Accept.
class CameraAssistanceScreen extends ConsumerStatefulWidget {
  const CameraAssistanceScreen({super.key});

  @override
  ConsumerState<CameraAssistanceScreen> createState() =>
      _CameraAssistanceScreenState();
}

class _CameraAssistanceScreenState
    extends ConsumerState<CameraAssistanceScreen> {
  CameraController? _cameraController;
  String? _activeCameraSessionId;
  bool _initializingCamera = false;

  Future<void> _startVisibleCamera(String sessionId) async {
    if (_initializingCamera || _activeCameraSessionId == sessionId) return;
    setState(() => _initializingCamera = true);
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          context.showSnackBar('No camera available on this device.', isError: true);
        }
        return;
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _activeCameraSessionId = sessionId;
      });
      await ref
          .read(locationRepositoryProvider)
          .markCameraSessionActive(sessionId);
    } catch (_) {
      if (mounted) {
        context.showSnackBar('Could not start camera preview.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _initializingCamera = false);
    }
  }

  Future<void> _stopVisibleCamera(String? sessionId) async {
    await _cameraController?.dispose();
    if (mounted) {
      setState(() {
        _cameraController = null;
        _activeCameraSessionId = null;
      });
    }
    if (sessionId != null) {
      await ref.read(locationRepositoryProvider).endCameraSession(sessionId);
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final couple = ref.watch(coupleConnectionProvider).valueOrNull;
    final partner = ref.watch(partnerProfileProvider).valueOrNull;
    final sessions =
        ref.watch(coupleCameraSessionsProvider).valueOrNull ?? const [];

    final pendingForMe = sessions
        .where((s) => s.isPendingApproval && s.targetUserId == uid)
        .cast<CameraSession?>()
        .firstWhere((_) => true, orElse: () => null);

    final activeForMe = sessions
        .where((s) => s.isApprovedOrActive && s.targetUserId == uid)
        .cast<CameraSession?>()
        .firstWhere((_) => true, orElse: () => null);

    final outgoingActive = sessions
        .where(
          (s) =>
              (s.isPendingApproval || s.isApprovedOrActive) &&
              s.requesterId == uid,
        )
        .cast<CameraSession?>()
        .firstWhere((_) => true, orElse: () => null);

    return Scaffold(
      appBar: AppBar(title: const Text('Camera Assistance')),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingMd),
        children: [
          AppCard(
            child: Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  color: AppColors.secondaryDark,
                ),
                const SizedBox(width: AppConstants.spacingMd),
                Expanded(
                  child: Text(
                    'Explicit Per-Session Consent: Camera Assistance never activates silently. Every session requires explicit acceptance and stays visible on screen.',
                    style: context.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingMd),
          if (pendingForMe != null) ...[
            AppCard(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.16),
                  AppColors.accent.withValues(alpha: 0.14),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Incoming Camera Assistance Request',
                    style: context.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${partner?.displayName ?? "Your partner"} is requesting a visible Camera Assistance session.',
                    style: context.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppConstants.spacingMd),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            await ref
                                .read(locationRepositoryProvider)
                                .respondToCameraSession(
                                  sessionId: pendingForMe.id,
                                  accept: true,
                                );
                            await _startVisibleCamera(pendingForMe.id);
                          },
                          child: const Text('Accept'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => ref
                              .read(locationRepositoryProvider)
                              .respondToCameraSession(
                                sessionId: pendingForMe.id,
                                accept: false,
                              ),
                          child: const Text('Decline'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppConstants.spacingMd),
          ],
          if (_cameraController != null &&
              _cameraController!.value.isInitialized) ...[
            Container(
              padding: const EdgeInsets.all(AppConstants.spacingSm),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppConstants.radiusSm),
              ),
              child: const Text(
                '● VISIBLE CAMERA SESSION ACTIVE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            AspectRatio(
              aspectRatio: _cameraController!.value.aspectRatio,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppConstants.radiusMd),
                child: CameraPreview(_cameraController!),
              ),
            ),
            const SizedBox(height: AppConstants.spacingMd),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () =>
                  _stopVisibleCamera(activeForMe?.id ?? _activeCameraSessionId),
              icon: const Icon(Icons.stop_rounded),
              label: const Text('End Camera Session'),
            ),
          ] else if (activeForMe != null) ...[
            GradientButton(
              label: 'Open Visible Camera Preview',
              isLoading: _initializingCamera,
              onPressed: () => _startVisibleCamera(activeForMe.id),
            ),
            const SizedBox(height: AppConstants.spacingSm),
            OutlinedButton(
              onPressed: () => _stopVisibleCamera(activeForMe.id),
              child: const Text('End Session'),
            ),
          ] else if (outgoingActive != null) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Session Status: ${outgoingActive.status.toUpperCase()}',
                    style: context.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    outgoingActive.isPendingApproval
                        ? 'Waiting for ${partner?.displayName ?? "your partner"} to explicitly accept on their phone.'
                        : 'Session accepted and visible on your partner’s screen.',
                    style: context.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppConstants.spacingMd),
                  OutlinedButton(
                    onPressed: () => ref
                        .read(locationRepositoryProvider)
                        .endCameraSession(outgoingActive.id),
                    child: const Text('End Request'),
                  ),
                ],
              ),
            ),
          ] else if (partner != null && couple != null && uid != null) ...[
            GradientButton(
              label: 'Request Camera Assistance',
              icon: Icons.videocam_rounded,
              onPressed: () async {
                try {
                  await ref
                      .read(locationRepositoryProvider)
                      .requestCameraSession(
                        coupleId: couple.coupleId,
                        requesterId: uid,
                        targetUserId: partner.uid,
                      );
                  if (context.mounted) {
                    context.showSnackBar(
                      'Camera Assistance request sent. Partner must accept.',
                    );
                  }
                } on AppException catch (e) {
                  if (context.mounted) {
                    context.showSnackBar(e.message, isError: true);
                  }
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}
