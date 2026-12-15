package __package__.support;

import com.microsoft.playwright.BrowserContext;
import com.microsoft.playwright.Page;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.TestInfo;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.api.extension.ExtensionContext;
import org.junit.jupiter.api.extension.TestWatcher;

/**
 * Base for plain JUnit 5 browser tests (the stories have their own hooks): each test gets a
 * fresh context and page on the app, traced, with the trace kept in build/traces/ only when
 * the test fails, exactly as for the stories.
 */
@ExtendWith(BasePlaywrightTest.TraceOnFailure.class)
public abstract class BasePlaywrightTest {
    protected BrowserContext context;
    protected Page page;

    @BeforeEach
    void openPage(TestInfo info) {
        context = Browsers.chromium().newContext();
        Traces.start(context, traceName(info.getTestClass(), info.getTestMethod().map(m -> m.getName())));
        page = context.newPage();
    }

    /** The app's address, started on a free port for this test run. */
    protected String baseUrl() {
        return TestApp.url();
    }

    private static String traceName(Optional<Class<?>> type, Optional<String> method) {
        return type.map(Class::getSimpleName).orElse("test") + "-" + method.orElse("");
    }

    /** Runs after the test and its @AfterEach methods, when the outcome is known. */
    static final class TraceOnFailure implements TestWatcher {
        @Override
        public void testSuccessful(ExtensionContext ctx) {
            finish(ctx, false);
        }

        @Override
        public void testAborted(ExtensionContext ctx, Throwable cause) {
            finish(ctx, false);
        }

        @Override
        public void testFailed(ExtensionContext ctx, Throwable cause) {
            finish(ctx, true);
        }

        private static void finish(ExtensionContext ctx, boolean failed) {
            ctx.getTestInstance()
                    .filter(BasePlaywrightTest.class::isInstance)
                    .map(BasePlaywrightTest.class::cast)
                    .filter(test -> test.context != null)
                    .ifPresent(test -> {
                        String name = traceName(ctx.getTestClass(), ctx.getTestMethod().map(m -> m.getName()));
                        try {
                            Traces.finish(test.context, name, failed);
                        } finally {
                            test.context.close();
                        }
                    });
        }
    }
}
