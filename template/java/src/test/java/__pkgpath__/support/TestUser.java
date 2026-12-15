package __package__.support;

/**
 * Who the tests act as. Never write a user into a test: take it from here, so a run can
 * pick another with ./gradlew test -DtestUser="Kim Lee".
 */
public final class TestUser {
    private TestUser() {}

    public static String name() {
        String name = System.getProperty("testUser", "").trim();
        return name.isEmpty() ? "Ada Okafor" : name;
    }
}
