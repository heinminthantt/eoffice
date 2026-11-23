import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/pdf/pdf_engine.dart';

enum Tool { hand, pen, highlighter, line, eraser }

class AnnotationState {
  final List<AnnotationStroke> strokes;
  final List<AnnotationStroke> redoStack;
  final Tool tool;
  final String penColor;
  final double penThickness;
  final String hlColor;
  final double hlThickness;
  final String lineColor;
  final double lineThickness;
  final int currentPage; // 1-based
  final double zoom;
  final bool isDirty;

  /// The document these strokes belong to. Strokes are only ever rendered
  /// or saved while the controller is bound to that same document (R-1).
  final String? documentId;

  const AnnotationState({
    this.strokes = const [],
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
    this.currentPage = 1,
    this.zoom = 1.0,
    this.isDirty = false,
  });

  String get activeColor {
    if (tool == Tool.highlighter) return hlColor;
    if (tool == Tool.line) return lineColor;
    return penColor;
  }

  double get activeThickness {
    if (tool == Tool.highlighter) return hlThickness;
    if (tool == Tool.line) return lineThickness;
    return penThickness;
  }

  bool get canUndo => strokes.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;

  AnnotationState copyWith({
    List<AnnotationStroke>? strokes,
    List<AnnotationStroke>? redoStack,
    Tool? tool,
    String? penColor,
    double? penThickness,
    String? hlColor,
    double? hlThickness,
    String? lineColor,
    double? lineThickness,
    int? currentPage,
    double? zoom,
    bool? isDirty,
    String? documentId,
  }) =>
      AnnotationState(
        strokes: strokes ?? this.strokes,
        redoStack: redoStack ?? this.redoStack,
        documentId: documentId ?? this.documentId,
        tool: tool ?? this.tool,
        penColor: penColor ?? this.penColor,
        penThickness: penThickness ?? this.penThickness,
        hlColor: hlColor ?? this.hlColor,
        hlThickness: hlThickness ?? this.hlThickness,
        lineColor: lineColor ?? this.lineColor,
        lineThickness: lineThickness ?? this.lineThickness,
        currentPage: currentPage ?? this.currentPage,
        zoom: zoom ?? this.zoom,
        isDirty: isDirty ?? this.isDirty,
      );
}

class AnnotationController extends Notifier<AnnotationState> {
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
    } else {
      state = state.copyWith(penColor: c);
    }
  }

  void setThickness(double v) {
    if (state.tool == Tool.highlighter) {
      state = state.copyWith(hlThickness: v);
    } else if (state.tool == Tool.line) {
      state = state.copyWith(lineThickness: v);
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

  void addStroke(AnnotationStroke s) {
    if (s.type == 'eraser') {
      final filtered = state.strokes.where((e) => e.pageNumber != s.pageNumber || !_intersects(e, s)).toList();
      state = state.copyWith(strokes: filtered, redoStack: [], isDirty: true);
    } else {
      state = state.copyWith(strokes: [...state.strokes, s], redoStack: [], isDirty: true);
    }
  }

  bool _intersects(AnnotationStroke a, AnnotationStroke eraser) {
    if (a.points.isEmpty || eraser.points.isEmpty) return false;
    for (final ep in eraser.points) {
      for (final ap in a.points) {
        if ((ap - ep).distance < 20) return true;
      }
    }
    return false;
  }

  void undo() {
    if (state.strokes.isEmpty) return;
    final last = state.strokes.last;
    state = state.copyWith(
      strokes: state.strokes.sublist(0, state.strokes.length - 1),
      redoStack: [...state.redoStack, last],
      isDirty: true,
    );
  }

  void redo() {
    if (state.redoStack.isEmpty) return;
    final last = state.redoStack.last;
    state = state.copyWith(
      strokes: [...state.strokes, last],
      redoStack: state.redoStack.sublist(0, state.redoStack.length - 1),
      isDirty: true,
    );
  }

  void load(List<AnnotationStroke> list) => state = state.copyWith(
        strokes: list,
        redoStack: [],
        currentPage: 1,
        isDirty: false,
      );

  List<AnnotationStroke> forPage(int page) => state.strokes.where((s) => s.pageNumber == page).toList();
}

final annotationControllerProvider = NotifierProvider<AnnotationController, AnnotationState>(AnnotationController.new);
