"""Regression cases for the structural options layout scan."""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from options_layout import findings


class OptionsLayoutTests(unittest.TestCase):
    def test_original_nameplates_and_chat_patterns(self):
        nameplates = """
            W:SectionHeader(parent, "HEALTH BAR", y)
            W:DualRow(parent, y, smooth, EUI.BlankRowCfg())
            if ticks and animations then
                W:DualRow(parent, y, ticks, damage)
                W:DualRow(parent, y, heal, EUI.BlankRowCfg())
            end
        """
        self.assertEqual([(a.left, b.left) for _, a, b in findings(nameplates)],
                         [("smooth", "ticks")])
        fixed = """
            W:SectionHeader(parent, "HEALTH BAR", y)
            if ticks and animations then
                W:DualRow(parent, y, smooth, ticks)
                W:DualRow(parent, y, damage, heal)
            else
                W:DualRow(parent, y, smooth, EUI.BlankRowCfg())
            end
        """
        chat = """
            W:SectionHeader(parent, "EXTRAS", y)
            W:DualRow(parent, y, learned, EUI.BlankRowCfg())
            if not forever then
                W:DualRow(parent, y, flyout, EUI.BlankRowCfg())
            end
        """
        self.assertEqual([(a.left, b.left) for _, a, b in findings(chat)],
                         [("learned", "flyout")])
        chat_fixed = """
            W:SectionHeader(parent, "EXTRAS", y)
            local right
            if not forever then right = flyout end
            W:DualRow(parent, y, learned, right or EUI.BlankRowCfg())
        """
        for ticks in ("true", "false"):
            for animations in ("true", "false"):
                for forever in ("true", "false"):
                    with self.subTest(ticks=ticks, animations=animations, forever=forever):
                        flags = f"local ticks, animations, forever = {ticks}, {animations}, {forever}\n"
                        self.assertEqual(bool(list(findings(flags + nameplates))),
                                         ticks == animations == "true")
                        self.assertEqual(bool(list(findings(flags + chat))), forever == "false")
                        self.assertEqual(list(findings(flags + fixed + chat_fixed)), [])

    def test_helper_calls_share_parent_and_section(self):
        source = """
            local function AddRow(p, left, right)
                return W:DualRow(p, y, left, right)
            end
            local parentAlias = parent
            local add = AddRow
            local slot = EUI.BlankRowCfg()
            W:SectionHeader(parent, "EXTRAS", y)
            if enabled then add(parentAlias, {text = "First"}, slot) end
            if enabled then AddRow(parent, {text = "Next"}, second) end
        """
        [(section, first, second)] = findings(source)
        self.assertEqual((section, first.left, second.left), ("EXTRAS", "First", "Next"))
        self.assertEqual(list(findings(source.replace("if enabled then AddRow",
                                                       "if not enabled then AddRow"))), [])

    def test_conditionally_empty_alias_and_left_slot(self):
        source = """
            local left
            if all then left = {text = "Left"} else left = EUI.BlankRowCfg() end
            local right = {text = "Right"}
            local add = W.DualRow
            add(W, parent, y, left, right)
        """
        [(_, first, second)] = findings(source)
        self.assertEqual(first, second)
        self.assertEqual(first.right, "Right")
        self.assertEqual(list(findings("local all = true\n" + source)), [])

    def test_auxiliary_content_only_fills_the_region_it_uses(self):
        source = """
            local row = W:DualRow(parent, y, first, EUI.BlankRowCfg())
            local region = row._rightRegion
            EUI.BuildInlineButton(region, "Choose Zones", click)
            W:DualRow(parent, y, second, third)
        """
        self.assertEqual(list(findings(source)), [])
        self.assertEqual(len(list(findings(source.replace("_rightRegion", "_leftRegion")))), 1)

    def test_config_factory_and_table_parameters(self):
        source = """
            local function Slider(name)
                return { type = "slider", text = name }
            end
            local function Settings(p, opts)
                local slot = opts.right
                W:DualRow(p, y, Slider("First"), slot or EUI.BlankRowCfg())
            end
            Settings(parent, { right = Slider("Second") })
            W:DualRow(parent, y, third, fourth)
        """
        self.assertEqual(list(findings(source)), [])
        [(_, first, following)] = findings(source.replace('right = Slider("Second")', ""))
        self.assertEqual(first.left, '{ type = slider , text = name }')
        self.assertEqual(following.left, "third")

    def test_early_exit_and_exclusive_literal_conditions(self):
        source = """
            if mode == "small" then
                W:DualRow(parent, y, first, EUI.BlankRowCfg())
            end
            if mode == "large" then
                W:DualRow(parent, y, other, next)
            end
            if mode ~= "small" then return end
            W:DualRow(parent, y, more, last)
        """
        [(_, first, following)] = findings(source)
        self.assertEqual((first.left, following.left), ("first", "more"))

    def test_detects_split_micro_menu_rows_and_accepts_packing(self):
        prefix = """
            W:SectionHeader(parent, "MICRO MENU", y)
        """
        split = """
            local menuRow = W:DualRow(parent, y,
                {text = 'Menu Elements'}, iconStyleCfg or EllesmereUI . BlankRowCfg ())
            W:DualRow(parent, y, {text = 'Show Guild Notes'}, EllesmereUI.BlankRowCfg())
        """
        packed = """
            W:DualRow(parent, y, {text = 'Menu Elements'}, iconStyleCfg or notesCfg)
            if iconStyleCfg then
                W:DualRow(parent, y, notesCfg, EllesmereUI.BlankRowCfg())
            end
        """
        [(section, blank, following)] = findings(prefix + split)
        self.assertEqual((section, blank.left, following.left),
                         ("MICRO MENU", "Menu Elements", "Show Guild Notes"))
        self.assertEqual(list(findings(prefix + packed)), [])

    def test_final_blank_width_and_independent_streams(self):
        source = """
            W:SectionHeader(parent, "FIRST", y)
            W:DualRow(parent, y, one, EUI.BlankRowCfg())
            W:DualRow(parent, y, fullWidth, nil)
            W:DualRow(parent, y, final, {type = "label", text = ""})
            W:DualRow(otherParent, y, unrelated, second)
            W:SectionHeader(parent, "SECOND", y)
            W:DualRow(parent, y, first, second)
            W:DualRow(parent, y, last, EUI.BlankRowCfg())
        """
        self.assertEqual(list(findings(source)), [])

    def test_empty_label_inside_callback_page_is_detected(self):
        source = """
            RegisterPage("Test", function()
                W:SectionHeader(parent, "TEST", y)
                W:DualRow(parent, y, one, {type = 'spacer'})
                -- W:SectionHeader(parent, "comment", y)
                W:DualRow(parent, y, two, three)
            end)
        """
        [(section, blank, following)] = findings(source)
        self.assertEqual((section, blank.left, following.left), ("TEST", "one", "two"))

    def test_alternative_branches_are_not_treated_as_consecutive(self):
        source = """
            if condition then
                W:DualRow(parent, y, left, EllesmereUI.BlankRowCfg())
            else
                W:DualRow(parent, y, one, two)
            end
        """
        self.assertEqual(list(findings(source)), [])


if __name__ == "__main__":
    unittest.main()
