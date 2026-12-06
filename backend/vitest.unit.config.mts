import { defineConfig } from "vitest/config";
import { fileURLToPath } from "node:url";

// Unit test fungsi murni (tanpa server/DB): npm run test:unit
export default defineConfig({
  resolve: { alias: { "@": fileURLToPath(new URL("./src", import.meta.url)) } },
  test: {
    include: ["tests/unit/**/*.test.ts"],
  },
});
