import * as crypto from "crypto";

const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const CODE_LENGTH = 8;
export const INVITATION_TTL_MS = 24 * 60 * 60 * 1000;

/**
 * Generates a cryptographically secure 8-character invitation code
 * formatted as XXXX-XXXX using an unambiguous uppercase alphabet.
 */
export function generateInvitationCode(): string {
  const bytes = crypto.randomBytes(CODE_LENGTH);
  let raw = "";
  for (let i = 0; i < CODE_LENGTH; i++) {
    raw += CODE_ALPHABET[bytes[i] % CODE_ALPHABET.length];
  }
  return `${raw.slice(0, 4)}-${raw.slice(4, 8)}`;
}

/**
 * Normalizes a user-entered code (strips hyphens/spaces, uppercases).
 */
export function normalizeInvitationCode(input: string): string {
  return input.replace(/[^A-Za-z0-9]/g, "").toUpperCase();
}

/**
 * Produces a deterministic SHA-256 hex digest of the normalized code.
 */
export function hashInvitationCode(code: string): string {
  const normalized = normalizeInvitationCode(code);
  return crypto.createHash("sha256").update(normalized).digest("hex");
}

export function isInvitationExpired(
  expiresAtMillis: number,
  nowMillis: number = Date.now(),
): boolean {
  return expiresAtMillis <= nowMillis;
}
