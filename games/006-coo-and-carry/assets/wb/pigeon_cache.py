#!/usr/bin/env python3
"""Rebuilds game 004's approved pigeon nodes into assets/wb/cache/pigeon/*.pkl for 006 previews only (reads 004's
build.py as a library; writes nothing inside games/004). Run once: python3 games/006-coo-and-carry/assets/wb/pigeon_cache.py"""
import importlib.util
import os
import pickle

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "..", "..", "004-bird-brain-heist", "assets", "pigeon", "build.py")
OUT = os.path.join(HERE, "cache", "pigeon")


def main():
    spec = importlib.util.spec_from_file_location("pigeon004", SRC)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    os.makedirs(OUT, exist_ok=True)
    for n in mod.ORDER:
        nd = mod.build(n)
        with open(os.path.join(OUT, n + ".pkl"), "wb") as fh:
            pickle.dump(nd, fh)


if __name__ == "__main__":
    main()
