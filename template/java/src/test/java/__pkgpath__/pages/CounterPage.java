package __package__.pages;

import com.microsoft.playwright.Locator;
import com.microsoft.playwright.Page;
import com.microsoft.playwright.options.AriaRole;

/**
 * The counter page, as a user sees it. Steps and tests talk to the page only through page
 * objects like this one, so a change of markup is fixed in one place. Only the designer
 * changes page objects. Locators go by role, label or test id, never XPath or CSS paths.
 */
public final class CounterPage {
    private final Page page;

    public CounterPage(Page page) {
        this.page = page;
    }

    public CounterPage open(String baseUrl) {
        page.navigate(baseUrl);
        return this;
    }

    public Locator heading() {
        return page.getByRole(AriaRole.HEADING, new Page.GetByRoleOptions().setLevel(1));
    }

    public Locator countButton() {
        return page.getByRole(AriaRole.BUTTON, new Page.GetByRoleOptions().setName("Count").setExact(true));
    }

    public Locator nameField() {
        return page.getByLabel("Your name");
    }

    public Locator greeting() {
        return page.getByRole(AriaRole.STATUS);
    }

    public Locator total() {
        return page.getByTestId("total");
    }

    public void count(int times) {
        for (int i = 0; i < times; i++) {
            countButton().click();
        }
    }

    public void typeName(String name) {
        nameField().fill(name);
    }
}
