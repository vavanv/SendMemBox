'use strict';

// Exercise the shared validators without child processes or a database.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { canonicalId, searchTerms, validateNote } = require('../sendmembox.cjs');

const note = { decision: 'Keep café exports local', reason: 'Preserve Unicode', author: 'Fixture' };

test('note validation preserves Unicode and defaults the optional reference', () => {
  assert.deepEqual(validateNote(note), { ...note, reference: '' });
  const formatted = { ...note, reason: 'First line\r\n\tSecond line', reference: 'docs/notes.md' };
  assert.deepEqual(validateNote(formatted), formatted);
});

test('note validation rejects missing fields, oversized fields, and unexpected properties', () => {
  for (const field of ['decision', 'reason', 'author']) {
    const requiredField = new RegExp('Invalid note field: ' + field);
    assert.throws(() => validateNote({ ...note, [field]: undefined }), requiredField);
    assert.throws(() => validateNote({ ...note, [field]: ' \t\n' }), requiredField);
  }
  assert.throws(() => validateNote({ ...note, reference: 42 }), /Invalid note field: reference/);
  assert.throws(() => validateNote({ ...note, approved: true }), /Unexpected note field/);
  assert.throws(() => validateNote([]), /Use a JSON note object/);
});

test('note validation enforces each field limit', () => {
  const limits = { decision: 600, reason: 1800, reference: 240, author: 80 };
  for (const [field, limit] of Object.entries(limits)) {
    const atLimit = 'a'.repeat(limit);
    assert.equal(validateNote({ ...note, [field]: atLimit })[field], atLimit);
    assert.throws(() => validateNote({ ...note, [field]: atLimit + 'a' }), new RegExp('Invalid note field: ' + field));
  }
});

test('note validation rejects likely credentials and display controls', () => {
  assert.throws(() => validateNote({ ...note, reason: 'password=synthetic-test' }), /Likely credential detected/);
  assert.throws(() => validateNote({ ...note, decision: 'unsafe\u202e text' }), /Invalid note field: decision/);
});

test('search tokens treat FTS operators as text and enforce query limits', () => {
  assert.equal(searchTerms('café café OR (exports*)'), '"café" OR "OR" OR "exports"');
  assert.equal(searchTerms('東京–42'), '"東京" OR "42"');
  assert.throws(() => searchTerms('??'), /one to twenty search terms/);
  assert.throws(() => searchTerms(Array.from({ length: 21 }, (_, index) => 'word' + index).join(' ')), /one to twenty search terms/);
  assert.throws(() => searchTerms('a'.repeat(301)), /up to 300 characters/);
  assert.throws(() => searchTerms(42), /up to 300 characters/);
});

test('search accepts exactly twenty distinct terms and a 300-character query', () => {
  const terms = Array.from({ length: 20 }, (_, index) => 'word' + index);
  assert.equal(searchTerms([...terms, ...terms].join(' ')), terms.map(term => '"' + term + '"').join(' OR '));
  const longest = 'a'.repeat(300);
  assert.equal(searchTerms(longest), '"' + longest + '"');
});

test('UUID validation normalizes uppercase and rejects non-string IDs', () => {
  assert.equal(canonicalId('AEFA0C02-5432-2345-8765-123456789ABC', 'note'), 'aefa0c02-5432-2345-8765-123456789abc');
  assert.throws(() => canonicalId(null, 'session'), /valid session ID/);
  assert.throws(() => canonicalId(' aefa0c02-5432-2345-8765-123456789abc', 'note'), /valid note ID/);
  assert.throws(() => canonicalId('aefa0c02-5432-2345-8765-123456789abg', 'note'), /valid note ID/);
});
