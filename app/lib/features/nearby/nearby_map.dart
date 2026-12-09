import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../core/theme/app_theme.dart';
import '../friends_map/friends_map_screen.dart';
import 'nearby_repository.dart';

/// Each kind of posting's pin colour, also shown on its filter chip as the map's key.
const listingKindColours = {ListingKind.listing: procapAmber, ListingKind.visit: procapCoral, ListingKind.rental: procapMint};

/// The Map pill's map: the reader's area as a navy dot and a pin for each posting nearby, in its kind's colour.
/// The map zooms to the chosen distance.
class NearbyMap extends ConsumerStatefulWidget {
  const NearbyMap({super.key, required this.centre, required this.items, required this.radiusKm});

  final LatLng centre;
  final List<NearbyPost> items;
  final int radiusKm;

  @override
  ConsumerState<NearbyMap> createState() => _NearbyMapState();
}

class _NearbyMapState extends ConsumerState<NearbyMap> {
  MapLibreMapController? _map;
  bool _styleLoaded = false;

  double get _zoom => switch (widget.radiusKm) { 1 => 14.2, 3 => 12.8, _ => 12.0 };

  @override
  void didUpdateWidget(NearbyMap old) {
    super.didUpdateWidget(old);
    if (old.radiusKm != widget.radiusKm || old.centre != widget.centre) {
      _map?.animateCamera(CameraUpdate.newLatLngZoom(widget.centre, _zoom));
    }
    if (old.items != widget.items) _drawPins();
  }

  Future<void> _drawPins() async {
    final map = _map;
    if (map == null || !_styleLoaded) return;
    String hex(Color colour) => '#${colour.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';
    await map.clearCircles();
    await map.addCircles([
      CircleOptions(geometry: widget.centre, circleRadius: 8, circleColor: hex(procapNavy), circleStrokeWidth: 3, circleStrokeColor: '#ffffff'),
      for (final item in widget.items)
        if (item case NearbyPost(:final lat?, :final lng?))
          CircleOptions(
            geometry: LatLng(lat, lng),
            circleRadius: 9,
            circleColor: hex(listingKindColours[item.kind]!),
            circleStrokeWidth: 3,
            circleStrokeColor: '#ffffff',
          ),
    ]);
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Radii.card),
          child: SizedBox(
            height: 240,
            child: ref.watch(mapViewProvider)(
              initialCamera: CameraPosition(target: widget.centre, zoom: _zoom),
              onMapCreated: (controller) => _map = controller,
              onStyleLoaded: () {
                _styleLoaded = true;
                _drawPins();
              },
            ),
          ),
        ),
      );
}
