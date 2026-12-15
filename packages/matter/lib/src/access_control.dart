/// 访问控制（Access Control 簇，Matter Core Specification §9.10）里用得到的一点：
/// 让设备把管理员权限授给某个主题（通常是 Fabric 的管理员 CAT）。
///
/// 早期版本配网时把"添加它的那台手机的节点 id"登记为管理员，别的手机（同一个 Fabric、
/// 不同的节点 id）因此没有权限；由原来那台手机给设备的 ACL 补一条 CAT 条目之后就都有了。
library;

import 'clusters.dart';
import 'controller.dart';
import 'tlv.dart';

/// Access Control 簇的属性。
abstract final class AccessControlAttribute {
  static const int acl = 0x0000;
}

/// ACL 条目的权限（AccessControlEntryPrivilegeEnum）。
abstract final class AccessPrivilege {
  static const int administer = 5;
}

/// ACL 条目的认证方式（AccessControlEntryAuthModeEnum）。
abstract final class AccessAuthMode {
  static const int caseSession = 2;
}

/// FabricIndex 字段的标签：设备填写，写入时不带。
const int _fabricIndexTag = 0xfe;

/// 在 [acl]（按 Fabric 过滤读出来的、本 Fabric 的 ACL）里给 [subject] 加一条 CASE 管理员条目，
/// 返回可以原样写回的整个列表；已经有这样一条（不限目标的）时返回 null。
TlvElement? aclWithAdministrator(TlvElement acl, int subject) {
  final entries = <TlvElement>[];
  for (final entry in acl.children) {
    final targets = entry[4];
    if (entry[1]?.asIntOrNull == AccessPrivilege.administer &&
        entry[2]?.asIntOrNull == AccessAuthMode.caseSession &&
        (targets == null || targets.type == TlvType.nil) &&
        (entry[3]?.children ?? const <TlvElement>[]).any(
          (s) => s.asIntOrNull == subject,
        )) {
      return null;
    }
    entries.add(
      TlvElement.struct([
        for (final field in entry.children)
          if (field.tag != _fabricIndexTag) field,
      ]),
    );
  }
  entries.add(
    TlvElement.struct([
      const TlvElement.uint(AccessPrivilege.administer, tag: 1),
      const TlvElement.uint(AccessAuthMode.caseSession, tag: 2),
      TlvElement.array([TlvElement.uint(subject)], tag: 3),
      const TlvElement.nil(tag: 4),
    ]),
  );
  return TlvElement.array(entries);
}

extension MatterNodeAccessControl on MatterNode {
  /// 确保设备把管理员权限授给 [subject]；返回是否改动了设备上的 ACL。
  ///
  /// 本控制器自己要有管理员权限，没有时设备拒绝（[MatterInteractionException]，access denied）。
  Future<bool> grantAdministrator(int subject) async {
    final acl = await readAttribute(
      0,
      ClusterId.accessControl,
      AccessControlAttribute.acl,
    );
    final updated = aclWithAdministrator(acl, subject);
    if (updated == null) return false;
    await writeAttribute(
      0,
      ClusterId.accessControl,
      AccessControlAttribute.acl,
      updated,
    );
    return true;
  }
}
