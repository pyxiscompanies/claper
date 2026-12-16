import assert from "node:assert/strict";
import test from "node:test";
import AnswerCounter from "../js/answer_counter.mjs";

test("tracks each answer on mount, input and update", () => {
  const boxes = ["one", "second"].map((value) => {
    const input = { value };
    const counter = {};
    return { input, counter, querySelector: (selector) => selector === "textarea" ? input : counter };
  });
  let listener;
  const el = {
    querySelectorAll: () => boxes,
    addEventListener: (_, callback) => { listener = callback; },
    removeEventListener: (_, callback) => { assert.equal(callback, listener); }
  };
  const hook = { ...AnswerCounter, el };
  hook.mounted();
  assert.deepEqual(boxes.map((box) => box.counter.textContent), [3, 6]);
  boxes[1].input.value = "changed";
  listener();
  assert.deepEqual(boxes.map((box) => box.counter.textContent), [3, 7]);
  boxes[0].counter.textContent = 0;
  hook.updated();
  assert.equal(boxes[0].counter.textContent, 3);
  hook.destroyed();
  hook.el = null;
  hook.updated();
  hook.destroyed();
});
