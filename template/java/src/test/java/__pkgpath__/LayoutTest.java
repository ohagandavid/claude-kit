package __package__;

import static org.junit.jupiter.api.Assertions.assertTrue;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;

/**
 * Holds the code to its plan: the table in src/main/java/__pkgpath__/README.md, a package for
 * each part of the app and what each may build on. The table is the source, so growing the
 * app means adding a row there, not changing this test. It also holds the unit tests to
 * their plan: a test class for every class, and no browser in the tests of the rules.
 */
class LayoutTest {
    private static final String BASE = "__package__";
    private static final Path MAIN = Path.of("src/main/java");
    private static final Path TESTS = Path.of("src/test/java");
    private static final Path MAP = MAIN.resolve("__pkgpath__/README.md");
    private static final int MAX_LINES = 300;
    private static final Pattern ROW = Pattern.compile("^\\|\\s*`([\\w.]+)`\\s*\\|([^|]*)\\|([^|]*)\\|([^|]*)\\|");
    /** What only a test of the web layer may use: the browser, the page objects, the running app. */
    private static final Pattern BROWSER = Pattern.compile("^import\\s+(?:static\\s+)?(com\\.microsoft\\.playwright\\.|" + Pattern.quote(BASE) + "\\.(?:pages|support)\\.)");
    private static final Pattern IMPORT = Pattern.compile("^import\\s+(?:static\\s+)?([\\w.]+)\\s*;");

    /** The map's rows, in order: each package and the packages it may build on. */
    private static Map<String, List<String>> map() throws IOException {
        Map<String, List<String>> rows = new LinkedHashMap<>();
        for (String line : Files.readAllLines(MAP)) {
            Matcher m = ROW.matcher(line);
            if (!m.find()) continue;
            List<String> may = new ArrayList<>();
            for (String p : m.group(3).replace("`", "").split(",")) {
                String name = p.trim();
                if (name.isEmpty() || name.equalsIgnoreCase("nothing") || name.equalsIgnoreCase("none")) continue;
                may.add(name.startsWith(BASE) ? name : BASE + "." + name);
            }
            rows.put(m.group(1), may);
        }
        return rows;
    }

    /** The packages whose row says they serve the web: the only ones whose tests may use a browser or the running app. */
    private static List<String> web() throws IOException {
        List<String> out = new ArrayList<>();
        for (String line : Files.readAllLines(MAP)) {
            Matcher m = ROW.matcher(line);
            if (m.find() && m.group(4).trim().toLowerCase().startsWith("yes")) out.add(m.group(1));
        }
        return out;
    }

    private static List<Path> sources(Path root) throws IOException {
        try (Stream<Path> all = Files.walk(root)) {
            return all.filter(p -> p.toString().endsWith(".java")).sorted().toList();
        }
    }

    /** src/main/java/shop/cart/Basket.java is in the package shop.cart. */
    private static String packageOf(Path source) {
        return MAIN.relativize(source.getParent()).toString().replace('/', '.').replace('\\', '.');
    }

    private static void none(List<String> found, String what) {
        assertTrue(found.isEmpty(), what + ":\n  " + String.join("\n  ", found));
    }

    @Test
    void everyPackageIsInTheMap() throws IOException {
        Map<String, List<String>> rows = map();
        assertTrue(!rows.isEmpty(), MAP + " has no table of packages (a row begins: | `" + BASE + "` |)");
        List<String> wrong = new ArrayList<>();
        for (Path f : sources(MAIN)) {
            String p = packageOf(f);
            if (!rows.containsKey(p)) wrong.add("the package " + p + " is not in the map (" + MAP + "): " + f);
        }
        List<String> order = new ArrayList<>(rows.keySet());
        rows.forEach((p, may) -> {
            for (String d : may) {
                if (order.indexOf(d) < 0 || order.indexOf(d) >= order.indexOf(p)) {
                    wrong.add(MAP + ": " + p + " may build on " + d + ", which is not a row above it");
                }
            }
        });
        none(wrong, "Packages outside the plan");
    }

    @Test
    void noClassImportsFromAPackageItMayNotBuildOn() throws IOException {
        Map<String, List<String>> rows = map();
        List<String> wrong = new ArrayList<>();
        for (Path f : sources(MAIN)) {
            String own = packageOf(f);
            List<String> may = rows.getOrDefault(own, List.of());
            for (String line : Files.readAllLines(f)) {
                Matcher m = IMPORT.matcher(line.trim());
                if (!m.find() || !m.group(1).startsWith(BASE + ".")) continue;
                // the longest package of the map that the imported name is in
                String from = rows.keySet().stream().filter(p -> m.group(1).startsWith(p + "."))
                        .max((a, b) -> a.length() - b.length()).orElse(BASE);
                if (!from.equals(own) && !may.contains(from)) {
                    wrong.add(f + " imports " + m.group(1) + " from " + from + ", which its row in the map does not let it build on");
                }
            }
        }
        none(wrong, "Imports against the plan (" + MAP + ")");
    }

    @Test
    void everyClassHasItsTestClass() throws IOException {
        List<String> wrong = new ArrayList<>();
        for (Path f : sources(MAIN)) {
            String name = f.getFileName().toString().replace(".java", "");
            if (name.equals("package-info") || name.equals("module-info")) continue;
            Path test = TESTS.resolve(MAIN.relativize(f.getParent())).resolve(name + "Test.java");
            if (!Files.exists(test)) wrong.add(name + " has no unit test: " + name + "Test is missing (" + test + ")");
        }
        none(wrong, "Classes without a test class (CLAUDE.md, \"Unit tests\")");
    }

    @Test
    void onlyTheWebLayersTestsUseABrowserOrTheRunningApp() throws IOException {
        Map<String, List<String>> rows = map();
        List<String> web = web();
        List<String> wrong = new ArrayList<>();
        for (Path f : sources(TESTS)) {
            String p = TESTS.relativize(f.getParent()).toString().replace('/', '.').replace('\\', '.');
            // pages, steps and support are the tests' own tools, not rows of the map
            if (!rows.containsKey(p) || web.contains(p)) continue;
            for (String line : Files.readAllLines(f)) {
                Matcher m = BROWSER.matcher(line.trim());
                if (m.find()) wrong.add(f + " imports " + m.group(1) + "..., but " + p + " does not serve the web: its tests are plain JUnit, with no browser and no server");
            }
        }
        none(wrong, "Unit tests of the rules that reach for the web (" + MAP + ")");
    }

    @Test
    void noSourceFileIsLongerThanTheLimit() throws IOException {
        List<String> wrong = new ArrayList<>();
        List<Path> all = new ArrayList<>(sources(MAIN));
        all.addAll(sources(TESTS));
        for (Path f : all) {
            int n = Files.readAllLines(f).size();
            if (n > MAX_LINES) wrong.add(f + ": it is " + n + " lines long; the limit is " + MAX_LINES);
        }
        none(wrong, "Source files longer than " + MAX_LINES + " lines");
    }
}
