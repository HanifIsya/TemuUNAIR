export interface CategoryRow {
  id: string;
  slug: string;
  name: string;
  sort_order: number;
  active: boolean;
}

export const toCategoryDto = (c: CategoryRow) => ({
  id: Number(c.id),
  slug: c.slug,
  name: c.name,
  sortOrder: c.sort_order,
  active: c.active,
});

/** "Jam Tangan Pintar" → "jam-tangan-pintar". */
export function slugify(name: string): string {
  return name
    .toLowerCase()
    .normalize("NFKD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}
