import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/gov_theme.dart';
import '../../../../../l10n/app_localizations.dart';
import '../../logic/annotation_controller.dart';

class AnnotationToolbar extends ConsumerStatefulWidget {
  final bool isFullscreen;
  final VoidCallback onToggleFullscreen;
  final bool editable;

  /// Whether the user may annotate at all (admin, not read-only). When
  /// true but [editable] is false, the bar is in read mode and shows an
  /// Annotate button instead of the drawing tools (Xodo pattern: the
  /// viewer opens for reading; tools are one tap away).
  final bool canAnnotate;
  final VoidCallback? onToggleAnnotate;

  const AnnotationToolbar({
    super.key,
    required this.isFullscreen,
    required this.onToggleFullscreen,
    this.editable = true,
    this.canAnnotate = false,
    this.onToggleAnnotate,
  });

  @override
  ConsumerState<AnnotationToolbar> createState() => _AnnotationToolbarState();
}

class _AnnotationToolbarState extends ConsumerState<AnnotationToolbar> {
  Tool? _popoverTool;

  final Map<String, List<Map<String, String>>> _palettes = {
    'pen': [
      {'value': '#dc2626', 'label': 'colorRed'},
      {'value': '#111827', 'label': 'colorBlack'},
      {'value': '#2563eb', 'label': 'colorBlue'},
      {'value': '#059669', 'label': 'colorGreen'},
    ],
    'highlighter': [
      {'value': '#ffd60a', 'label': 'colorYellow'},
      {'value': '#ff4d4d', 'label': 'colorRed'},
      {'value': '#2fd15c', 'label': 'colorGreen'},
      {'value': '#1e9bff', 'label': 'colorBlue'},
    ],
  };

  String _colorLabel(BuildContext context, String key) {
    final l10n = AppLocalizations.of(context)!;
    return switch (key) {
      'colorRed' => l10n.colorRed,
      'colorBlack' => l10n.colorBlack,
      'colorBlue' => l10n.colorBlue,
      'colorGreen' => l10n.colorGreen,
      'colorYellow' => l10n.colorYellow,
      _ => key,
    };
  }

  List<double> _sizesFor(Tool t) {
    if (t == Tool.highlighter) return [10.0, 16.0, 24.0];
    if (t == Tool.text) return [12.0, 16.0, 20.0, 28.0];
    return [2.0, 4.0, 7.0];
  }

  bool _isCustomizable(Tool tool) =>
      tool == Tool.pen || tool == Tool.highlighter || tool == Tool.line || tool == Tool.rectangle || tool == Tool.text;

  void _onToolPressed(Tool tool) {
    final notifier = ref.read(annotationControllerProvider.notifier);
    final current = ref.read(annotationControllerProvider).tool;

    if (current == tool) {
      // Re-tapping the active customizable tool toggles its color/size
      // popover. Selecting a tool never auto-opens it — the popover
      // popping on every switch was disorienting.
      if (_isCustomizable(tool)) {
        setState(() {
          _popoverTool = _popoverTool == tool ? null : tool;
        });
      }
    } else {
      notifier.setTool(tool);
      // Leaving a customizable tool always dismisses its popover so a
      // stale panel never floats above an unrelated tool.
      setState(() => _popoverTool = null);
    }
  }

  Color _hexToColor(String hex) {
    try {
      var h = hex.replaceAll('#', '');
      if (h.length == 3) h = h.split('').map((c) => c + c).join();
      return Color(int.parse('FF$h', radix: 16));
    } catch (e) {
      if (kDebugMode) debugPrint('Invalid annotation colour "$hex", using default: $e');
      return const Color(0xFF3574F0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(annotationControllerProvider);
    final notifier = ref.read(annotationControllerProvider.notifier);

    // NOTE: the popover must stay in-flow (Column, not an overflowing
    // Positioned): overflowed content paints but never receives taps, so
    // the color/stroke box looked alive yet was untappable.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Popover palette
        if (_popoverTool != null && widget.editable) ...[
          _buildPopover(state, notifier),
          const SizedBox(height: 8),
        ],

        // Floating bottom pill toolbar — horizontally scrollable so the
        // full tool set never overflows narrow phones (was a hard Row
        // overflow ≈500px content on a 360px screen).
        Container(
          constraints: const BoxConstraints(maxWidth: 560),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: context.gov.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.gov.border),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Read mode: one tap enters annotate mode.
              if (!widget.editable && widget.canAnnotate && widget.onToggleAnnotate != null) ...[
                _toolButton(
                  icon: Icons.edit_note_outlined,
                  tooltip: AppLocalizations.of(context)!.toolAnnotate,
                  isSelected: false,
                  onTap: widget.onToggleAnnotate!,
                ),
                _divider(),
              ],
              if (widget.editable) ...[
                // Pan Tool
                _toolButton(
                  icon: Icons.pan_tool_outlined,
                  tooltip: AppLocalizations.of(context)!.toolPan,
                  isSelected: state.tool == Tool.hand,
                  onTap: () => _onToolPressed(Tool.hand),
                ),
                // Pen Tool
                _toolButton(
                  icon: Icons.edit_outlined,
                  tooltip: AppLocalizations.of(context)!.toolPen,
                  isSelected: state.tool == Tool.pen,
                  onTap: () => _onToolPressed(Tool.pen),
                ),
                // Highlighter Tool
                _toolButton(
                  icon: Icons.highlight_outlined,
                  tooltip: AppLocalizations.of(context)!.toolHigh,
                  isSelected: state.tool == Tool.highlighter,
                  onTap: () => _onToolPressed(Tool.highlighter),
                ),
                // Line Tool
                _toolButton(
                  icon: Icons.horizontal_rule_rounded,
                  tooltip: AppLocalizations.of(context)!.toolLine,
                  isSelected: state.tool == Tool.line,
                  onTap: () => _onToolPressed(Tool.line),
                ),
                // Rectangle Tool
                _toolButton(
                  icon: Icons.crop_square_rounded,
                  tooltip: AppLocalizations.of(context)!.toolRect,
                  isSelected: state.tool == Tool.rectangle,
                  onTap: () => _onToolPressed(Tool.rectangle),
                ),
                // Free-text note Tool
                _toolButton(
                  icon: Icons.text_fields_rounded,
                  tooltip: AppLocalizations.of(context)!.toolText,
                  isSelected: state.tool == Tool.text,
                  onTap: () => _onToolPressed(Tool.text),
                ),
                // Eraser Tool
                _toolButton(
                  icon: Icons.cleaning_services_outlined,
                  tooltip: AppLocalizations.of(context)!.toolEraser,
                  isSelected: state.tool == Tool.eraser,
                  onTap: () => _onToolPressed(Tool.eraser),
                ),

                _divider(),

                // Undo
                _actionButton(
                  icon: Icons.undo_rounded,
                  tooltip: AppLocalizations.of(context)!.toolUndo,
                  enabled: state.canUndo,
                  onTap: () {
                    setState(() => _popoverTool = null);
                    notifier.undo();
                  },
                ),
                // Redo
                _actionButton(
                  icon: Icons.redo_rounded,
                  tooltip: AppLocalizations.of(context)!.toolRedo,
                  enabled: state.canRedo,
                  onTap: () {
                    setState(() => _popoverTool = null);
                    notifier.redo();
                  },
                ),

                _divider(),
              ],

              // Zoom Out
              _actionButton(
                icon: Icons.remove_rounded,
                tooltip: AppLocalizations.of(context)!.zoomOutT,
                enabled: true,
                onTap: () => notifier.zoomOut(),
              ),
              // Zoom Level % — tap resets to 100%
              Tooltip(
                message: AppLocalizations.of(context)!.resetZoomT,
                child: InkWell(
                  onTap: () => notifier.resetZoom(),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    // Vertical padding sized for a >=44px hit height (R-14).
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                    child: Text(
                      '${(state.zoom * 100).round()}%',
                      style: TextStyle(
                        color: context.gov.ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
              // Zoom In
              _actionButton(
                icon: Icons.add_rounded,
                tooltip: AppLocalizations.of(context)!.zoomInT,
                enabled: true,
                onTap: () => notifier.zoomIn(),
              ),

              _divider(),

              // Fullscreen
              _actionButton(
                icon: widget.isFullscreen
                    ? Icons.fullscreen_exit_rounded
                    : Icons.fullscreen_rounded,
                tooltip: widget.isFullscreen ? AppLocalizations.of(context)!.exitFullscrT : AppLocalizations.of(context)!.fullscrT,
                enabled: true,
                onTap: widget.onToggleFullscreen,
              ),

              // Annotate mode exit (back to read mode)
              if (widget.editable && widget.onToggleAnnotate != null) ...[
                _divider(),
                _toolButton(
                  icon: Icons.check_rounded,
                  tooltip: AppLocalizations.of(context)!.toolDoneAnnotating,
                  isSelected: false,
                  onTap: widget.onToggleAnnotate!,
                ),
              ],
            ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _divider() {
    return Container(
      width: 1,
      height: 22,
      color: context.gov.border,
      margin: const EdgeInsets.symmetric(horizontal: 5),
    );
  }

  Widget _toolButton({
    required IconData icon,
    required String tooltip,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final t = context.gov;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          onTap: onTap,
          // 44px hit area; the visible chip stays 36px (R-14).
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isSelected ? t.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: isSelected ? t.onAccent : t.ink2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String tooltip,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final t = context.gov;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          onTap: enabled ? onTap : null,
          // 44px hit area; the icon visual is unchanged (R-14).
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 19,
              color: enabled ? t.ink2 : t.borderStrong,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPopover(AnnotationState state, AnnotationController notifier) {
    final tool = _popoverTool!;
    final isHl = tool == Tool.highlighter;
    final palette = isHl ? _palettes['highlighter']! : _palettes['pen']!;
    final currentColor = state.activeColor;
    final currentThickness = state.activeThickness;
    final sizes = _sizesFor(tool);

    final t = context.gov;
    return Container(
      width: 240,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${tool.name.toUpperCase()} ${AppLocalizations.of(context)!.colorHdr}',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: t.ink3,
                  letterSpacing: 0.6,
                ),
              ),
              InkWell(
                onTap: () => setState(() => _popoverTool = null),
                borderRadius: BorderRadius.circular(6),
                // 44px hit area around the small close glyph (R-14).
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(Icons.close_rounded, size: 15, color: t.ink3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: palette.map((c) {
              final hex = c['value']!;
              final color = _hexToColor(hex);
              final isSel = currentColor.toLowerCase() == hex.toLowerCase();

              return Tooltip(
                message: _colorLabel(context, c['label']!),
                child: InkWell(
                  onTap: () => notifier.setColor(hex),
                  borderRadius: BorderRadius.circular(22),
                  // 44px hit area; the visible swatch stays 34px (R-14).
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSel ? t.accent : t.border,
                        width: isSel ? 2.5 : 1.5,
                      ),
                    ),
                    child: isSel
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            // White vanishes on yellow highlighter —
                            // flip to ink on light swatches.
                            color: color.computeLuminance() > 0.5
                                ? const Color(0xFF1F2328)
                                : Colors.white,
                          )
                        : null,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            isHl ? AppLocalizations.of(context)!.widthHdr : AppLocalizations.of(context)!.strokeHdr,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: t.ink3,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: sizes.map((s) {
              final isSel = (currentThickness - s).abs() < 0.5;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => notifier.setThickness(s),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: isSel ? t.accentSoft : t.surface,
                        border: Border.all(
                          color: isSel ? t.accent : t.border,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: (s * 1.5).clamp(4.0, 22.0),
                        height: (s * 0.7).clamp(3.0, 12.0),
                        decoration: BoxDecoration(
                          color: t.ink,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              '${currentThickness.toStringAsFixed(0)} pt',
              style: TextStyle(fontSize: 10, color: t.ink3),
            ),
          ),
        ],
      ),
    );
  }
}
