import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { userDate, isValidTimeZone } from '../utils/user-date';
import { updateProfileSchema } from '../modules/users/users.validation';
import { loginSchema, registerSchema } from '../modules/auth/auth.validation';
import { normalizeEmail } from '../utils/email';

describe('User-local dates (offline)', () => {
  for (const [zone, instant, expected] of [
    ['Asia/Colombo', '2026-11-09T19:30:00Z', '2026-11-10'], // 01:00 local
    ['America/Los_Angeles', '2026-11-11T01:00:00Z', '2026-11-10'], // 17:00 local
    ['Pacific/Auckland', '2026-11-10T12:00:00Z', '2026-11-11'],
    ['Asia/Colombo', '2026-11-10T18:29:59Z', '2026-11-10'],
    ['Asia/Colombo', '2026-11-10T18:30:00Z', '2026-11-11'],
    ['Pacific/Auckland', '2026-12-31T11:00:00Z', '2027-01-01'],
    ['America/Los_Angeles', '2026-07-11T00:00:00Z', '2026-07-10'], // daylight saving
    ['Invalid/Zone', '2026-11-10T23:00:00Z', '2026-11-10'],
  ]) it(zone + ' at ' + instant, () => assert.equal(userDate(new Date(instant), zone), expected));
  it('defaults missing zones to UTC', () => {
    assert.equal(userDate(new Date('2026-11-11T01:00:00Z')), '2026-11-11');
    assert.equal(userDate(new Date('2026-11-11T01:00:00Z'), null), '2026-11-11');
  });
  it('keeps a California evening plan eligible despite the later UTC date', () => {
    assert.equal('2026-11-10' < userDate(new Date('2026-11-11T01:00:00Z'), 'America/Los_Angeles'), false);
  });
});

describe('Schedule and email validation (offline)', () => {
  it('accepts legacy totals, separate fields, partial edits and real zones', () => {
    for (const input of [{ routineMinutes: 91 }, { morningRoutineMinutes: 45, windDownMinutes: 46 },
      { windDownMinutes: 30 }, { timeZone: 'Asia/Colombo' }, { timeZone: 'UTC' }]) {
      assert.equal(updateProfileSchema.safeParse(input).success, true);
    }
  });
  it('rejects ambiguous routines, out-of-range values and invalid zones', () => {
    for (const input of [{ routineMinutes: 90, morningRoutineMinutes: 45 }, { morningRoutineMinutes: 721 },
      { windDownMinutes: -1 }, { routineMinutes: 1441 }, { timeZone: 'Invalid/Zone' }, { timeZone: '+05:30' }]) {
      assert.equal(updateProfileSchema.safeParse(input).success, false);
    }
    assert.equal(isValidTimeZone(''), false);
  });
  it('normalizes email identically in service helper and both request schemas', () => {
    const input = { email: ' TEST@EXAMPLE.COM ', password: 'Password123!', displayName: 'Test' };
    assert.equal(normalizeEmail(input.email), 'test@example.com');
    assert.equal(loginSchema.parse(input).email, 'test@example.com');
    assert.equal(registerSchema.parse(input).email, 'test@example.com');
  });
});
