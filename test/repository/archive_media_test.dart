import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:valora_assets/main.dart';

void main() {
  test('archive includes media used only by nested snapshots', () {
    const historicalUri =
        'file:///data/user/0/com.valora.assets/files/old%20cover.png';
    const nestedPath = '/data/user/0/com.valora.assets/files/nested.png';
    final nested = jsonEncode({
      'assets': [
        {'id': 'nested', 'emoji': nestedPath, 'note': '/not-a-cover.png'},
      ],
      'wishes': [
        {'id': 'duplicate', 'iconValue': historicalUri},
      ],
    });
    final outer = jsonEncode({
      'assets': [
        {'id': 'historical', 'iconValue': historicalUri},
      ],
      'snapshots': [
        {'id': 'nested-snapshot', 'payload': nested},
      ],
    });
    final store = AppStore();
    store.snapshots.add(
      SnapshotRecord(
        id: 'old',
        label: 'Old backup',
        payload: outer,
        createdAt: DateTime.utc(2026, 1, 1),
      ),
    );

    final paths = collectLocalMediaPaths(store);

    expect(paths, contains(historicalUri));
    expect(paths, contains(nestedPath));
    expect(paths, hasLength(2));
  });
}
