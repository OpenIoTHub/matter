import 'package:matter/matter.dart';
import 'package:test/test.dart';

void main() {
  test('a share joins the same fabric and keeps each controller distinct', () {
    final source = MatterDirectory.create();
    source.devices.add(
      const MatterNodeRecord(
        nodeId: 7,
        name: 'Lamp',
        addresses: ['192.0.2.10:5540'],
      ),
    );
    final encoded = MatterDeviceShare.encode(
      source,
      preferences: const {'language': 'zh'},
    );

    final fresh = MatterDirectory.create();
    final plan = MatterDeviceShare.decode(encoded).apply(fresh);
    expect(plan.replacesFabric, isTrue);
    expect(plan.added, 1);
    expect(plan.directory.devices.single.name, 'Lamp');
    expect(plan.preferences['language'], 'zh');
    expect(plan.directory.fabric.sharesRootWith(source.fabric), isTrue);
    expect(
      plan.directory.fabric.controllerNodeId,
      isNot(source.fabric.controllerNodeId),
    );

    final again = MatterDeviceShare.decode(encoded).apply(plan.directory);
    expect(again.replacesFabric, isFalse);
    expect(
      again.directory.fabric.controllerNodeId,
      plan.directory.fabric.controllerNodeId,
    );
    expect(again.updated, 1);
    expect(again.added, 0);

    source.devices.add(const MatterNodeRecord(nodeId: 8, name: 'Lock'));
    final partial = MatterDeviceShare.decode(
      MatterDeviceShare.encode(source),
    ).apply(fresh, nodeIds: const {8});
    expect(partial.directory.devices.single.name, 'Lock');
  });

  test('a full local directory can be imported as a share', () {
    final source = MatterDirectory.create();
    source.devices.add(const MatterNodeRecord(nodeId: 3, name: 'Lock'));
    final plan = MatterDeviceShare.decode(
      source.encode(),
    ).apply(MatterDirectory.create());
    expect(plan.replacesFabric, isTrue);
    expect(plan.directory.devices.single.name, 'Lock');
    expect(plan.directory.fabric.sharesRootWith(source.fabric), isTrue);
  });

  test('broken share text is rejected', () {
    expect(() => MatterDeviceShare.decode('[]'), throwsFormatException);
    expect(
      () => MatterDeviceShare.decode('{"devices":[]}'),
      throwsFormatException,
    );
  });
}
