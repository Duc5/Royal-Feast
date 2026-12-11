#!/usr/bin/env python3
"""Moonpath solver for Level 4 (The Gilded Stag).

Reads data/levels/dark_forest.json, the same file the game loads, and checks
every claim the level design makes:

  * how many stone layouts exist and how many light the target (must be 1)
  * the fewest hits that solve each beat, from the chef's entry point
  * that no reachable position is a dead end
  * which places stray light can land (scars), and the scar-free order

Usage:  python3 tools/moonpath_solver.py            (prints a report)
        python3 tools/moonpath_solver.py --check    (exit 1 if a claim fails)

The rules here mirror scripts/puzzles/moon_board.gd exactly:
  - a hit tips a stone one cell away from the chef, only along its groove
  - a stone's face is the face of the tile it sits on: (x + y) even -> '/', odd -> '\\'
  - light travels cell by cell from the lantern and turns 90 degrees at a stone
  - light stops at the first cell that is not floor
"""
import itertools
import json
import os
import sys
from collections import deque

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIRS = {"N": (0, -1), "S": (0, 1), "E": (1, 0), "W": (-1, 0)}
SLASH = {"E": "N", "N": "E", "W": "S", "S": "W"}      # '/'
BACKSLASH = {"E": "S", "S": "E", "W": "N", "N": "W"}  # '\'
FLOOR = set(".Cwmgf")


def face(cell):
    return "/" if (cell[0] + cell[1]) % 2 == 0 else "\\"


class Level:
    def __init__(self, data):
        self.rows = data["rows"]
        self.w, self.h = data["size"]
        self.lanterns = {l["id"]: l for l in data["lanterns"]}
        self.stones = data["stones"]

    def char(self, cell):
        x, y = cell
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.rows[y][x]
        return "#"

    def is_floor(self, cell):
        return self.char(cell) in FLOOR

    def trace(self, lantern_id, stone_cells, opened=()):
        """Return (path, stop_cell, hit_target)."""
        lantern = self.lanterns[lantern_id]
        x, y = lantern["cell"]
        d = lantern["dir"]
        path = []
        for _ in range(self.w * self.h * 4):
            dx, dy = DIRS[d]
            x, y = x + dx, y + dy
            cell = (x, y)
            ch = self.char(cell)
            if ch == lantern["target"]:
                return path, cell, True
            if ch not in FLOOR and cell not in opened:
                return path, cell, False
            path.append(cell)
            if cell in stone_cells:
                d = SLASH[d] if face(cell) == "/" else BACKSLASH[d]
        return path, None, False


class Beat:
    """One puzzle beat: its stones, its lantern and where the chef enters."""

    def __init__(self, level, beat, lantern_id, entry):
        self.level = level
        self.stones = [s for s in level.stones if s["beat"] == beat]
        self.grooves = [[tuple(c) for c in s["groove"]] for s in self.stones]
        self.start = tuple(s["start"] for s in self.stones)
        self.lantern = lantern_id
        self.entry = entry

    def cells(self, state):
        return [g[i] for g, i in zip(self.grooves, state)]

    def lit(self, state):
        return self.level.trace(self.lantern, set(self.cells(state)))[2]

    def landing(self, state):
        return self.level.trace(self.lantern, set(self.cells(state)))[1]

    def reach(self, state, start):
        blocked = set(self.cells(state))
        seen, queue = {start}, deque([start])
        while queue:
            x, y = queue.popleft()
            for dx, dy in DIRS.values():
                n = (x + dx, y + dy)
                if n not in seen and self.level.is_floor(n) and n not in blocked:
                    seen.add(n)
                    queue.append(n)
        return seen

    def moves(self, state, chef):
        """Yield (stone index, new state, cell the chef stood on)."""
        reachable = self.reach(state, chef)
        occupied = set(self.cells(state))
        for i, k in enumerate(state):
            here = self.grooves[i][k]
            for j in (k - 1, k + 1):
                if 0 <= j < len(self.grooves[i]):
                    dest = self.grooves[i][j]
                    step = (dest[0] - here[0], dest[1] - here[1])
                    stand = (here[0] - step[0], here[1] - step[1])
                    if stand in reachable and dest not in occupied:
                        new = list(state)
                        new[i] = j
                        yield i, tuple(new), stand

    def explore(self):
        def key(state, chef):
            return state, min(self.reach(state, chef))

        start = key(self.start, self.entry)
        chef_at = {start: self.entry}
        edges, queue = {}, deque([start])
        while queue:
            k = queue.popleft()
            edges[k] = []
            if self.lit(k[0]):
                continue
            for _, new, stand in self.moves(k[0], chef_at[k]):
                nk = key(new, stand)
                edges[k].append(nk)
                if nk not in chef_at:
                    chef_at[nk] = stand
                    queue.append(nk)
        goals = {k for k in chef_at if self.lit(k[0])}
        back = {k: [] for k in chef_at}
        for a, bs in edges.items():
            for b in bs:
                back[b].append(a)
        alive, queue = set(goals), deque(goals)
        while queue:
            k = queue.popleft()
            for p in back[k]:
                if p not in alive:
                    alive.add(p)
                    queue.append(p)
        dist, prev, queue = {start: 0}, {start: None}, deque([start])
        while queue:
            k = queue.popleft()
            for n in edges[k]:
                if n not in dist:
                    dist[n], prev[n] = dist[k] + 1, k
                    queue.append(n)
        best = min(goals, key=lambda g: dist.get(g, 10 ** 9)) if goals else None
        route = []
        node = best
        while node is not None:
            route.append(node[0])
            node = prev.get(node)
        route.reverse()
        layouts = list(itertools.product(*[range(len(g)) for g in self.grooves]))
        return {
            "positions": len(chef_at),
            "dead": [k for k in chef_at if k not in alive],
            "fewest_hits": dist.get(best) if best else None,
            "route": route,
            "layouts": len(layouts),
            "solutions": [s for s in layouts if self.lit(s)],
            "landings": {self.landing(s) for s in layouts if not self.lit(s)},
        }

    def gentlest_route(self, length):
        """Among all routes of the given length that light the target, the one with fewest scars."""
        best = None

        def walk(route, chef):
            nonlocal best
            state = route[-1]
            if self.lit(state):
                scars = len(self.scars_along(route))
                if best is None or scars < best[0]:
                    best = (scars, list(route))
                return
            if len(route) > length:
                return
            for _, new, stand in self.moves(state, chef):
                if new not in route:
                    walk(route + [new], stand)

        walk([self.start], self.entry)
        return best[1] if best else []

    def scars_along(self, route):
        """Scar cells created by playing the given sequence of states."""
        start_landing = self.landing(route[0])
        scars = []
        for state in route[1:]:
            if self.lit(state):
                continue
            land = self.landing(state)
            if land != start_landing and land not in scars:
                scars.append(land)
        return scars


def describe(beat, route):
    names = [s["id"] for s in beat.stones]
    steps = []
    for a, b in zip(route, route[1:]):
        i = next(n for n in range(len(a)) if a[n] != b[n])
        here, there = beat.grooves[i][a[i]], beat.grooves[i][b[i]]
        d = {(1, 0): "east", (-1, 0): "west", (0, 1): "south", (0, -1): "north"}[(there[0] - here[0], there[1] - here[1])]
        steps.append(f"hit {names[i]} {d} -> {there} face {face(there)}")
    return steps


def main():
    with open(os.path.join(ROOT, "data", "levels", "dark_forest.json")) as f:
        level = Level(json.load(f))
    checks = []

    path = Beat(level, "path", "path", (6, 21))
    p = path.explore()
    print("PATH BEAT (teach)")
    print(f"  layouts {p['layouts']}, solutions {p['solutions']}, fewest hits {p['fewest_hits']}")
    for s in describe(path, p["route"]):
        print("   ", s)
    too_far = path.scars_along([path.start, (1,), (2,)])
    print(f"  rolling one tile too far scars: {too_far}")
    checks += [("path: exactly one lit layout", len(p["solutions"]) == 1),
               ("path: one hit opens the briar", p["fewest_hits"] == 1),
               ("path: too far scars the sapling", too_far == [(4, 18)] and level.char((4, 18)) == "p")]

    glade = Beat(level, "glade", "glade", (16, 9))
    g = glade.explore()
    print("GLADE BEAT (puzzle)")
    print(f"  layouts {g['layouts']}, solutions {len(g['solutions'])}, fewest hits {g['fewest_hits']}, "
          f"positions {g['positions']}, dead ends {len(g['dead'])}")
    for s in describe(glade, g["route"]):
        print("   ", s)
    gentle = glade.gentlest_route(g["fewest_hits"])
    print("  scar-free order:")
    for s in describe(glade, gentle):
        print("   ", s)
    scar_free = glade.scars_along(gentle)
    # playtest change: the glade has five stones now (lantern, low, ledge,
    # corner, tall) and the careless move is still the lantern stone going
    # north first, which throws the light out of the glade onto the path
    careless = [glade.start, (0, 3, 0, 2, 3)]
    careless_scars = glade.scars_along(careless)
    print(f"  scars along the scar-free order: {scar_free}")
    print(f"  scars if the lantern stone moves first: {careless_scars}")
    print(f"  every place wrong light can land: {sorted(c for c in g['landings'] if c)}")
    stored = tuple(st["solution"] for st in glade.stones)
    checks += [("glade: the level file's stored solution is the unique one", g["solutions"] == [stored]),
               ("path: the level file's stored solution is the unique one", p["solutions"] == [tuple(st["solution"] for st in path.stones)]),
               ("glade: 192 layouts", g["layouts"] == 192),
               ("glade: exactly one lit layout", len(g["solutions"]) == 1),
               ("glade: fewest hits is 10", g["fewest_hits"] == 10),
               ("glade: no dead ends", len(g["dead"]) == 0),
               ("glade: a 10-hit order leaves no scars", scar_free == [] and len(gentle) == 11),
               ("glade: moving the lantern stone first scars", careless_scars == [(16, 18)])]

    failed = [name for name, ok in checks if not ok]
    print("\nCHECKS")
    for name, ok in checks:
        print(f"  [{'ok' if ok else 'FAIL'}] {name}")
    if "--check" in sys.argv and failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
