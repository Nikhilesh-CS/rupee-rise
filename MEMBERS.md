# Managing RupeeRise Users

RupeeRise uses **open Google Sign-In**: anyone with the APK can sign in and immediately start their own private tracker. No manual approval is required.

- Sharing (**"Show my progress"**) is **OFF by default**, so nobody can read another user's progress unless that user turns it ON.
- Nobody can ever edit or delete another user's document (enforced by `firestore.rules`).
- The public landing-page counter (`stats/public.memberCount`) increments automatically by `+1` in the same atomic batch when a brand-new user creates their `users/{uid}` document for the first time.

## Remove or block a user

1. Open [Firebase Console](https://console.firebase.google.com/) → **RupeeRise (`rupeerise-2027-app`)**.
2. To block sign-in: **Build → Authentication → Users** → menu next to the user → **Disable account** (or **Delete account**).
3. To remove their tracker document: **Build → Firestore Database → Data → `users/{uid}`** → **Delete document**.
4. Optionally decrease `stats/public` → `memberCount` (must be an **integer**) by `1`.

## Adjust the public counter manually

1. Open **Firestore Database → Data → `stats` → `public`**.
2. Edit `memberCount` (must be an **integer**, not a string).
3. Save.

## Notes

- Never store names, emails, UPI IDs, or totals in `stats/public`.
- The UPI ID is stored strictly on each user's phone (`flutter_secure_storage`) and never enters Firestore.
