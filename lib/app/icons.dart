import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

const Map<String, String> kIconPaths = {
  'home': 'M3 11.5 12 4l9 7.5M5.5 10v10h13V10M9 20v-6h6v6',
  'search': 'm20 20-4.5-4.5M10.8 18a7.2 7.2 0 1 1 0-14.4 7.2 7.2 0 0 1 0 14.4Z',
  'plus': 'M12 5v14M5 12h14',
  'chat': 'M20 15a3 3 0 0 1-3 3H9l-5 3v-6a3 3 0 0 1-1-2.2V7a3 3 0 0 1 3-3h11a3 3 0 0 1 3 3v8Z',
  'user': 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8ZM4.5 21a7.5 7.5 0 0 1 15 0',
  'bell': 'M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9ZM10 21h4',
  'back': 'm15 18-6-6 6-6',
  'next': 'm9 18 6-6-6-6',
  'pin': 'M20 10c0 5-8 11-8 11S4 15 4 10a8 8 0 1 1 16 0Zm-8 3a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z',
  'clock': 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18Zm0-13v5l3 2',
  'camera': 'M4 7h3l1.5-2h7L17 7h3v12H4V7Zm8 9a4 4 0 1 0 0-8 4 4 0 0 0 0 8Z',
  'bookmark': 'M6 3h12v18l-6-4-6 4V3Z',
  'shield': 'M12 3 4.5 6v5.5c0 4.7 3.2 8 7.5 9.5 4.3-1.5 7.5-4.8 7.5-9.5V6L12 3Zm-3 9 2 2 4-4',
  'chart': 'M5 20V10m7 10V4m7 16v-7',
  'file': 'M6 3h8l4 4v14H6V3Zm8 0v5h5M9 13h6m-6 4h6',
  'users': 'M8.5 12a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7ZM2 21a6.5 6.5 0 0 1 13 0m2-10a3 3 0 1 0 0-6m0 9a6 6 0 0 1 5 6',
  'box': 'm4 7 8-4 8 4-8 4-8-4Zm0 0v10l8 4 8-4V7m-8 4v10',
  'settings': 'M12 15.5a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7Zm7-3.5 2-1-2-3-2 .6-2-1L15 5h-6L8 7l-2 1-2-.5-2 3.5 2 1v2l-2 1 2 3.5 2-.5 2 1 1 2h6l1-2 2-1 2 .5 2-3.5-2-1v-2Z',
  'sparkle': 'm12 3 1.3 4.2L17 9l-3.7 1.8L12 15l-1.3-4.2L7 9l3.7-1.8L12 3Zm6 10 .8 2.3L21 16l-2.2.7L18 19l-.8-2.3L15 16l2.2-.7L18 13Z',
  'filter': 'M4 6h16M7 12h10m-7 6h4',
  'eye': 'M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6S2 12 2 12Zm10 3a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z',
  'close': 'M6 6l12 12M18 6 6 18',
  'check': 'm5 12 4 4L19 6',
  'qr': 'M4 4h6v6H4V4Zm10 0h6v6h-6V4ZM4 14h6v6H4v-6Zm11 0v2m4-2v6m-4 0h2',
  'help': 'M9.5 9a2.5 2.5 0 1 1 4 2c-1 .7-1.5 1.2-1.5 2.5M12 18h.01M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20Z',
  'lock': 'M6 10h12v11H6V10Zm3 0V7a3 3 0 0 1 6 0v3',
  'image': 'M4 5h16v14H4V5Zm0 11 5-5 4 4 2-2 5 5M15 9h.01',
  'send': 'm3 3 18 9-18 9 4-9-4-9Zm4 9h14',
  'calendar': 'M5 4h14v17H5V4Zm3-2v4m8-4v4M5 9h14',
  'logout': 'M10 5H5v14h5m4-3 4-4-4-4m4 4H9',
  'menu': 'M4 7h16M4 12h16M4 17h16',
};

class TIcon extends StatelessWidget {
  const TIcon(
    this.name, {
    super.key,
    this.size = 22,
    this.color = AppColors.ink,
  });

  final String name;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final path = kIconPaths[name] ?? kIconPaths['file']!;
    final svg =
        '<svg xmlns="http://www.w3.org/2000/svg" width="$size" height="$size" viewBox="0 0 24 24" fill="none" stroke="#000000" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="$path"/></svg>';
    return SvgPicture.string(
      svg,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
