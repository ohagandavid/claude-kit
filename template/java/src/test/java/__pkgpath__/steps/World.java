package __package__.steps;

import com.microsoft.playwright.BrowserContext;
import com.microsoft.playwright.Page;

/** What one scenario shares between its hooks and steps (PicoContainer makes one per scenario). */
public class World {
    BrowserContext context;
    Page page;
}
