import assert from 'node:assert/strict';

/** Shared response checks for manually run live scripts; no connection on import. */
export function assertProfileSchedule(value: unknown, morning: number, windDown: number, timeZone = 'UTC'): void {
  const profile = value as Record<string, unknown>;
  assert.equal(profile.morningRoutineMinutes, morning);
  assert.equal(profile.windDownMinutes, windDown);
  assert.equal(profile.routineMinutes, morning + windDown);
  assert.equal(profile.timeZone, timeZone);
}
