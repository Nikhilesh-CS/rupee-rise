# Managing RupeeRise Members

RupeeRise is invite-only. Access is controlled by documents in the `members` collection inside the Firebase Console. The app cannot read or modify `members` or `stats/public`.

Time required: under 5 minutes per member.

## Add a member

1. Ask the person to install the RupeeRise APK and tap **Sign in with Google**.
2. They will see **"Ask the owner to add you"** with their User ID (`uid`) and a **Copy** button. Ask them to send you that `uid`.
3. Open the [Firebase Console](https://console.firebase.google.com/) and select your production RupeeRise project.
4. Go to **Build → Firestore Database → Data**.
5. Select the `members` collection (or click **Start collection** with Collection ID `members` if this is the first member).
6. Click **Add document**.
7. Set **Document ID** to the exact `uid` the person sent you.
8. Add one field (Firestore requires at least one field or a document value):
   - Field: `addedAt`
   - Type: `timestamp`
   - Value: current date and time
9. Click **Save**.
10. Update the public member counter:
    - Open collection `stats` → document `public`.
    - Increment the integer field `memberCount` by `1` (create `stats/public` with integer `memberCount: 1` if it does not exist yet).
    - Click **Update** (or **Save**).
11. Tell the person to reopen RupeeRise or tap **Check again**. They will now enter the app.

## Remove a member

1. In **Firebase Console → Build → Firestore Database → Data**, open the `members` collection.
2. Select the document matching the person's `uid`.
3. Click the menu icon → **Delete document** → confirm. (Their access is revoked immediately by Firestore rules.)
4. Open collection `stats` → document `public` and decrease the integer field `memberCount` by `1` (never below `0`).
5. Optional (only if the person asks for full server-side deletion of their saved ticks): open `users/{uid}` and delete that document too.

## Update the counter only

1. Open **Firestore Database → Data → `stats` → `public`**.
2. Edit `memberCount` (must be an **integer**, not a string).
3. Save. The landing page reads this single number via the Firestore REST API without requiring login.

## Notes

- Never put names, emails, UPI IDs, or totals in `stats/public` or `members/{uid}`.
- The UPI ID is stored strictly on each user's phone (`flutter_secure_storage`) and never exists in Firestore.
- If a member forgets which Google account they used, check **Build → Authentication → Users** to confirm the matching `uid`.
