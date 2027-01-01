#!/usr/bin/env python3
"""site/ is a static page: its version, links, ids and facts must be true."""

from __future__ import annotations

import re
import unittest
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "site"
REPO = "https://github.com/pedroknigge/documentation-manager"
SKILL_MD = ROOT / "skills/documentation-manager/SKILL.md"
AUDIT = ROOT / "skills/documentation-manager/scripts/audit-claims.sh"


class Page(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.ids: list[str] = []
        self.links: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        for key, value in attrs:
            if key == "id":
                self.ids.append(value or "")
            elif key in ("href", "src"):
                self.links.append(value or "")


def skill_version() -> str:
    text = SKILL_MD.read_text(encoding="utf-8")
    match = re.search(r'^\s*version:\s*"([^"]+)"', text, re.MULTILINE)
    if not match:
        raise AssertionError("SKILL.md metadata.version not found")
    return match.group(1)


def core_invariant_count() -> int:
    text = SKILL_MD.read_text(encoding="utf-8")
    block = text.split("## Core invariants (all modes)", 1)[1].split("\n## ", 1)[0]
    return len(re.findall(r"^\d+\.\s+\*\*", block, re.MULTILINE))


class SiteTests(unittest.TestCase):
    def setUp(self) -> None:
        self.version = skill_version()
        self.html = (SITE / "index.html").read_text(encoding="utf-8")
        self.llms = (SITE / "llms.txt").read_text(encoding="utf-8")
        self.audit = AUDIT.read_text(encoding="utf-8")
        self.page = Page()
        self.page.feed(self.html)

    def test_version_is_the_release_version(self) -> None:
        for name, text in (("index.html", self.html), ("llms.txt", self.llms)):
            named = set(re.findall(r"\b\d+\.\d+\.\d+\b", text))
            self.assertEqual(named, {self.version}, f"update the version in site/{name}")
        self.assertIn(f'"softwareVersion": "{self.version}"', self.html)

    def test_install_command_is_the_readme_command(self) -> None:
        self.assertIn("npx skills add pedroknigge/documentation-manager", self.html)
        self.assertIn("npx skills add pedroknigge/documentation-manager", self.llms)

    def test_fx_host_is_documented(self) -> None:
        for name, text in (("index.html", self.html), ("llms.txt", self.llms)):
            self.assertIn("fx", text, f"site/{name} missing fx host")
            self.assertIn("$documentation-manager", text, f"site/{name} missing fx invoke token")
        self.assertIn("Install the documentation-manager Agent Skill", self.llms)
        prompt_at = self.llms.find("Paste this prompt into the coding agent first")
        npx_at = self.llms.find("npx skills add pedroknigge/documentation-manager")
        self.assertGreater(prompt_at, -1, "llms.txt missing agent-prompt-first install heading")
        self.assertGreater(npx_at, prompt_at, "llms.txt must put the agent prompt before platform commands")

    def test_links_and_ids_resolve(self) -> None:
        self.assertEqual(len(self.page.ids), len(set(self.page.ids)), "duplicate id")
        links = self.page.links + re.findall(r"\]\((\S+?)\)", self.llms)
        for link in links:
            if link.startswith("#"):
                self.assertIn(link[1:], self.page.ids, link)
            elif link.startswith(f"{REPO}/blob/main/"):
                self.assertTrue((ROOT / link.split("/blob/main/")[1]).is_file(), link)
            elif not link.startswith(("https://", "http://", "mailto:")):
                target = link.split("#", 1)[0]
                if target:
                    self.assertTrue((SITE / target).is_file(), link)

    def test_required_site_assets_exist(self) -> None:
        for name in ("assets/styles.css", "assets/main.js", "assets/favicon.svg", "assets/og.png"):
            self.assertTrue((SITE / name).is_file(), name)

    def test_stats_match_the_package(self) -> None:
        invariants = core_invariant_count()
        self.assertIn(
            f'<span class="stat__value">{invariants}</span>'
            '<span class="stat__label">core invariants in SKILL.md</span>',
            self.html,
        )
        for flag in ("--list-claims", "--upsert-claims", "--record-haken", "--cascade-recommend"):
            self.assertIn(flag, self.audit)
            self.assertIn(flag, self.html)
        self.assertIn('<span class="stat__value">4</span><span class="stat__label">on-demand loops on audit-claims.sh</span>', self.html)
        self.assertIn('<span class="stat__value">5</span><span class="stat__label">claim verdicts in the matrix</span>', self.html)
        self.assertIn("0</span><span class=\"stat__label\">network calls in the local gate</span>", self.html)
        for verdict in ("OK", "Partial", "Missing", "Contradicted", "Unverifiable"):
            self.assertIn(verdict, self.html)

    def test_gate_contract_is_stated(self) -> None:
        # The gate rule must match the script's documented behavior.
        self.assertIn("Verdict=Contradicted", self.html)
        self.assertIn("Severity=critical", self.html)
        self.assertIn("critical_contradicted", self.audit)

    def test_llms_txt_covers_helpers_and_gate(self) -> None:
        for flag in ("--list-claims", "--upsert-claims", "--record-haken", "--cascade-recommend", "--group-by provenance"):
            self.assertIn(flag, self.llms)
        self.assertIn("Verdict=Contradicted", self.llms)
        self.assertIn("Severity=critical", self.llms)
        self.assertIn("air-gapped", self.llms.lower())


if __name__ == "__main__":
    unittest.main()
