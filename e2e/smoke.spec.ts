import { test, expect } from '@playwright/test';

test.describe('CHALLENGE core routes smoke check', () => {
  test('home route responds without server error', async ({ page }) => {
    const response = await page.goto('/');
    expect(response?.status()).toBeLessThan(500);
    await expect(page.locator('body')).toBeVisible();
  });

  for (const route of ['/dashboard', '/daily', '/competition', '/calendar', '/stats', '/review', '/settings', '/profile', '/relationships', '/u/00000000-0000-0000-0000-000000000001']) {
    test(`route ${route} renders or redirects cleanly without 500 error`, async ({ page }) => {
      const response = await page.goto(route);
      expect(response?.status()).toBeLessThan(500);
      await expect(page.locator('body')).toBeVisible();
    });
  }
});

test.describe('CHALLENGE interactive & runtime checks', () => {
  test('home page renders non-empty content without uncaught page errors', async ({ page }) => {
    const pageErrors: string[] = [];
    page.on('pageerror', (err) => pageErrors.push(err.message));

    const response = await page.goto('/');
    expect(response?.status()).toBeLessThan(500);
    const text = await page.locator('body').innerText();
    expect(text.trim().length).toBeGreaterThan(0);
    expect(pageErrors).toEqual([]);
  });
});


test.describe('CHALLENGE phone-first authentication screen', () => {
  test('signup form is reachable and fits a narrow mobile viewport', async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 800 });
    const pageErrors: string[] = [];
    page.on('pageerror', (error) => pageErrors.push(error.message));

    const response = await page.goto('/login');
    expect(response?.status()).toBeLessThan(500);
    await expect(page.getByRole('button', { name: 'أنشئ حساباً' })).toBeVisible();
    await page.getByRole('button', { name: 'أنشئ حساباً' }).click();

    await expect(page.getByRole('heading', { name: 'أنشئ حسابك' })).toBeVisible();
    await expect(page.getByPlaceholder('اسمك')).toBeVisible();
    await expect(page.getByPlaceholder('name@example.com')).toBeVisible();
    await expect(page.getByPlaceholder('٨ أحرف على الأقل')).toBeVisible();

    const dimensions = await page.evaluate(() => ({
      viewport: document.documentElement.clientWidth,
      document: document.documentElement.scrollWidth,
    }));
    expect(dimensions.document).toBeLessThanOrEqual(dimensions.viewport);
    expect(pageErrors).toEqual([]);
  });
});
