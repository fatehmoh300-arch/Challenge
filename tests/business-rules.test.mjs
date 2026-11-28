import test from "node:test";
import assert from "node:assert/strict";
import {
  isFastingDate,
  maxPointsForDate,
  pointsFromCompletions,
  isFullDay,
  maximumPointsForRange,
  isGoalActiveOnDate,
  assignCompetitionRanks,
} from "../src/lib/scoring.js";

test("fasting eligibility is limited to Monday and Thursday", () => {
  assert.equal(isFastingDate("2026-11-30"), true);
  assert.equal(isFastingDate("2026-12-03"), true);
  assert.equal(isFastingDate("2026-12-01"), false);
  assert.equal(isFastingDate("2026-12-06"), false);
});

test("challenge point ceiling is calculated from its own configured goals", () => {
  const goals = [
    { id: "read", points: 3, is_active: true, is_required: true },
    { id: "walk", points: 2, is_active: true, is_required: true },
    { id: "fast", points: 1, is_active: true, is_required: false, is_fasting: true },
  ];
  assert.equal(maxPointsForDate("2026-12-01", goals), 5);
  assert.equal(maxPointsForDate("2026-12-03", goals), 6);
  assert.equal(maxPointsForDate("2026-12-03", goals.slice(0, 2)), 5);
});

test("inactive goals and goals outside their active dates do not add points", () => {
  const goals = [
    { id: "one", points: 4, is_active: false, is_required: true },
    { id: "two", points: 2, is_active: true, is_required: true, active_from: "2026-12-05" },
    { id: "three", points: 3, is_active: true, is_required: false, active_until: "2026-12-04" },
  ];
  assert.equal(maxPointsForDate("2026-12-04", goals), 3);
  assert.equal(maxPointsForDate("2026-12-05", goals), 2);
});

test("earned points use the point award frozen on each completion", () => {
  const completions = [
    { habit_id: "read", points_awarded: 3 },
    { habit_id: "walk", points_awarded: 2 },
  ];
  const goals = [
    { id: "read", points: 10 },
    { id: "walk", points: 1 },
  ];
  assert.equal(pointsFromCompletions(completions), 5);
  assert.equal(pointsFromCompletions([]), 0);
});

test("a full day requires all required goals but not optional fasting", () => {
  const goals = [
    { id: "read", points: 2, is_active: true, is_required: true },
    { id: "walk", points: 1, is_active: true, is_required: true },
    { id: "fast", points: 1, is_active: true, is_required: false, is_fasting: true },
  ];
  assert.equal(isFullDay([{ habit_id: "read" }], goals, "2026-12-03"), false);
  assert.equal(isFullDay([{ habit_id: "read" }, { habit_id: "walk" }], goals, "2026-12-03"), true);
});

test("maximum range points are based on the configured challenge goals", () => {
  const goals = [
    { id: "a", points: 2, is_active: true, is_required: true },
    { id: "fast", points: 1, is_active: true, is_required: false, is_fasting: true },
  ];
  assert.equal(maximumPointsForRange("2026-11-30", "2026-12-01", goals), 5);
});


test("deactivated goals retain their historical active window", () => {
  const goal = {
    id: "historic",
    points: 4,
    is_active: false,
    is_required: true,
    active_from: "2026-11-01",
    active_until: "2026-11-10",
  };
  assert.equal(isGoalActiveOnDate(goal, "2026-11-10"), true);
  assert.equal(isGoalActiveOnDate(goal, "2026-11-11"), false);
  assert.equal(isGoalActiveOnDate({ ...goal, active_until: null }, "2026-11-05"), false);
});

test("competition ranks share ties and skip occupied places", () => {
  const ranked = assignCompetitionRanks([
    { user_id: "c", display_name: "ج", points: 80 },
    { user_id: "a", display_name: "أ", points: 100 },
    { user_id: "b", display_name: "ب", points: 100 },
    { user_id: "d", display_name: "د", points: 60 },
  ]);
  assert.deepEqual(ranked.map((row) => [row.user_id, row.competition_rank]), [
    ["a", 1],
    ["b", 1],
    ["c", 3],
    ["d", 4],
  ]);
});

test("three-way tie at the third place remains a shared third place", () => {
  const ranked = assignCompetitionRanks([
    { user_id: "a", display_name: "أ", points: 120 },
    { user_id: "b", display_name: "ب", points: 100 },
    { user_id: "c", display_name: "ج", points: 90 },
    { user_id: "d", display_name: "د", points: 90 },
    { user_id: "e", display_name: "هـ", points: 90 },
  ]);
  assert.deepEqual(ranked.map((row) => row.competition_rank), [1, 2, 3, 3, 3]);
});


test("point totals never fall back to completion row counts without goal definitions", () => {
  assert.equal(pointsFromCompletions([
    { habit_id: "a", points_awarded: 7 },
    { habit_id: "b", points_awarded: 0 },
  ], []), 7);
});


test("missing frozen award contributes zero and never reads mutable goal points", () => {
  assert.equal(pointsFromCompletions([
    { habit_id: "old-goal", points_awarded: null },
    { habit_id: "unknown-goal" },
  ]), 0);
});

test("pending and rejected evidence never earns points or completes a required goal", () => {
  const completions = [
    { habit_id: "read", points_awarded: 7, review_status: "pending" },
    { habit_id: "walk", points_awarded: 3, review_status: "rejected" },
    { habit_id: "stretch", points_awarded: 2, review_status: "approved" },
  ];
  const goals = [
    { id: "read", is_active: true, is_required: true, points: 7 },
    { id: "walk", is_active: true, is_required: true, points: 3 },
    { id: "stretch", is_active: true, is_required: false, points: 2 },
  ];
  assert.equal(pointsFromCompletions(completions), 2);
  assert.equal(isFullDay(completions, goals, "2026-11-28"), false);
  assert.equal(
    isFullDay([
      { habit_id: "read", review_status: "approved" },
      { habit_id: "walk", review_status: "approved" },
    ], goals, "2026-11-28"),
    true,
  );
});
