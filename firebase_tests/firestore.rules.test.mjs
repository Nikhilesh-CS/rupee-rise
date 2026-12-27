import { readFileSync } from "node:fs";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { after, before, beforeEach, describe, it } from "node:test";
import assert from "node:assert/strict";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  arrayRemove,
  arrayUnion,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  increment,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
} from "firebase/firestore";

const __dirname = dirname(fileURLToPath(import.meta.url));
const rules = readFileSync(resolve(__dirname, "..", "firestore.rules"), "utf8");

let testEnv;

function validUserPayload(overrides = {}) {
  return {
    name: "Alice",
    visible: false,
    days: [1, 2, 250],
    updatedAt: serverTimestamp(),
    ...overrides,
  };
}

async function seedUsersAndCounter() {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const adminDb = ctx.firestore();
    await setDoc(doc(adminDb, "stats", "public"), { memberCount: 2 });
    await setDoc(doc(adminDb, "members", "alice"), { addedAt: Timestamp.now() });
    await setDoc(doc(adminDb, "users", "alice"), {
      name: "Alice",
      visible: false,
      days: [1, 2, 250],
      updatedAt: Timestamp.now(),
    });
    await setDoc(doc(adminDb, "users", "bob"), {
      name: "Bob",
      visible: true,
      days: [10, 20],
      updatedAt: Timestamp.now(),
    });
  });
}

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: "demo-rupeerise",
    firestore: { rules },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await seedUsersAndCounter();
});

after(async () => {
  await testEnv.cleanup();
});

describe("stats/public", () => {
  it("allows anyone to get the public counter", async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const carolDb = testEnv.authenticatedContext("carol").firestore();

    const snap = await assertSucceeds(getDoc(doc(anonDb, "stats", "public")));
    assert.equal(snap.data().memberCount, 2);
    await assertSucceeds(getDoc(doc(carolDb, "stats", "public")));
  });

  it("allows a brand-new user to increment memberCount by +1 only with own users/{uid} create", async () => {
    const carolDb = testEnv.authenticatedContext("carol").firestore();
    const batch = writeBatch(carolDb);
    batch.set(
      doc(carolDb, "users", "carol"),
      validUserPayload({ name: "Carol", days: [] }),
    );
    batch.update(doc(carolDb, "stats", "public"), {
      memberCount: increment(1),
    });
    await assertSucceeds(batch.commit());

    const snap = await assertSucceeds(getDoc(doc(carolDb, "stats", "public")));
    assert.equal(snap.data().memberCount, 3);

    // Existing user cannot increment a second time
    await assertFails(
      updateDoc(doc(carolDb, "stats", "public"), { memberCount: increment(1) }),
    );
  });

  it("denies listing, creating, deleting, standalone writes, and tampered increments on stats/public", async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const aliceDb = testEnv.authenticatedContext("alice").firestore();
    const daveDb = testEnv.authenticatedContext("dave").firestore();

    await assertFails(getDocs(collection(anonDb, "stats")));
    await assertFails(getDocs(collection(aliceDb, "stats")));
    await assertFails(
      setDoc(doc(anonDb, "stats", "public"), { memberCount: 99 }),
    );
    await assertFails(
      updateDoc(doc(daveDb, "stats", "public"), { memberCount: increment(1) }),
    );
    await assertFails(
      updateDoc(doc(aliceDb, "stats", "public"), { memberCount: increment(1) }),
    );
    await assertFails(deleteDoc(doc(aliceDb, "stats", "public")));

    // Batch with +2 instead of +1 must fail
    const badDelta = writeBatch(daveDb);
    badDelta.set(
      doc(daveDb, "users", "dave"),
      validUserPayload({ name: "Dave", days: [] }),
    );
    badDelta.update(doc(daveDb, "stats", "public"), {
      memberCount: increment(2),
    });
    await assertFails(badDelta.commit());

    // Batch with negative increment must fail
    const negative = writeBatch(daveDb);
    negative.set(
      doc(daveDb, "users", "dave"),
      validUserPayload({ name: "Dave", days: [] }),
    );
    negative.update(doc(daveDb, "stats", "public"), {
      memberCount: increment(-1),
    });
    await assertFails(negative.commit());

    // Batch adding an extra field to stats/public must fail
    const extraField = writeBatch(daveDb);
    extraField.set(
      doc(daveDb, "users", "dave"),
      validUserPayload({ name: "Dave", days: [] }),
    );
    extraField.update(doc(daveDb, "stats", "public"), {
      memberCount: increment(1),
      hack: true,
    });
    await assertFails(extraField.commit());
  });
});

describe("members legacy collection", () => {
  it("denies all client reads and writes on members/{uid}", async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const aliceDb = testEnv.authenticatedContext("alice").firestore();

    await assertFails(getDoc(doc(anonDb, "members", "alice")));
    await assertFails(getDoc(doc(aliceDb, "members", "alice")));
    await assertFails(getDocs(collection(aliceDb, "members")));
    await assertFails(
      setDoc(doc(aliceDb, "members", "carol"), { addedAt: serverTimestamp() }),
    );
    await assertFails(deleteDoc(doc(aliceDb, "members", "alice")));
  });
});

describe("unauthenticated isolation", () => {
  it("blocks signed-out clients from reading or writing anything except stats/public", async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();

    await assertFails(getDoc(doc(anonDb, "users", "bob")));
    await assertFails(getDoc(doc(anonDb, "users", "alice")));
    await assertFails(
      getDocs(query(collection(anonDb, "users"), where("visible", "==", true))),
    );
    await assertFails(setDoc(doc(anonDb, "users", "anon"), validUserPayload()));
    await assertFails(getDoc(doc(anonDb, "other", "secret")));
  });
});

describe("user visibility and ownership", () => {
  it("blocks reading a hidden user's document while allowing visible reads", async () => {
    const aliceDb = testEnv.authenticatedContext("alice").firestore();
    const bobDb = testEnv.authenticatedContext("bob").firestore();
    const carolDb = testEnv.authenticatedContext("carol").firestore();

    await assertSucceeds(getDoc(doc(aliceDb, "users", "alice")));
    const carolSnap = await assertSucceeds(
      getDoc(doc(carolDb, "users", "carol")),
    );
    assert.equal(carolSnap.exists(), false);

    // Hidden Alice is unreadable by Bob
    await assertFails(getDoc(doc(bobDb, "users", "alice")));

    // Visible Bob is readable by Alice and new signed-in user Carol
    await assertSucceeds(getDoc(doc(aliceDb, "users", "bob")));
    await assertSucceeds(getDoc(doc(carolDb, "users", "bob")));

    // Query where visible == true returns only visible users
    const visibleSnap = await assertSucceeds(
      getDocs(query(collection(aliceDb, "users"), where("visible", "==", true))),
    );
    assert.deepEqual(
      visibleSnap.docs.map((d) => d.id),
      ["bob"],
    );

    // Unfiltered collection query is denied
    await assertFails(getDocs(collection(aliceDb, "users")));
  });

  it("blocks writing another user's document and denies client deletes", async () => {
    const aliceDb = testEnv.authenticatedContext("alice").firestore();

    await assertFails(
      updateDoc(doc(aliceDb, "users", "bob"), {
        days: arrayUnion(30),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(setDoc(doc(aliceDb, "users", "carol"), validUserPayload()));
    await assertFails(deleteDoc(doc(aliceDb, "users", "alice")));
    await assertFails(deleteDoc(doc(aliceDb, "users", "bob")));
  });

  it("denies arbitrary subcollections and unknown paths", async () => {
    const aliceDb = testEnv.authenticatedContext("alice").firestore();
    await assertFails(getDoc(doc(aliceDb, "users", "alice", "private", "note")));
    await assertFails(
      setDoc(doc(aliceDb, "users", "alice", "private", "note"), { a: 1 }),
    );
    await assertFails(getDoc(doc(aliceDb, "config", "app")));
  });
});

describe("users/{uid} schema validation", () => {
  it("allows valid create, all 365 unique days, and arrayUnion/arrayRemove updates", async () => {
    const carolDb = testEnv.authenticatedContext("carol").firestore();
    const aliceDb = testEnv.authenticatedContext("alice").firestore();
    const all365 = Array.from({ length: 365 }, (_, i) => i + 1);

    await assertSucceeds(
      setDoc(
        doc(carolDb, "users", "carol"),
        validUserPayload({ name: "Carol", days: [] }),
      ),
    );
    await assertSucceeds(
      updateDoc(doc(carolDb, "users", "carol"), {
        days: arrayUnion(1, 365),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(carolDb, "users", "carol"), {
        days: arrayRemove(1),
        updatedAt: serverTimestamp(),
      }),
    );
    await assertSucceeds(
      setDoc(
        doc(carolDb, "users", "carol"),
        validUserPayload({ name: "Carol", days: all365 }),
      ),
    );
    await assertSucceeds(
      updateDoc(doc(aliceDb, "users", "alice"), {
        visible: true,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it("rejects extra fields and missing required fields", async () => {
    const carolDb = testEnv.authenticatedContext("carol").firestore();
    const ref = doc(carolDb, "users", "carol");

    await assertFails(setDoc(ref, validUserPayload({ upiId: "9999999999@jio" })));
    await assertFails(setDoc(ref, validUserPayload({ total: 253 })));
    await assertFails(setDoc(ref, validUserPayload({ email: "c@example.com" })));
    await assertFails(setDoc(ref, { name: "Carol", visible: false, days: [] }));
  });

  it("rejects invalid names, visible types, and forged timestamps", async () => {
    const carolDb = testEnv.authenticatedContext("carol").firestore();
    const ref = doc(carolDb, "users", "carol");

    await assertFails(setDoc(ref, validUserPayload({ name: "" })));
    await assertFails(setDoc(ref, validUserPayload({ name: "   " })));
    await assertFails(setDoc(ref, validUserPayload({ name: "A".repeat(31) })));
    await assertFails(setDoc(ref, validUserPayload({ name: 123 })));
    await assertFails(setDoc(ref, validUserPayload({ visible: "true" })));
    await assertFails(setDoc(ref, validUserPayload({ visible: 1 })));
    await assertFails(
      setDoc(ref, validUserPayload({ updatedAt: Timestamp.fromMillis(1000) })),
    );
    await assertFails(
      setDoc(ref, validUserPayload({ updatedAt: "2027-01-01T00:00:00Z" })),
    );
  });

  it("rejects out-of-range, non-integer, and duplicate days", async () => {
    const carolDb = testEnv.authenticatedContext("carol").firestore();
    const ref = doc(carolDb, "users", "carol");

    await assertFails(setDoc(ref, validUserPayload({ days: [0] })));
    await assertFails(setDoc(ref, validUserPayload({ days: [366] })));
    await assertFails(setDoc(ref, validUserPayload({ days: [-5] })));
    await assertFails(setDoc(ref, validUserPayload({ days: [1.5] })));
    await assertFails(setDoc(ref, validUserPayload({ days: ["1"] })));
    await assertFails(setDoc(ref, validUserPayload({ days: [null] })));
    await assertFails(setDoc(ref, validUserPayload({ days: "1,2,3" })));
    await assertFails(setDoc(ref, validUserPayload({ days: [5, 5] })));
    await assertFails(setDoc(ref, validUserPayload({ days: [1, 2, 2, 3] })));
  });
});
