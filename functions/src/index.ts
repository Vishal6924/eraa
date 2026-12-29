import * as admin from "firebase-admin";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import {
  generateInvitationCode,
  hashInvitationCode,
  INVITATION_TTL_MS,
  isInvitationExpired,
  normalizeInvitationCode,
} from "./connectionLogic";

admin.initializeApp();
const db = admin.firestore();

function requireAuth(auth?: { uid: string }): string {
  if (!auth?.uid) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  return auth.uid;
}

async function sendNotificationToUser(
  uid: string,
  title: string,
  body: string,
  type: string,
): Promise<void> {
  try {
    const userDoc = await db.collection("users").doc(uid).get();
    const tokens = userDoc.data()?.fcmTokens;
    if (!Array.isArray(tokens) || tokens.length === 0) return;

    const validTokens = tokens.filter(
      (t): t is string => typeof t === "string" && t.length > 0,
    );
    if (validTokens.length === 0) return;

    await admin.messaging().sendEachForMulticast({
      tokens: validTokens,
      notification: { title, body },
      data: { type },
    });
  } catch {
    // Notification delivery is best-effort and must not fail connection state transitions.
  }
}

export const createPartnerInvitation = onCall(async (request) => {
  const senderId = requireAuth(request.auth);
  const now = Date.now();
  const code = generateInvitationCode();
  const codeHash = hashInvitationCode(code);
  const expiresAt = admin.firestore.Timestamp.fromMillis(now + INVITATION_TTL_MS);

  const result = await db.runTransaction(async (tx) => {
    const userRef = db.collection("users").doc(senderId);
    const userSnap = await tx.get(userRef);
    const userData = userSnap.data();

    if (!userSnap.exists || !userData) {
      throw new HttpsError("failed-precondition", "User profile not found.");
    }
    if (userData.accountStatus !== "active") {
      throw new HttpsError("failed-precondition", "Account is not active.");
    }
    if (userData.coupleId) {
      throw new HttpsError(
        "failed-precondition",
        "You are already connected with a partner.",
      );
    }

    const pendingSnap = await tx.get(
      db
        .collection("partnerInvitations")
        .where("senderId", "==", senderId)
        .where("status", "==", "pending"),
    );

    for (const doc of pendingSnap.docs) {
      const data = doc.data();
      const docExpires = data.expiresAt?.toMillis?.() ?? 0;
      if (!isInvitationExpired(docExpires, now)) {
        throw new HttpsError(
          "already-exists",
          "You already have an active pending invitation.",
        );
      }
      tx.update(doc.ref, { status: "expired" });
    }

    const invRef = db.collection("partnerInvitations").doc();
    tx.set(invRef, {
      senderId,
      recipientId: null,
      invitationCodeHash: codeHash,
      status: "pending",
      expiresAt,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      acceptedAt: null,
    });

    return {
      invitationId: invRef.id,
      code,
      expiresAtMillis: expiresAt.toMillis(),
      status: "pending",
    };
  });

  return result;
});

export const submitInvitationCode = onCall(async (request) => {
  const claimerId = requireAuth(request.auth);
  const rawCode = request.data?.code;
  if (typeof rawCode !== "string" || normalizeInvitationCode(rawCode).length < 6) {
    throw new HttpsError("invalid-argument", "Please enter a valid invitation code.");
  }

  const codeHash = hashInvitationCode(rawCode);
  const now = Date.now();

  const result = await db.runTransaction(async (tx) => {
    const claimerRef = db.collection("users").doc(claimerId);
    const claimerSnap = await tx.get(claimerRef);
    const claimerData = claimerSnap.data();

    if (!claimerSnap.exists || !claimerData || claimerData.accountStatus !== "active") {
      throw new HttpsError("failed-precondition", "Your account is not eligible.");
    }
    if (claimerData.coupleId) {
      throw new HttpsError(
        "failed-precondition",
        "You are already connected with a partner.",
      );
    }

    const invSnap = await tx.get(
      db
        .collection("partnerInvitations")
        .where("invitationCodeHash", "==", codeHash)
        .limit(1),
    );

    if (invSnap.empty) {
      throw new HttpsError("not-found", "Invitation code not found.");
    }

    const invDoc = invSnap.docs[0];
    const invData = invDoc.data();

    if (invData.status !== "pending") {
      throw new HttpsError(
        "failed-precondition",
        `This invitation is already ${invData.status}.`,
      );
    }

    const expiresAtMillis = invData.expiresAt?.toMillis?.() ?? 0;
    if (isInvitationExpired(expiresAtMillis, now)) {
      tx.update(invDoc.ref, { status: "expired" });
      throw new HttpsError("deadline-exceeded", "This invitation code has expired.");
    }

    if (invData.senderId === claimerId) {
      throw new HttpsError(
        "invalid-argument",
        "You cannot use your own invitation code.",
      );
    }

    if (invData.recipientId && invData.recipientId !== claimerId) {
      throw new HttpsError(
        "failed-precondition",
        "This invitation has already been claimed by another user.",
      );
    }

    const senderSnap = await tx.get(db.collection("users").doc(invData.senderId));
    const senderData = senderSnap.data();
    if (!senderSnap.exists || !senderData || senderData.accountStatus !== "active") {
      throw new HttpsError("failed-precondition", "Sender account is unavailable.");
    }
    if (senderData.coupleId) {
      throw new HttpsError(
        "failed-precondition",
        "The sender is already connected with a partner.",
      );
    }

    tx.update(invDoc.ref, { recipientId: claimerId });

    return {
      invitationId: invDoc.id,
      senderId: invData.senderId as string,
      senderDisplayName: (senderData.displayName as string) || "Your Partner",
      expiresAtMillis,
      status: "pending",
    };
  });

  await sendNotificationToUser(
    result.senderId,
    "Partner Request Claimed",
    "Your partner entered your invitation code and is reviewing the connection.",
    "partner_invitation_claimed",
  );

  return result;
});

export const acceptPartnerInvitation = onCall(async (request) => {
  const recipientId = requireAuth(request.auth);
  const invitationId = request.data?.invitationId;
  if (typeof invitationId !== "string" || !invitationId) {
    throw new HttpsError("invalid-argument", "Invitation ID is required.");
  }

  const now = Date.now();

  const result = await db.runTransaction(async (tx) => {
    const invRef = db.collection("partnerInvitations").doc(invitationId);
    const invSnap = await tx.get(invRef);
    const invData = invSnap.data();

    if (!invSnap.exists || !invData) {
      throw new HttpsError("not-found", "Invitation not found.");
    }
    if (invData.recipientId !== recipientId) {
      throw new HttpsError(
        "permission-denied",
        "Only the invitation recipient can accept this request.",
      );
    }
    if (invData.status !== "pending") {
      throw new HttpsError(
        "failed-precondition",
        `Invitation is already ${invData.status}.`,
      );
    }

    const expiresAtMillis = invData.expiresAt?.toMillis?.() ?? 0;
    if (isInvitationExpired(expiresAtMillis, now)) {
      tx.update(invRef, { status: "expired" });
      throw new HttpsError("deadline-exceeded", "This invitation has expired.");
    }

    const senderId = invData.senderId as string;
    if (senderId === recipientId) {
      throw new HttpsError("invalid-argument", "Cannot connect with yourself.");
    }

    const senderRef = db.collection("users").doc(senderId);
    const recipientRef = db.collection("users").doc(recipientId);
    const [senderSnap, recipientSnap] = await Promise.all([
      tx.get(senderRef),
      tx.get(recipientRef),
    ]);

    const senderData = senderSnap.data();
    const recipientData = recipientSnap.data();
    if (!senderData || !recipientData) {
      throw new HttpsError("failed-precondition", "User profile missing.");
    }
    if (senderData.coupleId || recipientData.coupleId) {
      throw new HttpsError(
        "failed-precondition",
        "One of the accounts is already connected.",
      );
    }

    const coupleRef = db.collection("couples").doc();
    tx.set(coupleRef, {
      memberIds: [senderId, recipientId],
      connectionStatus: "connected",
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    tx.update(senderRef, {
      coupleId: coupleRef.id,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    tx.update(recipientRef, {
      coupleId: coupleRef.id,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    tx.update(invRef, {
      status: "accepted",
      acceptedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return {
      coupleId: coupleRef.id,
      senderId,
      recipientDisplayName: (recipientData.displayName as string) || "Your Partner",
    };
  });

  await sendNotificationToUser(
    result.senderId,
    "Connection Accepted",
    `${result.recipientDisplayName} accepted your Togetherly invitation.`,
    "partner_invitation_accepted",
  );

  return { coupleId: result.coupleId, status: "accepted" };
});

export const rejectPartnerInvitation = onCall(async (request) => {
  const recipientId = requireAuth(request.auth);
  const invitationId = request.data?.invitationId;
  if (typeof invitationId !== "string" || !invitationId) {
    throw new HttpsError("invalid-argument", "Invitation ID is required.");
  }

  const senderId = await db.runTransaction(async (tx) => {
    const invRef = db.collection("partnerInvitations").doc(invitationId);
    const invSnap = await tx.get(invRef);
    const invData = invSnap.data();

    if (!invSnap.exists || !invData) {
      throw new HttpsError("not-found", "Invitation not found.");
    }
    if (invData.recipientId !== recipientId) {
      throw new HttpsError(
        "permission-denied",
        "Only the invitation recipient can reject this request.",
      );
    }
    if (invData.status !== "pending") {
      throw new HttpsError(
        "failed-precondition",
        `Invitation is already ${invData.status}.`,
      );
    }

    tx.update(invRef, { status: "rejected" });
    return invData.senderId as string;
  });

  await sendNotificationToUser(
    senderId,
    "Invitation Declined",
    "Your partner invitation was declined.",
    "partner_invitation_rejected",
  );

  return { status: "rejected" };
});

export const cancelPartnerInvitation = onCall(async (request) => {
  const senderId = requireAuth(request.auth);
  const invitationId = request.data?.invitationId;
  if (typeof invitationId !== "string" || !invitationId) {
    throw new HttpsError("invalid-argument", "Invitation ID is required.");
  }

  await db.runTransaction(async (tx) => {
    const invRef = db.collection("partnerInvitations").doc(invitationId);
    const invSnap = await tx.get(invRef);
    const invData = invSnap.data();

    if (!invSnap.exists || !invData) {
      throw new HttpsError("not-found", "Invitation not found.");
    }
    if (invData.senderId !== senderId) {
      throw new HttpsError(
        "permission-denied",
        "Only the sender can cancel this invitation.",
      );
    }
    if (invData.status !== "pending") {
      throw new HttpsError(
        "failed-precondition",
        `Invitation is already ${invData.status}.`,
      );
    }

    tx.update(invRef, { status: "cancelled" });
  });

  return { status: "cancelled" };
});

export const disconnectPartner = onCall(async (request) => {
  const uid = requireAuth(request.auth);

  const partnerId = await db.runTransaction(async (tx) => {
    const userRef = db.collection("users").doc(uid);
    const userSnap = await tx.get(userRef);
    const coupleId = userSnap.data()?.coupleId as string | undefined;

    if (!coupleId) {
      throw new HttpsError("failed-precondition", "You are not connected to a partner.");
    }

    const coupleRef = db.collection("couples").doc(coupleId);
    const coupleSnap = await tx.get(coupleRef);
    const coupleData = coupleSnap.data();

    if (!coupleSnap.exists || !coupleData) {
      tx.update(userRef, {
        coupleId: null,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return null;
    }

    const memberIds: string[] = Array.isArray(coupleData.memberIds)
      ? coupleData.memberIds
      : [];
    if (!memberIds.includes(uid)) {
      throw new HttpsError("permission-denied", "You are not a member of this couple.");
    }

    for (const memberId of memberIds) {
      tx.update(db.collection("users").doc(memberId), {
        coupleId: null,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }

    tx.update(coupleRef, {
      connectionStatus: "disconnected",
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return memberIds.find((id) => id !== uid) ?? null;
  });

  if (partnerId) {
    await sendNotificationToUser(
      partnerId,
      "Partner Disconnected",
      "Your Togetherly couple connection has been disconnected.",
      "partner_disconnected",
    );
  }

  return { status: "disconnected" };
});

export const expirePendingInvitations = onSchedule("every 60 minutes", async () => {
  const now = admin.firestore.Timestamp.now();
  const expiredSnap = await db
    .collection("partnerInvitations")
    .where("status", "==", "pending")
    .where("expiresAt", "<=", now)
    .get();

  if (expiredSnap.empty) return;

  const batch = db.batch();
  const senderIds: string[] = [];
  for (const doc of expiredSnap.docs) {
    batch.update(doc.ref, { status: "expired" });
    const senderId = doc.data().senderId;
    if (typeof senderId === "string") {
      senderIds.push(senderId);
    }
  }
  await batch.commit();

  await Promise.all(
    senderIds.map((senderId) =>
      sendNotificationToUser(
        senderId,
        "Invitation Expired",
        "Your partner invitation expired after 24 hours.",
        "partner_invitation_expired",
      ),
    ),
  );
});
