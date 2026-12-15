package __package__;

import static org.junit.jupiter.api.Assertions.assertEquals;

import __package__.support.TestApp;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import org.junit.jupiter.api.Test;

/** The server itself, without a browser. */
class AppTest {
    private final HttpClient http = HttpClient.newHttpClient();

    private HttpResponse<String> get(String path) throws Exception {
        return http.send(HttpRequest.newBuilder(URI.create(TestApp.url() + path)).build(), HttpResponse.BodyHandlers.ofString());
    }

    @Test
    void servesThePageAsHtml() throws Exception {
        HttpResponse<String> page = get("");
        assertEquals(200, page.statusCode());
        assertEquals("text/html; charset=utf-8", page.headers().firstValue("Content-Type").orElse(""));
    }

    @Test
    void anUnknownPathIsNotFound() throws Exception {
        assertEquals(404, get("nothing-here.html").statusCode());
    }

    @Test
    void refusesToClimbOutOfThePublicFolder() throws Exception {
        assertEquals(404, get("..%2FApp.class").statusCode());
    }
}
