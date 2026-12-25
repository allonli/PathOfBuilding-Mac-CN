"""在独立 Windows 桌面用随包 PowerShell 辅助程序核对更新控件。"""
from pathlib import Path
import sys
import tempfile
import desktop

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT.parent / "tests"))
from check_package_window import driver


def main():
    with tempfile.TemporaryDirectory(dir=HERE, prefix="update-window-") as tmp:
        app = Path(tmp) / "测试 空格" / "双语版"
        source = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "app"
        desktop.copy_clean(source, app)
        (app / "Profile/language").write_text("zh\n")
        with (app / "Launch.lua").open("a", encoding="utf-8") as file:
            file.write(driver())
        events = app / "events.txt"
        try:
            desktop.run(app, timeout=60, check_update=True)
        finally:
            if events.exists():
                print(events.read_text(encoding="utf-8"))
        assert events.read_text(encoding="utf-8").splitlines()[-1] == "PASS"


if __name__ == "__main__":
    main()
