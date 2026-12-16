import 'package:chat/features/conversations/domain/conversation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const owner = GroupRole.owner,
      admin = GroupRole.admin,
      member = GroupRole.member,
      none = GroupRole.none;

  test('permissions parse with admins-only defaults, like the rules', () {
    expect(
      GroupPermissions.fromMap(null),
      const GroupPermissions(send: Audience.admins),
    );
    expect(GroupPermissions.fromMap({'send': 'all'}).send, Audience.all);
    expect(const GroupPermissions().toMap(), {
      'send': 'all',
      'addMembers': 'admins',
      'editInfo': 'admins',
    });
  });

  test('audience checks', () {
    const p = GroupPermissions(send: Audience.all, addMembers: Audience.admins);
    expect(GroupPolicy.canSend(p, member), isTrue);
    expect(GroupPolicy.canSend(p, none), isFalse);
    expect(GroupPolicy.canAddMembers(p, member), isFalse);
    expect(GroupPolicy.canAddMembers(p, admin), isTrue);
    expect(
      GroupPolicy.canSend(
        const GroupPermissions(send: Audience.admins),
        member,
      ),
      isFalse,
    );
  });

  test('removal follows the role hierarchy', () {
    expect(GroupPolicy.canRemove(admin, member), isTrue);
    expect(GroupPolicy.canRemove(admin, admin), isFalse);
    expect(GroupPolicy.canRemove(owner, admin), isTrue);
    expect(GroupPolicy.canRemove(owner, owner), isFalse);
    expect(GroupPolicy.canRemove(member, member), isFalse);
  });

  test('role changes and ownership', () {
    expect(GroupPolicy.canPromote(admin, member), isTrue);
    expect(GroupPolicy.canPromote(member, member), isFalse);
    expect(GroupPolicy.canDemote(admin, admin), isFalse);
    expect(GroupPolicy.canDemote(owner, admin), isTrue);
    expect(GroupPolicy.canTransferTo(owner, member), isTrue);
    expect(GroupPolicy.canTransferTo(admin, member), isFalse);
  });

  test('the owner must transfer before leaving', () {
    expect(GroupPolicy.canLeave(owner), isFalse);
    expect(GroupPolicy.canLeave(admin), isTrue);
    expect(GroupPolicy.canLeave(member), isTrue);
  });

  test('group name validation', () {
    expect(GroupPolicy.validateName('  '), isNotNull);
    expect(GroupPolicy.validateName('x' * 81), isNotNull);
    expect(GroupPolicy.validateName('Trip'), isNull);
  });
}
