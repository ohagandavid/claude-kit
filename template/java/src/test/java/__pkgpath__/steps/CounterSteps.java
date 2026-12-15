package __package__.steps;

import static com.microsoft.playwright.assertions.PlaywrightAssertions.assertThat;

import __package__.pages.CounterPage;
import __package__.support.TestApp;
import __package__.support.TestUser;
import io.cucumber.java.en.Given;
import io.cucumber.java.en.Then;
import io.cucumber.java.en.When;

/** The steps of tests/stories/counter.feature, through the CounterPage page object. */
public class CounterSteps {
    private final World world;
    private CounterPage counter;

    public CounterSteps(World world) {
        this.world = world;
    }

    @Given("the test user opens the app")
    public void opensTheApp() {
        counter = new CounterPage(world.page).open(TestApp.url());
    }

    @When("they click Count {int} time(s)")
    public void clickCount(int times) {
        counter.count(times);
    }

    @When("they type their name")
    public void typeTheirName() {
        counter.typeName(TestUser.name());
    }

    @Then("the page says {string}")
    public void pageSays(String text) {
        assertThat(counter.total()).hasText(text);
    }

    @Then("the page greets them by name")
    public void greetsThem() {
        assertThat(counter.greeting()).hasText("Hello, " + TestUser.name() + "!");
    }
}
