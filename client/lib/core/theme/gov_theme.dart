import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../l10n/app_localizations.dart';

/// YouTrack (JetBrains 2025+ UI) design language:
/// - flat panels (no blur shadows), 1px hairline borders
/// - small radii (4 tags / 6 controls / 8 panels)
/// - dense rows (32-36px), compact type (12-14px), Inter everywhere
/// - JetBrains blue accent, light + dark (Darcula-style) palettes
class GovTokens extends ThemeExtension<GovTokens> {
  final Color canvas;      // app background
  final Color surface;     // panels, cards, bars
  final Color muted;       // subtle filled area (gov100)
  final Color hover;       // hover fill
  final Color border;      // hairline
  final Color borderStrong;
  final Color ink;         // primary text
  final Color ink2;        // secondary text
  final Color ink3;        // muted text / icons
  final Color accent;
  final Color accentDeep;  // accent as text/icon on soft bg
  final Color accentSoft;  // tinted bg (selected nav, tag bg)
  final Color accentSoftStrong;
  final Color onAccent;
  final Color danger, dangerDeep, dangerSoft, dangerLine;
  final Color positive, positiveDeep, positiveSoft, positiveLine;
  final Color warning, warningDeep, warningSoft, warningLine;
  final Color inverted;    // strong pill bg (selected chips, snackbar)
  final Color onInverted;
  final Color scrim;
  final Color stateDraftBg, stateDraftFg;
  final Color stateSubmittedBg, stateSubmittedFg;
  final Color stateReviewBg, stateReviewFg;
  final Color stateReviewedBg, stateReviewedFg;
  final Color sidebarBg, sidebarHover, sidebarActive, sidebarActiveFg;
  final Color rowHover, rowSelected;

  const GovTokens({
    required this.canvas, required this.surface, required this.muted, required this.hover,
    required this.border, required this.borderStrong,
    required this.ink, required this.ink2, required this.ink3,
    required this.accent, required this.accentDeep, required this.accentSoft,
    required this.accentSoftStrong, required this.onAccent,
    required this.danger, required this.dangerDeep, required this.dangerSoft, required this.dangerLine,
    required this.positive, required this.positiveDeep, required this.positiveSoft, required this.positiveLine,
    required this.warning, required this.warningDeep, required this.warningSoft, required this.warningLine,
    required this.inverted, required this.onInverted, required this.scrim,
    required this.stateDraftBg, required this.stateDraftFg,
    required this.stateSubmittedBg, required this.stateSubmittedFg,
    required this.stateReviewBg, required this.stateReviewFg,
    required this.stateReviewedBg, required this.stateReviewedFg,
    required this.sidebarBg, required this.sidebarHover, required this.sidebarActive, required this.sidebarActiveFg,
    required this.rowHover, required this.rowSelected,
  });

  static const light = GovTokens(
    canvas: Color(0xFFF7F8FA),
    surface: Color(0xFFFFFFFF),
    muted: Color(0xFFEEF0F3),
    hover: Color(0xFFF2F3F5),
    border: Color(0xFFE5E7EB),
    borderStrong: Color(0xFFCBD0D6),
    ink: Color(0xFF1F2328),
    ink2: Color(0xFF5F6672),
    ink3: Color(0xFF8B929B),
    accent: Color(0xFF3574F0),
    accentDeep: Color(0xFF2757C4),
    accentSoft: Color(0xFFEAEEFB),
    accentSoftStrong: Color(0xFFD8E2FA),
    onAccent: Color(0xFFFFFFFF),
    danger: Color(0xFFC9372C),
    dangerDeep: Color(0xFFA02C22),
    dangerSoft: Color(0xFFFCEBE9),
    dangerLine: Color(0xFFF5CFCB),
    positive: Color(0xFF1F845A),
    positiveDeep: Color(0xFF166747),
    positiveSoft: Color(0xFFEAF6F0),
    positiveLine: Color(0xFFC2E5D2),
    warning: Color(0xFFB35C00),
    warningDeep: Color(0xFF8A4B00),
    warningSoft: Color(0xFFFFF3E4),
    warningLine: Color(0xFFF5DDBE),
    inverted: Color(0xFF26282C),
    onInverted: Color(0xFFFFFFFF),
    scrim: Color(0xFF17191C),
    stateDraftBg: Color(0xFFEEF0F3), stateDraftFg: Color(0xFF4C5158),
    stateSubmittedBg: Color(0xFFE8EEFB), stateSubmittedFg: Color(0xFF2B5CC7),
    stateReviewBg: Color(0xFFFFF3E4), stateReviewFg: Color(0xFF9A5400),
    stateReviewedBg: Color(0xFFEAF6F0), stateReviewedFg: Color(0xFF1F845A),
    sidebarBg: Color(0xFFF7F8FA),
    sidebarHover: Color(0xFFECEEF1),
    sidebarActive: Color(0xFFE8EEFB),
    sidebarActiveFg: Color(0xFF2757C4),
    rowHover: Color(0xFFF5F6F8),
    rowSelected: Color(0xFFEDF2FD),
  );

  static const dark = GovTokens(
    canvas: Color(0xFF1E1F22),
    surface: Color(0xFF2B2D30),
    muted: Color(0xFF25282B),
    hover: Color(0xFF333639),
    border: Color(0xFF393B40),
    borderStrong: Color(0xFF4E5054),
    ink: Color(0xFFDFE1E5),
    ink2: Color(0xFFA8ADB5),
    ink3: Color(0xFF787E85),
    accent: Color(0xFF548AF7),
    accentDeep: Color(0xFF7AA2FF),
    accentSoft: Color(0xFF2C3B5D),
    accentSoftStrong: Color(0xFF36476E),
    onAccent: Color(0xFF101720),
    danger: Color(0xFFDB5C5C),
    dangerDeep: Color(0xFFE88E8E),
    dangerSoft: Color(0xFF4A2B2B),
    dangerLine: Color(0xFF6B4343),
    positive: Color(0xFF5FAD65),
    positiveDeep: Color(0xFF82C687),
    positiveSoft: Color(0xFF2C4536),
    positiveLine: Color(0xFF3D5A48),
    warning: Color(0xFFE79A3C),
    warningDeep: Color(0xFFF3BC77),
    warningSoft: Color(0xFF4E3A20),
    warningLine: Color(0xFF5F4B27),
    inverted: Color(0xFFE8EAED),
    onInverted: Color(0xFF1F2226),
    scrim: Color(0xFF111214),
    stateDraftBg: Color(0xFF37393D), stateDraftFg: Color(0xFFC9CCD1),
    stateSubmittedBg: Color(0xFF2C3B60), stateSubmittedFg: Color(0xFF7CA6F8),
    stateReviewBg: Color(0xFF4E3A20), stateReviewFg: Color(0xFFF0B165),
    stateReviewedBg: Color(0xFF2C4536), stateReviewedFg: Color(0xFF6FBB74),
    sidebarBg: Color(0xFF1B1C1E),
    sidebarHover: Color(0xFF2A2C2F),
    sidebarActive: Color(0xFF2C3B60),
    sidebarActiveFg: Color(0xFF7CA6FF),
    rowHover: Color(0xFF333639),
    rowSelected: Color(0xFF303D5C),
  );

  @override
  GovTokens copyWith({Color? canvas, Color? surface, Color? muted, Color? hover,
      Color? border, Color? borderStrong, Color? ink, Color? ink2, Color? ink3,
      Color? accent, Color? accentDeep, Color? accentSoft, Color? accentSoftStrong,
      Color? onAccent, Color? danger, Color? dangerDeep, Color? dangerSoft, Color? dangerLine,
      Color? positive, Color? positiveDeep, Color? positiveSoft, Color? positiveLine,
      Color? warning, Color? warningDeep, Color? warningSoft, Color? warningLine,
      Color? inverted, Color? onInverted, Color? scrim,
      Color? stateDraftBg, Color? stateDraftFg,
      Color? stateSubmittedBg, Color? stateSubmittedFg,
      Color? stateReviewBg, Color? stateReviewFg,
      Color? stateReviewedBg, Color? stateReviewedFg,
      Color? sidebarBg, Color? sidebarHover, Color? sidebarActive, Color? sidebarActiveFg,
      Color? rowHover, Color? rowSelected}) {
    return GovTokens(
      canvas: canvas ?? this.canvas, surface: surface ?? this.surface,
      muted: muted ?? this.muted, hover: hover ?? this.hover,
      border: border ?? this.border, borderStrong: borderStrong ?? this.borderStrong,
      ink: ink ?? this.ink, ink2: ink2 ?? this.ink2, ink3: ink3 ?? this.ink3,
      accent: accent ?? this.accent, accentDeep: accentDeep ?? this.accentDeep,
      accentSoft: accentSoft ?? this.accentSoft,
      accentSoftStrong: accentSoftStrong ?? this.accentSoftStrong,
      onAccent: onAccent ?? this.onAccent,
      danger: danger ?? this.danger, dangerDeep: dangerDeep ?? this.dangerDeep,
      dangerSoft: dangerSoft ?? this.dangerSoft, dangerLine: dangerLine ?? this.dangerLine,
      positive: positive ?? this.positive, positiveDeep: positiveDeep ?? this.positiveDeep,
      positiveSoft: positiveSoft ?? this.positiveSoft, positiveLine: positiveLine ?? this.positiveLine,
      warning: warning ?? this.warning, warningDeep: warningDeep ?? this.warningDeep,
      warningSoft: warningSoft ?? this.warningSoft, warningLine: warningLine ?? this.warningLine,
      inverted: inverted ?? this.inverted, onInverted: onInverted ?? this.onInverted,
      scrim: scrim ?? this.scrim,
      stateDraftBg: stateDraftBg ?? this.stateDraftBg, stateDraftFg: stateDraftFg ?? this.stateDraftFg,
      stateSubmittedBg: stateSubmittedBg ?? this.stateSubmittedBg, stateSubmittedFg: stateSubmittedFg ?? this.stateSubmittedFg,
      stateReviewBg: stateReviewBg ?? this.stateReviewBg, stateReviewFg: stateReviewFg ?? this.stateReviewFg,
      stateReviewedBg: stateReviewedBg ?? this.stateReviewedBg, stateReviewedFg: stateReviewedFg ?? this.stateReviewedFg,
      sidebarBg: sidebarBg ?? this.sidebarBg, sidebarHover: sidebarHover ?? this.sidebarHover,
      sidebarActive: sidebarActive ?? this.sidebarActive, sidebarActiveFg: sidebarActiveFg ?? this.sidebarActiveFg,
      rowHover: rowHover ?? this.rowHover, rowSelected: rowSelected ?? this.rowSelected,
    );
  }

  @override
  GovTokens lerp(GovTokens? other, double t) {
    if (other == null) return this;
    Color m(Color a, Color b) => lerpToken(a, b, t);
    return GovTokens(
      canvas: m(canvas, other.canvas), surface: m(surface, other.surface),
      muted: m(muted, other.muted), hover: m(hover, other.hover),
      border: m(border, other.border), borderStrong: m(borderStrong, other.borderStrong),
      ink: m(ink, other.ink), ink2: m(ink2, other.ink2), ink3: m(ink3, other.ink3),
      accent: m(accent, other.accent), accentDeep: m(accentDeep, other.accentDeep),
      accentSoft: m(accentSoft, other.accentSoft),
      accentSoftStrong: m(accentSoftStrong, other.accentSoftStrong),
      onAccent: m(onAccent, other.onAccent),
      danger: m(danger, other.danger), dangerDeep: m(dangerDeep, other.dangerDeep),
      dangerSoft: m(dangerSoft, other.dangerSoft), dangerLine: m(dangerLine, other.dangerLine),
      positive: m(positive, other.positive), positiveDeep: m(positiveDeep, other.positiveDeep),
      positiveSoft: m(positiveSoft, other.positiveSoft), positiveLine: m(positiveLine, other.positiveLine),
      warning: m(warning, other.warning), warningDeep: m(warningDeep, other.warningDeep),
      warningSoft: m(warningSoft, other.warningSoft), warningLine: m(warningLine, other.warningLine),
      inverted: m(inverted, other.inverted), onInverted: m(onInverted, other.onInverted),
      scrim: m(scrim, other.scrim),
      stateDraftBg: m(stateDraftBg, other.stateDraftBg), stateDraftFg: m(stateDraftFg, other.stateDraftFg),
      stateSubmittedBg: m(stateSubmittedBg, other.stateSubmittedBg), stateSubmittedFg: m(stateSubmittedFg, other.stateSubmittedFg),
      stateReviewBg: m(stateReviewBg, other.stateReviewBg), stateReviewFg: m(stateReviewFg, other.stateReviewFg),
      stateReviewedBg: m(stateReviewedBg, other.stateReviewedBg), stateReviewedFg: m(stateReviewedFg, other.stateReviewedFg),
      sidebarBg: m(sidebarBg, other.sidebarBg), sidebarHover: m(sidebarHover, other.sidebarHover),
      sidebarActive: m(sidebarActive, other.sidebarActive), sidebarActiveFg: m(sidebarActiveFg, other.sidebarActiveFg),
      rowHover: m(rowHover, other.rowHover), rowSelected: m(rowSelected, other.rowSelected),
    );
  }

  static Color lerpToken(Color a, Color b, double t) => Color.lerp(a, b, t)!;
}

/// Semantic token accessor: `final t = context.gov;`
extension GovCtxX on BuildContext {
  GovTokens get gov => Theme.of(this).extension<GovTokens>()!;
}

/// One place for motion: fast for feedback, medium for navigation.
class GovMotion {
  GovMotion._();
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 320);
  static const Curve ease = Curves.easeOutCubic;
}

/// Spacing scale — use these instead of ad-hoc numbers.
class GovSpace {
  GovSpace._();
  static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 20, xxl = 28;
  static const double radiusSm = 6, radiusMd = 8, radiusLg = 10, radiusXl = 12;
}

/// Responsive tiers, single source of truth for every screen + shell:
/// - compact: phones, iPad Slide Over, narrow windows (<700)
/// - medium: tablets portrait/landscape, small laptop windows (700–1099)
/// - expanded: desktop / large tablets landscape / big windows (>=1100)
enum GovFormFactor { compact, medium, expanded }

class GovBreakpoints {
  GovBreakpoints._();
  static const double compactMax = 700;
  static const double mediumMax = 1100;

  static GovFormFactor of(double width) => width < compactMax
      ? GovFormFactor.compact
      : width < mediumMax
          ? GovFormFactor.medium
          : GovFormFactor.expanded;

  /// Horizontal padding for the content area per tier.
  static double contentPadding(double width) => switch (of(width)) {
        GovFormFactor.compact => 16,
        GovFormFactor.medium => 20,
        GovFormFactor.expanded => 28,
      };

  /// Max content width per tier (tablets read better slightly narrower).
  static double contentMaxWidth(double width) => switch (of(width)) {
        GovFormFactor.compact => 720,
        GovFormFactor.medium => 880,
        GovFormFactor.expanded => 1200,
      };

  /// Column count for stat/meta grids: e.g. columns(w, 1, 2, 4).
  static int columns(double width, int compact, int medium, int expanded) =>
      switch (of(width)) {
        GovFormFactor.compact => compact,
        GovFormFactor.medium => medium,
        GovFormFactor.expanded => expanded,
      };
}

/// Backend meta rows (categories/departments) vary by endpoint: Laravel
/// paginators, `data`-wrapped lists, or plain lists — and keys drift
/// (`id` vs `code`, `name` vs `label`). These never throw and never
/// return "null", so dropdowns degrade to usable instead of empty/crash.
String govMetaId(Map<String, dynamic> m) =>
    (m['id'] ?? m['code'] ?? m['value'] ?? '').toString();

String govMetaName(Map<String, dynamic> m) =>
    (m['name'] ?? m['label'] ?? m['code'] ?? '').toString();

/// Backend serializes empty PHP arrays as JSON [] instead of {} —
/// any direct `as Map<String, dynamic>` cast then throws
/// "type 'List<dynamic>' is not a subtype of type 'Map<String,dynamic>?'".
/// These never throw: non-map -> empty map, non-list -> empty list.
Map<String, dynamic> govAsMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return Map<String, dynamic>.from(v);
  return <String, dynamic>{};
}

List<dynamic> govAsList(dynamic v) {
  if (v is List) return v;
  if (v is Map) {
    final m = Map<String, dynamic>.from(v);
    for (final key in ['data', 'items']) {
      if (m[key] is List) return m[key] as List;
    }
  }
  return <dynamic>[];
}

/// Single source of truth for "is this notification unread?".
/// Tolerant to backend drift: bool, 0/1 ints, "0"/"1" strings, or a
/// missing flag with `read_at` as fallback. The badge counter and the
/// list item must use this — separate checks drifted apart and the
/// badge silently showed nothing while the list showed unread dots.
bool govIsUnread(Map<String, dynamic> m) {
  final v = m['is_read'];
  if (v is bool) return !v;
  if (v is num) return v == 0;
  if (v is String) {
    final s = v.toLowerCase();
    if (s == 'true' || s == '1') return false;
    if (s == 'false' || s == '0') return true;
  }
  return m['read_at'] == null;
}

/// Unwrap a meta list from any envelope the backend sends: plain list,
/// `{data: [...]}`, Laravel paginator, or `{categories/departments: ...}`.
List<Map<String, dynamic>> govMetaList(dynamic v) {
  if (v is List) {
    return v
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((m) => govMetaId(m).isNotEmpty && govMetaName(m).isNotEmpty)
        .toList();
  }
  if (v is Map) {
    final m = Map<String, dynamic>.from(v);
    for (final key in ['data', 'categories', 'departments', 'items']) {
      if (m[key] != null) {
        final inner = govMetaList(m[key]);
        if (inner.isNotEmpty) return inner;
      }
    }
  }
  return [];
}

/// Text scaling for accessibility: normal (1.0), lg (1.125), xl (1.25)
enum TextScaleLevel { normal, lg, xl }

class TextScaleNotifier extends Notifier<TextScaleLevel> {
  @override
  TextScaleLevel build() => TextScaleLevel.normal;

  void cycle() {
    state = switch (state) {
      TextScaleLevel.normal => TextScaleLevel.lg,
      TextScaleLevel.lg => TextScaleLevel.xl,
      TextScaleLevel.xl => TextScaleLevel.normal,
    };
  }

  void setLevel(TextScaleLevel level) => state = level;

  double get factor => switch (state) {
        TextScaleLevel.normal => 1.0,
        TextScaleLevel.lg => 1.125,
        TextScaleLevel.xl => 1.25,
      };

  String get label => switch (state) {
        TextScaleLevel.normal => 'A',
        TextScaleLevel.lg => 'A+',
        TextScaleLevel.xl => 'A++',
      };
}

final textScaleProvider =
    NotifierProvider<TextScaleNotifier, TextScaleLevel>(TextScaleNotifier.new);

/// Dense YouTrack-ish type ramp. Myanmar glyphs fall back to system
/// fonts via MiSansMyanmar (bundled, offline).
TextTheme _govTextTheme(GovTokens t) {
  const family = 'Inter';
  const fallback = ['MiSansMyanmar'];
  TextStyle s({double? size, FontWeight? weight, Color? color, double? spacing, double? height, List<FontFeature>? features}) =>
      TextStyle(fontFamily: family, fontFamilyFallback: fallback, fontSize: size, fontWeight: weight, color: color, letterSpacing: spacing, height: height, fontFeatures: features);
  return TextTheme(
    displaySmall: s(size: 22, weight: FontWeight.w700, color: t.ink, spacing: -0.4, height: 1.25),
    headlineSmall: s(size: 18, weight: FontWeight.w700, color: t.ink, spacing: -0.2, height: 1.3),
    titleLarge: s(size: 15, weight: FontWeight.w600, color: t.ink, height: 1.35),
    titleMedium: s(size: 13.5, weight: FontWeight.w600, color: t.ink, height: 1.4),
    titleSmall: s(size: 12.5, weight: FontWeight.w600, color: t.ink, height: 1.4),
    bodyLarge: s(size: 14, color: t.ink, height: 1.5),
    bodyMedium: s(size: 13.5, color: t.ink2, height: 1.5),
    bodySmall: s(size: 12.5, color: t.ink2, height: 1.45),
    labelLarge: s(size: 13, weight: FontWeight.w600, color: t.ink),
    labelMedium: s(size: 11.5, weight: FontWeight.w600, color: t.ink2, spacing: 0.6),
    labelSmall: s(size: 10.5, weight: FontWeight.w700, color: t.ink3, spacing: 0.8),
  );
}

class GovTheme {
  GovTheme._();

  static ThemeData _build(GovTokens t, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: t.accent,
      onPrimary: t.onAccent,
      primaryContainer: t.accentSoft,
      onPrimaryContainer: t.accentDeep,
      secondary: t.accent,
      onSecondary: t.onAccent,
      secondaryContainer: t.accentSoft,
      onSecondaryContainer: t.accentDeep,
      tertiary: t.ink2,
      error: t.danger,
      onError: Colors.white,
      surface: t.surface,
      onSurface: t.ink,
      surfaceContainerLowest: t.surface,
      surfaceContainerLow: t.canvas,
      surfaceContainer: t.muted,
      surfaceContainerHigh: t.hover,
      surfaceContainerHighest: t.border,
      outline: t.borderStrong,
      outlineVariant: t.border,
      onSurfaceVariant: t.ink2,
      inverseSurface: t.inverted,
      onInverseSurface: t.onInverted,
      surfaceTint: Colors.transparent,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [t],
      scaffoldBackgroundColor: t.canvas,
      textTheme: _govTextTheme(t),
      appBarTheme: AppBarTheme(
        backgroundColor: t.surface,
        foregroundColor: t.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 15, fontWeight: FontWeight.w600, color: t.ink),
        iconTheme: IconThemeData(color: t.ink2, size: 21),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: t.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: t.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: t.accent, width: 1.5)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: t.danger)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: t.danger, width: 1.5)),
        hintStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, color: t.ink3),
        labelStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, color: t.ink2),
        prefixIconColor: t.ink3,
        suffixIconColor: t.ink3,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.accent,
          foregroundColor: t.onAccent,
          minimumSize: const Size(48, 34),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          textStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.muted,
          foregroundColor: t.ink,
          minimumSize: const Size(48, 34),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          textStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.ink,
          minimumSize: const Size(48, 34),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          side: BorderSide(color: t.borderStrong),
          textStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.accent,
          minimumSize: const Size(44, 32),
          textStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(36, 36), foregroundColor: t.ink2),
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: t.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: t.muted,
        selectedColor: t.accentSoft,
        checkmarkColor: t.accentDeep,
        labelStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 12, fontWeight: FontWeight.w600, color: t.ink),
        secondaryLabelStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 12, fontWeight: FontWeight.w600, color: t.accentDeep),
        side: BorderSide(color: t.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: t.ink,
        unselectedLabelColor: t.ink2,
        labelStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, fontWeight: FontWeight.w500),
        indicatorColor: t.accent,
        dividerColor: t.border,
        indicatorSize: TabBarIndicatorSize.label,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: t.inverted,
        contentTextStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], color: t.onInverted, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        titleTextStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 15, fontWeight: FontWeight.w600, color: t.ink),
        contentTextStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, height: 1.5, color: t.ink2),
      ),
      dividerTheme: DividerThemeData(color: t.border, thickness: 1, space: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: t.accent, linearTrackColor: t.muted),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.surface,
        indicatorColor: t.accentSoft,
        surfaceTintColor: Colors.transparent,
        height: 64,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontFamily: 'Inter',
              fontFamilyFallback: const ['MiSansMyanmar'],
              fontSize: 11,
              fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
              color: states.contains(WidgetState.selected) ? t.accentDeep : t.ink3,
            )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 21,
              color: states.contains(WidgetState.selected) ? t.accentDeep : t.ink3,
            )),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: t.sidebarBg,
        indicatorColor: t.sidebarActive,
        selectedIconTheme: IconThemeData(color: t.sidebarActiveFg, size: 21),
        unselectedIconTheme: IconThemeData(color: t.ink3, size: 21),
        selectedLabelTextStyle: TextStyle(color: t.sidebarActiveFg, fontSize: 11, fontWeight: FontWeight.w600),
        unselectedLabelTextStyle: TextStyle(color: t.ink3, fontSize: 11, fontWeight: FontWeight.w500),
        groupAlignment: 0,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: t.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: t.border)),
        textStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, color: t.ink),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: t.inverted, borderRadius: BorderRadius.circular(4)),
        textStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], color: t.onInverted, fontSize: 11),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        waitDuration: const Duration(milliseconds: 500),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: Color(0xFFC9372C),
        textColor: Colors.white,
        textStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 11, height: 1),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: TextStyle(fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar'], fontSize: 13, color: t.ink),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? t.accent : t.borderStrong),
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? t.onAccent : t.surface),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? t.accent : Colors.transparent),
        side: BorderSide(color: t.borderStrong, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
      ),
    );
  }

  static ThemeData get lightTheme => _build(GovTokens.light, Brightness.light);
  static ThemeData get darkTheme => _build(GovTokens.dark, Brightness.dark);
}

/// Monospace-ish ID text (document numbers): tabular figures.
const govMonoStyle = TextStyle(
  fontFamily: 'Inter',
  fontFamilyFallback: ['MiSansMyanmar'],
  fontFeatures: [FontFeature.tabularFigures()],
);

/// YouTrack-style state tag: flat 4px radius, 11px semibold, no icon.
class GovStatusBadge extends StatelessWidget {
  final String status;
  final bool isNew;

  const GovStatusBadge({super.key, required this.status, this.isNew = false});

  (Color, Color) _pair(GovTokens t) {
    if (isNew) return (t.danger, Colors.white);
    final s = status.toUpperCase().replaceAll('-', '_');
    return switch (s) {
      'SUBMITTED' => (t.stateSubmittedBg, t.stateSubmittedFg),
      'UNDER_REVIEW' => (t.stateReviewBg, t.stateReviewFg),
      'REVIEWED' => (t.stateReviewedBg, t.stateReviewedFg),
      'DRAFT' => (t.stateDraftBg, t.stateDraftFg),
      'TRASH' => (t.muted, t.ink2),
      _ => (t.stateDraftBg, t.stateDraftFg),
    };
  }

  String _label(BuildContext context, String s) {
    final l10n = AppLocalizations.of(context);
    final key = status.toUpperCase().replaceAll('-', '_');
    if (isNew) return l10n?.newTag ?? 'NEW';
    return switch (key) {
      'SUBMITTED' => l10n?.stateSubmitted ?? key,
      'UNDER_REVIEW' => l10n?.stateReview ?? key,
      'REVIEWED' => l10n?.stateReviewed ?? key,
      'TRASH' => l10n?.stateTrash ?? key,
      'DRAFT' => l10n?.stateDraft ?? key,
      _ => key,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final (bg, fg) = _pair(t);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(
        _label(context, status),
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.2, fontFamily: 'Inter', fontFamilyFallback: const ['MiSansMyanmar']),
      ),
    );
  }
}

/// Back-compat button API, powered by the dense Material theme.
class GovButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final bool isPrimary;
  final bool isDanger;
  final bool isFullWidth;
  final bool isLoading;

  const GovButton({super.key, required this.onPressed, required this.child, this.isPrimary = false, this.isDanger = false, this.isFullWidth = false, this.isLoading = false});

  factory GovButton.primary({Key? key, required VoidCallback? onPressed, required Widget child, bool isFullWidth = false, bool isLoading = false}) =>
      GovButton(key: key, onPressed: onPressed, isPrimary: true, isFullWidth: isFullWidth, isLoading: isLoading, child: child);

  factory GovButton.secondary({Key? key, required VoidCallback? onPressed, required Widget child, bool isFullWidth = false, bool isLoading = false}) =>
      GovButton(key: key, onPressed: onPressed, isPrimary: false, isFullWidth: isFullWidth, isLoading: isLoading, child: child);

  factory GovButton.danger({Key? key, required VoidCallback? onPressed, required Widget child, bool isFullWidth = false, bool isLoading = false}) =>
      GovButton(key: key, onPressed: onPressed, isDanger: true, isFullWidth: isFullWidth, isLoading: isLoading, child: child);

  @override
  Widget build(BuildContext context) {
    final loadingChild = const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2));
    Widget btn;
    if (isDanger) {
      btn = FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: context.gov.danger,
          foregroundColor: Colors.white,
        ),
        child: isLoading ? loadingChild : child,
      );
    } else if (isPrimary) {
      btn = FilledButton(onPressed: isLoading ? null : onPressed, child: isLoading ? loadingChild : child);
    } else {
      btn = OutlinedButton(onPressed: isLoading ? null : onPressed, child: isLoading ? loadingChild : child);
    }
    if (isFullWidth) return SizedBox(width: double.infinity, child: btn);
    return btn;
  }
}

/// Flat YouTrack panel: 1px border, 8px radius, no shadow.
class GovCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const GovCard({super.key, required this.child, this.padding = const EdgeInsets.all(GovSpace.lg), this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.border),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), child: card),
    );
  }
}

/// Page header: title + optional subtitle + optional action. One pattern
/// everywhere so non-technical users always know where they are.
class GovPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;

  const GovPageHeader({super.key, required this.title, this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: text.displaySmall),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: text.bodySmall),
              ],
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ],
    );
  }
}

/// Small caps section label ("RECENT DOCUMENTS").
class GovSectionLabel extends StatelessWidget {
  final String label;
  final Widget? trailing;
  const GovSectionLabel(this.label, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label.toUpperCase(), style: Theme.of(context).textTheme.labelSmall),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Search field with icon + clear button, dense height, debounced by caller.
class GovSearchField extends StatefulWidget {
  final ValueChanged<String> onChanged;
  final String hint;
  final TextEditingController? controller;

  const GovSearchField({super.key, required this.onChanged, this.hint = 'Search…', this.controller});

  @override
  State<GovSearchField> createState() => _GovSearchFieldState();
}

class _GovSearchFieldState extends State<GovSearchField> {
  // The fallback controller lives in state: previously a new one was
  // allocated inside build() on every rebuild, churning controller identity
  // (and dropping the _SearchInner listener registration with it).
  TextEditingController? _owned;

  TextEditingController get _ctrl => widget.controller ?? (_owned ??= TextEditingController());

  @override
  void dispose() {
    _owned?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _SearchInner(
      controller: _ctrl,
      owned: widget.controller == null,
      hint: widget.hint,
      onChanged: widget.onChanged,
    );
  }
}

class _SearchInner extends StatefulWidget {
  final TextEditingController controller;
  final bool owned;
  final String hint;
  final ValueChanged<String> onChanged;
  const _SearchInner({required this.controller, required this.owned, required this.hint, required this.onChanged});

  @override
  State<_SearchInner> createState() => _SearchInnerState();
}

class _SearchInnerState extends State<_SearchInner> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
  }

  void _onText() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    // The controller is owned (and disposed) by GovSearchField's state or by
    // the caller — never here.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      onChanged: widget.onChanged,
      style: const TextStyle(fontFamily: 'Inter', fontFamilyFallback: ['MiSansMyanmar'], fontSize: 13),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search_rounded, size: 18),
        prefixIconConstraints: const BoxConstraints(minWidth: 36),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        suffixIcon: widget.controller.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.clear_rounded, size: 16),
                tooltip: AppLocalizations.of(context)?.clearSearchT ?? 'Clear search',
                onPressed: () {
                  widget.controller.clear();
                  widget.onChanged('');
                },
              ),
      ),
    );
  }
}

/// Pulsing skeleton block — layout-stable loading (no spinner flash).
/// [pulse] lets a parent (GovListSkeleton) share one controller between
/// many blocks: one ticker + layer-only opacity updates, no rebuilds.
class GovSkeleton extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;
  final Animation<double>? pulse;
  const GovSkeleton({super.key, this.width, this.height = 14, this.radius = 4, this.pulse});

  @override
  State<GovSkeleton> createState() => _GovSkeletonState();
}

class _GovSkeletonState extends State<GovSkeleton> with SingleTickerProviderStateMixin {
  // Created ONLY when no shared pulse is supplied — previously every block
  // spun up its own repeating controller even when the parent passed one,
  // so a 6-row skeleton ran ~19 tickers at once.
  AnimationController? _c;

  @override
  void initState() {
    super.initState();
    if (widget.pulse == null) {
      _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(GovSkeleton old) {
    super.didUpdateWidget(old);
    if (widget.pulse == null && _c == null) {
      _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
    } else if (widget.pulse != null && _c != null) {
      _c!.dispose();
      _c = null;
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final block = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(color: t.muted, borderRadius: BorderRadius.circular(widget.radius)),
    );
    // ponytail: FadeTransition = layer-only opacity, no per-tick rebuild
    // (AnimatedBuilder+Opacity rebuilt the subtree every tick).
    return FadeTransition(
      opacity: widget.pulse ?? _c!,
      child: block,
    );
  }
}

/// List skeleton: N rounded rows sharing ONE pulse controller.
class GovListSkeleton extends StatefulWidget {
  final int rows;
  const GovListSkeleton({super.key, this.rows = 5});

  @override
  State<GovListSkeleton> createState() => _GovListSkeletonState();
}

class _GovListSkeletonState extends State<GovListSkeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return Column(
      children: List.generate(
        widget.rows,
        (i) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: t.surface, border: Border.all(color: t.border), borderRadius: BorderRadius.circular(8)),
          child: FadeTransition(
            opacity: _c,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GovSkeleton(width: 220, height: 13, pulse: _c),
                const SizedBox(height: 8),
                GovSkeleton(width: 140, height: 11, pulse: _c),
                const SizedBox(height: 8),
                GovSkeleton(height: 11, pulse: _c),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Friendly empty state: big icon, plain-language title, one clear action.
class GovEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const GovEmptyState({super.key, required this.icon, required this.title, required this.subtitle, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = context.gov;
    return GovCard(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(color: t.accentSoft, borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 24, color: t.accentDeep),
          ),
          const SizedBox(height: 12),
          Text(title, style: text.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(subtitle, style: text.bodySmall, textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

/// Friendly error with retry — used by every list screen.
class GovErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const GovErrorView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final t = context.gov;
    return GovCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(color: t.dangerSoft, borderRadius: BorderRadius.circular(8)),
            child: Icon(Icons.cloud_off_outlined, size: 24, color: t.danger),
          ),
          const SizedBox(height: 12),
          Text(l10n?.loadFailT ?? 'Something didn’t load', style: text.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text(message, style: text.bodySmall, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded, size: 16), label: Text(l10n?.retryB ?? 'Try again')),
        ],
      ),
    );
  }
}

/// Dense issue row (YouTrack list item): leading icon tile + title +
/// mono number + meta + state tag + chevron. Border-only, no blur.
class GovDocTile extends StatelessWidget {
  final String title;
  final String documentNumber;
  final String meta;
  final String status;
  final bool isNew;
  final VoidCallback onTap;
  final Widget? trailingAction;

  const GovDocTile({
    super.key,
    required this.title,
    required this.documentNumber,
    required this.meta,
    required this.status,
    this.isNew = false,
    required this.onTap,
    this.trailingAction,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: isNew ? t.accent : t.border, width: isNew ? 1.4 : 1),
        borderRadius: BorderRadius.circular(8),
      ),
      // ponytail: hardEdge + no shadow — tiles repeat per row; antiAlias
      // clip + blur per row janked every list scroll on all devices.
      clipBehavior: Clip.hardEdge,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 34, height: 34,
                  decoration: BoxDecoration(
                    color: isNew ? t.accent : t.accentSoft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(Icons.picture_as_pdf_outlined, size: 17, color: isNew ? t.onAccent : t.accentDeep),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleMedium?.copyWith(fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text(documentNumber,
                              style: const TextStyle(fontFamily: 'Inter', fontFamilyFallback: ['MiSansMyanmar'], fontFeatures: [FontFeature.tabularFigures()], fontSize: 11, color: Color(0xFF8B929B))),
                          if (meta.isNotEmpty) ...[
                            const Text('  ·  ', style: TextStyle(fontSize: 11, color: Color(0xFFC9CDD3))),
                            Expanded(child: Text(meta, style: text.bodySmall?.copyWith(fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GovStatusBadge(status: status, isNew: isNew),
                if (trailingAction != null) ...[const SizedBox(width: 8), trailingAction!]
                else const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.chevron_right_rounded, color: Color(0xFFC0C4CA), size: 20)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact stat tile: tinted icon, big number, label, tap-through.
class GovStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final Color tint;
  final VoidCallback onTap;

  const GovStatCard({super.key, required this.icon, required this.label, required this.count, required this.tint, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = context.gov;
    return Material(
      color: t.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: t.border)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                child: Icon(icon, color: tint, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('$count', style: text.headlineSmall?.copyWith(fontSize: 19, fontFeatures: const [FontFeature.tabularFigures()])),
                    Text(label, style: text.bodySmall?.copyWith(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings-style row: tinted icon tile + label + chevron. One obvious
/// row per action for non-technical users.
class GovMenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final Color tint;
  final VoidCallback? onTap;
  final bool destructive;

  const GovMenuRow({
    super.key,
    required this.icon,
    required this.label,
    this.subtitle,
    required this.tint,
    this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = context.gov;
    final fg = destructive ? t.danger : t.ink;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 32, height: 32,
                decoration: BoxDecoration(
                  color: destructive ? t.dangerSoft : tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: destructive ? t.danger : tint, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.titleMedium?.copyWith(color: fg, fontSize: 13)),
                    if (subtitle != null)
                      Text(subtitle!, style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFFC0C4CA), size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

/// Text-only wordmark: "Secure" in ink + "Review" in accent, with an
/// optional tracking-wide eyebrow underneath.
class GovWordmark extends StatelessWidget {
  final double fontSize;
  final bool light;
  final bool compact;
  final EdgeInsetsGeometry padding;
  const GovWordmark({
    super.key,
    this.fontSize = 16,
    this.light = false,
    this.compact = false,
    this.padding = const EdgeInsets.symmetric(vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ink = light ? Colors.white : context.gov.ink;
    final accent = light ? const Color(0xFF7AA2FF) : context.gov.accent;
    final sub = light ? const Color(0xFFA8ADB5) : context.gov.ink3;
    final body = compact
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'Secure', style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: fontSize)),
                  TextSpan(text: 'Review', style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: fontSize)),
                ]),
              ),
              const SizedBox(height: 2),
              Text(l10n?.brandDocs ?? 'DOCS', style: TextStyle(color: sub, fontSize: 8.5, fontWeight: FontWeight.w700, letterSpacing: 2)),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'Secure', style: TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: fontSize, letterSpacing: -0.3)),
                  TextSpan(text: 'Review', style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: fontSize, letterSpacing: -0.3)),
                ]),
              ),
              const SizedBox(height: 2),
              Text(l10n?.brandSecureInternal ?? 'SECURE · INTERNAL', style: TextStyle(color: sub, fontSize: 8.5, fontWeight: FontWeight.w700, letterSpacing: 1)),
            ],
          );
    return Padding(padding: padding, child: body);
  }
}

/// Numbered pagination bar shared by inbox + document lists:
/// "Page x of y" + Prev / windowed numbers / Next + total count.
class GovPagination extends StatelessWidget {
  final int page;
  final int lastPage;
  final int total;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final ValueChanged<int> onJump;
  const GovPagination({
    super.key,
    required this.page,
    required this.lastPage,
    required this.total,
    required this.onJump,
    this.onPrev,
    this.onNext,
  });

  List<int> _window() {
    if (lastPage <= 5) return List.generate(lastPage, (i) => i + 1);
    if (page <= 3) return [1, 2, 3, 4, lastPage];
    if (page >= lastPage - 2) return [1, lastPage - 3, lastPage - 2, lastPage - 1, lastPage];
    return [1, page - 1, page, page + 1, lastPage];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = context.gov;
    final nums = _window();
    final smallBtn = OutlinedButton.styleFrom(
      minimumSize: const Size(30, 28),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      side: BorderSide(color: t.border),
      foregroundColor: t.ink2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    );
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton(
              onPressed: onPrev,
              style: smallBtn,
              child: Text(l10n?.prevB ?? '← Prev'),
            ),
            for (var i = 0; i < nums.length; i++) ...[
              if (i > 0 && nums[i] - nums[i - 1] > 1)
                Text('…', style: TextStyle(color: t.ink3, fontSize: 12)),
              nums[i] == page
                  ? Container(
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: t.inverted,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text('${nums[i]}',
                          style: TextStyle(color: t.onInverted, fontSize: 12, fontWeight: FontWeight.w600)),
                    )
                  : OutlinedButton(
                      onPressed: () => onJump(nums[i]),
                      style: smallBtn,
                      child: Text('${nums[i]}'),
                    ),
            ],
            OutlinedButton(
              onPressed: onNext,
              style: smallBtn,
              child: Text(l10n?.nextB ?? 'Next →'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(l10n?.pageOf(page, lastPage, total) ?? 'Page $page of $lastPage · $total total',
            style: TextStyle(fontSize: 12, color: t.ink3)),
      ],
    );
  }
}

/// Department chip with fully explicit colors: selected = soft blue pill
/// with deep accent text; idle = muted pill. Explicit under both themes —
/// under some Material3 color combinations the label silently blends into
/// the pill and reads as an empty chip.
class GovDeptChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool locked;
  final String? tooltip;
  final ValueChanged<bool> onSelected;
  const GovDeptChip({
    super.key,
    required this.label,
    required this.selected,
    this.locked = false,
    this.tooltip,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    final sideColor = selected
        ? t.accent
        : locked
            ? t.warning
            : t.border;
    final chip = FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? t.accentDeep : t.ink2,
          fontFamily: 'Inter',
          fontFamilyFallback: const ['MiSansMyanmar'],
        ),
      ),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      selectedColor: t.accentSoft,
      backgroundColor: t.surface,
      side: BorderSide(color: sideColor),
      avatar: locked
          ? Icon(Icons.lock_outline_rounded, size: 12, color: selected ? t.warningDeep : t.warning)
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4), side: BorderSide(color: sideColor)),
    );
    if (tooltip == null || tooltip!.isEmpty) return chip;
    return Tooltip(message: tooltip!, child: chip);
  }
}

/// Compact table action: 28px target that fits narrow columns and wraps
/// instead of overflowing the row. Use inside table cells — never full-size
/// GovButtons there (three of those overflow a tablet column by ~100px).
class GovTableAction extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool danger;
  const GovTableAction({super.key, required this.label, required this.onPressed, this.danger = false});

  @override
  Widget build(BuildContext context) {
    final t = context.gov;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 28),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        foregroundColor: danger ? t.danger : t.ink2,
        side: BorderSide(color: danger ? t.dangerLine : t.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
      child: Text(label),
    );
  }
}

/// Smooth route transition for go_router. Slide + nested AnimatedSwitchers
/// composited two pages per frame and janked on all devices, and a pure
/// fade-in cross-blended the incoming page over the still-opaque outgoing
/// page (old content showed through, then popped out). Now: the incoming
/// page fades in with a barely-there rise while the outgoing page fades out
/// via [secondaryAnimation], and routed screens paint their own opaque
/// canvas background, so the blend is background-over-background, never
/// content-over-content. Animations are built with drive()/Tween chains —
/// no CurvedAnimation is allocated per navigation (the old one leaked).
Page<dynamic> govPage({required LocalKey key, required Widget child}) {
  return CustomTransitionPage(
    key: key,
    child: child,
    opaque: true,
    transitionDuration: GovMotion.medium,
    reverseTransitionDuration: GovMotion.fast,
    transitionsBuilder: (context, animation, secondary, child) {
      final curved = animation.drive(CurveTween(curve: GovMotion.ease));
      final fadeOut = secondary.drive(
        Tween<double>(begin: 1, end: 0).chain(CurveTween(curve: GovMotion.ease)),
      );
      return FadeTransition(
        opacity: fadeOut,
        child: SlideTransition(
          position: curved.drive(
            Tween<Offset>(begin: const Offset(0, 0.015), end: Offset.zero),
          ),
          child: FadeTransition(opacity: curved, child: child),
        ),
      );
    },
  );
}


