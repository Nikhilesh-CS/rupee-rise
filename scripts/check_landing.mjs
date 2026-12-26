import { readFileSync, existsSync } from "node:fs";
import { resolve, dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = dirname(fileURLToPath(import.meta.url));
const rootDir = resolve(__dirname, "..");
const publicDir = join(rootDir, "public");
const indexPath = join(publicDir, "index.html");
const stylesPath = join(publicDir, "styles.css");
const firebaseJsonPath = join(rootDir, "firebase.json");

const errors = [];

function checkNoForbiddenHosts(content, fileLabel) {
  const forbiddenHosts = [
    "googletagmanager.com",
    "google-analytics.com",
    "fonts.googleapis.com",
    "fonts.gstatic.com",
    "connect.facebook.net",
    "hotjar.com",
    "segment.com",
    "cdnjs.cloudflare.com",
    "unpkg.com",
    "jsdelivr.net",
  ];
  const lower = content.toLowerCase();
  for (const host of forbiddenHosts) {
    if (lower.includes(host)) {
      errors.push(`${fileLabel} references disallowed third-party host: ${host}`);
    }
  }
}

function checkNoPlaceholders(content, fileLabel) {
  if (/TODO|FIXME|PLACEHOLDER/i.test(content)) {
    errors.push(`${fileLabel} contains forbidden marker (TODO/FIXME/PLACEHOLDER).`);
  }
}

function verifyLocalAsset(ref, fileLabel) {
  const cleanRef = ref.split("?")[0].replace(/^\/+/, "");
  if (!cleanRef) return;
  const target = resolve(publicDir, cleanRef);
  if (!target.startsWith(publicDir) || !existsSync(target)) {
    errors.push(`${fileLabel} has broken or unsafe local reference: ${ref}`);
  }
}

if (!existsSync(indexPath)) {
  errors.push("Missing public/index.html");
} else {
  const html = readFileSync(indexPath, "utf8");
  checkNoPlaceholders(html, "public/index.html");
  checkNoForbiddenHosts(html, "public/index.html");

  const inlineScriptMatches = html.match(/<script(?![^>]*\bsrc=)[^>]*>/gi);
  if (inlineScriptMatches) {
    errors.push(
      `Found inline <script> tag violating strict CSP: ${inlineScriptMatches.join(", ")}`,
    );
  }
  if (/<style\b/i.test(html)) {
    errors.push("Found inline <style> block violating strict CSP (style-src 'self').");
  }
  if (/\sstyle\s*=/i.test(html)) {
    errors.push("Found inline style attribute violating strict CSP (style-src 'self').");
  }
  if (/<form\b/i.test(html)) {
    errors.push("Landing page must not contain any <form> element.");
  }

  const attrRegex = /\b(?:href|src)=["']([^"'#]+)["']/gi;
  let match;
  while ((match = attrRegex.exec(html)) !== null) {
    const ref = match[1].trim();
    if (ref.startsWith("https://") || ref.startsWith("mailto:") || ref.startsWith("data:")) {
      continue;
    }
    if (ref.startsWith("http://")) {
      errors.push(`Insecure http:// link found: ${ref}`);
      continue;
    }
    verifyLocalAsset(ref, "public/index.html");
  }
}

if (!existsSync(stylesPath)) {
  errors.push("Missing public/styles.css");
} else {
  const css = readFileSync(stylesPath, "utf8");
  checkNoPlaceholders(css, "public/styles.css");
  checkNoForbiddenHosts(css, "public/styles.css");

  const urlRegex = /url\(\s*["']?([^"')]+)["']?\s*\)/gi;
  let match;
  while ((match = urlRegex.exec(css)) !== null) {
    const ref = match[1].trim();
    if (ref.startsWith("data:")) continue;
    if (ref.startsWith("http://") || ref.startsWith("https://")) {
      errors.push(`public/styles.css must not load external asset: ${ref}`);
      continue;
    }
    verifyLocalAsset(ref, "public/styles.css");
  }
}

for (const jsFile of ["config.js", "app.js"]) {
  const fullPath = join(publicDir, jsFile);
  if (!existsSync(fullPath)) {
    errors.push(`Missing public/${jsFile}`);
    continue;
  }
  const src = readFileSync(fullPath, "utf8");
  checkNoPlaceholders(src, `public/${jsFile}`);
  checkNoForbiddenHosts(src, `public/${jsFile}`);
  if (/document\.cookie/i.test(src)) {
    errors.push(`public/${jsFile} must not use document.cookie.`);
  }
  if (/localStorage|sessionStorage/i.test(src)) {
    errors.push(`public/${jsFile} must not store browser data.`);
  }
}

if (!existsSync(firebaseJsonPath)) {
  errors.push("Missing firebase.json");
} else {
  const firebaseConfig = JSON.parse(readFileSync(firebaseJsonPath, "utf8"));
  const headerRules = firebaseConfig?.hosting?.headers ?? [];
  const allHeaders = new Map();

  for (const rule of headerRules) {
    if (rule.source === "**") {
      for (const h of rule.headers ?? []) {
        allHeaders.set(h.key.toLowerCase(), h.value);
      }
    }
  }

  const requiredHeaders = [
    "content-security-policy",
    "x-content-type-options",
    "x-frame-options",
    "referrer-policy",
    "permissions-policy",
    "strict-transport-security",
    "cross-origin-opener-policy",
  ];

  for (const header of requiredHeaders) {
    if (!allHeaders.has(header) || !allHeaders.get(header).trim()) {
      errors.push(`firebase.json is missing required global security header: ${header}`);
    }
  }

  const csp = allHeaders.get("content-security-policy") ?? "";
  for (const directive of [
    "default-src 'none'",
    "script-src 'self'",
    "style-src 'self'",
    "font-src 'self'",
    "frame-ancestors 'none'",
    "base-uri 'none'",
    "form-action 'none'",
    "object-src 'none'",
  ]) {
    if (!csp.includes(directive)) {
      errors.push(`CSP missing strict directive: ${directive}`);
    }
  }
  if (csp.includes("'unsafe-inline'") || csp.includes("'unsafe-eval'")) {
    errors.push("CSP must not allow 'unsafe-inline' or 'unsafe-eval'.");
  }
  if (allHeaders.get("x-content-type-options") !== "nosniff") {
    errors.push("X-Content-Type-Options must be 'nosniff'.");
  }
  if (allHeaders.get("x-frame-options") !== "DENY") {
    errors.push("X-Frame-Options must be 'DENY'.");
  }
}

if (errors.length > 0) {
  console.error("Landing page / security header check failed:");
  for (const err of errors) {
    console.error(`  - ${err}`);
  }
  process.exit(1);
}

console.log("Landing page link, font, script, CSP, and security header checks passed.");
