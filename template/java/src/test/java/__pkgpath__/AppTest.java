package __package__;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import __package__.support.TestApp;
import com.sun.net.httpserver.HttpServer;
import java.io.ByteArrayOutputStream;
import java.io.PrintStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.util.Map;
import org.junit.jupiter.api.Test;

/**
 * The unit tests of App, the server itself, without a browser: what it serves, what it
 * refuses, and which port it takes. Every class has a test class like this one, and a full
 * run fails unless the tests ran every line and branch (CLAUDE.md, "Unit tests").
 */
class AppTest {
    private final HttpClient http = HttpClient.newHttpClient();

    private HttpResponse<String> send(String method, String path) throws Exception {
        HttpRequest request = HttpRequest.newBuilder(URI.create(TestApp.url() + path)).method(method, HttpRequest.BodyPublishers.noBody()).build();
        return http.send(request, HttpResponse.BodyHandlers.ofString());
    }

    private HttpResponse<String> get(String path) throws Exception {
        return send("GET", path);
    }

    private static String type(HttpResponse<String> response) {
        return response.headers().firstValue("Content-Type").orElse("");
    }

    @Test
    void servesThePageAsHtml() throws Exception {
        HttpResponse<String> page = get("");
        assertEquals(200, page.statusCode());
        assertEquals("text/html; charset=utf-8", type(page));
        assertTrue(page.body().contains("<title>__PROJECT__</title>"), "the page is the app's own");
    }

    @Test
    void servesAFileByItsNameWithTheTypeOfItsExtension() throws Exception {
        HttpResponse<String> script = get("app.js");
        assertEquals(200, script.statusCode());
        assertEquals("text/javascript; charset=utf-8", type(script));
        assertEquals("text/css; charset=utf-8", type(get("style.css")));
    }

    @Test
    void aHeadRequestGetsTheHeadersAndNoBody() throws Exception {
        HttpResponse<String> head = send("HEAD", "");
        assertEquals(200, head.statusCode());
        assertEquals("text/html; charset=utf-8", type(head));
        assertEquals("", head.body());
    }

    @Test
    void anyOtherMethodIsNotAllowed() throws Exception {
        HttpResponse<String> post = send("POST", "");
        assertEquals(405, post.statusCode());
        assertEquals("Method not allowed", post.body());
    }

    @Test
    void anUnknownPathIsNotFound() throws Exception {
        HttpResponse<String> missing = get("nothing-here.html");
        assertEquals(404, missing.statusCode());
        assertEquals("Not found", missing.body());
    }

    @Test
    void refusesToClimbOutOfThePublicFolder() throws Exception {
        assertEquals(404, get("..%2FApp.class").statusCode());
    }

    @Test
    void thePortIsTheFirstArgumentThenThePortVariableThen8080() {
        assertEquals("9000", App.port(new String[] {"9000"}, Map.of("PORT", "7000")));
        assertEquals("7000", App.port(new String[0], Map.of("PORT", "7000")));
        assertEquals("8080", App.port(new String[0], Map.of()));
    }

    @Test
    void runStartsTheServerAndSaysWhereItIs() throws Exception {
        ByteArrayOutputStream said = new ByteArrayOutputStream();
        // port 0 takes a free port, so this server never meets the one the other tests use
        HttpServer server = App.run(new String[] {"0"}, Map.of(), new PrintStream(said, true, StandardCharsets.UTF_8));
        try {
            int port = server.getAddress().getPort();
            assertEquals("__PROJECT__ on http://localhost:" + port + "/", said.toString(StandardCharsets.UTF_8).trim());
            HttpRequest request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port + "/")).build();
            assertEquals(200, http.send(request, HttpResponse.BodyHandlers.ofString()).statusCode());
        } finally {
            server.stop(0);
        }
    }

    @Test
    void mainStartsOnThePortItIsGiven() {
        // main keeps its server to itself, so this one runs until the tests' JVM ends, as the app does
        assertDoesNotThrow(() -> App.main(new String[] {"0"}));
    }
}
