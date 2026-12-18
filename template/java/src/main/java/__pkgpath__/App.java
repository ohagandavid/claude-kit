package __package__;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.InputStream;
import java.io.PrintStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.concurrent.Executors;

/**
 * __PROJECT__: serves the pages in src/main/resources/public with the JDK's own HTTP server,
 * so the app needs nothing beyond Java 21.
 */
public final class App {
    private static final Map<String, String> TYPES = Map.of(
            "html", "text/html; charset=utf-8",
            "css", "text/css; charset=utf-8",
            "js", "text/javascript; charset=utf-8",
            "svg", "image/svg+xml",
            "png", "image/png",
            "ico", "image/x-icon");

    private App() {}

    /** Starts the app on the port given as the first argument, or $PORT, or 8080. */
    public static void main(String[] args) throws IOException {
        run(args, System.getenv(), System.out);
    }

    /** What main does, with the environment and the output handed in, so a test can call it and stop the server. */
    static HttpServer run(String[] args, Map<String, String> env, PrintStream out) throws IOException {
        HttpServer server = start(new InetSocketAddress(Integer.parseInt(port(args, env))));
        out.println("__PROJECT__ on http://localhost:" + server.getAddress().getPort() + "/");
        return server;
    }

    /** The port to serve on: the first argument, or $PORT, or 8080. */
    static String port(String[] args, Map<String, String> env) {
        return args.length > 0 ? args[0] : env.getOrDefault("PORT", "8080");
    }

    /** Starts serving at the address; port 0 takes a free port (the tests do), read back from getAddress(). */
    public static HttpServer start(InetSocketAddress address) throws IOException {
        HttpServer server = HttpServer.create(address, 0);
        server.createContext("/", App::serve);
        server.setExecutor(Executors.newVirtualThreadPerTaskExecutor());
        server.start();
        return server;
    }

    private static void serve(HttpExchange exchange) throws IOException {
        // The exchange is closed whatever the answer was, and however answering ended.
        try (exchange) {
            answer(exchange);
        }
    }

    private static void answer(HttpExchange exchange) throws IOException {
        String method = exchange.getRequestMethod();
        if (!method.equals("GET") && !method.equals("HEAD")) {
            send(exchange, 405, "text/plain; charset=utf-8", "Method not allowed".getBytes(StandardCharsets.UTF_8));
            return;
        }
        String path = exchange.getRequestURI().getPath();
        if (path.endsWith("/")) path += "index.html";
        // Only files under public/ are served; a path climbing out of it is simply not found.
        InputStream in = path.contains("..") ? null : App.class.getResourceAsStream("/public" + path);
        if (in == null) {
            send(exchange, 404, "text/plain; charset=utf-8", "Not found".getBytes(StandardCharsets.UTF_8));
            return;
        }
        byte[] body;
        try (in) { body = in.readAllBytes(); }
        String ext = path.substring(path.lastIndexOf('.') + 1);
        send(exchange, 200, TYPES.getOrDefault(ext, "application/octet-stream"), body);
    }

    private static void send(HttpExchange exchange, int status, String type, byte[] body) throws IOException {
        exchange.getResponseHeaders().set("Content-Type", type);
        boolean head = exchange.getRequestMethod().equals("HEAD");
        exchange.sendResponseHeaders(status, head ? -1 : body.length);
        if (!head) exchange.getResponseBody().write(body);
    }
}
