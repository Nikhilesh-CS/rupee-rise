(function () {
  "use strict";

  const config = window.RUPEERISE_CONFIG || {};
  const IST_OFFSET_MS = (5 * 60 + 30) * 60 * 1000;
  const DAY_MS = 24 * 60 * 60 * 1000;
  const REPO_PATTERN = /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/;
  const PROJECT_PATTERN = /^[a-z0-9-]+$/;

  // 1. Intro animation (~2s, skippable, respects prefers-reduced-motion)
  const introEl = document.getElementById("intro");
  const skipBtn = document.getElementById("intro-skip");
  if (introEl) {
    const reduceMotion =
      window.matchMedia &&
      window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const finishIntro = function () {
      if (introEl.classList.contains("is-done")) return;
      introEl.classList.add("is-done");
      window.setTimeout(function () {
        introEl.remove();
      }, 360);
    };
    if (skipBtn) {
      skipBtn.addEventListener("click", finishIntro);
    }
    introEl.addEventListener("click", finishIntro);
    window.setTimeout(finishIntro, reduceMotion ? 320 : 2000);
  }

  // 2. IST launch-date countdown (disappears automatically on 1 Jan 2027 IST)
  function istDateUtcMs(date) {
    const shifted = new Date(date.getTime() + IST_OFFSET_MS);
    return Date.UTC(
      shifted.getUTCFullYear(),
      shifted.getUTCMonth(),
      shifted.getUTCDate(),
    );
  }

  const badgeEl = document.getElementById("status-badge");
  const countdownEl = document.getElementById("countdown-text");
  const launchInstant = new Date(
    config.launchDateIsoIst || "2027-01-01T00:00:00+05:30",
  );
  const now = new Date();
  const isLaunched = now.getTime() >= launchInstant.getTime();

  if (isLaunched) {
    if (badgeEl) badgeEl.textContent = "Live";
    if (countdownEl) {
      countdownEl.textContent = "2027 challenge is live. Pay any day in any order.";
    }
  } else {
    const diffDays = Math.max(
      0,
      Math.round((istDateUtcMs(launchInstant) - istDateUtcMs(now)) / DAY_MS),
    );
    const label = diffDays === 1 ? "day" : "days";
    if (badgeEl) badgeEl.textContent = "Starts 1 Jan 2027";
    if (countdownEl) {
      countdownEl.textContent =
        "Starts 1 Jan 2027 · " + diffDays + " " + label + " left.";
    }
  }

  // 3. Live member counter via Firestore REST API (no SDK, no login, no cookies)
  const countEl = document.getElementById("member-count");
  const projectId =
    typeof config.firebaseProjectId === "string"
      ? config.firebaseProjectId.trim()
      : "";

  if (countEl && PROJECT_PATTERN.test(projectId)) {
    const counterUrl =
      "https://firestore.googleapis.com/v1/projects/" +
      encodeURIComponent(projectId) +
      "/databases/(default)/documents/stats/public";

    fetch(counterUrl, { method: "GET", credentials: "omit", cache: "no-store" })
      .then(function (res) {
        if (!res.ok) throw new Error("Counter unavailable");
        return res.json();
      })
      .then(function (json) {
        const raw =
          json &&
          json.fields &&
          json.fields.memberCount &&
          json.fields.memberCount.integerValue;
        const parsed = Number.parseInt(raw, 10);
        if (Number.isInteger(parsed) && parsed >= 0) {
          const word = parsed === 1 ? "person rising" : "people rising";
          countEl.textContent = parsed + " " + word;
        }
      })
      .catch(function () {
        // Keep honest "Invite-only" fallback if offline or not yet provisioned.
      });
  }

  // 4. Latest GitHub Release APK link and SHA-256 checksum
  const downloadLink = document.getElementById("download-link");
  const releasePageLink = document.getElementById("release-page-link");
  const releaseStatus = document.getElementById("release-status");
  const shaEl = document.getElementById("sha256-value");

  const repo =
    typeof config.githubRepo === "string" ? config.githubRepo.trim() : "";
  const staticSha =
    typeof config.releaseSha256 === "string" ? config.releaseSha256.trim() : "";

  if (staticSha && shaEl && /^[a-fA-F0-9]{64}$/.test(staticSha)) {
    shaEl.textContent = staticSha.toLowerCase();
  }

  if (REPO_PATTERN.test(repo)) {
    const apkUrl =
      "https://github.com/" + repo + "/releases/latest/download/RupeeRise.apk";
    const latestPageUrl = "https://github.com/" + repo + "/releases/latest";

    if (downloadLink) {
      downloadLink.setAttribute("href", apkUrl);
      downloadLink.classList.remove("is-disabled");
      downloadLink.removeAttribute("aria-disabled");
    }
    if (releasePageLink) {
      releasePageLink.setAttribute("href", latestPageUrl);
      releasePageLink.classList.remove("is-hidden");
    }
    if (releaseStatus) {
      releaseStatus.textContent =
        "Downloads the latest signed RupeeRise.apk directly from GitHub Releases.";
    }

    if (shaEl && !/^[a-fA-F0-9]{64}$/.test(staticSha)) {
      fetch("https://api.github.com/repos/" + repo + "/releases/latest", {
        method: "GET",
        credentials: "omit",
        headers: { Accept: "application/vnd.github+json" },
      })
        .then(function (res) {
          if (!res.ok) throw new Error("No release yet");
          return res.json();
        })
        .then(function (release) {
          if (release && typeof release.body === "string") {
            const match = release.body.match(/\b([a-fA-F0-9]{64})\b/);
            if (match) {
              shaEl.textContent = match[1].toLowerCase();
            }
          }
        })
        .catch(function () {
          // Leave static message if offline or release not yet created.
        });
    }
  }
})();
