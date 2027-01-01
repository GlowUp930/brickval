import assert from "node:assert/strict";
import test from "node:test";
import { lotReply } from "../src/lib/lot-guess";

test("the reply follows the live total, not a fixed answer", () => {
  assert.equal(lotReply(9309, 0), "Worth $53 more than your best guess.");
  assert.equal(lotReply(9309, 1), "Worth $14 more than your best guess.");
  assert.equal(lotReply(9309, 2), "You got it.");
});

test("a total in a lower range is explained the other way round", () => {
  assert.equal(lotReply(6050, 1), "You got it.");
  assert.equal(lotReply(6050, 2), "Worth $19 less than your lowest guess.");
  assert.equal(lotReply(3100, 1), "Worth $9 less than your lowest guess.");
});

test("a total between two printed ranges belongs to the lower one", () => {
  assert.equal(lotReply(7950, 1), "You got it.");
  assert.equal(lotReply(7950, 2), "Worth $1 less than your lowest guess.");
  assert.equal(lotReply(4000, 1), "You got it.");
  assert.equal(lotReply(4050, 0), "Worth $1 more than your best guess.");
});
