import { defineConfig } from "vitest/config";

// Unit test fungsi murni (tanpa server/DB): npm run test:unit
export default defineConfig({
  test: {
    include: ["tests/unit/**/*.test.ts"],
  },
});
