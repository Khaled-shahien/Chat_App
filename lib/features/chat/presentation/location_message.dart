import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/device_location_source.dart';
import '../domain/location_source.dart';
import '../domain/shared_location.dart';

final locationSourceProvider = Provider<LocationSource>(
  (ref) => DeviceLocationSource(),
);

/// Opens a link in another app; false when nothing could open it.
final openExternalUrlProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// Asks for one fix and lets the user check it before anything is sent. Pops with the
/// location to send, or null.
class LocationConfirmSheet extends ConsumerStatefulWidget {
  const LocationConfirmSheet({super.key});

  @override
  ConsumerState<LocationConfirmSheet> createState() =>
      _LocationConfirmSheetState();
}

class _LocationConfirmSheetState extends ConsumerState<LocationConfirmSheet> {
  LocationFix? _fix;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  Future<void> _locate() async {
    setState(() => _fix = null);
    final fix = await ref.read(locationSourceProvider).current();
    if (mounted) setState(() => _fix = fix);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final source = ref.read(locationSourceProvider);
    final fix = _fix;
    final Widget body;
    final List<Widget> actions;
    switch (fix) {
      case null:
        body = const Row(
          children: [
            SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 16),
            Expanded(child: Text('Finding your location…')),
          ],
        );
        actions = [_cancel(context)];
      case LocationFound(:final location):
        final acc = location.accuracy;
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Send your current location to this chat?'),
            const SizedBox(height: 12),
            Text(LocationPolicy.coordinates(location), style: text.titleMedium),
            if (acc != null)
              Text(
                'Accurate to ${LocationPolicy.accuracyLabel(acc)}',
                style: text.bodySmall,
              ),
            const SizedBox(height: 8),
            Text(
              'Everyone in this chat will see this exact point. It is sent once and is not updated.',
              style: text.bodySmall,
            ),
          ],
        );
        actions = [
          _cancel(context),
          FilledButton(
            key: const Key('sendLocation'),
            onPressed: () => Navigator.pop(context, location),
            child: const Text('Send'),
          ),
        ];
      case LocationServiceOff():
        body = const Text('Location is turned off on this device.');
        actions = [
          _cancel(context),
          TextButton(
            onPressed: source.openLocationSettings,
            child: const Text('Open settings'),
          ),
          FilledButton(onPressed: _locate, child: const Text('Try again')),
        ];
      case LocationDenied():
        body = const Text('Allow location access to share where you are.');
        actions = [
          _cancel(context),
          FilledButton(onPressed: _locate, child: const Text('Try again')),
        ];
      case LocationDeniedForever():
        body = const Text(
          'Location access is turned off for this app. You can allow it in the app settings.',
        );
        actions = [
          _cancel(context),
          FilledButton(
            onPressed: source.openAppSettings,
            child: const Text('App settings'),
          ),
        ];
      case LocationUnavailable():
        body = const Text(
          'Could not find your location. Move to an open area and try again.',
        );
        actions = [
          _cancel(context),
          FilledButton(onPressed: _locate, child: const Text('Try again')),
        ];
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Share location', style: text.titleLarge),
            const SizedBox(height: 16),
            body,
            const SizedBox(height: 16),
            // Full width so the buttons can sit at the end; a bare Wrap shrinks to fit them.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: actions,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cancel(BuildContext context) => TextButton(
    onPressed: () => Navigator.pop(context),
    child: const Text('Cancel'),
  );
}

/// A shared point: pin, coordinates and accuracy; tap opens it in a maps app.
class LocationBody extends ConsumerWidget {
  const LocationBody({super.key, required this.location, required this.color});

  final SharedLocation location;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final acc = location.accuracy;
    final coords = LocationPolicy.coordinates(location);
    return Semantics(
      button: true,
      label: 'Location $coords. Open in maps',
      excludeSemantics: true,
      child: InkWell(
        key: Key('location_$coords'),
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final messenger = ScaffoldMessenger.of(context);
          var opened = false;
          try {
            opened = await ref.read(openExternalUrlProvider)(
              LocationPolicy.mapsUrl(location),
            );
          } catch (_) {}
          if (!opened) {
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(
                  content: Text('No app on this device can open maps.'),
                ),
              );
          }
        },
        child: Container(
          width: 260,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFD32F2F),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(Icons.location_on, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Location',
                      style: text.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      coords,
                      style: text.labelSmall?.copyWith(
                        color: color.withValues(alpha: 0.8),
                      ),
                    ),
                    Text(
                      acc == null
                          ? 'Open in maps'
                          : '${LocationPolicy.accuracyLabel(acc)} · Open in maps',
                      style: text.labelSmall?.copyWith(
                        color: color.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.open_in_new,
                size: 20,
                color: color.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
