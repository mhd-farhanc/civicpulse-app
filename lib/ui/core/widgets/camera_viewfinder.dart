import 'dart:io';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

/// Distortion-free, tall camera viewfinder shared by citizen and worker screens.
class CameraViewfinderFrame extends StatelessWidget {
  const CameraViewfinderFrame({
    super.key,
    required this.controller,
    this.capturedPhoto,
    this.cameraLoading = false,
    this.cameraError,
    this.onRetryCamera,
    this.flashMode = FlashMode.off,
    this.onToggleFlash,
    this.topBadges = const [],
    this.showReticle = false,
    this.processingOverlay,
  });

  final CameraController? controller;
  final File? capturedPhoto;
  final bool cameraLoading;
  final String? cameraError;
  final VoidCallback? onRetryCamera;
  final FlashMode flashMode;
  final VoidCallback? onToggleFlash;
  final List<Widget> topBadges;
  final bool showReticle;
  final Widget? processingOverlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPortrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;
    final frameAspectRatio = isPortrait ? (3 / 4) : (4 / 3);
    final isInitialized = controller?.value.isInitialized == true;

    Widget preview;
    if (capturedPhoto != null) {
      preview = Image.file(capturedPhoto!, fit: BoxFit.cover);
    } else if (isInitialized && controller != null) {
      preview = _UndistortedCameraPreview(
        controller: controller!,
        isPortrait: isPortrait,
      );
    } else {
      preview = Container(
        color: const Color(0xFF151A1E),
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                cameraError == null
                    ? Icons.photo_camera_outlined
                    : Icons.no_photography_outlined,
                size: 48,
                color: Colors.white70,
              ),
              const SizedBox(height: 12),
              Text(
                cameraLoading
                    ? 'Starting camera…'
                    : cameraError ?? 'Camera unavailable',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 15),
              ),
              if (!cameraLoading &&
                  cameraError != null &&
                  onRetryCamera != null) ...[
                const SizedBox(height: 14),
                FilledButton.tonal(
                  onPressed: onRetryCamera,
                  child: const Text('Try camera again'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.75),
          width: 1.4,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: AspectRatio(
          aspectRatio: frameAspectRatio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              preview,
              if (capturedPhoto == null && isInitialized && showReticle)
                IgnorePointer(
                  child: CustomPaint(painter: _LensReticlePainter()),
                ),
              if (topBadges.isNotEmpty ||
                  (capturedPhoto == null &&
                      isInitialized &&
                      onToggleFlash != null))
                Positioned(
                  left: 14,
                  top: 14,
                  right: 14,
                  child: Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: topBadges,
                        ),
                      ),
                      if (capturedPhoto == null &&
                          isInitialized &&
                          onToggleFlash != null) ...[
                        const SizedBox(width: 8),
                        Material(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: 'Toggle flash',
                            onPressed: onToggleFlash,
                            icon: Icon(
                              switch (flashMode) {
                                FlashMode.auto => Icons.flash_auto_rounded,
                                FlashMode.torch => Icons.flash_on_rounded,
                                _ => Icons.flash_off_rounded,
                              },
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ?processingOverlay,
            ],
          ),
        ),
      ),
    );
  }
}

class _UndistortedCameraPreview extends StatelessWidget {
  const _UndistortedCameraPreview({
    required this.controller,
    required this.isPortrait,
  });

  final CameraController controller;
  final bool isPortrait;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final previewSize = controller.value.previewSize;
        final sensorRatio = previewSize != null && previewSize.height > 0
            ? previewSize.width / previewSize.height
            : controller.value.aspectRatio;
        final visualAspectRatio =
            isPortrait ? (1 / sensorRatio) : sensorRatio;
        final boxWidth = constraints.maxWidth > 0 ? constraints.maxWidth : 360.0;
        final boxHeight = boxWidth / visualAspectRatio;

        return ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: boxWidth,
              height: boxHeight,
              child: CameraPreview(controller),
            ),
          ),
        );
      },
    );
  }
}

class _LensReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const margin = 28.0;
    const corner = 24.0;
    final left = margin;
    final top = margin + 28;
    final right = size.width - margin;
    final bottom = size.height - margin;

    canvas.drawPath(
      Path()
        ..moveTo(left, top + corner)
        ..lineTo(left, top)
        ..lineTo(left + corner, top),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(right - corner, top)
        ..lineTo(right, top)
        ..lineTo(right, top + corner),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(left, bottom - corner)
        ..lineTo(left, bottom)
        ..lineTo(left + corner, bottom),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(right - corner, bottom)
        ..lineTo(right, bottom)
        ..lineTo(right, bottom - corner),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
