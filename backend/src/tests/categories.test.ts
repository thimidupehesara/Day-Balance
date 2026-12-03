import { normalizeCategoryName } from '../modules/categories/category-name';
import { MAX_CUSTOM_CATEGORIES } from '../modules/categories/categories.constants';
import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createCategorySchema } from '../modules/categories/categories.validation';
import {
  canUseCategory,
  canUseCategoryId,
  customCategoryPrefix,
  getCategoryOwnerUserId,
} from '../modules/categories/category-access';

describe('Private custom categories (offline)', () => {
  it('accepts and trims names and descriptions', () => {
    const result = createCategorySchema.parse({ name: '  Guitar  ', description: ' Practice daily ' });
    assert.equal(result.name, 'Guitar');
    assert.equal(result.description, 'Practice daily');
    assert.equal(result.color, '#A9CEC6');
  });
  it('rejects empty or oversized names and arbitrary fields or colors', () => {
    for (const input of [{name:' '}, {name:'x'.repeat(41)}, {name:'Guitar', color:'red'},
      {name:'Guitar', id:'academic'}, {name:'Guitar', userId:'another-user'},
      {name:'Guitar', description:'x'.repeat(101)}]) {
      assert.equal(createCategorySchema.safeParse(input).success, false);
    }
  });
  it('allows built-ins and the exact owner regardless of category ID format', () => {
    assert.equal(canUseCategory('user-a', null), true);
    assert.equal(canUseCategory('user-a', 'user-a'), true);
    assert.equal(canUseCategory('user-b', 'user-a'), false);
    assert.equal(canUseCategory('user', 'user-a'), false);
    assert.equal(canUseCategory('user-a', 'user-a-forged'), false);
  });
  it('enforces ownership on legacy custom:<userId>:<uuid> category IDs', () => {
    assert.equal(getCategoryOwnerUserId('academic'), null);
    assert.equal(getCategoryOwnerUserId('custom:user-a:123'), 'user-a');
    assert.equal(getCategoryOwnerUserId('custom:'), '');
    assert.equal(canUseCategoryId('user-a', 'academic'), true);
    assert.equal(canUseCategoryId('user-a', customCategoryPrefix('user-a') + '123'), true);
    assert.equal(canUseCategoryId('user-b', customCategoryPrefix('user-a') + '123'), false);
    assert.equal(canUseCategoryId('user', customCategoryPrefix('user-a') + '123'), false);
    assert.equal(canUseCategoryId('user-a', 'custom:user-a-forged:123'), false);
    assert.equal(canUseCategoryId('user-a', 'custom:'), false);
  });
  it('normalizes repeated spaces and casing, rejects empty and long names', () => {
    assert.equal(normalizeCategoryName('  gUITAR   PRACTICE  '), 'Guitar practice');
    assert.equal(normalizeCategoryName('read\tAND\nREST'), 'Read and rest');
    assert.equal(normalizeCategoryName('a'.repeat(30)).length, 30);
    assert.equal(Array.from(normalizeCategoryName('🌙'.repeat(30))).length, 30);
    assert.throws(() => normalizeCategoryName(' '.repeat(5)));
    assert.throws(() => normalizeCategoryName('a'.repeat(31)));
    assert.equal(MAX_CUSTOM_CATEGORIES, 20);
  });
});
