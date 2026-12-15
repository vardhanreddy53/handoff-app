import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../app/maps_setup.dart';
import '../../../data/models/address.dart';
import '../../../services/maps_service.dart';
import '../controllers/browse_controller.dart';
import '../controllers/building_map_controller.dart';

/// Browse's map view (FR-40, US-4): the building and Northeastern's Boston
/// campus on a map, the distance between them, directions in the phone's maps
/// app, and how many items each unit has. Tapping a unit shows its items.
///
/// Needs a [BrowseController] and a [BuildingMapController] above it. Without
/// a Maps key ([mapsReady]) everything shows except the map itself.
class BuildingMapView extends StatelessWidget {
  /// Creates the map view.
  const BuildingMapView({super.key});

  Future<void> _directions(BuildContext context, BuildingMapController map) async {
    final problem = await map.openDirections();
    if (problem != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final map = context.watch<BuildingMapController>();
    final browse = context.watch<BrowseController>();
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final address = map.address;

    if (map.loading) {
      return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
    }
    if (address == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(map.error?.message ?? "We couldn't load the map.", style: muted, textAlign: TextAlign.center),
            TextButton(onPressed: map.retry, child: const Text('Try again')),
          ],
        ),
      );
    }

    final counts = browse.unitCounts;
    final total = counts.fold<int>(0, (sum, c) => sum + c.count);
    final miles = map.distanceMiles;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 260,
            child: mapsReady && map.hasLocation ? _BuildingMap(address: address) : _NoMap(address: address),
          ),
        ),
        const SizedBox(height: 12),
        if (map.hasLocation && miles != null)
          Row(
            children: [
              Icon(Icons.school_outlined, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(MapsService.distanceLabel(miles), style: theme.textTheme.bodyLarge)),
            ],
          ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: map.hasLocation ? () => _directions(context, map) : null,
          icon: const Icon(Icons.directions_outlined),
          label: const Text('Directions'),
        ),
        const SizedBox(height: 24),
        Semantics(header: true, child: Text('Items in each unit', style: theme.textTheme.titleMedium)),
        const SizedBox(height: 4),
        if (total == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Nothing is listed at this address yet.', style: muted),
          ),
        for (final (:unit, :count) in counts)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.meeting_room_outlined, color: theme.colorScheme.primary),
            title: Text(unit.isOwnUnit ? '${unit.label} (yours)' : unit.label),
            subtitle: Text(count == 0 ? 'No items' : '$count ${count == 1 ? 'item' : 'items'}'),
            trailing: count == 0 ? null : const Icon(Icons.chevron_right),
            onTap: count == 0 ? null : () => browse.showUnitInList(unit.unitId),
          ),
      ],
    );
  }
}

/// The live Google map: the building, and the campus when it's close enough to fit.
class _BuildingMap extends StatelessWidget {
  const _BuildingMap({required this.address});

  final Address address;

  /// Beyond this, the campus would make the building too small to see.
  static const double _showCampusWithinMiles = 15;

  @override
  Widget build(BuildContext context) {
    final building = LatLng(address.latitude, address.longitude);
    const campus = LatLng(MapsService.campusLatitude, MapsService.campusLongitude);
    final nearCampus =
        MapsService.distanceToCampusMiles(address.latitude, address.longitude) <= _showCampusWithinMiles;

    return Semantics(
      label: nearCampus
          ? 'Map of ${address.street} and Northeastern\'s Boston campus'
          : 'Map of ${address.street}',
      child: GoogleMap(
        initialCameraPosition: CameraPosition(target: building, zoom: 15),
        markers: {
          Marker(
            markerId: const MarkerId('building'),
            position: building,
            infoWindow: InfoWindow(title: address.street, snippet: 'Your building'),
          ),
          if (nearCampus)
            Marker(
              markerId: const MarkerId('campus'),
              position: campus,
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
              infoWindow: const InfoWindow(title: 'Northeastern University', snippet: 'Boston campus'),
            ),
        },
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        mapToolbarEnabled: false,
        // Lets the map pan inside the scrolling page.
        gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
        onMapCreated: (controller) async {
          if (!nearCampus) return;
          // Wait a frame so the map knows its size before fitting both places.
          await Future<void>.delayed(const Duration(milliseconds: 300));
          final bounds = LatLngBounds(
            southwest: LatLng(
              building.latitude < campus.latitude ? building.latitude : campus.latitude,
              building.longitude < campus.longitude ? building.longitude : campus.longitude,
            ),
            northeast: LatLng(
              building.latitude > campus.latitude ? building.latitude : campus.latitude,
              building.longitude > campus.longitude ? building.longitude : campus.longitude,
            ),
          );
          try {
            await controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 56));
          } catch (_) {
            // The map was closed before it finished; nothing to fix.
          }
        },
      ),
    );
  }
}

/// Shown instead of the map when there is no Maps key or no coordinates.
class _NoMap extends StatelessWidget {
  const _NoMap({required this.address});

  final Address address;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        // Scrolls inside the map's space at large text sizes (NFR-6).
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.map_outlined, size: 40, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(height: 8),
              Text(address.displayAddress, textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                "The map can't be shown right now.",
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
