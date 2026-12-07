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

    const { bookingId, email, phone, callbackUrl } = req.body;
    if (!bookingId || !email) return res.status(400).json({ error: "bookingId and email required" });

    const bookingSnap = await getFirestore().collection("bookings").doc(bookingId).get();
    if (!bookingSnap.exists) return res.status(404).json({ error: "Booking not found" });
    const booking = bookingSnap.data();
    if (booking.userId !== decoded.uid) return res.status(403).json({ error: "Not your booking" });
    if (booking.status !== "pending") return res.status(409).json({ error: "Booking not awaiting payment" });

    const amount = Number(booking.totalPrice);
    if (!(amount > 0)) return res.status(409).json({ error: "Booking has no valid amount" });

    const reference = `BOOK_${Date.now()}_${Math.random().toString(36).slice(2, 10)}`;
    const paystackRes = await fetch("https://api.paystack.co/transaction/initialize", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${process.env.PAYSTACK_SECRET_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        email,
        amount: Math.round(amount * 100),
        currency: "KES",
        reference,
        callback_url: callbackUrl,
        metadata: { bookingId, userId: decoded.uid, phone: phone ?? null },
      }),
    });
    const json = await paystackRes.json();
    if (!json.status) return res.status(502).json({ error: json.message ?? "Paystack init failed" });

    return res.status(200).json({ reference, authorizationUrl: json.data.authorization_url });
  } catch (e) {
    const authError = typeof e.code === "string" && e.code.startsWith("auth/");
    return res.status(authError ? 401 : 500).json({ error: e.message });
  }
};