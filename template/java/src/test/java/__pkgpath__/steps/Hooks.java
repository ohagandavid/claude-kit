package __package__.steps;

import __package__.support.Browsers;
import __package__.support.Traces;
import io.cucumber.java.After;
import io.cucumber.java.Before;
import io.cucumber.java.Scenario;

/** Each scenario: a fresh, traced browser context; the trace is kept only if the scenario fails. */
public class Hooks {
    private final World world;

    public Hooks(World world) {
        this.world = world;
    }

    @Before
    public void openBrowser(Scenario scenario) {
        world.context = Browsers.chromium().newContext();
        Traces.start(world.context, scenario.getName());
        world.page = world.context.newPage();
    }

    @After
    public void closeBrowser(Scenario scenario) {
        try {
            Traces.finish(world.context, scenario.getName(), scenario.isFailed());
        } finally {
            world.context.close();
        }
    }
}
