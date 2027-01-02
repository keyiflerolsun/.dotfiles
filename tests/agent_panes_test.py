#!/usr/bin/env python3
# Bu araç @keyiflerolsun tarafından | @KekikAkademi için yazılmıştır.

"""agent_panes denetimi: python3 tests/agent_panes_test.py (depo kökünden).

Araç geçici HOME'daki uydurma oturum dosyalarıyla ve kendi tmux sunucusunda koşar; açık oturumlara dokunmaz.
"""

import json, os, shutil, subprocess, tempfile, unittest
from pathlib import Path

TOOL    = Path(__file__).resolve().parent.parent / ".dots/.local/bin/agent_panes"
SESSION = "11111111-2222-3333-4444-555555555555"


@unittest.skipUnless(shutil.which("tmux"), "tmux yok")
class AgentPanes(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home     = Path(temp.name)
        self.sessions = self.home / ".claude/sessions"
        self.sessions.mkdir(parents=True)
        self.env = {**os.environ, "HOME": temp.name, "TMUX_TMPDIR": temp.name}
        self.env.pop("TMUX", None)
        self.tmux("-f", "/dev/null", "new-session", "-d", "-s", "ana", "sleep 60")
        self.addCleanup(self.tmux, "kill-server")
        self.tmux("split-window", "-d", "-t", "ana", "sleep 60")
        self.panes = self.tmux("list-panes", "-a", "-F", "#{pane_id}").split()

    def run_(self, *command):
        return subprocess.run(command, env=self.env, capture_output=True, text=True, check=True).stdout

    def tmux(self, *args):
        return self.run_("tmux", *args)

    def session(self, pane, status, pid=None, session=SESSION):
        data = {"pid" : pid or os.getpid(), "tmux" : f"Claude:@0.{pane}", "sessionId" : session} | ({"status" : status} if status else {})
        (self.sessions / f"{pane[1:]}.json").write_text(json.dumps(data))

    def states(self):
        self.run_(TOOL, "mark")
        return self.tmux("list-panes", "-t", "ana", "-F", "#{@agent_state}").split("\n")[:-1]

    def test_each_pane_keeps_its_own_state(self):
        first, second = self.panes
        self.assertEqual(self.states(), ["", ""])
        self.session(first, "busy")
        self.session(second, "idle")
        self.assertEqual(self.states(), ["busy", "idle"])
        self.session(second, "shell")
        self.assertEqual(self.states(), ["busy", "idle"])
        self.session(second, None)  # açılmakta olan oturum
        self.assertEqual(self.states(), ["busy", ""])
        self.session(first, "waiting")
        (self.sessions / f"{second[1:]}.json").unlink()
        self.assertEqual(self.states(), ["waiting", ""])

    def test_agy_state_comes_from_its_title_while_it_runs(self):
        agy = self.home / "agy"
        shutil.copy(shutil.which("sleep"), agy)
        self.tmux("respawn-pane", "-k", "-t", self.panes[1], f"exec {agy} 60")
        for mark, state in (("\uf013", "busy"), ("\uf0f3", "waiting"), ("\uf00c", "idle"), ("başka", "")):
            self.tmux("select-pane", "-t", self.panes[1], "-T", f"{mark} agy")
            self.assertEqual(self.states(), ["", state])

        self.tmux("select-pane", "-t", self.panes[0], "-T", "\uf013 agy")
        self.assertEqual(self.states(), ["", ""])

    def test_dead_and_half_written_sessions_are_skipped(self):
        first, second = self.panes
        dead = subprocess.Popen(["true"])
        dead.wait()
        self.session(first, "busy", pid=dead.pid)
        (self.sessions / "yarim.json").write_text('{"pid": ')
        self.assertEqual(self.run_(TOOL), "")

    def test_save_rewrites_only_agent_panes(self):
        window        = self.tmux("display-message", "-p", "-t", "ana", "#{window_index}").strip()
        first, second = self.tmux("list-panes", "-t", "ana", "-F", "#{pane_index}").split()
        self.session(self.panes[0], "busy")
        row    = "pane\tana\t{}\t1\t:*\t{}\tad\t:/tmp\t1\t{}\t:{}"
        record = self.home / "kayit.txt"
        kept   = [
            row.format(window, second, "nvim", "nvim a.txt"),
            row.format("9", first, "claude", "claude"),
            "window\tana\t0\t:a\t1\t:*\tx\t:",
            "state\tana\t"
        ]
        record.write_text("\n".join([row.format(window, first, "claude", "uv run kopru"), *kept]) + "\n")
        self.run_(TOOL, "save", record)
        self.assertEqual(record.read_text().splitlines(), [row.format(window, first, "claude", f"claude --resume {SESSION}"), *kept])

    def test_save_keeps_the_permission_mode(self):
        self.session(self.panes[0], "busy")
        window, index = self.tmux("display-message", "-p", "-t", self.panes[0], "#{window_index} #{pane_index}").split()
        record        = self.home / "kayit.txt"
        row           = f"pane\tana\t{window}\t1\t:*\t{index}\tad\t:/tmp\t1\tclaude\t:claude "
        for before in ("--dangerously-skip-permissions", f"--dangerously-skip-permissions --resume {SESSION}", "-c --dangerously-skip-permissions"):
            record.write_text(f"{row}{before}\n")
            self.run_(TOOL, "save", record)
            self.assertEqual(record.read_text(), f"{row}--dangerously-skip-permissions --resume {SESSION}\n")

    def test_save_never_writes_a_foreign_command(self):
        self.session(self.panes[0], "busy", session="x; rm -rf ~")
        window, index = self.tmux("display-message", "-p", "-t", self.panes[0], "#{window_index} #{pane_index}").split()
        record        = self.home / "kayit.txt"
        text          = f"pane\tana\t{window}\t1\t:*\t{index}\tad\t:/tmp\t1\tclaude\t:claude\n"
        record.write_text(text)
        self.run_(TOOL, "save", record)
        self.assertEqual(record.read_text(), text)


if __name__ == "__main__":
    unittest.main()
