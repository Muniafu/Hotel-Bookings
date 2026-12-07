const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const admin = require("firebase-admin");

admin.initializeApp();
const paystackSecret = defineSecret("PAYSTACK_SECRET_KEY");

exports.initializePayment = onCall({ secrets: [paystackSecret] }, async (req) => {
  if (!req.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  const { bookingId, email, phone, callbackUrl } = req.data;
  if (!bookingId || !email) throw new HttpsError("invalid-argument", "bookingId and email are required.");

  const bookingSnap = await admin.firestore().collection("bookings").doc(bookingId).get();
  if (!bookingSnap.exists) throw new HttpsError("not-found", "Booking not found.");
  const booking = bookingSnap.data();
  if (booking.userId !== req.auth.uid) throw new HttpsError("permission-denied", "Not your booking.");
  if (booking.status !== "pending") throw new HttpsError("failed-precondition", "Booking is not awaiting payment.");

  const amount = Number(booking.totalPrice);
  if (!(amount > 0)) throw new HttpsError("failed-precondition", "Booking has no valid amount.");

  const reference = `BOOK_${Date.now()}_${Math.random().toString(36).slice(2, 10)}`;
  const res = await fetch("https://api.paystack.co/transaction/initialize", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${paystackSecret.value()}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      email,
      amount: Math.round(amount * 100),
      currency: "KES",
      reference,
      callback_url: callbackUrl,
      metadata: { bookingId, userId: req.auth.uid, phone: phone ?? null },
    }),
  });
  const json = await res.json();
  if (!json.status) throw new HttpsError("internal", json.message ?? "Paystack initialization failed.");

  return { reference, authorizationUrl: json.data.authorization_url };
});

exports.verifyPayment = onCall({ secrets: [paystackSecret] }, async (req) => {
  if (!req.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  const { reference } = req.data;
  if (!reference) throw new HttpsError("invalid-argument", "reference is required.");

  const res = await fetch(
    `https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`,
    { headers: { Authorization: `Bearer ${paystackSecret.value()}` } }
  );
  const json = await res.json();
  const verified = json.status === true && json.data?.status === "success";
  if (!verified) return { verified: false };

  const meta = json.data.metadata ?? {};
  const bookingId = meta.bookingId;
  const paidAmount = json.data.amount / 100;

  if (bookingId) {
    const bookingSnap = await admin.firestore().collection("bookings").doc(bookingId).get();
    const booking = bookingSnap.data();
    if (!booking || booking.userId !== req.auth.uid) {
      throw new HttpsError("permission-denied", "Not your booking.");
    }
    if (Math.round(Number(booking.totalPrice) * 100) !== json.data.amount) {
      throw new HttpsError("failed-precondition", "Paid amount does not match booking total.");
    }

    const db = admin.firestore();
    await db.runTransaction(async (tx) => {
      tx.set(
        db.collection("payments").doc(reference),
        {
          id: reference,
          bookingId,
          userId: booking.userId,
          amount: paidAmount,
          currency: json.data.currency,
          status: "successful",
          paymentMethod: json.data.channel ?? "card",
          reference,
          serverVerified: true,
          createdAt: new Date(json.data.created_at ?? Date.now()).toISOString(),
          completedAt: new Date().toISOString(),
        },
        { merge: true }
      );
      tx.set(db.collection("bookings").doc(bookingId), { status: "confirmed", paymentId: reference }, { merge: true });
    });
  }
  return { verified: true, bookingId: bookingId ?? null };
});