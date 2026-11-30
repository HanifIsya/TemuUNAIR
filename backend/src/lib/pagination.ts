import { z } from "zod";

export const PaginationSchema = z.object({
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(20),
});

export type Pagination = z.infer<typeof PaginationSchema>;

export function offsetOf(p: Pagination): number {
  return (p.page - 1) * p.limit;
}

export function paged<T>(items: T[], p: Pagination, total: number) {
  return { items, page: p.page, limit: p.limit, total };
}
