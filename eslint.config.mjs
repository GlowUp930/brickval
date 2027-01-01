import { defineConfig, globalIgnores } from "eslint/config";
import nextVitals from "eslint-config-next/core-web-vitals";
import nextTs from "eslint-config-next/typescript";

const SERVER_MODULES = /(?:^|\/)lib\/(?:anthropic|auth|backend-error-reporting|bricklink|brickset|cache|clerk-copy|ebay|frankfurter|revenuecat-entitlement|scan-gate|scan-request-access|signed-in-user|stripe|supabase)$/;
const SECRET_PUBLIC_NAME = /^NEXT_PUBLIC_\w*(?:SECRET|SERVICE_ROLE|PRIVATE|PASSWORD|TOKEN|CERT|API_KEY|ANTHROPIC|BRICKLINK|BRICKSET|EBAY)/;

const secrets = {
  rules: {
    "no-server-module-in-browser": {
      create(context) {
        const isBrowserCode =
          /\/src\/components\//.test(context.filename) ||
          context.sourceCode.ast.body.some((node) => node.directive === "use client");
        if (!isBrowserCode) return {};
        const check = (node) => {
          if (node.importKind === "type" || node.exportKind === "type") return;
          if (typeof node.source?.value === "string" && SERVER_MODULES.test(node.source.value)) {
            context.report({
              node,
              message: `"${node.source.value}" is server-only. Call it from a route in src/app/api and fetch that route instead.`,
            });
          }
        };
        return { ImportDeclaration: check, ImportExpression: check, ExportNamedDeclaration: check, ExportAllDeclaration: check };
      },
    },
    "no-secret-in-public-env": {
      create(context) {
        const check = (node, name) => {
          if (typeof name === "string" && SECRET_PUBLIC_NAME.test(name)) {
            context.report({
              node,
              message: `"${name}" would be sent to every visitor. Remove the NEXT_PUBLIC_ prefix and read it on the server.`,
            });
          }
        };
        return {
          Identifier: (node) => check(node, node.name),
          Literal: (node) => check(node, node.value),
        };
      },
    },
  },
};

const eslintConfig = defineConfig([
  ...nextVitals,
  ...nextTs,
  {
    files: ["src/**/*.{ts,tsx}", "*.{ts,mjs}"],
    plugins: { secrets },
    rules: {
      "secrets/no-server-module-in-browser": "error",
      "secrets/no-secret-in-public-env": "error",
    },
  },
  // Override default ignores of eslint-config-next.
  globalIgnores([
    // Default ignores of eslint-config-next:
    ".next/**",
    "out/**",
    "build/**",
    "next-env.d.ts",
    "brickval-mobile/**",
    "apps/expo-previous/**",
  ]),
]);

export default eslintConfig;
