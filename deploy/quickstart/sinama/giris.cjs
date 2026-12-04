// YALNIZ YEREL DEMO: bir demo kullanıcının tarayıcıda hesap merkezine girişi (uctan-uca.sh çağırır).
// Gereken: playwright-core (NODE_PATH ile) ve Chrome. Ortam: QS_MY_ORIGIN, QS_E_ORIGIN,
// QS_SINAMA_KULLANICI, QS_SINAMA_PAROLA; isteğe bağlı QS_SINAMA_CHROME (Chrome'un yolu) ve
// QS_SINAMA_CIKTI (ekran görüntüsünün klasörü).
// Sertifika denetimini uctan-uca.sh curl --cacert ile yapar; tarayıcı yerel CA'yı tanımadığı için
// sertifika hatalarını yok sayar.
"use strict";

const path = require("node:path");
const { chromium } = require("playwright-core");

const my = new URL(process.env.QS_MY_ORIGIN);
const e = new URL(process.env.QS_E_ORIGIN);
const username = process.env.QS_SINAMA_KULLANICI;
const password = process.env.QS_SINAMA_PAROLA;
const outputDir = process.env.QS_SINAMA_CIKTI || ".";

async function main() {
  if (!username || !password) throw new Error("QS_SINAMA_KULLANICI ve QS_SINAMA_PAROLA gerekli");
  const browser = await chromium.launch(
    process.env.QS_SINAMA_CHROME
      ? { executablePath: process.env.QS_SINAMA_CHROME }
      : { channel: "chrome" },
  );
  const context = await browser.newContext({ ignoreHTTPSErrors: true, locale: "tr-TR" });
  const page = await context.newPage();
  const shot = (name) =>
    page.screenshot({ path: path.join(outputDir, `giris-${username}-${name}.png`), fullPage: true }).catch(() => {});
  try {
    await page.goto(new URL("/api/auth/login?returnTo=%2F", my).href);
    await page.waitForURL((url) => url.origin === e.origin, { timeout: 30_000 });
    const usernameField = page.locator('input[name="username"]');
    // e-skylab-theme önce bir karşılama gösterir: "E-postayla devam et".
    const emailChoice = page.getByText(/E-postayla devam et|Continue with e-?mail/i).first();
    await Promise.race([
      usernameField.waitFor({ timeout: 15_000 }),
      emailChoice.waitFor({ timeout: 15_000 }),
    ]).catch(() => {});
    if (!(await usernameField.isVisible()) && (await emailChoice.isVisible())) {
      await emailChoice.click();
    }
    await usernameField.fill(username);
    const passwordField = page.locator('input[name="password"]');
    if (!(await passwordField.isVisible())) {
      // Önce kullanıcı adı, sonra parola soran akış.
      await page.locator('input[name="username"]').press("Enter");
      await passwordField.waitFor({ timeout: 15_000 });
    }
    await passwordField.fill(password);
    await Promise.all([
      page.waitForURL((url) => url.origin === my.origin && !url.pathname.startsWith("/login"), {
        timeout: 60_000,
      }),
      passwordField.press("Enter"),
    ]);
    await page.waitForLoadState("networkidle", { timeout: 30_000 }).catch(() => {});
    // Oturumla kimlik: hesap merkezi kişinin token'ıyla Keycloak'tan okur.
    const identity = await page.request.get(new URL("/api/account/identity", my).href);
    const body = identity.ok() ? await identity.json() : null;
    if (!body || body.username !== username) {
      throw new Error(`/api/account/identity HTTP ${identity.status()}, kullanıcı ${body ? body.username : "-"}`);
    }
    await shot("tamam");
    console.log(`${username}: ${page.url().replace(my.origin, "")} (${await page.title()}), kimlik okundu`);
  } catch (error) {
    await shot("hata");
    console.error(`${username}: ${error.message}; son adres ${page.url().split("?")[0]}`);
    process.exitCode = 1;
  } finally {
    await browser.close();
  }
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
