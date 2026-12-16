"""python3 -m unittest discover -s scripts/tests"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import build


def callback(name: str) -> str:
    return f"0000bf60 00000000     0                 godot::internal::EngineClassRegistration<godot::{name}>::callback()\n"


def helper(name: str, prefix: str = "_ZN") -> str:
    return (f"002f17ac 00000001     1         pose_tracker.os:"
            f"(.bss${prefix}5godot{len(name)}{name}37_gde_engine_class_registration_helperE)\n")


class UnregisteredClassesTest(unittest.TestCase):
    def test_all_registered(self):
        link_map = callback("Image") + callback("Node3D") + helper("Image") + helper("Node3D")
        self.assertEqual(build.unregistered_classes(link_map), set())

    def test_removed_class_is_reported(self):
        link_map = callback("Image") + callback("RefCounted") + helper("RefCounted")
        self.assertEqual(build.unregistered_classes(link_map), {"Image"})

    def test_guard_variable_is_not_a_registration(self):
        # Cas réel de la version 0.1.0 : seule la variable de garde (_ZGVN) restait.
        self.assertEqual(build.unregistered_classes(callback("Image") + helper("Image", "_ZGVN")), {"Image"})

    def test_unreadable_map_is_an_error(self):
        with self.assertRaises(ValueError):
            build.unregistered_classes("")


if __name__ == "__main__":
    unittest.main()
