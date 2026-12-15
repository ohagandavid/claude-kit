package __package__.support;

import com.microsoft.playwright.Browser;
import com.microsoft.playwright.BrowserType;
import com.microsoft.playwright.Playwright;

/**
 * One headless Chromium for the whole test run: launching a browser takes far longer than
 * opening a fresh context, and each test gets its own context (cookies, storage, trace).
 */
public final class Browsers {
    private static Playwright playwright;
    private static Browser chromium;

    private Browsers() {}

    public static synchronized Browser chromium() {
        if (chromium == null) {
            playwright = Playwright.create();
            chromium = playwright.chromium().launch(new BrowserType.LaunchOptions().setHeadless(true));
            Runtime.getRuntime().addShutdownHook(new Thread(playwright::close));
        }
        return chromium;
    }
}
