from pathlib import Path
import argparse


class Study:
    def __init__(self, source):
        self.root = Path(source).resolve()
        if not (self.root / "SOURCE_DATA_MAP.csv").is_file():
            raise FileNotFoundError("Supply the extracted Code_and_Data directory.")

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False

    def file(self, key):
        return self.root / key.removeprefix("Code_and_Data/")

    def read(self, key):
        return self.file(key).read_bytes()

    def open(self, key):
        return self.file(key).open("rb")

    def namelist(self):
        folder = self.root / "analysis/04_results/formal/records"
        return ["Code_and_Data/" + p.relative_to(self.root).as_posix()
                for d in folder.iterdir() if d.is_dir()
                for p in d.iterdir() if p.is_file()]


def arguments(quant=False):
    parser = argparse.ArgumentParser(description="Read the extracted study data and write a separate result table.")
    parser.add_argument("source", type=Path, help="Extracted Code_and_Data directory")
    parser.add_argument("output", type=Path, help="Directory for new CSV output")
    if quant:
        parser.add_argument("--bits", type=int, choices=[12,14,16], default=14)
    args = parser.parse_args()
    args.output.mkdir(exist_ok=True, parents=True)
    return args
