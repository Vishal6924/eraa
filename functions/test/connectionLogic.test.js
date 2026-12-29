const test = require("node:test");
const assert = require("node:assert/strict");
const {
  generateInvitationCode,
  normalizeInvitationCode,
  hashInvitationCode,
  isInvitationExpired,
  INVITATION_TTL_MS,
} = require("../lib/connectionLogic");

test("generateInvitationCode produces 8-char XXXX-XXXX high-entropy codes", () => {
  const code1 = generateInvitationCode();
  const code2 = generateInvitationCode();
  assert.match(code1, /^[A-Z2-9]{4}-[A-Z2-9]{4}$/);
  assert.notEqual(code1, code2);
});

test("hashInvitationCode normalizes hyphens, spaces, and case", () => {
  const hashA = hashInvitationCode("abcd-2345");
  const hashB = hashInvitationCode("ABCD 2345");
  assert.equal(hashA, hashB);
  assert.equal(hashA.length, 64);
  assert.equal(normalizeInvitationCode("ab cd-23"), "ABCD23");
});

test("isInvitationExpired checks 24-hour boundary accurately", () => {
  const now = 1_700_000_000_000;
  assert.equal(isInvitationExpired(now + INVITATION_TTL_MS, now), false);
  assert.equal(isInvitationExpired(now, now), true);
  assert.equal(isInvitationExpired(now - 1, now), true);
});
