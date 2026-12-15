import 'package:matter/matter.dart';
import 'package:test/test.dart';

void main() {
  test('renaming a record keeps the node id', () {
    const record = MatterNodeRecord(
      nodeId: 7,
      name: 'Lamp',
      productName: 'Light',
    );
    final renamed = record.copyWith(name: 'Desk');
    expect(renamed.name, 'Desk');
    expect(renamed.nodeId, record.nodeId);
    expect(renamed.productName, 'Light');
    expect(record.name, 'Lamp');
  });
}
