package __package__.support;

import __package__.App;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;

/** The app under test: started once per test run on a free loopback port, stopped when the JVM ends. */
public final class TestApp {
    private static HttpServer server;

    private TestApp() {}

    /** The app's address, such as http://127.0.0.1:41234/ (it starts on first use). */
    public static synchronized String url() {
        if (server == null) {
            try {
                server = App.start(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0));
            } catch (IOException e) {
                throw new UncheckedIOException("The app did not start", e);
            }
            HttpServer started = server;
            Runtime.getRuntime().addShutdownHook(new Thread(() -> started.stop(0)));
        }
        return "http://127.0.0.1:" + server.getAddress().getPort() + "/";
    }
}
