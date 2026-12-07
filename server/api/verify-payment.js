const { initializeApp, getApps, cert } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore } = require("firebase-admin/firestore");

if (!getApps().length) {
  initializeApp({ credential: cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT)) });
}

module.exports = async (req, res) => {
  if (req.method !== "POST") return res.status(405).end();
  try {
    const token = (req.headers.authorization || "").replace("Bearer ", "");
    const decoded = await getAuth().verifyIdToken(token);

    const { reference } = req.body;
    if (!reference) return res.status(400).json({ error: "reference required" });

    const paystackRes = await fetch(
      `https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`,
      { headers: { Authorization: `Bearer ${process.env.PAYSTACK_SECRET_KEY}` } }
    );
    const json = await paystackRes.json();
    const verified = json.status === true && json.data?.status === "success";
    if (!verified) return res.status(200).json({ verified: false });

    const meta = json.data.metadata ?? {};
    const bookingId = meta.bookingId;
    if (!bookingId) return res.status(422).json({ error: "Payment metadata missing bookingId" });
    const bookingSnap = await getFirestore().collection("bookings").doc(bookingId).get();
    const booking = bookingSnap.data();
    if (!booking || booking.userId !== decoded.uid) {
      return res.status(403).json({ error: "Not your booking" });
    }
    if (Math.round(Number(booking.totalPrice) * 100) !== json.data.amount) {
      return res.status(409).json({ error: "Paid amount does not match booking total" });
    }

    const db = getFirestore();
    await db.runTransaction(async (tx) => {
      tx.set(
        db.collection("payments").doc(reference),
        {
          id: reference,
          bookingId,
          userId: booking.userId,
          amount: json.data.amount / 100,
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

    return res.status(200).json({ verified: true, bookingId });
  } catch (e) {
    const authError = typeof e.code === "string" && e.code.startsWith("auth/");
    return res.status(authError ? 401 : 500).json({ error: e.message });
  }
};