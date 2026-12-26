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
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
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

async function seedMembersAndDocs() {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const adminDb = ctx.firestore();
    await setDoc(doc(adminDb, "stats", "public"), { memberCount: 3 });
    await setDoc(doc(adminDb, "members", "alice"), { addedAt: Timestamp.now() });
    await setDoc(doc(adminDb, "members", "bob"), { addedAt: Timestamp.now() });
    await setDoc(doc(adminDb, "members", "carol"), { addedAt: Timestamp.now() });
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
  await seedMembersAndDocs();
});

after(async () => {
  await testEnv.cleanup();
});

describe("stats/public", () => {
  it("allows anyone to get the public counter", async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const outsiderDb = testEnv.authenticatedContext("outsider").firestore();
    const aliceDb = testEnv.authenticatedContext("alice").firestore();

    const snap = await assertSucceeds(getDoc(doc(anonDb, "stats", "public")));
    assert.equal(snap.data().memberCount, 3);
    await assertSucceeds(getDoc(doc(outsiderDb, "stats", "public")));
    await assertSucceeds(getDoc(doc(aliceDb, "stats", "public")));
  });

  it("denies listing stats and all client writes to stats/public", async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const aliceDb = testEnv.authenticatedContext("alice").firestore();

    await assertFails(getDocs(collection(anonDb, "stats")));
    await assertFails(getDocs(collection(aliceDb, "stats")));
    await assertFails(setDoc(doc(anonDb, "stats", "public"), { memberCount: 99 }));
    await assertFails(setDoc(doc(aliceDb, "stats", "public"), { memberCount: 99 }));
    await assertFails(updateDoc(doc(aliceDb, "stats", "public"), { memberCount: 99 }));
    await assertFails(deleteDoc(doc(aliceDb, "stats", "public")));
  });
});

describe("members collection", () => {
  it("denies all client reads and writes on members/{uid}", async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const outsiderDb = testEnv.authenticatedContext("outsider").firestore();
    const aliceDb = testEnv.authenticatedContext("alice").firestore();

    await assertFails(getDoc(doc(anonDb, "members", "alice")));
    await assertFails(getDoc(doc(aliceDb, "members", "alice")));
    await assertFails(getDocs(collection(aliceDb, "members")));
    await assertFails(setDoc(doc(outsiderDb, "members", "outsider"), { addedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(aliceDb, "members", "outsider"), { addedAt: serverTimestamp() }));
    await assertFails(deleteDoc(doc(aliceDb, "members", "alice")));
  });
});

describe("outsider isolation", () => {
  it("blocks outsiders from reading or writing anything except stats/public", async () => {
    const anonDb = testEnv.unauthenticatedContext().firestore();
    const outsiderDb = testEnv.authenticatedContext("outsider").firestore();

    await assertFails(getDoc(doc(anonDb, "users", "bob")));
    await assertFails(getDoc(doc(outsiderDb, "users", "alice")));
    await assertFails(getDoc(doc(outsiderDb, "users", "bob")));
    await assertFails(getDoc(doc(outsiderDb, "users", "outsider")));
    await assertFails(
      getDocs(query(collection(outsiderDb, "users"), where("visible", "==", true))),
    );
    await assertFails(setDoc(doc(outsiderDb, "users", "outsider"), validUserPayload()));
    await assertFails(getDoc(doc(outsiderDb, "other", "secret")));
    await assertFails(setDoc(doc(outsiderDb, "other", "secret"), { x: 1 }));
  });
});

describe("member visibility and ownership", () => {
  it("blocks reading a hidden user's document while allowing visible reads", async () => {
    const aliceDb = testEnv.authenticatedContext("alice").firestore();
    const bobDb = testEnv.authenticatedContext("bob").firestore();
    const carolDb = testEnv.authenticatedContext("carol").firestore();

    // Owner reads own hidden doc and non-existent own doc (for membership check)
    await assertSucceeds(getDoc(doc(aliceDb, "users", "alice")));
    const carolSnap = await assertSucceeds(getDoc(doc(carolDb, "users", "carol")));
    assert.equal(carolSnap.exists(), false);

    // Hidden Alice is unreadable by Bob
    await assertFails(getDoc(doc(bobDb, "users", "alice")));

    // Visible Bob is readable by Alice
    await assertSucceeds(getDoc(doc(aliceDb, "users", "bob")));

    // Query where visible == true returns only visible members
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

  it("denies arbitrary subcollections and unknown paths even for members", async () => {
    const aliceDb = testEnv.authenticatedContext("alice").firestore();
    await assertFails(getDoc(doc(aliceDb, "users", "alice", "private", "note")));
    await assertFails(setDoc(doc(aliceDb, "users", "alice", "private", "note"), { a: 1 }));
    await assertFails(getDoc(doc(aliceDb, "config", "app")));
  });
});

describe("users/{uid} schema validation", () => {
  it("allows valid create, all 365 unique days, and arrayUnion/arrayRemove updates", async () => {
    const carolDb = testEnv.authenticatedContext("carol").firestore();
    const aliceDb = testEnv.authenticatedContext("alice").firestore();
    const all365 = Array.from({ length: 365 }, (_, i) => i + 1);

    await assertSucceeds(
      setDoc(doc(carolDb, "users", "carol"), validUserPayload({ name: "Carol", days: [] })),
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
      setDoc(doc(carolDb, "users", "carol"), validUserPayload({ name: "Carol", days: all365 })),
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
