/** Invite codes: 22 letters and digits (about 131 random bits). */
export function validInviteCode(code: unknown): code is string {
  return typeof code === 'string' && /^[A-Za-z0-9]{22}$/.test(code);
}

export interface InvitePreview {
  conversationId: string;
  name: string;
  memberCount: number;
  photoPath: string | null;
  member: boolean;
}

/**
 * What a signed-in user holding [code] may learn about its group: only while the code is the
 * group's current one. Null for an unknown, reset or turned-off link.
 */
export function previewFor(
  code: string,
  invite: Record<string, unknown> | null,
  conv: Record<string, unknown> | null,
  uid: string,
): InvitePreview | null {
  if (!invite || !conv) return null;
  if (conv.type !== 'group' || conv.inviteCode !== code) return null;
  const members = Array.isArray(conv.memberIds) ? conv.memberIds as string[] : [];
  return {
    conversationId: String(invite.cid),
    name: typeof conv.name === 'string' ? conv.name : 'Group',
    memberCount: members.length,
    photoPath: typeof conv.photoPath === 'string' ? conv.photoPath : null,
    member: members.includes(uid),
  };
}
