"""Regression tests for the CFG component analysis used by the lifter."""
import random
import sys
import unittest
from pathlib import Path

CORE = Path(__file__).resolve().parents[1] / 'catlog' / 'luraph' / 'core'
sys.path.insert(0, str(CORE))
import structure


def naive_components(nodes, graph):
    nodes = set(nodes)
    reach = {}
    for node in nodes:
        visited = set()
        todo = [node]
        while todo:
            current = todo.pop()
            if current in visited or current not in nodes:
                continue
            visited.add(current)
            todo.extend(graph[current])
        reach[node] = visited
    left = set(nodes)
    out = set()
    while left:
        node = next(iter(left))
        component = frozenset(x for x in left if x in reach[node] and node in reach[x])
        out.add(component)
        left.difference_update(component)
    return out


class LuraphComponentsTests(unittest.TestCase):
    def test_random_graphs_match_reachability_oracle(self):
        rng = random.Random(12345)
        for size in range(1, 26):
            for _ in range(8):
                graph = {i: [j for j in range(size + 1) if rng.random() < 0.12]
                         for i in range(size)}
                nodes = list(graph)
                rng.shuffle(nodes)
                actual = {frozenset(c) for c in structure.sccs(nodes, graph.__getitem__)}
                self.assertEqual(actual, naive_components(nodes, graph))

    def test_generator_input_and_out_of_graph_edges(self):
        graph = {0: [1, 9], 1: [0], 2: [2]}
        actual = structure.sccs((n for n in [2, 0, 1]), graph.__getitem__)
        self.assertEqual(actual, [{2}, {0, 1}])

    def test_large_cycle_without_recursion(self):
        count = 12000
        actual = structure.sccs(list(range(count)), lambda n: [(n + 1) % count])
        self.assertEqual(len(actual), 1)
        self.assertEqual(len(actual[0]), count)


if __name__ == '__main__':
    unittest.main()
