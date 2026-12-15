package __package__;

import static com.microsoft.playwright.assertions.PlaywrightAssertions.assertThat;

import __package__.pages.CounterPage;
import __package__.support.BasePlaywrightTest;
import org.junit.jupiter.api.Test;

/** A plain JUnit 5 browser test, for checks that read better as code than as a story. */
class HomePageTest extends BasePlaywrightTest {
    @Test
    void theHomePageIsNamedAfterTheApp() {
        CounterPage counter = new CounterPage(page).open(baseUrl());
        assertThat(page).hasTitle("__PROJECT__");
        assertThat(counter.heading()).hasText("__PROJECT__");
        assertThat(counter.total()).hasText("Not counted yet.");
    }
}
