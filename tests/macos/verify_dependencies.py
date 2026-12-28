"""024 AC-5. Keep the graph strict as the probe grows."""
import unittest

from verify import verify_dependencies

EDGE = "apps/probe -> packages/bte (75)"
GRAPH = EDGE + "\nskipped=0"
LIBS = "/private/tmp/probe:\n\t/usr/lib/libSystem.B.dylib (compatibility version 1.0.0)"


class Dependencies(unittest.TestCase):
    def test_weight(self):
        for count in (1, 45, 75, 100):
            verify_dependencies(GRAPH.replace("75", str(count)), LIBS)

    def test_only_core(self):
        for graph in ("", EDGE, GRAPH.replace("=0", "=1"), GRAPH.replace("75", "0"),
                      GRAPH.replace("75", "-1"), GRAPH.replace("75", "1.5"),
                      GRAPH.replace("75", "1) extra ("), GRAPH.replace("bte", "ui"),
                      "packages/bte -> apps/probe (1)\nskipped=0", EDGE + "\n" + GRAPH,
                      "apps/probe -> .blood/pkgs/abc (2)\n" + GRAPH,
                      GRAPH + "\napps/probe -> shared/desktop (1)"):
            with self.subTest(graph=graph), self.assertRaises(RuntimeError):
                verify_dependencies(graph, LIBS)

    def test_only_system_library(self):
        for libs in ("", LIBS.replace("/usr/lib/", "/tmp/"), LIBS.replace("libSystem", "AppKit"),
                     LIBS + "\n\t/System/Library/Frameworks/AppKit.framework/AppKit"):
            with self.subTest(libs=libs), self.assertRaises(RuntimeError):
                verify_dependencies(GRAPH, libs)


if __name__ == "__main__":
    unittest.main()
