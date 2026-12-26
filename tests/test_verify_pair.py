from pathlib import Path

import pytest

from toolcall_replay.cli import main


@pytest.mark.parametrize("change", ["report.json", "report.html", "missing"])
def test_verify_replays_without_overwriting_evidence(
    tmp_path: Path, change: str, capsys: pytest.CaptureFixture[str]
) -> None:
    suite = Path(__file__).resolve().parents[1] / "examples" / "synthetic-suite.json"
    args = [str(suite), "--output-dir", str(tmp_path)]
    verdict = main(["evaluate", *args])
    assert verdict == 1  # The example intentionally violates three rules.
    assert main(["verify", *args]) == 0
    assert "verdict=FAIL" in capsys.readouterr().out
    target = tmp_path / change
    if change == "missing":
        (tmp_path / "report.html").unlink()
    else:
        target.write_bytes(target.read_bytes() + b" ")
    before = {p.name: p.read_bytes() for p in tmp_path.iterdir()}
    assert main(["verify", *args]) == 2
    assert "REPORT_MISMATCH" in capsys.readouterr().err
    assert {p.name: p.read_bytes() for p in tmp_path.iterdir()} == before
