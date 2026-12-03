export function normalizeCategoryName(value: string): string {
  const trimmed = value.trim().replace(/\s+/gu, ' ').toLowerCase();
  const [first, ...rest] = Array.from(trimmed);
  const name = first ? first.toUpperCase() + rest.join('') : '';
  if (!name) throw new Error('Enter a category name');
  if (Array.from(name).length > 30) throw new Error('Category names must be 30 characters or fewer');
  return name;
}
