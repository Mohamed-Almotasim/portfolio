import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Optional artwork for the miniature world (docs/automation.md, "Custom
/// assets"). Every element of the board is painted in code first; when an
/// image is present for its id, the painter draws the image into the same
/// rect instead. Nothing in the simulation or the geometry reads this, so
/// art can be added, replaced or removed one element at a time.
///
/// Ids are `name` or `name.state`, e.g. `station_payment.automated`,
/// `van_a.brake`. The painter asks for the most specific id first.
abstract final class BenchArtIds {
  static const vanA = 'van_a';
  static const vanB = 'van_b';
  static const warehouse = 'warehouse';
  static const house = 'customer_house';
  static const worker = 'worker';
  static const parcel = 'parcel';
  static const tree = 'scenery_tree';
  static const lamp = 'scenery_lamp';
  static const bench = 'scenery_bench';
  static const pallets = 'scenery_pallets';
  static const hedge = 'scenery_hedge';

  /// `station_<taskId>`, e.g. `station_order`.
  static String station(String taskId) => 'station_$taskId';
}

/// Decoded images by id. Empty by default: the painted world ships as is.
class BenchArt {
  const BenchArt([this.images = const {}]);

  final Map<String, ui.Image> images;

  /// The image for `id.state`, else `id`, else null.
  ui.Image? find(String id, [String? state]) =>
      (state == null ? null : images['$id.$state']) ?? images[id];

  /// Draws [id] into [dst] if there is art for it; false means "paint the
  /// fallback".
  bool draw(Canvas canvas, Rect dst, String id, [String? state]) {
    final image = find(id, state);
    if (image == null) return false;
    paintImage(canvas: canvas, rect: dst, image: image, fit: BoxFit.contain);
    return true;
  }
}

/// The artwork in use. A loader can override this with decoded images
/// (e.g. `ui.instantiateImageCodec` over assets listed in pubspec.yaml).
final benchArtProvider = Provider<BenchArt>((_) => const BenchArt());
