import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show HSVColor;

// Estimate the foreground, not the most common backdrop. Abstain if the
// centre has no distinct colour or two candidates are equally plausible.
Future<String?> suggestPhotoColor(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: 64,
      targetHeight: 64,
    );
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null) return null;
        final scores = <String, double>{};
        for (var y = 0; y < 64; y++) {
          for (var x = 0; x < 64; x++) {
            final center = x >= 22 && x < 42 && y >= 22 && y < 42;
            final border = x < 8 || x >= 56 || y < 8 || y >= 56;
            if (!center && !border) continue;
            final offset = (y * 64 + x) * 4;
            if (data.getUint8(offset + 3) < 240) continue;
            final color = HSVColor.fromColor(
              ui.Color.fromARGB(
                255,
                data.getUint8(offset),
                data.getUint8(offset + 1),
                data.getUint8(offset + 2),
              ),
            );
            final code = _colorCode(color);
            // Compare the fractions among 20² centre vs 64²-48² border pixels.
            scores[code] = (scores[code] ?? 0) + (center ? 1 / 400 : -1 / 1792);
          }
        }
        final ranked = scores.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        if (ranked.isEmpty || ranked.first.value < .15) return null;
        if (ranked.length > 1 && ranked[1].value > ranked.first.value * .85) {
          return null;
        }
        return ranked.first.key;
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  } on Exception {
    return null;
  }
}

String _colorCode(HSVColor c) {
  if (c.value < .2 || (c.value < .40 && c.saturation < .55)) return 'hitam';
  if (c.saturation < .17) return c.value > .88 ? 'putih' : 'abu_abu';
  if (c.hue < 15 || c.hue >= 345) return 'merah';
  if (c.hue < 45) return c.value < .7 ? 'cokelat' : 'oranye';
  if (c.hue < 70) return 'kuning';
  if (c.hue < 165) return 'hijau';
  if (c.hue < 255) return c.value < .48 ? 'navy' : 'biru';
  return c.hue < 310 ? 'ungu' : 'pink';
}
