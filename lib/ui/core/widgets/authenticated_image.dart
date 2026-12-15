import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Displays an authenticated backend image loaded via an async byte fetcher.
class AuthenticatedImage extends StatefulWidget {
  const AuthenticatedImage({
    super.key,
    required this.cacheKey,
    required this.loader,
    this.height = 200,
    this.borderRadius = 16,
    this.fit = BoxFit.cover,
  });

  final String cacheKey;
  final Future<Uint8List> Function() loader;
  final double height;
  final double borderRadius;
  final BoxFit fit;

  @override
  State<AuthenticatedImage> createState() => _AuthenticatedImageState();
}

class _AuthenticatedImageState extends State<AuthenticatedImage> {
  late Future<Uint8List> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.loader();
  }

  @override
  void didUpdateWidget(covariant AuthenticatedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey) {
      _future = widget.loader();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: FutureBuilder<Uint8List>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return Container(
                color: scheme.surfaceContainerHigh,
                child: const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
              );
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Container(
                color: scheme.surfaceContainerHigh,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      color: scheme.onSurfaceVariant,
                      size: 28,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Photo unavailable',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            }
            return Image.memory(
              snapshot.data!,
              fit: widget.fit,
              gaplessPlayback: true,
            );
          },
        ),
      ),
    );
  }
}
