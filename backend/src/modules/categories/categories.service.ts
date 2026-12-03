import { randomUUID } from 'node:crypto';
import { and, asc, eq, inArray, sql } from 'drizzle-orm';
import { db } from '../../db/connection';
import { categories, userCategories, users } from '../../db/schema';
import { MAX_CUSTOM_CATEGORIES } from './categories.constants';
import { CreateCategoryInput } from './categories.validation';
import {
  builtinCategoryCondition,
  canUseCategoryId,
  categoryAccessCondition,
  ownedCustomCategoryCondition,
} from './category-access';
import { normalizeCategoryName } from './category-name';

export interface Category {
  id: string;
  name: string;
  description: string;
  color: string;
  icon: string;
  sortOrder: number;
}

export class CategoriesService {
  static async getAllCategories(): Promise<Category[]> {
    return db
      .select()
      .from(categories)
      .where(builtinCategoryCondition())
      .orderBy(asc(categories.sortOrder));
  }

  static async getAvailableCategories(userId: string): Promise<Category[]> {
    return db
      .select()
      .from(categories)
      .where(categoryAccessCondition(userId))
      .orderBy(asc(categories.sortOrder), asc(categories.name));
  }

  static async validateCategoryAccess(
    userId: string,
    categoryIds: string[],
  ): Promise<void> {
    const uniqueIds = Array.from(new Set(categoryIds));
    if (uniqueIds.length === 0) return;

    const existing = await db
      .select({ id: categories.id })
      .from(categories)
      .where(inArray(categories.id, uniqueIds));

    if (
      existing.length !== uniqueIds.length ||
      existing.some((cat) => !canUseCategoryId(userId, cat.id))
    ) {
      const err = new Error('One or more invalid category IDs provided');
      (err as any).statusCode = 400;
      throw err;
    }
  }

  static async createCustomCategory(
    userId: string,
    input: CreateCategoryInput,
  ): Promise<Category> {
    const name = normalizeCategoryName(input.name);

    return db.transaction(async (tx) => {
      // Serialize creations for this user so duplicate names and limits hold under concurrency.
      await tx
        .select({ id: users.id })
        .from(users)
        .where(eq(users.id, userId))
        .for('update');

      const owned = await tx
        .select({ id: categories.id })
        .from(categories)
        .where(ownedCustomCategoryCondition(userId));

      if (owned.length >= MAX_CUSTOM_CATEGORIES) {
        const err = new Error(
          `You can add up to ${MAX_CUSTOM_CATEGORIES} custom categories`,
        );
        (err as any).statusCode = 400;
        throw err;
      }

      const duplicate = await tx
        .select({ id: categories.id })
        .from(categories)
        .where(
          and(
            categoryAccessCondition(userId),
            sql`lower(${categories.name}) = lower(${name})`,
          ),
        );

      if (duplicate.length > 0) {
        const err = new Error('A category with this name already exists');
        (err as any).statusCode = 409;
        throw err;
      }

      const [category] = await tx
        .insert(categories)
        .values({
          id: `custom:${userId}:${randomUUID()}`,
          name,
          description: input.description,
          color: input.color,
          icon: 'category',
          sortOrder: 100 + owned.length,
        })
        .returning();

      await tx.insert(userCategories).values({
        userId,
        categoryId: category.id,
      });

      return category;
    });
  }

  static async getUserCategories(userId: string): Promise<Category[]> {
    return db
      .select({
        id: categories.id,
        name: categories.name,
        description: categories.description,
        color: categories.color,
        icon: categories.icon,
        sortOrder: categories.sortOrder,
      })
      .from(userCategories)
      .innerJoin(categories, eq(userCategories.categoryId, categories.id))
      .where(
        and(
          eq(userCategories.userId, userId),
          categoryAccessCondition(userId),
        ),
      )
      .orderBy(asc(categories.sortOrder));
  }

  static async setUserCategories(
    userId: string,
    categoryIds: string[],
  ): Promise<Category[]> {
    const uniqueIds = Array.from(new Set(categoryIds));

    await this.validateCategoryAccess(userId, uniqueIds);

    // Replace user's selected categories atomically
    await db.transaction(async (tx) => {
      await tx
        .select({ id: users.id })
        .from(users)
        .where(eq(users.id, userId))
        .for('update');

      await tx.delete(userCategories).where(eq(userCategories.userId, userId));

      if (uniqueIds.length > 0) {
        await tx.insert(userCategories).values(
          uniqueIds.map((categoryId) => ({
            userId,
            categoryId,
          })),
        );
      }
    });

    return this.getUserCategories(userId);
  }
}
