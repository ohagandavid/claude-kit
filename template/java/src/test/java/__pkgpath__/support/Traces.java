package __package__.support;

import com.microsoft.playwright.BrowserContext;
import com.microsoft.playwright.Tracing;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Locale;

/**
 * A Playwright trace per test, kept only when the test fails: build/traces/<test-name>.zip
 * (-DtraceDir moves it). Open one with ./gradlew playwright --args="show-trace <zip>".
 */
public final class Traces {
    private Traces() {}

    /** Starts tracing the context, and drops the trace an earlier failing run of this test left. */
    public static void start(BrowserContext context, String testName) {
        try {
            Files.deleteIfExists(file(testName));
        } catch (IOException e) {
            throw new UncheckedIOException(e);
        }
        context.tracing().start(new Tracing.StartOptions().setScreenshots(true).setSnapshots(true));
    }

    /** Stops tracing; saves the trace only when the test failed, and says where. */
    public static void finish(BrowserContext context, String testName, boolean failed) {
        if (!failed) {
            context.tracing().stop();
            return;
        }
        Path zip = file(testName);
        context.tracing().stop(new Tracing.StopOptions().setPath(zip));
        System.err.println("trace: " + zip);
    }

    /** build/traces/one-click-is-counted-in-the-singular.zip for "One click is counted in the singular". */
    public static Path file(String testName) {
        String slug = testName.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9]+", "-").replaceAll("^-|-$", "");
        return Path.of(System.getProperty("traceDir", "build/traces")).resolve((slug.isEmpty() ? "test" : slug) + ".zip");
    }
}
