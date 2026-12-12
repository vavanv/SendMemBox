'use strict';

// Exercise the shared validators without child processes or a database.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { canonicalId, searchTerms, validateNote } = require('../sendmembox.cjs');

const note = { decision: 'Keep café exports local', reason: 'Preserve Unicode', author: 'Fixture' };

test('note validation preserves Unicode and defaults the optional reference', () => {
  assert.deepEqual(validateNote(note), { ...note, reference: '' });
  assert.equal(validateNote({ ...note, decision: 'a'.repeat(600) }).decision.length, 600);
});

test('note validation rejects missing fields, oversized fields, and unexpected properties', () => {
  assert.throws(() => validateNote({ ...note, author: ' ' }), /Invalid note field: author/);
  assert.throws(() => validateNote({ ...note, decision: 'a'.repeat(601) }), /Invalid note field: decision/);
  assert.throws(() => validateNote({ ...note, approved: true }), /Unexpected note field/);
  assert.throws(() => validateNote([]), /Use a JSON note object/);
});

test('note validation rejects likely credentials and display controls', () => {
  assert.throws(() => validateNote({ ...note, reason: 'password=synthetic-test' }), /Likely credential detected/);
  assert.throws(() => validateNote({ ...note, decision: 'unsafe\u202e text' }), /Invalid note field: decision/);
});

test('search tokens treat FTS operators as text and enforce query limits', () => {
  assert.equal(searchTerms('café café OR (exports*)'), '"café" OR "OR" OR "exports"');
  assert.throws(() => searchTerms('??'), /one to twenty search terms/);
  assert.throws(() => searchTerms(Array.from({ length: 21 }, (_, index) => 'word' + index).join(' ')), /one to twenty search terms/);
  assert.throws(() => searchTerms('a'.repeat(301)), /up to 300 characters/);
});

test('UUID validation normalizes uppercase and rejects non-string IDs', () => {
  assert.equal(canonicalId('AEFA0C02-5432-2345-8765-123456789ABC', 'note'), 'aefa0c02-5432-2345-8765-123456789abc');
  assert.throws(() => canonicalId(null, 'session'), /valid session ID/);
});
