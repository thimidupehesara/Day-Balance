import { like, notLike, or } from 'drizzle-orm';
import { categories } from '../../db/schema';

const CUSTOM_PREFIX = 'custom:';

function escapeLikePattern(value: string): string {
  return value.replace(/[\\%_]/g, '\\$&');
}

export const customCategoryPrefix = (userId: string): string =>
  `${CUSTOM_PREFIX}${userId}:`;

/**
 * Extracts the owner user ID encoded in a legacy custom category ID (`custom:<userId>:<uuid>`).
 * Built-in categories do not start with `custom:` and return `null`.
 */
export function getCategoryOwnerUserId(categoryId: string): string | null {
  if (!categoryId.startsWith(CUSTOM_PREFIX)) {
    return null;
  }
  const rest = categoryId.slice(CUSTOM_PREFIX.length);
  const sepIndex = rest.indexOf(':');
  if (sepIndex <= 0 || sepIndex === rest.length - 1) {
    return '';
  }
  return rest.slice(0, sepIndex);
}

export const canUseCategory = (
  userId: string,
  ownerUserId: string | null,
): boolean => ownerUserId === null || (Boolean(userId) && ownerUserId === userId);

export const canUseCategoryId = (
  userId: string,
  categoryId: string,
): boolean => canUseCategory(userId, getCategoryOwnerUserId(categoryId));

export const builtinCategoryCondition = () =>
  notLike(categories.id, `${CUSTOM_PREFIX}%`);

export const ownedCustomCategoryCondition = (userId: string) =>
  like(categories.id, `${CUSTOM_PREFIX}${escapeLikePattern(userId)}:%`);

export const categoryAccessCondition = (userId: string) =>
  or(builtinCategoryCondition(), ownedCustomCategoryCondition(userId));
