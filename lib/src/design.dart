/// Design system: per-track colour identity, semantic colours, typography
/// with Burmese line-height, responsive breakpoints and shared components.
///
/// Track identity (identity colour is for bands/chips/progress/selected
/// states, never body text, never the only signal):
///   Korea  cobalt  #2456C8 (+ sky accent)
///   Japan  indigo  #2F4B7C (+ sakura accent, chips only)
///   English teal   #0E7C7B (+ mint accent)
///   China  crimson #B02A30 (+ amber accent, chips only)
/// Semantic correct/wrong/warning are fixed across tracks and distinct
/// from selection (track colour), so "correct" never reads as "selected".
library;

import "package:flutter/material.dart";
import "package:flutter/services.dart" show Clipboard, ClipboardData;

import "logic.dart" show Skill;
import "strings.dart";

/// Keep in sync with pubspec.yaml `version:` (0.4.2+7).
const String kAppVersion = "0.4.2";

/// Breakpoints (logical px): <600 phone, 600-1024 tablet/small window,
/// >1024 desktop.
abstract final class Breakpoints {
  static const double phone = 600;
  static const double desktop = 1024;
  static const double railExtended = 1280;
}

bool isPhoneWidth(double w) => w < Breakpoints.phone;
bool isDesktopWidth(double w) => w > Breakpoints.desktop;

/// Colour identity for one track in one brightness.
class TrackPalette {
  final Color identity; // saturated identity (bands, fills, selected)
  final Color onIdentity;
  final Color accent; // small accents / chips only
  final Color container; // tinted surface for cards/bands
  final Color onContainer;
  const TrackPalette({
    required this.identity,
    required this.onIdentity,
    required this.accent,
    required this.container,
    required this.onContainer,
  });

  static TrackPalette of(String track, Brightness b) {
    final dark = b == Brightness.dark;
    switch (track) {
      case "japan":
        return dark
            ? const TrackPalette(
                identity: Color(0xFF93A8CC),
                onIdentity: Color(0xFF16233C),
                accent: Color(0xFFE58AA5),
                container: Color(0xFF26334D),
                onContainer: Color(0xFFD7E1F2),
              )
            : const TrackPalette(
                identity: Color(0xFF2F4B7C),
                onIdentity: Colors.white,
                accent: Color(0xFFE58AA5),
                container: Color(0xFFE2E9F4),
                onContainer: Color(0xFF1D3157),
              );
      case "english":
        return dark
            ? const TrackPalette(
                identity: Color(0xFF4FB8B5),
                onIdentity: Color(0xFF07302F),
                accent: Color(0xFF8FD8C7),
                container: Color(0xFF173B3A),
                onContainer: Color(0xFFCDEEEB),
              )
            : const TrackPalette(
                identity: Color(0xFF0E7C7B),
                onIdentity: Colors.white,
                accent: Color(0xFF35A58F),
                container: Color(0xFFDDF0EE),
                onContainer: Color(0xFF084F4E),
              );
      case "china":
        return dark
            ? const TrackPalette(
                identity: Color(0xFFE07A7E),
                onIdentity: Color(0xFF3D0E10),
                accent: Color(0xFFD99A2B),
                container: Color(0xFF472326),
                onContainer: Color(0xFFF6D9DA),
              )
            : const TrackPalette(
                identity: Color(0xFFB02A30),
                onIdentity: Colors.white,
                accent: Color(0xFFD99A2B),
                container: Color(0xFFF7E3E3),
                onContainer: Color(0xFF701A1F),
              );
      case "korea":
      default:
        return dark
            ? const TrackPalette(
                identity: Color(0xFF7FA6F0),
                onIdentity: Color(0xFF0E2148),
                accent: Color(0xFF6EC3DF),
                container: Color(0xFF22355C),
                onContainer: Color(0xFFD6E4FC),
              )
            : const TrackPalette(
                identity: Color(0xFF2456C8),
                onIdentity: Colors.white,
                accent: Color(0xFF2E8FC4),
                container: Color(0xFFE0E9FB),
                onContainer: Color(0xFF173A8A),
              );
    }
  }
}

/// Fixed semantic colours (correct / wrong / warning) for both themes.
class Semantic {
  final Color correct, correctTint, onCorrectTint;
  final Color wrong, wrongTint, onWrongTint;
  final Color warning, warningTint, onWarningTint;
  const Semantic({
    required this.correct,
    required this.correctTint,
    required this.onCorrectTint,
    required this.wrong,
    required this.wrongTint,
    required this.onWrongTint,
    required this.warning,
    required this.warningTint,
    required this.onWarningTint,
  });

  static Semantic of(Brightness b) => b == Brightness.dark
      ? const Semantic(
          correct: Color(0xFF5FC97E),
          correctTint: Color(0xFF1C3A26),
          onCorrectTint: Color(0xFFC9F0D4),
          wrong: Color(0xFFF28B82),
          wrongTint: Color(0xFF46211E),
          onWrongTint: Color(0xFFF9DEDB),
          warning: Color(0xFFF2C14E),
          warningTint: Color(0xFF453512),
          onWarningTint: Color(0xFFFBEBC2),
        )
      : const Semantic(
          correct: Color(0xFF1E8E3E),
          correctTint: Color(0xFFE3F4E8),
          onCorrectTint: Color(0xFF14532A),
          wrong: Color(0xFFD93025),
          wrongTint: Color(0xFFFCE8E6),
          onWrongTint: Color(0xFF7A1A12),
          warning: Color(0xFFB26A00),
          warningTint: Color(0xFFFEF3DC),
          onWarningTint: Color(0xFF6B4200),
        );
}

extension SemanticX on BuildContext {
  Semantic get semantic => Semantic.of(Theme.of(this).brightness);
  TrackPalette paletteFor(String track) =>
      TrackPalette.of(track, Theme.of(this).brightness);
}

/// ThemeExtension carrying the active track palette.
class TrackTheme extends ThemeExtension<TrackTheme> {
  final String track;
  final TrackPalette palette;
  const TrackTheme(this.track, this.palette);

  @override
  TrackTheme copyWith({String? track, TrackPalette? palette}) =>
      TrackTheme(track ?? this.track, palette ?? this.palette);

  @override
  TrackTheme lerp(TrackTheme? other, double t) =>
      t < 0.5 ? this : (other ?? this);
}

extension TrackThemeX on BuildContext {
  TrackPalette get trackPalette =>
      Theme.of(this).extension<TrackTheme>()?.palette ??
      TrackPalette.of("korea", Theme.of(this).brightness);
}

final _themeCache = <String, ThemeData>{};

/// Build the app theme. [track] re-themes the accent identity; neutral
/// surfaces stay identical across tracks. Cached: ColorScheme.fromSeed is
/// expensive and TrackScope rebuilds on every screen build.
ThemeData appTheme(Brightness brightness, {String track = "korea"}) =>
    _themeCache.putIfAbsent(
      "$track-${brightness.name}",
      () => _buildAppTheme(brightness, track: track),
    );

ThemeData _buildAppTheme(Brightness brightness, {String track = "korea"}) {
  final dark = brightness == Brightness.dark;
  final palette = TrackPalette.of(track, brightness);
  final base = ColorScheme.fromSeed(
    seedColor: palette.identity,
    brightness: brightness,
  );
  final scheme = base.copyWith(
    primary: palette.identity,
    onPrimary: palette.onIdentity,
    primaryContainer: palette.container,
    onPrimaryContainer: palette.onContainer,
    secondary: palette.accent,
    surface: dark ? const Color(0xFF171A21) : const Color(0xFFF6F7F9),
    onSurface: dark ? const Color(0xFFE8EAF0) : const Color(0xFF191D26),
    surfaceContainerLowest: dark ? const Color(0xFF12141A) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF1C2029) : Colors.white,
    surfaceContainer: dark ? const Color(0xFF21252F) : const Color(0xFFEFF1F5),
    surfaceContainerHigh: dark
        ? const Color(0xFF272C38)
        : const Color(0xFFE7EAF0),
    surfaceContainerHighest: dark
        ? const Color(0xFF2E333F)
        : const Color(0xFFDEE3EC),
    onSurfaceVariant: dark ? const Color(0xFFB9BFCB) : const Color(0xFF4A5163),
    outline: dark ? const Color(0xFF4A5163) : const Color(0xFF9AA1B1),
    outlineVariant: dark ? const Color(0xFF2E333F) : const Color(0xFFE3E6EC),
    error: Semantic.of(brightness).wrong,
  );

  // Burmese stacked glyphs clip at Latin line-heights: body >= 1.6.
  TextStyle st(double size, FontWeight w, double h) => TextStyle(
    fontSize: size,
    fontWeight: w,
    height: h,
    color: scheme.onSurface,
  );
  final textTheme = TextTheme(
    displaySmall: st(32, FontWeight.w700, 1.25),
    headlineSmall: st(24, FontWeight.w700, 1.35),
    titleLarge: st(20, FontWeight.w700, 1.4),
    titleMedium: st(16, FontWeight.w600, 1.45),
    titleSmall: st(14, FontWeight.w600, 1.45),
    bodyLarge: st(16, FontWeight.w400, 1.6),
    bodyMedium: st(15, FontWeight.w400, 1.6),
    bodySmall: st(13, FontWeight.w400, 1.55),
    labelLarge: st(15, FontWeight.w600, 1.4),
    labelMedium: st(13, FontWeight.w600, 1.4),
    labelSmall: st(12, FontWeight.w600, 1.4),
  );

  final radius = BorderRadius.circular(14);
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: "NotoSansMyanmar",
    fontFamilyFallback: const ["Roboto", "Noto Sans", "sans-serif"],
    textTheme: textTheme,
    scaffoldBackgroundColor: scheme.surface,
    extensions: [TrackTheme(track, palette)],
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: st(18, FontWeight.w700, 1.35),
      shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: const TextStyle(
          fontFamily: "NotoSansMyanmar",
          fontSize: 16,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: const TextStyle(
          fontFamily: "NotoSansMyanmar",
          fontSize: 15,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 44),
        textStyle: const TextStyle(
          fontFamily: "NotoSansMyanmar",
          fontSize: 15,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      side: BorderSide(color: scheme.outlineVariant),
      labelStyle: st(13, FontWeight.w600, 1.4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
      fillColor: scheme.surfaceContainerLow,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      titleTextStyle: st(16, FontWeight.w600, 1.45),
      subtitleTextStyle: TextStyle(
        fontFamily: "NotoSansMyanmar",
        fontSize: 13.5,
        height: 1.55,
        color: scheme.onSurfaceVariant,
      ),
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: palette.container,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.all(st(12, FontWeight.w600, 1.3)),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: palette.container,
      selectedIconTheme: IconThemeData(color: palette.identity),
      labelType: NavigationRailLabelType.all,
      selectedLabelTextStyle: st(12, FontWeight.w700, 1.3),
      unselectedLabelTextStyle: st(12, FontWeight.w500, 1.3),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.identity,
      linearTrackColor: palette.container,
      circularTrackColor: palette.container,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      showDragHandle: true,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}

/// Re-theme a subtree for [track] (accent identity only; neutrals shared).
class TrackScope extends StatelessWidget {
  final String track;
  final Widget child;
  const TrackScope({super.key, required this.track, required this.child});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Theme(
      data: appTheme(brightness, track: track),
      child: child,
    );
  }
}

/// Centred, max-width content column. Phone: full width, 16dp padding.
class ContentColumn extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  const ContentColumn({
    super.key,
    required this.child,
    this.maxWidth = 960,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    // Align (not Center) so the column never expands vertically inside
    // bottom bars / scroll views and squeezes siblings to zero height.
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Scrollable page body with centred max width.
class PageScroll extends StatelessWidget {
  final List<Widget> children;
  final double maxWidth;
  final ScrollController? controller;
  const PageScroll({
    super.key,
    required this.children,
    this.maxWidth = 960,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    // Lazy per-child building: a lesson page has many heavy sections
    // (cards, dialogue, checkpoint); building them all in one Column
    // janked scrolling on phone. Each child is its own sliver item.
    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.symmetric(vertical: 16),
      cacheExtent: 900,
      addAutomaticKeepAlives: false,
      itemCount: children.length,
      itemBuilder: (context, i) => ContentColumn(
        maxWidth: maxWidth,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: children[i],
      ),
    );
  }
}

/// Pinned bottom action bar (thumb zone), safe-area aware.
class BottomActionBar extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const BottomActionBar({super.key, required this.child, this.maxWidth = 960});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: ContentColumn(
          maxWidth: maxWidth,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: child,
        ),
      ),
    );
  }
}

/// Consistent empty state: icon, teaching message, one action.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.trackPalette;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: palette.container,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 34, color: palette.identity),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.6, color: scheme.onSurfaceVariant),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onAction,
                  icon: Icon(actionIcon ?? Icons.arrow_forward),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Section heading with optional trailing action.
class SectionHeader extends StatelessWidget {
  final String title;
  final IconData? icon;
  final Widget? trailing;
  const SectionHeader({
    super.key,
    required this.title,
    this.icon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20, color: context.trackPalette.identity),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Small non-tappable metadata tag (visually distinct from filter chips).
class MetaTag extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? color;
  const MetaTag({super.key, required this.label, this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: c),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: c,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Free / Pro chip shown before tap on gated content.
class TierChip extends StatelessWidget {
  final bool pro;
  final S s;
  const TierChip({super.key, required this.pro, required this.s});

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: pro ? sem.warningTint : context.semantic.correctTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            pro ? Icons.lock_outline : Icons.lock_open_outlined,
            size: 13,
            color: pro ? sem.onWarningTint : sem.onCorrectTint,
          ),
          const SizedBox(width: 4),
          Text(
            pro ? s.pro : s.free,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.35,
              color: pro ? sem.onWarningTint : sem.onCorrectTint,
            ),
          ),
          if (!pro) const SizedBox.shrink(),
          // keep scheme referenced for future tint tweaks
          if (scheme.brightness == Brightness.dark) const SizedBox.shrink(),
        ],
      ),
    );
  }
}

/// Progress ring with centred percent (tabular numerals).
class ProgressRing extends StatelessWidget {
  final double fraction;
  final double size;
  final Color? color;
  final String? centerLabel;
  const ProgressRing({
    super.key,
    required this.fraction,
    this.size = 56,
    this.color,
    this.centerLabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.trackPalette.identity;
    final pct = (fraction.clamp(0, 1) * 100).round();
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: fraction.clamp(0, 1),
              strokeWidth: size / 9,
              color: c,
              backgroundColor: c.withValues(alpha: 0.16),
            ),
          ),
          Text(
            centerLabel ?? "$pct%",
            style: TextStyle(
              fontSize: size / 3.6,
              fontWeight: FontWeight.w700,
              height: 1.2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Stat tile: icon, big tabular value, label. Optionally tappable.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color? color;
  final VoidCallback? onTap;
  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.trackPalette.identity;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: c),
              const SizedBox(height: 8),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum OptionState { idle, selected, correct, wrong, dimmed }

/// Answer option tile: letter chip, clear selected state (track colour),
/// semantic correct/wrong after reveal (icon + colour + label upstream).
class OptionTile extends StatelessWidget {
  final int index;
  final String text;
  final OptionState state;
  final VoidCallback? onTap;
  const OptionTile({
    super.key,
    required this.index,
    required this.text,
    this.state = OptionState.idle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sem = context.semantic;
    final palette = context.trackPalette;
    final letter = String.fromCharCode(65 + (index % 26));

    Color bg = scheme.surfaceContainerLow;
    Color border = scheme.outlineVariant;
    double borderWidth = 1;
    Color chipBg = scheme.surfaceContainer;
    Color chipFg = scheme.onSurfaceVariant;
    Widget? trailing;
    switch (state) {
      case OptionState.idle:
        break;
      case OptionState.selected:
        bg = palette.container;
        border = palette.identity;
        borderWidth = 2;
        chipBg = palette.identity;
        chipFg = palette.onIdentity;
        trailing = Icon(Icons.radio_button_checked, color: palette.identity);
      case OptionState.correct:
        bg = sem.correctTint;
        border = sem.correct;
        borderWidth = 2;
        chipBg = sem.correct;
        chipFg = Colors.white;
        trailing = Icon(Icons.check_circle, color: sem.correct);
      case OptionState.wrong:
        bg = sem.wrongTint;
        border = sem.wrong;
        borderWidth = 2;
        chipBg = sem.wrong;
        chipFg = Colors.white;
        trailing = Icon(Icons.cancel, color: sem.wrong);
      case OptionState.dimmed:
        bg = scheme.surfaceContainerLow;
        chipBg = scheme.surfaceContainer;
        trailing = Icon(
          Icons.radio_button_unchecked,
          color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
        );
    }
    final dim = state == OptionState.dimmed;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border, width: borderWidth),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: chipBg,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    letter,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      height: 1.2,
                      color: chipFg,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.55,
                        fontWeight:
                            state == OptionState.selected ||
                                state == OptionState.correct
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: dim
                            ? scheme.onSurface.withValues(alpha: 0.55)
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: trailing,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Correct/wrong feedback panel: icon + label + Burmese explanation.
/// Never colour-only.
class FeedbackPanel extends StatelessWidget {
  final bool correct;
  final String title;
  final String? explanation;
  final String? explanationLabel;
  const FeedbackPanel({
    super.key,
    required this.correct,
    required this.title,
    this.explanation,
    this.explanationLabel,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final fg = correct ? sem.onCorrectTint : sem.onWrongTint;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: correct ? sem.correctTint : sem.wrongTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (correct ? sem.correct : sem.wrong).withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                correct ? Icons.check_circle : Icons.cancel,
                color: correct ? sem.correct : sem.wrong,
                size: 24,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
          if (explanation != null && explanation!.isNotEmpty) ...[
            const SizedBox(height: 8),
            if (explanationLabel != null)
              Text(
                explanationLabel!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                  color: fg,
                ),
              ),
            SelectableText(
              explanation!,
              style: TextStyle(fontSize: 15, height: 1.65, color: fg),
            ),
          ],
        ],
      ),
    );
  }
}

/// Info / message banner with semantic tint.
class MessageBanner extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool isError;
  final bool isSuccess;
  final VoidCallback? onTap;
  const MessageBanner({
    super.key,
    required this.icon,
    required this.text,
    this.isError = false,
    this.isSuccess = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final bg = isError
        ? sem.wrongTint
        : isSuccess
        ? sem.correctTint
        : scheme.surfaceContainer;
    final fg = isError
        ? sem.onWrongTint
        : isSuccess
        ? sem.onCorrectTint
        : scheme.onSurface;
    final content = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 14.5, height: 1.6, color: fg),
            ),
          ),
          if (onTap != null) Icon(Icons.chevron_right, size: 20, color: fg),
        ],
      ),
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: content,
      ),
    );
  }
}

/// External lesson link as a labelled row with copy action (no raw URL).
class LinkRow extends StatelessWidget {
  final String label;
  final String url;
  final S s;
  const LinkRow({
    super.key,
    required this.label,
    required this.url,
    required this.s,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.trackPalette;
    return Card(
      child: ListTile(
        leading: Icon(Icons.school_outlined, color: palette.identity),
        title: Text(label),
        subtitle: Text(
          s.t(
            "Offline app မို့ link ကူးပြီး browser မှာ ဖွင့်ပါ",
            "Offline app — copy the link and open it in your browser",
          ),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.copy_outlined),
          tooltip: s.t("Link ကူးရန်", "Copy link"),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: url));
            if (!context.mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(s.linkCopied)));
          },
        ),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: url));
          if (!context.mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(s.linkCopied)));
        },
      ),
    );
  }
}

/// Horizontal progress bar with tabular count label.
class ProgressHeader extends StatelessWidget {
  final int current; // 1-based display
  final int total;
  final String? trailing;
  const ProgressHeader({
    super.key,
    required this.current,
    required this.total,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              "$current / $total",
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.4,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const Spacer(),
            if (trailing != null)
              Flexible(
                child: Text(
                  trailing!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : (current / total).clamp(0, 1),
            minHeight: 8,
          ),
        ),
      ],
    );
  }
}

/// Format MMK amounts from logic constants: 25000 -> "25,000 MMK".
String fmtMmk(int amount) {
  final raw = amount.toString();
  final buf = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) buf.write(",");
    buf.write(raw[i]);
  }
  return "$buf MMK";
}

/// App mark: rounded square, cobalt-to-teal, translate icon (no emoji).
class AppMark extends StatelessWidget {
  final double size;
  const AppMark({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2456C8), Color(0xFF0E7C7B)],
        ),
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      child: Icon(Icons.translate, color: Colors.white, size: size * 0.52),
    );
  }
}

/// Four-skill icon + label (shared by hub, practice titles).
IconData skillIcon(Skill skill) => switch (skill) {
  Skill.listening => Icons.headphones_outlined,
  Skill.speaking => Icons.record_voice_over_outlined,
  Skill.reading => Icons.menu_book_outlined,
  Skill.writing => Icons.edit_note_outlined,
};

String skillName(Skill skill, S s) => switch (skill) {
  Skill.listening => s.t("Listening · နားထောင်ရန်", "Listening"),
  Skill.speaking => s.t("Speaking · ပြောရန်", "Speaking"),
  Skill.reading => s.t("Reading · ဖတ်ရန်", "Reading"),
  Skill.writing => s.t("Writing · ရေးရန်", "Writing"),
};
