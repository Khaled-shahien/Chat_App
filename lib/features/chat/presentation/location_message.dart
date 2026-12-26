import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/device_location_source.dart';
import '../domain/location_source.dart';
import '../domain/shared_location.dart';
import '../../../core/written_text.dart';
import '../../../l10n/l10n.dart';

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
        body = Row(
          children: [
            const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 16),
            Expanded(child: Text(context.l10n.findingLocation)),
          ],
        );
        actions = [_cancel(context)];
      case LocationFound(:final location):
        final acc = location.accuracy;
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.sendLocationQuestion),
            const SizedBox(height: 12),
            Text(
              ltr(LocationPolicy.coordinates(location)),
              style: text.titleMedium,
            ),
            if (acc != null)
              Text(
                context.l10n.accurateTo(context.l10n.accuracy(acc)),
                style: text.bodySmall,
              ),
            const SizedBox(height: 8),
            Text(context.l10n.sendLocationNote, style: text.bodySmall),
          ],
        );
        actions = [
          _cancel(context),
          FilledButton(
            key: const Key('sendLocation'),
            onPressed: () => Navigator.pop(context, location),
            child: Text(context.l10n.send),
          ),
        ];
      case LocationServiceOff():
        body = Text(context.l10n.locationOff);
        actions = [
          _cancel(context),
          TextButton(
            onPressed: source.openLocationSettings,
            child: Text(context.l10n.openSettings),
          ),
          FilledButton(onPressed: _locate, child: Text(context.l10n.tryAgain)),
        ];
      case LocationDenied():
        body = Text(context.l10n.locationNeeded);
        actions = [
          _cancel(context),
          FilledButton(onPressed: _locate, child: Text(context.l10n.tryAgain)),
        ];
      case LocationDeniedForever():
        body = Text(context.l10n.locationBlocked);
        actions = [
          _cancel(context),
          FilledButton(
            onPressed: source.openAppSettings,
            child: Text(context.l10n.appSettings),
          ),
        ];
      case LocationUnavailable():
        body = Text(context.l10n.locationFailed);
        actions = [
          _cancel(context),
          FilledButton(onPressed: _locate, child: Text(context.l10n.tryAgain)),
        ];
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.shareLocation, style: text.titleLarge),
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
    child: Text(context.l10n.cancel),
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
      label: context.l10n.locationLabel(coords),
      excludeSemantics: true,
      child: InkWell(
        key: Key('location_$coords'),
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final messenger = ScaffoldMessenger.of(context);
          final l = context.l10n;
          var opened = false;
          try {
            opened = await ref.read(openExternalUrlProvider)(
              LocationPolicy.mapsUrl(location),
            );
          } catch (_) {}
          if (!opened) {
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(l.noMapsApp)));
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
                      context.l10n.location,
                      style: text.bodyMedium?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      ltr(coords),
                      style: text.labelSmall?.copyWith(
                        color: color.withValues(alpha: 0.8),
                      ),
                    ),
                    Text(
                      acc == null
                          ? context.l10n.openInMaps
                          : '${context.l10n.accuracy(acc)} · ${context.l10n.openInMaps}',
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
