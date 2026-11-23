import 'package:flutter_test/flutter_test.dart';
import 'package:secure_document_review/core/theme/gov_theme.dart';

// Regression probes for empty category/department dropdowns + the
// dashboard "List<dynamic> is not a subtype of Map<String, dynamic>":
// backend envelopes drift (plain list, paginator, data-wrapped, []).
void main() {
  test('plain list passes through', () {
    final out = govMetaList([
      {'id': 1, 'name': 'Finance'},
      {'id': 2, 'name': 'HR'},
    ]);
    expect(out.map((e) => e['name']), ['Finance', 'HR']);
  });

  test('laravel paginator unwraps via data key', () {
    final out = govMetaList({
      'current_page': 1,
      'data': [
        {'id': 3, 'name': 'Legal'},
      ],
    });
    expect(out.single['name'], 'Legal');
  });

  test('empty php array and garbage yield empty, never throw', () {
    expect(govMetaList([]), isEmpty);
    expect(govMetaList(null), isEmpty);
    expect(govMetaList('nope'), isEmpty);
    expect(govMetaList([null, 'x', 42]), isEmpty);
  });

  test('id/code and name/label fallbacks', () {
    expect(govMetaId({'code': 'FIN'}), 'FIN');
    expect(govMetaId({}), isEmpty);
    expect(govMetaName({'label': 'Legal'}), 'Legal');
    expect(govMetaName({'code': 'HR'}), 'HR');
  });
}
