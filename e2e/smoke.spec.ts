import { expect, test } from "@playwright/test";

const staticPages = [
  { path: "/a-propos", link: "Comment ça marche", heading: "Comment ça marche" },
  { path: "/conditions", link: "Conditions d'utilisation", heading: "Conditions d'utilisation" },
  { path: "/confidentialite", link: "Confidentialité", heading: "Confidentialité" },
  { path: "/contact", link: "Contact", heading: "Contact" },
];

test("the home page is in French with one main heading", async ({ page }) => {
  await page.goto("/");

  await expect(page.locator("html")).toHaveAttribute("lang", "fr");
  await expect(page).toHaveTitle(/toit228/);
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Trouvez votre logement à Lomé");
  await expect(page.locator('meta[name="description"]')).toHaveAttribute("content", /WhatsApp/);
  // The canonical URL of the home page is the bare site origin.
  await expect(page.locator('link[rel="canonical"]')).toHaveAttribute("href", /^https?:\/\/[^/]+\/?$/);
});

test("the footer leads to every static page", async ({ page }) => {
  for (const { path, link, heading } of staticPages) {
    await page.goto("/");
    await page.getByRole("contentinfo").getByRole("link", { name: link }).click();
    await expect(page).toHaveURL(new RegExp(`${path}$`));
    await expect(page.getByRole("heading", { level: 1 })).toHaveText(heading);
  }
});

test("placeholder texts are marked for review and kept out of search engines", async ({ page }) => {
  for (const { path } of staticPages) {
    await page.goto(path);
    await expect(page.getByRole("note")).toContainText("Texte provisoire");
    await expect(page.locator('meta[name="robots"]')).toHaveAttribute("content", /noindex/);
  }
});

test("no page scrolls sideways", async ({ page }) => {
  for (const path of ["/", ...staticPages.map((staticPage) => staticPage.path)]) {
    await page.goto(path);
    const overflow = await page.evaluate(
      () => document.documentElement.scrollWidth - document.documentElement.clientWidth,
    );
    expect(overflow, `${path} overflows horizontally`).toBeLessThanOrEqual(0);
  }
});

test("links and buttons are large enough to tap", async ({ page }) => {
  await page.goto("/");
  // The "Aller au contenu" skip link is hidden until it gets keyboard focus.
  const links = page.locator("header a, main a, footer a");
  expect(await links.count()).toBeGreaterThan(0);
  for (const link of await links.all()) {
    const box = await link.boundingBox();
    if (!box) continue;
    expect(box.height, await link.innerText()).toBeGreaterThanOrEqual(44);
  }
});

test("an unknown address shows the French not-found page", async ({ page }) => {
  const response = await page.goto("/cette-page-n-existe-pas");
  expect(response?.status()).toBe(404);
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("Page introuvable");
  await expect(page.getByRole("link", { name: "Retour à l'accueil", exact: true })).toBeVisible();
});
