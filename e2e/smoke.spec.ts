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
    await expect(page.locator('[data-auth-ready="true"]')).toBeVisible();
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

  test('signup and login screens switch in both directions after hydration', async ({ page }) => {
    await page.setViewportSize({ width: 360, height: 800 });
    await page.goto('/login');
    await expect(page.locator('[data-auth-ready="true"]')).toBeVisible();

    await expect(page.getByRole('heading', { name: 'مرحباً بعودتك' })).toBeVisible();
    await page.getByRole('button', { name: 'أنشئ حساباً' }).click();
    await expect(page.getByRole('heading', { name: 'أنشئ حسابك' })).toBeVisible();
    await page.getByRole('button', { name: 'سجّل الدخول' }).click();
    await expect(page.getByRole('heading', { name: 'مرحباً بعودتك' })).toBeVisible();
    await page.getByRole('button', { name: 'أنشئ حساباً' }).click();
    await expect(page.getByRole('heading', { name: 'أنشئ حسابك' })).toBeVisible();
  });

  test('signup validates fields and displays authentication errors without contacting production', async ({ page }) => {
    let signupRequestUrl = '';
    await page.route('**/auth/v1/signup**', async (route) => {
      const request = route.request();
      const corsHeaders = {
        'access-control-allow-origin': 'http://127.0.0.1:3000',
        'access-control-allow-methods': 'POST, OPTIONS',
        'access-control-allow-headers': 'apikey, authorization, content-type, x-client-info',
        'access-control-max-age': '86400',
      };

      if (request.method() === 'OPTIONS') {
        await route.fulfill({ status: 204, headers: corsHeaders });
        return;
      }

      signupRequestUrl = request.url();
      await route.fulfill({
        status: 400,
        contentType: 'application/json',
        headers: corsHeaders,
        body: JSON.stringify({
          code: 'weak_password',
          message: 'رفض تجريبي من خدمة المصادقة',
        }),
      });
    });

    await page.setViewportSize({ width: 360, height: 800 });
    await page.goto('/login');
    await expect(page.locator('[data-auth-ready="true"]')).toBeVisible();
    await page.getByRole('button', { name: 'أنشئ حساباً' }).click();
    await expect(page.getByRole('heading', { name: 'أنشئ حسابك' })).toBeVisible();

    const name = page.getByPlaceholder('اسمك');
    const email = page.getByPlaceholder('name@example.com');
    const password = page.getByPlaceholder('٨ أحرف على الأقل');
    const form = page.locator('form');

    await name.fill('A');
    await email.fill('not-an-email');
    await password.fill('123');
    expect(await form.evaluate((element: HTMLFormElement) => element.checkValidity())).toBe(false);

    await name.fill('Test User');
    await email.fill('qa@example.invalid');
    await password.fill('secure-test-password');
    expect(await form.evaluate((element: HTMLFormElement) => element.checkValidity())).toBe(true);

    await page.getByRole('button', { name: 'إنشاء الحساب' }).click();
    await expect(page.getByText('رفض تجريبي من خدمة المصادقة')).toBeVisible();
    expect(signupRequestUrl).toContain('https://challenge-e2e.invalid/auth/v1/signup');
  });

});
