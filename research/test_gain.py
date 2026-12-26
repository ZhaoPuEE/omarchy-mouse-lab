"""Synthetic trials only. No device observations or file I/O."""

import io
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest.mock import patch

if __package__:
    from . import gain
else:
    import gain


def synthetic_rows():
    for speed, ms in (("slow", 500), ("medium", 200), ("fast", 100)):
        for mode in ("baseline", "enabled"):
            for mouse, px in (("M1", 200), ("M2", 300), ("M3", 240)):
                if mode == "enabled" and speed != "fast":
                    px = 220
                for trial in range(1, 21):
                    yield f"{mouse},{mode},{speed},{trial},20,{ms},{px}"


def analyze(rows):
    stream = io.StringIO(gain.HEADER + "\n" + "\n".join(rows))
    output = io.StringIO()
    with redirect_stdout(output):
        status = gain.report(gain.read_trials(stream))
    return status, output.getvalue()


class SyntheticGainTests(unittest.TestCase):
    @patch.object(gain.Path, "is_file", return_value=True)
    @patch.object(gain.Path, "open")
    def test_read_only_cli(self, open_file, _):
        data = gain.HEADER + "\n" + "\n".join(synthetic_rows())
        with redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
            open_file.return_value = io.StringIO(data)
            self.assertEqual(gain.main(["synthetic.csv"]), 0)
            open_file.assert_called_once_with("r", encoding="utf-8-sig", newline="")
            open_file.return_value = io.StringIO(gain.HEADER)
            self.assertEqual(gain.main(["synthetic.csv"]), 1)
            open_file.return_value = io.StringIO("bad header")
            with self.assertRaises(SystemExit) as error:
                gain.main(["synthetic.csv"])
            self.assertEqual(error.exception.code, 2)

    def test_worst_pair_and_speed_layers(self):
        status, output = analyze(synthetic_rows())
        self.assertEqual(status, 0)
        self.assertIn("slow baseline pair=M1/M2 gap_px_at_20mm=100.000 error_pct=40.000", output)
        self.assertIn("slow reduction_pp=40.000", output)
        self.assertIn("fast reduction_pp=0.000", output)

    def test_normalization_mad_and_regression(self):
        rows = list(synthetic_rows())
        for i in range(20):
            mm, g = (19.8, 9) if i < 10 else (20.2, 11)
            rows[i] = f"M1,baseline,slow,{i+1},{mm},{mm*25},{mm*g}"
        rows[60:80] = [row.replace(",220", ",110") for row in rows[60:80]]
        _, output = analyze(rows)
        self.assertIn("slow baseline M1 20 40.00 10.0000 1.0000", output)
        self.assertIn("slow reduction_pp=-26.667", output)

    def test_incomplete_design(self):
        rows = list(synthetic_rows())
        for sample, reason in (([], "two mice"), (rows[:20], "two mice"),
                               (rows[:-1], "M3 enabled fast n=19/20"),
                               (rows[60:], "M1 baseline slow n=0/20")):
            status, output = analyze(sample)
            self.assertEqual(status, 1)
            self.assertIn(reason, output)
            self.assertNotIn("reduction_pp", output)

    def test_invalid_input(self):
        row = "M1,baseline,slow,1,20,500,200"
        with self.assertRaisesRegex(ValueError, "duplicate"):
            analyze([row, row])
        with self.assertRaisesRegex(ValueError, "header"):
            gain.read_trials(io.StringIO(gain.HEADER + ",serial\n"))
        for old, new in (("M1", "device"), ("baseline", "other"), ("slow", "fast"),
                         (",1,", ",01,"), (",20,", ",21,"), ("500", "0"),
                         ("500", "nan"), ("200", "inf"), ("200", "-1"), ("200", "2,x")):
            with self.subTest(new=new), self.assertRaises(ValueError):
                analyze([row.replace(old, new)])


if __name__ == "__main__":
    unittest.main()
