// Public, non-secret runtime settings for the RupeeRise static landing page.
// Set firebaseProjectId to enable the live Firestore REST counter (stats/public.memberCount).
// Set githubRepo (format: "owner/repo") to link directly to the latest GitHub Release APK.
window.RUPEERISE_CONFIG = Object.freeze({
  launchDateIsoIst: "2027-01-01T00:00:00+05:30",
  firebaseProjectId: "rupeerise-2027-app",
  githubRepo: "Nikhilesh-CS/rupee-rise",
  releaseSha256: "",
});
