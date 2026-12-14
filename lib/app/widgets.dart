import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'api.dart';
import 'models.dart';
import 'menu.dart';
import 'theme.dart';

class Tap extends StatelessWidget {
  const Tap({
    super.key,
    required this.onTap,
    required this.child,
    this.behavior = HitTestBehavior.opaque,
  });

  final VoidCallback? onTap;
  final Widget child;
  final HitTestBehavior behavior;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(behavior: behavior, onTap: onTap, child: child);
  }
}

class TLogo extends StatelessWidget {
  const TLogo({super.key, this.size = 46, this.radius = 14});

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        logoAsset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: AppGradients.hero,
            borderRadius: BorderRadius.circular(radius),
          ),
          alignment: Alignment.center,
          child: Text(
            'TU',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: size * 0.32,
            ),
          ),
        ),
      ),
    );
  }
}

class TButton extends StatelessWidget {
  const TButton({
    super.key,
    this.label,
    this.onTap,
    this.kind = 'primary',
    this.icon,
    this.child,
    this.disabled = false,
    this.width,
    this.minHeight = 50,
  });

  final String? label;
  final VoidCallback? onTap;
  final String kind;
  final String? icon;
  final Widget? child;
  final bool disabled;
  final double? width;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    late Color bg;
    late Color fg;
    Border? border;
    switch (kind) {
      case 'secondary':
        bg = Colors.white;
        fg = AppColors.navy;
        border = Border.all(color: const Color(0xFFD8E0EB));
        break;
      case 'danger':
        bg = const Color(0xFFC94D58);
        fg = Colors.white;
        break;
      case 'ghost':
        bg = Colors.transparent;
        fg = AppColors.muted;
        break;
      default:
        bg = AppColors.blue;
        fg = Colors.white;
    }

    return Opacity(
      opacity: disabled ? 0.6 : 1,
      child: Tap(
        onTap: disabled ? null : onTap,
        child: Container(
          width: width ?? double.infinity,
          constraints: BoxConstraints(minHeight: minHeight),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: border,
            boxShadow: kind == 'primary'
                ? [
                    BoxShadow(
                      color: AppColors.blue.withValues(alpha: 0.18),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (child != null)
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, child: child!),
                )
              else ...[
                Flexible(
                  child: Text(
                    label ?? '',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: fg,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (icon != null) ...[
                  const SizedBox(width: 9),
                  TIcon(icon!, size: 18, color: fg),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class TBadge extends StatelessWidget {
  const TBadge(
    this.text, {
    super.key,
    this.tone = 'blue',
    this.icon,
    this.iconSize = 13,
  });

  final String text;
  final String tone;
  final String? icon;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    late Color fg;
    late Color bg;
    switch (tone) {
      case 'green':
        fg = const Color(0xFF247957);
        bg = const Color(0xFFE7F6F0);
        break;
      case 'red':
        fg = const Color(0xFFB8414C);
        bg = const Color(0xFFFDECEE);
        break;
      case 'yellow':
        fg = const Color(0xFF7C6500);
        bg = const Color(0xFFFFF3B9);
        break;
      default:
        fg = AppColors.blue;
        bg = const Color(0xFFEAF2FF);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            TIcon(icon!, size: iconSize, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class IconButtonBox extends StatelessWidget {
  const IconButtonBox({
    super.key,
    required this.icon,
    this.onTap,
    this.badge = 0,
    this.color = AppColors.ink,
  });

  final String icon;
  final VoidCallback? onTap;
  final int badge;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          boxShadow: const [
            BoxShadow(
              color: Color(0x101D345B),
              blurRadius: 14,
              offset: Offset(0, 3),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            TIcon(icon, size: 22, color: color),
            if (badge > 0)
              Positioned(
                top: -9,
                right: -9,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 19),
                  height: 19,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE65360),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$badge',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.back = false,
    this.onBack,
    this.onNotify,
    this.badge = 0,
    this.action,
    this.showLogo = true,
  });

  final String title;
  final bool back;
  final VoidCallback? onBack;
  final VoidCallback? onNotify;
  final int badge;
  final Widget? action;
  final bool showLogo;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      margin: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          if (back)
            IconButtonBox(icon: 'back', onTap: onBack)
          else if (showLogo)
            const TLogo()
          else
            const SizedBox(width: 0),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'TEMU UNAIR',
                  style: TextStyle(
                    color: AppColors.blue,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.2,
                    letterSpacing: -0.6,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
          action ?? IconButtonBox(icon: 'bell', badge: badge, onTap: onNotify),
        ],
      ),
    );
  }
}

class AdminChip extends StatelessWidget {
  const AdminChip({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const TIcon('user', size: 20, color: Colors.white),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 19,
                letterSpacing: -0.4,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ),
          if (action != null)
            Tap(
              onTap: onAction,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    action!,
                    style: const TextStyle(
                      color: AppColors.blue,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const TIcon('next', size: 17, color: AppColors.blue),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class TAvatar extends StatelessWidget {
  const TAvatar(this.text, {super.key, this.size = 48, this.online = false});

  final String text;
  final double size;
  final bool online;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFFE7EFFF),
              shape: BoxShape.circle,
            ),
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.blue,
                fontSize: size * 0.27,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (online)
            Positioned(
              right: 0,
              bottom: 1,
              child: Container(
                width: size * 0.23,
                height: size * 0.23,
                decoration: BoxDecoration(
                  color: const Color(0xFF2AAA78),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ItemThumb extends StatelessWidget {
  const ItemThumb({
    super.key,
    required this.report,
    this.width = 92,
    this.height = 92,
    this.radius = 14,
    this.headers = const {},
  });

  final Report report;
  final double width;
  final double height;
  final double radius;
  final Map<String, String> headers;

  @override
  Widget build(BuildContext context) {
    final lost = report.type == ReportType.lost;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: width,
        height: height,
        color: lost ? const Color(0xFFFDECEE) : const Color(0xFFEAF2FF),
        child: report.image != null && report.image!.isNotEmpty
            ? (report.image!.startsWith('http')
                  ? Image.network(
                      report.image!,
                      width: width,
                      height: height,
                      fit: BoxFit.cover,
                      headers: headers,
                      errorBuilder: (_, _, _) => _fallback(lost),
                    )
                  : Image.asset(
                      report.image!,
                      width: width,
                      height: height,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _fallback(lost),
                    ))
            : _fallback(lost),
      ),
    );
  }

  Widget _fallback(bool lost) {
    return Center(
      child: TIcon(
        'image',
        size: width * 0.38,
        color: lost ? const Color(0xFFAD4550) : AppColors.blue,
      ),
    );
  }
}

class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.report,
    required this.onOpen,
    this.api,
  });

  final Report report;
  final VoidCallback onOpen;
  final ApiClient? api;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onOpen,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            ItemThumb(
              report: report,
              headers: api?.headersForUrl(report.image ?? '') ?? const {},
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      TBadge(
                        report.type == ReportType.lost ? 'Hilang' : 'Ditemukan',
                        tone: report.type == ReportType.lost ? 'red' : 'blue',
                      ),
                      if (report.score != null)
                        TBadge('${report.score}% cocok', tone: 'green'),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    report.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const TIcon('pin', size: 15, color: AppColors.muted),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          report.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${report.date} • ${report.status}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const TIcon('next', size: 20, color: Color(0xFF8B95A7)),
          ],
        ),
      ),
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key, required this.isRequired});

  final String label;
  final bool isRequired;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: label,
      children: [
        if (isRequired)
          const TextSpan(
            text: ' *',
            semanticsLabel: ', wajib diisi',
            style: TextStyle(color: AppColors.red),
          ),
      ],
    ),
    style: const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
    ),
  );
}

class TField extends StatelessWidget {
  const TField({
    super.key,
    required this.label,
    required this.child,
    this.error = false,
    this.isRequired = false,
    this.errorText = 'Kolom ini wajib diisi.',
  });

  final String label;
  final Widget child;
  final bool error;
  final bool isRequired;
  final String errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label, isRequired: isRequired),
        const SizedBox(height: 7),
        child,
        if (error) ...[
          const SizedBox(height: 5),
          Text(
            errorText,
            style: const TextStyle(fontSize: 12, color: Color(0xFFB8404B)),
          ),
        ],
      ],
    );
  }
}

InputDecoration tInputDecoration({
  String? hint,
  Widget? prefix,
  Widget? suffix,
}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
      color: Color(0xFF8992A3),
      fontSize: 14,
      fontWeight: FontWeight.w400,
    ),
    prefixIcon: prefix,
    suffixIcon: suffix,
    isDense: true,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 15),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: Color(0xFFDBE2EB)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: Color(0xFFDBE2EB)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: AppColors.blue, width: 1.4),
    ),
  );
}

class ReasonField extends StatelessWidget {
  const ReasonField(this.controller, {super.key, required this.minimum, required this.maximum});
  final TextEditingController controller;
  final int minimum;
  final int maximum;

  @override
  Widget build(BuildContext context) => TField(
    label: 'Alasan',
    isRequired: true,
    child: TextField(
      controller: controller,
      maxLines: 3,
      maxLength: maximum,
      decoration: tInputDecoration(hint: 'Jelaskan alasannya…').copyWith(
        helperText: 'Minimal $minimum karakter.',
      ),
    ),
  );
}

class InlineError extends StatelessWidget {
  const InlineError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFFDEBED),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TIcon('close', size: 18, color: Color(0xFFA93C47)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFFA93C47),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class InfoNote extends StatelessWidget {
  const InfoNote({super.key, required this.text, this.icon = 'sparkle'});

  final String text;
  final String icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 15),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF4FF),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TIcon(icon, size: 20, color: AppColors.blue),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFF53647F),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.action,
    this.onAction,
  });

  final String icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(25),
            ),
            alignment: Alignment.center,
            child: TIcon(icon, size: 36, color: AppColors.blue),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.6,
              color: AppColors.muted,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 18),
            TButton(
              kind: 'secondary',
              label: action,
              onTap: onAction,
              width: 180,
            ),
          ],
        ],
      ),
    );
  }
}

class RowItem extends StatelessWidget {
  const RowItem({super.key, required this.a, required this.b});

  final String a;
  final String b;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEDF0F4))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              a,
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              b,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ToastBar extends StatelessWidget {
  const ToastBar({super.key, required this.text, this.isError = false});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 20,
      right: 20,
      bottom: 92,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isError ? const Color(0xFF992F3D) : const Color(0xFF17365F),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color(0xA1101D35),
                blurRadius: 40,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Row(
            children: [
              TIcon(isError ? 'close' : 'check', size: 18, color: Colors.white),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BottomNav extends StatelessWidget {
  const BottomNav({
    super.key,
    required this.role,
    required this.route,
    required this.onGo,
  });

  final Role role;
  final String route;
  final ValueChanged<String> onGo;

  static const userNav = [
    ['home', 'home', 'Beranda'],
    ['my-reports', 'file', 'Laporan'],
    ['profile', 'user', 'Profil'],
  ];

  static const adminNav = [
    ['admin-dashboard', 'chart', 'Dashboard'],
    ['admin-tools', 'menu', 'Kelola'],
    ['admin-analytics', 'chart', 'Analitik'],
    ['admin-profile', 'user', 'Profil'],
  ];

  @override
  Widget build(BuildContext context) {
    final data = role == Role.user ? userNav : adminNav;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        height: 88,
        padding: const EdgeInsets.only(top: 8, left: 8, right: 8, bottom: 12),
        decoration: const BoxDecoration(
          color: Color(0xF2FFFFFF),
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Row(
          children: [
            for (final item in data)
              Expanded(
                child: Tap(
                  onTap: () => onGo(item[0]),
                  child: _navItem(item, route == item[0], item[0] == 'report'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _navItem(List<String> item, bool active, bool prominent) {
    final color = active ? AppColors.blue : const Color(0xFF8D97A8);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (prominent)
          Transform.translate(
            offset: const Offset(0, -27),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFFE66D), Color(0xFFFFC822)],
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x55D8A900),
                    blurRadius: 22,
                    offset: Offset(0, 9),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const TIcon('plus', size: 24, color: AppColors.navy),
            ),
          )
        else
          TIcon(item[1], size: 22, color: color),
        const SizedBox(height: 2),
        Text(
          item[2],
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class PhoneFrame extends StatelessWidget {
  const PhoneFrame({
    super.key,
    required this.child,
    required this.showStatusBar,
  });

  final Widget child;
  final bool showStatusBar;

  @override
  Widget build(BuildContext context) {
    return child;
  }
}

class DashedRRectPainter extends CustomPainter {
  DashedRRectPainter({
    required this.color,
    this.radius = 17,
    this.dash = 7,
    this.gap = 5,
    this.stroke = 1.5,
  });

  final Color color;
  final double radius;
  final double dash;
  final double gap;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant DashedRRectPainter old) => old.color != color;
}

class DashedBox extends StatelessWidget {
  const DashedBox({
    super.key,
    required this.child,
    this.radius = 17,
    this.color = const Color(0xFF9DB9E4),
  });

  final Widget child;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: DashedRRectPainter(color: color, radius: radius),
      child: child,
    );
  }
}

class Stepper extends StatelessWidget {
  const Stepper({super.key, required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    const labels = ['Detail', 'Lokasi', 'Tinjau'];
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      child: Row(
        children: [
          for (var i = 1; i <= 3; i++)
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: step >= i
                          ? AppColors.blue
                          : const Color(0xFFE5E9F0),
                      shape: BoxShape.circle,
                      boxShadow: step >= i
                          ? const [
                              BoxShadow(
                                color: Color(0xFFE5EEFF),
                                spreadRadius: 4,
                              ),
                            ]
                          : null,
                    ),
                    child: step > i
                        ? const TIcon('check', size: 16, color: Colors.white)
                        : Text(
                            '$i',
                            style: TextStyle(
                              color: step >= i
                                  ? Colors.white
                                  : const Color(0xFF7F899A),
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[i - 1],
                    style: TextStyle(
                      fontSize: 12,
                      color: step >= i ? AppColors.ink : AppColors.muted,
                      fontWeight: step >= i ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
