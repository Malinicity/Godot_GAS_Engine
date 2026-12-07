"""Equivalence checks for the exact duplication comparison optimizations."""
from __future__ import annotations

import itertools
import random
import sys
import unittest
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from lib import duplication_matching as matching
from lib.duplication_units import Category, Unit


class MatchingEquivalenceTests(unittest.TestCase):
    def test_scores_equal_reference_on_seeded_signed_histograms(self):
        rng = random.Random(20261207)
        for _ in range(1000):
            left = {key: rng.randint(-3, 9) for key in rng.sample(range(20), rng.randrange(21))}
            right = {key: rng.randint(-3, 9) for key in rng.sample(range(20), rng.randrange(21))}
            keys = set(left) | set(right)
            denominator = sum(max(left.get(key, 0), right.get(key, 0)) for key in keys)
            numerator = sum(min(left.get(key, 0), right.get(key, 0)) for key in keys)
            expected = numerator / denominator if denominator else 1.0
            self.assertEqual(matching.weighted(left, right), expected)
            a, b = frozenset(map(str, left)), frozenset(map(str, right))
            self.assertEqual(matching.jaccard(a, b), len(a & b) / len(a | b) if a | b else 1.0)

    def test_empty_and_disjoint_inputs(self):
        self.assertEqual(matching.weighted({}, {}), 1.0)
        self.assertEqual(matching.weighted({"first": 2}, {"second": 3}), 0.0)
        self.assertEqual(matching.jaccard(frozenset(), frozenset()), 1.0)

    def test_candidate_pairs_equal_brute_force_with_language_and_owner_caps(self):
        rng = random.Random(72)
        units = [
            Unit(
                str(index), str(index % 3), str(index), 1, 9, (),
                frozenset(str(key) for key in rng.sample(range(15), 4)),
                Counter(), Category.EXECUTABLE, frozenset(),
            )
            for index in range(40)
        ]
        for cross_language, cap in itertools.product((False, True), (1, 3, 8, 40)):
            policy = matching.MatchPolicy(max_feature_owners=cap, cross_language=cross_language)
            expected = set()
            for i, j in itertools.combinations(range(len(units)), 2):
                left, right = units[i], units[j]
                bucket = matching.bucket_key(left, policy)
                if bucket != matching.bucket_key(right, policy):
                    continue
                for feature in left.shingles & right.shingles:
                    owners = sum(
                        feature in unit.shingles and matching.bucket_key(unit, policy) == bucket
                        for unit in units
                    )
                    if owners <= cap:
                        expected.add((i, j))
                        break
            self.assertEqual(matching.candidate_pairs(units, policy), expected)


if __name__ == "__main__":
    unittest.main()
