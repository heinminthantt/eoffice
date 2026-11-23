import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/pdf/pdf_engine.dart';
import 'annotation_commands.dart';

enum Tool { hand, pen, highlighter, line, rectangle, text, eraser }

class AnnotationState {
  final List<AnnotationStroke> strokes;
  final List<AnnotationCommand> undoStack;
  final List<AnnotationCommand> redoStack;
  final Tool tool;
  final String penColor;
  final double penThickness;
  final String hlColor;
  final double hlThickness;
  final String lineColor;
  final double lineThickness;
  final String shapeColor;
  final double shapeThickness;
  final String textColor;
  final double textFontSize;
  final int currentPage; // 1-based
  final double zoom;
  final bool isDirty;

  /// The document these strokes belong to. Strokes are only ever rendered
  /// or saved while the controller is bound to that same document (R-1).
  final String? documentId;

  const AnnotationState({
    this.strokes = const [],
    this.undoStack = const [],
    this.redoStack = const [],
    this.documentId,
    // Hand first: the page list scrolls on open. Pen-first trapped users
    // who couldn't scroll until they discovered the pan tool.
    this.tool = Tool.hand,
    this.penColor = '#dc2626',
    this.penThickness = 3.0,
    this.hlColor = '#ffd60a',
    this.hlThickness = 16.0,
    this.lineColor = '#dc2626',
    this.lineThickness = 3.0,
    this.shapeColor = '#2563eb',
    this.shapeThickness = 3.0,
    this.textColor = '#111827',
    this.textFontSize = 16.0,
    this.currentPage = 1,
    this.zoom = 1.0,
    this.isDirty = false,
  });

  String get activeColor {
    if (tool == Tool.highlighter) return hlColor;
    if (tool == Tool.line) return lineColor;
    if (tool == Tool.rectangle) return shapeColor;
    if (tool == Tool.text) return textColor;
    return penColor;
  }

  double get activeThickness {
    if (tool == Tool.highlighter) return hlThickness;
    if (tool == Tool.line) return lineThickness;
    if (tool == Tool.rectangle) return shapeThickness;
    if (tool == Tool.text) return textFontSize;
    return penThickness;
  }

  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;

  AnnotationState copyWith({
    List<AnnotationStroke>? strokes,
    List<AnnotationCommand>? undoStack,
    List<AnnotationCommand>? redoStack,
    Tool? tool,
    String? penColor,
    double? penThickness,
    String? hlColor,
    double? hlThickness,
    String? lineColor,
    double? lineThickness,
    String? shapeColor,
    double? shapeThickness,
    String? textColor,
    double? textFontSize,
    int? currentPage,
    double? zoom,
    bool? isDirty,
    String? documentId,
  }) =>
      AnnotationState(
        strokes: strokes ?? this.strokes,
        undoStack: undoStack ?? this.undoStack,
        redoStack: redoStack ?? this.redoStack,
        documentId: documentId ?? this.documentId,
        tool: tool ?? this.tool,
        penColor: penColor ?? this.penColor,
        penThickness: penThickness ?? this.penThickness,
        hlColor: hlColor ?? this.hlColor,
        hlThickness: hlThickness ?? this.hlThickness,
        lineColor: lineColor ?? this.lineColor,
        lineThickness: lineThickness ?? this.lineThickness,
        shapeColor: shapeColor ?? this.shapeColor,
        shapeThickness: shapeThickness ?? this.shapeThickness,
        textColor: textColor ?? this.textColor,
        textFontSize: textFontSize ?? this.textFontSize,
        currentPage: currentPage ?? this.currentPage,
        zoom: zoom ?? this.zoom,
        isDirty: isDirty ?? this.isDirty,
      );
}

class AnnotationController extends Notifier<AnnotationState> {
  /// Gesture token of the eraser drag currently feeding [addStroke], so
  /// every move event of one drag coalesces into a single undoable
  /// command. Reset when any other mutation happens.
  Object? _eraserGesture;

  @override
  AnnotationState build() => const AnnotationState();

  /// Bind the controller to [documentId] before a document is shown.
  ///
  /// Returns true when a DIFFERENT document was bound before: all strokes,
  /// redo history, page and zoom are then reset, so unsaved work from the
  /// previous document can never render over — or be saved against — this
  /// one. Tool/colour/thickness are user preferences and are kept.
  /// Re-entering the SAME document keeps its unsaved strokes untouched.
  bool beginDocument(String documentId) {
    if (state.documentId == documentId) return false;
    state = AnnotationState(
      documentId: documentId,
      tool: state.tool,
      penColor: state.penColor,
      penThickness: state.penThickness,
      hlColor: state.hlColor,
      hlThickness: state.hlThickness,
      lineColor: state.lineColor,
      lineThickness: state.lineThickness,
    );
    return true;
  }

  bool isBoundTo(String documentId) => state.documentId == documentId;

  void setTool(Tool t) => state = state.copyWith(tool: t);

  void setColor(String c) {
    if (state.tool == Tool.highlighter) {
      state = state.copyWith(hlColor: c);
    } else if (state.tool == Tool.line) {
      state = state.copyWith(lineColor: c);
    } else if (state.tool == Tool.rectangle) {
      state = state.copyWith(shapeColor: c);
    } else if (state.tool == Tool.text) {
      state = state.copyWith(textColor: c);
    } else {
      state = state.copyWith(penColor: c);
    }
  }

  void setThickness(double v) {
    if (state.tool == Tool.highlighter) {
      state = state.copyWith(hlThickness: v);
    } else if (state.tool == Tool.line) {
      state = state.copyWith(lineThickness: v);
    } else if (state.tool == Tool.rectangle) {
      state = state.copyWith(shapeThickness: v);
    } else if (state.tool == Tool.text) {
      state = state.copyWith(textFontSize: v.clamp(8.0, 48.0).toDouble());
    } else {
      state = state.copyWith(penThickness: v);
    }
  }

  void setPage(int p) => state = state.copyWith(currentPage: p);

  void zoomIn() {
    final next = (state.zoom + 0.15).clamp(0.5, 2.5);
    state = state.copyWith(zoom: next);
  }

  void zoomOut() {
    final next = (state.zoom - 0.15).clamp(0.5, 2.5);
    state = state.copyWith(zoom: next);
  }

  void resetZoom() => state = state.copyWith(zoom: 1.0);
  void setZoom(double z) => state = state.copyWith(zoom: z.clamp(0.5, 2.5));
  void markClean() => state = state.copyWith(isDirty: false);

  /// Snapshot of the per-tool settings, for persistence across sessions.
  Map<String, dynamic> toolSettingsSnapshot() => {
        'tool': state.tool.name,
        'penColor': state.penColor,
        'penThickness': state.penThickness,
        'hlColor': state.hlColor,
        'hlThickness': state.hlThickness,
        'lineColor': state.lineColor,
        'lineThickness': state.lineThickness,
        'shapeColor': state.shapeColor,
        'shapeThickness': state.shapeThickness,
        'textColor': state.textColor,
        'textFontSize': state.textFontSize,
      };

  /// Restore persisted per-tool settings. Unknown or missing values keep
  /// the current defaults; the hand tool is never restored as the active
  /// tool's *settings* problem — restoring the last tool is intended, and
  /// the viewer still opens in read mode regardless (see PdfViewerScreen).
  void restoreToolSettings(Map<String, dynamic> m) {
    double d(String k, double fallback) {
      final v = m[k];
      if (v is num && v.isFinite) return v.toDouble();
      return fallback;
    }

    String s(String k, String fallback) {
      final v = m[k];
      return (v is String && v.isNotEmpty) ? v : fallback;
    }

    Tool? tool;
    final name = m['tool'];
    if (name is String) {
      for (final t in Tool.values) {
        if (t.name == name) tool = t;
      }
    }
    state = state.copyWith(
      tool: tool ?? state.tool,
      penColor: s('penColor', state.penColor),
      penThickness: d('penThickness', state.penThickness),
      hlColor: s('hlColor', state.hlColor),
      hlThickness: d('hlThickness', state.hlThickness),
      lineColor: s('lineColor', state.lineColor),
      lineThickness: d('lineThickness', state.lineThickness),
      shapeColor: s('shapeColor', state.shapeColor),
      shapeThickness: d('shapeThickness', state.shapeThickness),
      textColor: s('textColor', state.textColor),
      textFontSize: d('textFontSize', state.textFontSize),
    );
  }

  void _push(AnnotationCommand cmd) {
    state = state.copyWith(
      strokes: cmd.apply(state.strokes),
      undoStack: [...state.undoStack, cmd],
      redoStack: const [],
      isDirty: true,
    );
  }

  /// Add one annotation. Eraser strokes are not stored: they remove the
  /// strokes they touch, as an undoable [RemoveAnnotationsCommand].
  /// Pass the same [gesture] object for every move event of one eraser
  /// drag so the whole drag becomes a single undo step.
  void addStroke(AnnotationStroke s, {Object? gesture}) {
    if (s.type == 'eraser') {
      final hits = strokesHitByEraser(state.strokes, s.pageNumber, s.points);
      if (hits.isEmpty) return; // Erasing empty space changes nothing.
      final partial = RemoveAnnotationsCommand(hits, label: 'erase');
      final next = partial.apply(state.strokes);
      final top = state.undoStack.isEmpty ? null : state.undoStack.last;
      if (gesture != null && identical(gesture, _eraserGesture) && top is RemoveAnnotationsCommand) {
        // Same drag: fold this move's removals into the running command.
        // `partial`'s indices are relative to the pre-this-move list,
        // which is exactly the list `top` leaves behind — absorb remaps
        // them to the pre-drag list.
        top.absorb(partial);
        state = state.copyWith(strokes: next, isDirty: true);
      } else {
        _eraserGesture = gesture;
        state = state.copyWith(
          strokes: next,
          undoStack: [...state.undoStack, partial],
          redoStack: const [],
          isDirty: true,
        );
      }
    } else {
      _eraserGesture = null;
      _push(AddAnnotationCommand(s));
    }
  }

  /// Remove every annotation on [page] as one undoable command.
  void clearPage(int page) {
    final removed = <(int, AnnotationStroke)>[];
    for (var i = 0; i < state.strokes.length; i++) {
      if (state.strokes[i].pageNumber == page) removed.add((i, state.strokes[i]));
    }
    if (removed.isEmpty) return;
    _eraserGesture = null;
    _push(RemoveAnnotationsCommand(removed, label: 'clear-page'));
  }

  void undo() {
    if (state.undoStack.isEmpty) return;
    _eraserGesture = null;
    final cmd = state.undoStack.last;
    state = state.copyWith(
      strokes: cmd.revert(state.strokes),
      undoStack: state.undoStack.sublist(0, state.undoStack.length - 1),
      redoStack: [...state.redoStack, cmd],
      isDirty: true,
    );
  }

  void redo() {
    if (state.redoStack.isEmpty) return;
    _eraserGesture = null;
    final cmd = state.redoStack.last;
    state = state.copyWith(
      strokes: cmd.apply(state.strokes),
      undoStack: [...state.undoStack, cmd],
      redoStack: state.redoStack.sublist(0, state.redoStack.length - 1),
      isDirty: true,
    );
  }

  void load(List<AnnotationStroke> list) => state = state.copyWith(
        strokes: list,
        undoStack: const [],
        redoStack: const [],
        currentPage: 1,
        isDirty: false,
      );

  List<AnnotationStroke> forPage(int page) => state.strokes.where((s) => s.pageNumber == page).toList();
}

final annotationControllerProvider = NotifierProvider<AnnotationController, AnnotationState>(AnnotationController.new);
