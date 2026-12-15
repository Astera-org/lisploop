"""Check the serving-cost design with a fixed cap and varying chart depth."""
from pathlib import Path
import runpy

if __name__ == "__main__":
    runpy.run_path(str(Path(__file__).with_name("served.py")))["main"]("checkout")
